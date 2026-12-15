import AVFoundation

/// An engine is created for each press. No audio graph runs while idle.
final class Microphone {
    private var engine: AVAudioEngine?
    private let session = AVAudioSession.sharedInstance()

    func start(id: UInt32, relay: Relay) throws {
        try session.setCategory(.record, mode: .measurement, options: [])
        try session.setPreferredSampleRate(48_000)
        try session.setPreferredIOBufferDuration(0.01)
        try session.setActive(true)
        do {
            let graph = AVAudioEngine()
            let input = graph.inputNode
            let source = input.outputFormat(forBus: 0)
            guard source.channelCount > 0, source.sampleRate > 0,
                  let packer = AudioPacker(source: source, send: { [weak relay] pcm, time in
                      relay?.transmit(pcm, for: id, captured: time)
                  }) else { throw MicFailure.invalidFormat }
            let sink = AVAudioSinkNode { _, frames, list in
                packer.push(frames, list)
                return noErr
            }
            graph.attach(sink)
            graph.connect(input, to: sink, format: source)
            graph.prepare()
            try graph.start()
            engine = graph
        } catch {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            throw error
        }
    }

    func stop() {
        guard let engine else { return }
        engine.stop()
        self.engine = nil
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    private enum MicFailure: Error { case invalidFormat }
}

/// A preallocated slot bounds capture latency. The real-time thread never
/// waits for conversion, the main thread or the socket.
final class AudioPacker: @unchecked Sendable {
    private let slot = DispatchSemaphore(value: 1)
    private let queue = DispatchQueue(label: "DiveRelay.pcm", qos: .userInteractive)
    private let converter: AVAudioConverter
    private let source: AVAudioPCMBuffer
    private let target: AVAudioPCMBuffer
    private let send: (Data, TimeInterval) -> Void
    private var pending = Data()
    private var previous: TimeInterval = 0

    init?(source format: AVAudioFormat, send: @escaping (Data, TimeInterval) -> Void) {
        guard let output = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 48000,
                                         channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: format, to: output),
              let source = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096),
              let target = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 16384) else { return nil }
        self.converter = converter
        self.source = source
        self.target = target
        self.send = send
        converter.primeMethod = .none
    }

    func push(_ frames: AVAudioFrameCount, _ list: UnsafePointer<AudioBufferList>) {
        guard frames > 0, frames <= source.frameCapacity, slot.wait(timeout: .now()) == .success else { return }
        source.frameLength = frames
        let dst = UnsafeMutableAudioBufferListPointer(source.mutableAudioBufferList)
        let src = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: list))
        guard src.count == dst.count else { slot.signal(); return }
        for i in src.indices {
            guard let from = src[i].mData, let to = dst[i].mData,
                  src[i].mDataByteSize == dst[i].mDataByteSize else { slot.signal(); return }
            memcpy(to, from, Int(dst[i].mDataByteSize))
        }
        let now = ProcessInfo.processInfo.systemUptime
        queue.async {
            defer { self.slot.signal() }
            self.convert(now)
        }
    }

    private func convert(_ now: TimeInterval) {
        if now - previous > 0.05 { pending.removeAll(keepingCapacity: true) }
        previous = now
        var consumed = false
        var error: NSError?
        let status = converter.convert(to: target, error: &error) { _, state in
            if consumed { state.pointee = .noDataNow; return nil }
            consumed = true
            state.pointee = .haveData
            return self.source
        }
        guard status != .error, let ptr = target.int16ChannelData?[0] else { return }
        pending.append(UnsafeRawPointer(ptr).assumingMemoryBound(to: UInt8.self), count: Int(target.frameLength)*2)
        while pending.count >= 960 {
            send(Data(pending.prefix(960)), now)
            pending.removeFirst(960)
        }
    }
}
