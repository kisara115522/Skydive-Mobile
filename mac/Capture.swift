import Foundation
import CoreGraphics
import ScreenCaptureKit
import VideoToolbox

enum Failure: Error {
    case unavailable(String)
    case status(OSStatus)
}
func check(_ status: OSStatus) throws {
    if status != noErr { throw Failure.status(status) }
}

extension Data {
    mutating func appendBE<T: FixedWidthInteger>(_ value: T) {
        var big = value.bigEndian
        Swift.withUnsafeBytes(of: &big) { append(contentsOf: $0) }
    }
}

// Convert the AVCC sample to Annex B and repeat SPS/PPS with every IDR.
func annexB(_ sample: CMSampleBuffer, key: Bool) throws -> Data {
    guard let format = sample.formatDescription, let block = sample.dataBuffer else {
        throw Failure.unavailable("missing H.264 sample")
    }
    var out = Data()
    let start: UInt32 = 1
    if key {
        var count = 0
        try check(CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: 0,
            parameterSetPointerOut: nil, parameterSetSizeOut: nil, parameterSetCountOut: &count, nalUnitHeaderLengthOut: nil))
        for i in 0..<count {
            var ptr: UnsafePointer<UInt8>?
            var n = 0
            try check(CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: i,
                parameterSetPointerOut: &ptr, parameterSetSizeOut: &n, parameterSetCountOut: nil, nalUnitHeaderLengthOut: nil))
            guard let ptr else { throw Failure.unavailable("parameter set") }
            out.appendBE(start)
            out.append(ptr, count: n)
        }
    }
    let length = CMBlockBufferGetDataLength(block)
    var bytes = Data(count: length)
    try bytes.withUnsafeMutableBytes { dst in
        guard let address = dst.baseAddress else { throw Failure.unavailable("empty block") }
        try check(CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: address))
        var offset = 0
        while offset + 4 <= length {
            let n = Int(UInt32(bigEndian: dst.loadUnaligned(fromByteOffset: offset, as: UInt32.self)))
            guard n > 0, offset + 4 + n <= length else { throw Failure.unavailable("invalid NAL") }
            dst.storeBytes(of: start.bigEndian, toByteOffset: offset, as: UInt32.self)
            offset += 4 + n
        }
        if offset != length { throw Failure.unavailable("trailing bytes") }
    }
    out.append(bytes)
    return out
}

final class Grabber: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "DiveRelay.screen", qos: .userInteractive)
    private let slots = DispatchSemaphore(value: 2)
    private let writer = DispatchQueue(label: "DiveRelay.pipe", qos: .userInitiated)
    private var latest: CVPixelBuffer?
    private var forceNext = true
    private var last: UInt64 = 0
    private var lastKey: UInt64 = 0
    private let session: VTCompressionSession
    private var timer: DispatchSourceTimer?
    init(_ width: Int, _ height: Int, _ rate: Int) throws {
        let spec: [CFString: Any] = [
            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true
        ]
        var encoder: VTCompressionSession?
        try check(VTCompressionSessionCreate(allocator: nil, width: Int32(width), height: Int32(height),
            codecType: kCMVideoCodecType_H264, encoderSpecification: spec as CFDictionary,
            imageBufferAttributes: nil, compressedDataAllocator: nil, outputCallback: nil,
            refcon: nil, compressionSessionOut: &encoder))
        guard let encoder else { throw Failure.unavailable("H264 hardware") }
        session = encoder
        super.init()
        let settings: [CFString: Any] = [
            kVTCompressionPropertyKey_RealTime: true,
            kVTCompressionPropertyKey_AllowFrameReordering: false,
            kVTCompressionPropertyKey_ProfileLevel: kVTProfileLevel_H264_Baseline_AutoLevel,
            kVTCompressionPropertyKey_ExpectedFrameRate: 60,
            kVTCompressionPropertyKey_AverageBitRate: rate,
            kVTCompressionPropertyKey_MaxKeyFrameInterval: 120
        ]
        for (key,value) in settings {
            try check(VTSessionSetProperty(session, key: key, value: value as CFTypeRef))
        }
        try check(VTCompressionSessionPrepareToEncodeFrames(session))
    }

    func runTimer() {
        // Static screens need a following frame to release jitter buffers and recover loss.
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(40))
        t.setEventHandler { [weak self] in
            guard let s = self, let pixel = s.latest else { return }
            let now = DispatchTime.now().uptimeNanoseconds
            if s.forceNext || now - s.last > 38_000_000 { s.encode(pixel, now) }
        }
        timer = t
        t.resume()
    }
    func requestKey() { queue.async { self.forceNext = true } }
    func stop() {
        timer?.cancel()
        queue.sync { latest = nil }
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
        VTCompressionSessionInvalidate(session)
    }
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        fputs("ScreenCaptureKit stopped\n", stderr)
        exit(2)
    }
    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sample.isValid,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let state = attachments.first?[.status] as? Int,
              let status = SCFrameStatus(rawValue: state) else { return }
        if status == .blank || status == .stopped || status == .suspended { exit(3) }
        guard status == .complete, let b = sample.imageBuffer else { return }
        latest = b
        encode(b, DispatchTime.now().uptimeNanoseconds)
    }
    private func encode(_ buffer: CVPixelBuffer, _ now: UInt64) {
        guard now > last + 500_000, slots.wait(timeout: .now()) == .success else { return }
        last = now
        let force = forceNext || now - lastKey > 2_000_000_000
        if force { forceNext = false; lastKey = now }
        let props = force ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
        let ts = CMTime(value: Int64(now), timescale: 1_000_000_000)
        let result = VTCompressionSessionEncodeFrame(session, imageBuffer: buffer, presentationTimeStamp: ts,
            duration: .invalid, frameProperties: props, infoFlagsOut: nil) { [self] err, _, sample in
            guard err == noErr, let sample else { slots.signal(); requestKey(); return }
            do {
                let a = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
                let key = !(a?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false)
                let data = try annexB(sample, key: key)
                var record = Data()
                record.appendBE(UInt32(data.count))
                record.appendBE(now)
                record.append(key ? 1 : 0)
                record.append(data)
                let packet = record
                writer.async { [self] in
                    do { try FileHandle.standardOutput.write(contentsOf: packet) }
                    catch { exit(0) }
                    slots.signal()
                }
            } catch { exit(4) }
        }
        if result != noErr { slots.signal(); exit(5) }
    }
}

