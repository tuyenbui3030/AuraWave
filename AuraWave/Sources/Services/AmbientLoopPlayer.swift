import AVFoundation
import QuartzCore
import Foundation

/// Plays one bundled, seamless ambient recording in an endless gapless loop.
/// Streams from disk via `AVAudioPlayerNode.scheduleFile` / `scheduleSegment`
/// (the file is never decoded into one big PCM buffer).
///
/// Control methods (`play`, `pause`, `stop`, `setTargetVolume`) must be called on the main thread.
final class AmbientLoopPlayer {
    let kind: SoundLayerKind
    let node = AVAudioPlayerNode()
    let format: AVAudioFormat

    private let file: AVAudioFile
    private let totalFrames: AVAudioFramePosition

    // Generation counter: completion callbacks from an older generation never reschedule.
    private let lock = NSLock()
    private var generation: Int = 0
    private var hasQueuedAudio = false

    private var rampTimer: Timer?

    /// True between `play()` and `pause()/stop()`.
    private(set) var isPlaying = false

    /// Failable: returns nil when the kind is synthesized or the resource is missing/unreadable.
    init?(kind: SoundLayerKind) {
        guard let name = kind.fileName,
              let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let audioFile = try? AVAudioFile(forReading: url),
              audioFile.length > 1 else {
            return nil
        }
        self.kind = kind
        self.file = audioFile
        self.format = audioFile.processingFormat
        self.totalFrames = audioFile.length
        node.volume = 0.0
    }

    deinit {
        rampTimer?.invalidate()
        lock.lock()
        generation &+= 1
        lock.unlock()
    }

    // MARK: - Transport

    /// Starts (or resumes) playback. The engine must be running.
    func play() {
        if !hasQueuedAudio {
            scheduleFresh()
        }
        node.play()
        isPlaying = true
    }

    func pause() {
        guard isPlaying else { return }
        node.pause()
        isPlaying = false
    }

    func stop() {
        rampTimer?.invalidate()
        rampTimer = nil
        lock.lock()
        generation &+= 1
        hasQueuedAudio = false
        lock.unlock()
        node.stop()
        node.volume = 0.0
        isPlaying = false
    }

    /// Drops the queue and starts again from a random position (used after engine restarts).
    func restart() {
        let wasVolume = node.volume
        stop()
        node.volume = wasVolume
        play()
    }

    // MARK: - Volume

    func setImmediateVolume(_ value: Float) {
        rampTimer?.invalidate()
        rampTimer = nil
        node.volume = min(max(value, 0.0), 1.0)
    }

    /// Ramps `node.volume` to `v` over `ramp` seconds with a ~30 Hz main-thread timer.
    func setTargetVolume(_ v: Float, ramp: TimeInterval, completion: (() -> Void)? = nil) {
        let target = min(max(v.isFinite ? v : 0.0, 0.0), 1.0)
        rampTimer?.invalidate()
        rampTimer = nil

        if ramp <= 0.01 || abs(node.volume - target) < 0.0005 {
            node.volume = target
            completion?()
            return
        }

        let startValue = node.volume
        let startTime = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] t in
            guard let self = self else {
                t.invalidate()
                return
            }
            let progress = Float(min((CACurrentMediaTime() - startTime) / ramp, 1.0))
            self.node.volume = startValue + (target - startValue) * progress
            if progress >= 1.0 {
                t.invalidate()
                if self.rampTimer === t { self.rampTimer = nil }
                self.node.volume = target
                completion?()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        rampTimer = timer
    }

    // MARK: - Scheduling

    private func currentGeneration() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return generation
    }

    private func scheduleFresh() {
        lock.lock()
        generation &+= 1
        let gen = generation
        hasQueuedAudio = true
        lock.unlock()

        // Start somewhere in the first 90% of the loop so each session sounds a little different.
        let maxStart = max(AVAudioFramePosition(Double(totalFrames) * 0.9), 0)
        let startFrame = maxStart > 0 ? AVAudioFramePosition.random(in: 0..<maxStart) : 0
        let remaining = AVAudioFrameCount(max(totalFrames - startFrame, 1))

        node.scheduleSegment(
            file,
            startingFrame: startFrame,
            frameCount: remaining,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            self?.scheduleNextIteration(generation: gen)
        }
        scheduleNextIteration(generation: gen, force: true)
    }

    /// Queues one more full iteration. Called once at start (`force`) and on every completion.
    private func scheduleNextIteration(generation gen: Int, force: Bool = false) {
        guard currentGeneration() == gen else { return }
        node.scheduleFile(
            file,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            self?.scheduleNextIteration(generation: gen)
        }
    }
}
