import AVFoundation

/// Soft UI sounds for join, leave and start (LobbyTone), lobby only: callers never play one while a game runs.
/// All audio work happens on this object's own serial queue, so play() only enqueues and never holds up the
/// controller poll. The engine starts for a sound and stops shortly after it ends, so nothing keeps the audio
/// hardware busy once the game is up.
final class LobbySounds: @unchecked Sendable {
    /// The one switch: false turns every lobby sound off.
    static let enabled = true
    /// Player volume on top of LobbyTone.peak.
    static let volume: Float = 0.7

    private let queue = DispatchQueue(label: "local.smash.couch.lobby-sounds", qos: .utility)
    // Only touched on `queue`.
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private var buffers: [LobbyTone: AVAudioPCMBuffer] = [:]
    private var stopWork: DispatchWorkItem?

    func play(_ tone: LobbyTone) {
        guard Self.enabled else { return }
        queue.async { self.start(tone) }
    }

    private func start(_ tone: LobbyTone) {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: LobbyTone.sampleRate, channels: 1) else { return }
        if engine == nil {
            // Output only: the input node is never touched, so no microphone access is involved.
            let engine = AVAudioEngine(), player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            player.volume = Self.volume
            self.engine = engine
            self.player = player
        }
        guard let engine, let player, let buffer = buffer(tone, format) else { return }
        do {
            if !engine.isRunning { try engine.start() }
        } catch {
            return  // no output device or audio unavailable: stay silent
        }
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
        stopWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.player?.stop()
            self?.engine?.stop()
        }
        stopWork = work
        queue.asyncAfter(deadline: .now() + tone.duration + 0.3, execute: work)
    }

    private func buffer(_ tone: LobbyTone, _ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        if let cached = buffers[tone] { return cached }
        let samples = tone.samples()
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        for (index, value) in samples.enumerated() { channel[index] = value }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        buffers[tone] = buffer
        return buffer
    }
}