@main
struct Capture {
    static func main() async {
        do { try await run() }
        catch { fputs("Capture: \(error)\n", stderr); exit(1) }
    }
    static func run() async throws {
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            throw Failure.unavailable("Allow screen recording for the launching terminal, then restart.")
        }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        if CommandLine.arguments.contains("--list") {
            for d in content.displays {
                print("\(d.displayID) \(d.width)x\(d.height)\(d.displayID == CGMainDisplayID() ? " main" : "")")
            }
            return
        }
        let args = Array(CommandLine.arguments.dropFirst())
        let id = args.first.flatMap(UInt32.init) ?? CGMainDisplayID()
        guard let d = content.displays.first(where: { $0.displayID == id }) else {
            throw Failure.unavailable("display")
        }
        let maxWidth = args.count > 1 ? Int(args[1]) ?? 1920 : 1920
        let rate = args.count > 2 ? Int(args[2]) ?? 12 : 12
        let w = min(3840,max(320,maxWidth)) / 2 * 2
        let h = (w * d.height / d.width) / 2 * 2
        let handler = try Grabber(w,h,min(max(rate,2),60)*1_000_000)
        let filter = SCContentFilter(display: d, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.captureResolution = .best
        config.width = w
        config.height = h
        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        config.minimumFrameInterval = CMTime(value: 1,timescale: 60)
        config.queueDepth = 5
        config.capturesAudio = false
        config.showsCursor = true
        let stream = SCStream(filter: filter, configuration: config, delegate: handler)
        try stream.addStreamOutput(handler,type: .screen,sampleHandlerQueue: handler.queue)
        try await stream.startCapture()
        handler.runTimer()
        for try await line in FileHandle.standardInput.bytes.lines {
            if line == "quit" { break }
            if line == "key" { handler.requestKey(); continue }
            let n = line.split(separator: " ").compactMap { Double($0) }
            guard n.count == 3, n.allSatisfy({$0.isFinite}) else { continue }
            let zoom = max(1, min(4,n[2]))
            let side = 1/zoom
            let x = min(1-side,max(0,n[0]-side/2))
            let y = min(1-side,max(0,n[1]-side/2))
            config.sourceRect = CGRect(x:x*Double(d.width),y:y*Double(d.height),
                width:side*Double(d.width),height:side*Double(d.height))
            try await stream.updateConfiguration(config)
            handler.requestKey()
        }
        try? await stream.stopCapture()
        handler.stop()
    }
}
