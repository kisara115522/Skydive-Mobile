// Synthetic and local only. No display, microphone, network, or file input.
import Foundation
import VideoToolbox
import CoreText

let fps = 60
let warmup = 30
let samples = 300

func check(_ status: OSStatus, _ step: String) {
    guard status == noErr else { fatalError("\(step) failed: \(status)") }
}

func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }

// Render a deterministic mock editor once. Move a viewport down it at 4 px/frame.
func template(width: Int, height: Int) -> [UInt8] {
    let rows = height + (warmup + samples) * 4
    var plane = [UInt8](repeating: 32, count: width * rows)
    plane.withUnsafeMutableBytes { bytes in
        let c = CGContext(data: bytes.baseAddress, width: width, height: rows, bitsPerComponent: 8,
                          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                          bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        let font = CTFontCreateWithName("Menlo" as CFString, 21, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.87, alpha: 1)
        ]
        for i in 0..<(rows / 32) {
            let content = String(format: "%04d    let updates = buffer.latest(frame: %07d)  // 中文  O0 Il1 {} [] () -> 0x%08X", i, i * 319, i * 733)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: content, attributes: attrs))
            for offset in stride(from: 14, to: width, by: 1180) {
                c.textPosition = CGPoint(x: offset, y: i * 32 + 7)
                CTLineDraw(line, c)
            }
        }
    }
    return plane
}

final class Results: @unchecked Sendable {
    private let lock = NSLock()
    private var durations: [Double] = []
    private var totalBytes = 0
    func append(frame: Int, start: UInt64, status: OSStatus, sample: CMSampleBuffer?) {
        let end = now()
        check(status, "callback")
        guard frame >= warmup, let sample = sample, CMSampleBufferDataIsReady(sample) else { return }
        lock.lock()
        defer { lock.unlock() }
        durations.append(Double(end - start) / 1_000_000)
        totalBytes += CMSampleBufferGetTotalSampleSize(sample)
    }
    func report(_ label: String, elapsed: Double) {
        lock.lock()
        defer { lock.unlock() }
        let sorted = durations.sorted()
        guard !sorted.isEmpty else { fatalError("No frames") }
        func p(_ percent: Int) -> Double { sorted[(sorted.count * percent + 99) / 100 - 1] }
        let mbps = Double(totalBytes * 8 * fps) / Double(samples) / 1_000_000
        print(label, String(format: "frames=%d/%d p50=%.2fms p95=%.2fms p99=%.2fms max=%.2fms payload=%.2fMbps paced=%.2ffps",
                           sorted.count, samples, p(50), p(95), p(99), sorted.last!, mbps, Double(samples + warmup) / elapsed))
        precondition(sorted.count == samples, "Missing measured output frames")
    }
}

func measure(_ width: Int, _ height: Int, _ mbps: Int) {
    let pixels = template(width: width, height: height)
    let spec: [CFString: Any] = [
        kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
        kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true
    ]
    let attrs: [CFString: Any] = [
        kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        kCVPixelBufferWidthKey: width, kCVPixelBufferHeightKey: height,
        kCVPixelBufferIOSurfacePropertiesKey: [:] as [String: Any]
    ]
    var out: VTCompressionSession?
    check(VTCompressionSessionCreate(allocator: nil, width: Int32(width), height: Int32(height),
        codecType: kCMVideoCodecType_H264, encoderSpecification: spec as CFDictionary,
        imageBufferAttributes: attrs as CFDictionary, compressedDataAllocator: nil,
        outputCallback: nil, refcon: nil, compressionSessionOut: &out), "create")
    let session = out!
    defer { VTCompressionSessionInvalidate(session) }
    let settings: [CFString: Any] = [
        kVTCompressionPropertyKey_RealTime: true,
        kVTCompressionPropertyKey_AllowFrameReordering: false,
        kVTCompressionPropertyKey_ExpectedFrameRate: fps,
        kVTCompressionPropertyKey_AverageBitRate: mbps * 1_000_000,
        kVTCompressionPropertyKey_MaxKeyFrameInterval: fps * 2
    ]
    for (key, value) in settings {
        check(VTSessionSetProperty(session, key: key, value: value as CFTypeRef), key as String)
    }
    check(VTCompressionSessionPrepareToEncodeFrames(session), "prepare")
    // RequireHardwareAcceleratedVideoEncoder makes creation fail if only software is available.
    let pool = VTCompressionSessionGetPixelBufferPool(session)!
    let results = Results()
    let start = now()
    for frame in 0..<(warmup + samples) {
        let target = start + UInt64(frame) * 1_000_000_000 / UInt64(fps)
        let current = now()
        if current < target { Thread.sleep(forTimeInterval: Double(target - current) / 1e9) }
        autoreleasepool {
            var item: CVPixelBuffer?
            check(CVPixelBufferPoolCreatePixelBuffer(nil, pool, &item), "buffer")
            let buffer = item!
            check(CVPixelBufferLockBaseAddress(buffer, []), "lock")
            let y = CVPixelBufferGetBaseAddressOfPlane(buffer, 0)!
            let pitch = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
            pixels.withUnsafeBytes { raw in
                let src = raw.baseAddress!.advanced(by: width * frame * 4)
                for row in 0..<height { memcpy(y + pitch * row, src + width * row, width) }
            }
            memset(CVPixelBufferGetBaseAddressOfPlane(buffer, 1)!, 128,
                   CVPixelBufferGetBytesPerRowOfPlane(buffer, 1) * CVPixelBufferGetHeightOfPlane(buffer, 1))
            check(CVPixelBufferUnlockBaseAddress(buffer, []), "unlock")
            let pts = CMTime(value: Int64(frame), timescale: Int32(fps))
            let duration = CMTime(value: 1, timescale: Int32(fps))
            let sent = now()
            check(VTCompressionSessionEncodeFrame(session, imageBuffer: buffer, presentationTimeStamp: pts,
                duration: duration, frameProperties: nil, infoFlagsOut: nil) { status, _, sample in
                results.append(frame: frame, start: sent, status: status, sample: sample)
            }, "encode")
        }
    }
    check(VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid), "drain")
    let elapsed = Double(now() - start) / 1e9 + 1.0 / Double(fps)
    results.report("\(width)x\(height)@\(fps) H264 hardware target=\(mbps)Mbps", elapsed: elapsed)
}

measure(1920, 1080, 12)
measure(2560, 1440, 20)
measure(3024, 1964, 30)
