import AVFoundation
import UIKit

final class VideoSurface: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
    var display: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
}

// All packet work stays on the socket delegate's serial queue. The display
// renderer accepts samples off the main thread and owns decoder selection.
final class VideoDecoder {
    private let renderer: AVSampleBufferVideoRenderer
    private var format: CMVideoFormatDescription?
    private var waitingForIDR = true
    private var previous: UInt32?
    var resolution: (Int, Int) = (0, 0)
    var frames = 0

    init(renderer: AVSampleBufferVideoRenderer) {
        self.renderer = renderer
    }

    func consume(_ packet: Data) -> Bool {
        guard packet.count > 13 else { return false }
        let seq = packet.word(0)
        let key = packet[8] == 1
        defer { previous = seq }
        if let previous, seq != previous &+ 1 { waitingForIDR = true }
        if renderer.status == .failed || renderer.requiresFlushToResumeDecoding {
            renderer.flush()
            waitingForIDR = true
        }
        guard !waitingForIDR || key else { return false }
        guard renderer.isReadyForMoreMediaData else {
            waitingForIDR = true
            return false
        }
        let pts = CMTime(value: Int64(packet.word(4)), timescale: 90_000)
        guard let bytes = avcc(packet), let format,
              let sample = makeSample(bytes, pts, format) else {
            waitingForIDR = true
            return false
        }
        waitingForIDR = false
        renderer.enqueue(sample)
        frames += 1
        return true
    }

    private func avcc(_ packet: Data) -> Data? {
        let prefix = Data([0, 0, 0, 1])
        guard packet.word(9) == 1 else { return nil }
        var sps: Data?, pps: Data?
        var output = Data(capacity: packet.count)
        var pos = 13
        while pos < packet.count {
            let end = packet.range(of: prefix, in: pos..<packet.count)?.lowerBound ?? packet.count
            guard end > pos else { return nil }
            let range = pos..<end
            switch packet[pos] & 31 {
            case 7: sps = packet.subdata(in: range)
            case 8: pps = packet.subdata(in: range)
            default:
                output.appendWord(UInt32(range.count))
                output.append(packet[range])
            }
            pos = end + 4
        }
        if let sps, let pps {
            var desc: CMVideoFormatDescription?
            let status = sps.withUnsafeBytes { a in
                pps.withUnsafeBytes { b in
                    CMVideoFormatDescriptionCreateFromH264ParameterSets(
                        allocator: kCFAllocatorDefault, parameterSetCount: 2,
                        parameterSetPointers: [a.bindMemory(to: UInt8.self).baseAddress!,
                                               b.bindMemory(to: UInt8.self).baseAddress!],
                        parameterSetSizes: [a.count, b.count], nalUnitHeaderLength: 4,
                        formatDescriptionOut: &desc)
                }
            }
            guard status == noErr, let desc else { return nil }
            let size = CMVideoFormatDescriptionGetDimensions(desc)
            guard size.width > 0, size.height > 0, size.width <= 8192, size.height <= 8192 else { return nil }
            resolution = (Int(size.width), Int(size.height))
            format = desc
        }
        return output.isEmpty ? nil : output
    }

    private func makeSample(_ data: Data, _ pts: CMTime, _ format: CMVideoFormatDescription) -> CMSampleBuffer? {
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: data.count,
            blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
            dataLength: data.count, flags: 0, blockBufferOut: &block) == noErr,
            let block else { return nil }
        let copied = data.withUnsafeBytes {
            CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: block,
                                          offsetIntoDestination: 0, dataLength: $0.count)
        }
        guard copied == noErr else { return nil }
        var sample: CMSampleBuffer?
        var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: pts, decodeTimeStamp: .invalid)
        var size = data.count
        guard CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format, sampleCount: 1,
            sampleTimingEntryCount: 1, sampleTimingArray: &timing,
            sampleSizeEntryCount: 1, sampleSizeArray: &size, sampleBufferOut: &sample) == noErr, let sample else { return nil }
        if let attributes = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true) as? [NSMutableDictionary] {
            attributes.first?[kCMSampleAttachmentKey_DisplayImmediately] = true
        }
        return sample
    }
}
