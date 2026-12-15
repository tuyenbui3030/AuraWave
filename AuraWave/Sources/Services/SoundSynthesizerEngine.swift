import AVFoundation
import Foundation
import os

// MARK: - Shared Render Parameters

struct AudioEngineRenderParams {
    var layerVolumes: [SoundLayerKind: Float]
    var brainwaveEnabled: Bool
    var beatFrequencyHz: Double
    var carrierFrequencyHz: Double
    var brainwaveVolume: Float
    var frequencyMode: FrequencyMode
    var masterVolume: Float
    var fadeMultiplier: Float

    init(
        layerVolumes: [SoundLayerKind: Float] = [:],
        brainwaveEnabled: Bool = false,
        beatFrequencyHz: Double = 4.0,
        carrierFrequencyHz: Double = 200.0,
        brainwaveVolume: Float = 0.0,
        frequencyMode: FrequencyMode = .binaural,
        masterVolume: Float = 1.0,
        fadeMultiplier: Float = 1.0
    ) {
        self.layerVolumes = layerVolumes
        self.brainwaveEnabled = brainwaveEnabled
        self.beatFrequencyHz = beatFrequencyHz
        self.carrierFrequencyHz = carrierFrequencyHz
        self.brainwaveVolume = brainwaveVolume
        self.frequencyMode = frequencyMode
        self.masterVolume = masterVolume
        self.fadeMultiplier = fadeMultiplier
    }
}

// MARK: - Lock-Protected Real-Time Parameter Transport

private struct RenderTargets {
    var pinkNoise: Float = 0.0
    var brownNoise: Float = 0.0

    var brainwaveEnabled: Bool = false
    var beatFrequencyHz: Double = 4.0
    var carrierFrequencyHz: Double = 200.0
    var brainwaveVolume: Float = 0.0
    var isIsochronic: Bool = false

    var masterVolume: Float = 1.0
    var fadeMultiplier: Float = 1.0
}

/// Heap-allocated unfair-lock container shared between control thread(s) and the real-time audio thread.
/// The render thread uses `os_unfair_lock_trylock` exclusively — zero priority inversion, zero allocations.
private final class SharedAudioState {
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private var targets: RenderTargets = RenderTargets()
    private var isPlaying: Bool = false
    private var chimeTriggerCount: UInt64 = 0
    private var resetEnvelopeFlag: Bool = false

    init() {
        lock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)
        lock.initialize(to: os_unfair_lock())
    }

    deinit {
        lock.deinitialize(count: 1)
        lock.deallocate()
    }

    func updateTargets(_ newTargets: RenderTargets) {
        os_unfair_lock_lock(lock)
        targets = newTargets
        os_unfair_lock_unlock(lock)
    }

    func setPlaying(_ playing: Bool, resetEnvelope: Bool) {
        os_unfair_lock_lock(lock)
        isPlaying = playing
        if resetEnvelope {
            resetEnvelopeFlag = true
        }
        os_unfair_lock_unlock(lock)
    }

    func triggerChime() {
        os_unfair_lock_lock(lock)
        chimeTriggerCount &+= 1
        os_unfair_lock_unlock(lock)
    }

    /// Real-time safe non-blocking snapshot read.
    /// If contended, returns `false` and the caller retains its previous cached snapshot.
    @discardableResult
    func tryRead(
        targets outTargets: inout RenderTargets,
        isPlaying outPlaying: inout Bool,
        chimeCount outChimeCount: inout UInt64,
        shouldResetEnvelope outResetEnvelope: inout Bool
    ) -> Bool {
        guard os_unfair_lock_trylock(lock) else {
            outResetEnvelope = false
            return false
        }
        outTargets = targets
        outPlaying = isPlaying
        outChimeCount = chimeTriggerCount
        outResetEnvelope = resetEnvelopeFlag
        resetEnvelopeFlag = false
        os_unfair_lock_unlock(lock)
        return true
    }
}

// MARK: - Real-Time DSP Building Blocks (Pure Value Types, Zero Allocations)

private struct Xorshift64 {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func nextUInt64() -> UInt64 {
        var x = state
        x ^= x << 13
        x ^= x >> 7
        x ^= x << 17
        state = x
        return x
    }

    /// Uniform Float in [0, 1)
    mutating func nextUnitFloat() -> Float {
        let bits = UInt32(nextUInt64() >> 40)
        return Float(bits) * (1.0 / 16777216.0)
    }

    /// Uniform Float in [-1, 1]
    mutating func nextBipolarFloat() -> Float {
        return nextUnitFloat() * 2.0 - 1.0
    }
}

/// Paul Kellet's 7-stage 1/f pink noise filter.
private struct PinkNoiseFilter {
    private var b0: Float = 0.0
    private var b1: Float = 0.0
    private var b2: Float = 0.0
    private var b3: Float = 0.0
    private var b4: Float = 0.0
    private var b5: Float = 0.0
    private var b6: Float = 0.0

    mutating func process(_ white: Float) -> Float {
        b0 = 0.99886 * b0 + white * 0.0555179
        b1 = 0.99332 * b1 + white * 0.0750759
        b2 = 0.96900 * b2 + white * 0.1538520
        b3 = 0.86650 * b3 + white * 0.3104856
        b4 = 0.55000 * b4 + white * 0.5329522
        b5 = -0.7616 * b5 - white * 0.0168980
        let pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362
        b6 = white * 0.115926
        return pink * 0.11
    }
}

// MARK: - Real-Time DSP Kernel (Owned Exclusively by Audio Render Thread)

private final class DSPKernel {
    private let sampleRateF: Float
    private let invSampleRate: Double
    private let twoPi: Double = 2.0 * Double.pi

    // Cached snapshot from SharedAudioState
    private var targets: RenderTargets = RenderTargets()
    private var isPlayingTarget: Bool = false
    private var lastChimeCount: UInt64 = 0

    // Smoothed parameters (per-sample slew to guarantee click-free transitions)
    private let gainAlpha: Float
    private let freqAlpha: Double
    private var smoothPink: Float = 0.0
    private var smoothBrown: Float = 0.0
    private var smoothBrainwaveGain: Float = 0.0
    private var smoothIsoMix: Float = 0.0
    private var smoothMaster: Float = 1.0
    private var smoothFade: Float = 1.0
    private var smoothPlayEnv: Float = 0.0
    private var smoothCarrierHz: Double = 200.0
    private var smoothBeatHz: Double = 4.0

    // Independent stereo PRNGs
    private var rngL: Xorshift64 = Xorshift64(seed: 0x1A2B3C4D5E6F7789)
    private var rngR: Xorshift64 = Xorshift64(seed: 0x987654321FEDCBA3)

    // Layer 7: Pink Noise
    private var dedicatedPinkL = PinkNoiseFilter()
    private var dedicatedPinkR = PinkNoiseFilter()

    // Layer 8: Brown Noise
    private var dedicatedBrownL: Float = 0.0
    private var dedicatedBrownR: Float = 0.0

    // Brainwave Oscillators
    private var binauralLeftPhase: Double = 0.0
    private var binauralRightPhase: Double = 0.0
    private var isochronicCarrierPhase: Double = 0.0
    private var isochronicBeatPhase: Double = 0.0

    // Pomodoro Transition Chime (528 Hz + 1056 Hz harmonic bell, 1.8s)
    private var chimeActive: Bool = false
    private var chimeElapsed: Double = 0.0
    private var chimePhase1: Double = 0.0
    private var chimePhase2: Double = 0.0
    private let chimeDuration: Double = 1.8

    init(sampleRate: Double) {
        let validSR = sampleRate > 0.0 ? sampleRate : 44100.0
        self.sampleRateF = Float(validSR)
        self.invSampleRate = 1.0 / validSR

        self.gainAlpha = Float(1.0 - exp(-1.0 / (0.020 * validSR)))
        self.freqAlpha = 1.0 - exp(-1.0 / (0.030 * validSR))
    }

    func render(
        frameCount: Int,
        left: UnsafeMutablePointer<Float>,
        right: UnsafeMutablePointer<Float>?,
        sharedState: SharedAudioState
    ) {
        var latestChimeCount = lastChimeCount
        var shouldResetEnvelope = false
        sharedState.tryRead(
            targets: &targets,
            isPlaying: &isPlayingTarget,
            chimeCount: &latestChimeCount,
            shouldResetEnvelope: &shouldResetEnvelope
        )

        if shouldResetEnvelope {
            smoothPlayEnv = 0.0
        }

        if latestChimeCount != lastChimeCount {
            lastChimeCount = latestChimeCount
            chimeActive = true
            chimeElapsed = 0.0
            chimePhase1 = 0.0
            chimePhase2 = 0.0
        }

        let targetPlayEnv: Float = isPlayingTarget ? 1.0 : 0.0
        let targetBrainwaveGain: Float = targets.brainwaveEnabled ? (targets.brainwaveVolume * 0.18) : 0.0
        let targetIsoMix: Float = targets.isIsochronic ? 1.0 : 0.0

        for i in 0..<frameCount {
            // Smooth all scalar parameters per sample
            smoothPink = smoothGain(current: smoothPink, target: targets.pinkNoise)
            smoothBrown = smoothGain(current: smoothBrown, target: targets.brownNoise)

            smoothBrainwaveGain = smoothGain(current: smoothBrainwaveGain, target: targetBrainwaveGain)
            smoothIsoMix += (targetIsoMix - smoothIsoMix) * gainAlpha
            smoothMaster = smoothGain(current: smoothMaster, target: targets.masterVolume)
            smoothFade = smoothGain(current: smoothFade, target: targets.fadeMultiplier)
            smoothPlayEnv = smoothGain(current: smoothPlayEnv, target: targetPlayEnv)

            smoothCarrierHz += (targets.carrierFrequencyHz - smoothCarrierHz) * freqAlpha
            smoothBeatHz += (targets.beatFrequencyHz - smoothBeatHz) * freqAlpha

            var natureL: Float = 0.0
            var natureR: Float = 0.0

            // 7. Pink Noise (Paul Kellet 7-stage stereo)
            if smoothPink > 0.0 {
                let pL = dedicatedPinkL.process(rngL.nextBipolarFloat()) * 0.75
                let pR = dedicatedPinkR.process(rngR.nextBipolarFloat()) * 0.75
                natureL += pL * smoothPink
                natureR += pR * smoothPink
            }

            // 8. Brown Noise (leaky integrator stereo)
            if smoothBrown > 0.0 {
                dedicatedBrownL = (dedicatedBrownL + 0.02 * rngL.nextBipolarFloat()) / 1.02
                dedicatedBrownR = (dedicatedBrownR + 0.02 * rngR.nextBipolarFloat()) / 1.02
                natureL += dedicatedBrownL * 2.2 * smoothBrown
                natureR += dedicatedBrownR * 2.2 * smoothBrown
            }

            // Brainwave Generator (Binaural & Isochronic)
            var bwL: Float = 0.0
            var bwR: Float = 0.0
            if smoothBrainwaveGain > 0.0 {
                let halfBeat = smoothBeatHz * 0.5
                let leftFreq = max(smoothCarrierHz - halfBeat, 20.0)
                let rightFreq = max(smoothCarrierHz + halfBeat, 20.0)

                binauralLeftPhase += twoPi * leftFreq * invSampleRate
                if binauralLeftPhase >= twoPi { binauralLeftPhase -= twoPi }

                binauralRightPhase += twoPi * rightFreq * invSampleRate
                if binauralRightPhase >= twoPi { binauralRightPhase -= twoPi }

                isochronicCarrierPhase += twoPi * smoothCarrierHz * invSampleRate
                if isochronicCarrierPhase >= twoPi { isochronicCarrierPhase -= twoPi }

                isochronicBeatPhase += twoPi * smoothBeatHz * invSampleRate
                if isochronicBeatPhase >= twoPi { isochronicBeatPhase -= twoPi }

                let binL = Float(sin(binauralLeftPhase))
                let binR = Float(sin(binauralRightPhase))

                let isoEnvelope = Float(0.5 + 0.5 * sin(isochronicBeatPhase))
                let isoSample = Float(sin(isochronicCarrierPhase)) * isoEnvelope

                let binWeight = 1.0 - smoothIsoMix
                bwL = (binL * binWeight + isoSample * smoothIsoMix) * smoothBrainwaveGain
                bwR = (binR * binWeight + isoSample * smoothIsoMix) * smoothBrainwaveGain
            }

            // Pomodoro Transition Chime
            var chimeL: Float = 0.0
            var chimeR: Float = 0.0
            if chimeActive {
                let (cL, cR) = synthesizeChime()
                chimeL = cL
                chimeR = cR
            }

            let overallGain = smoothMaster * smoothFade * smoothPlayEnv
            let rawL = (natureL + bwL) * overallGain + chimeL * smoothMaster
            let rawR = (natureR + bwR) * overallGain + chimeR * smoothMaster

            // Soft limiter (tanhf) prevents harsh digital clipping even with all 8 layers at 100%
            let outL = tanhf(rawL * 0.85)
            let outR = tanhf(rawR * 0.85)

            if let rightPtr = right {
                left[i] = outL
                rightPtr[i] = outR
            } else {
                left[i] = (outL + outR) * 0.5
            }
        }
    }

    @inline(__always)
    private func smoothGain(current: Float, target: Float) -> Float {
        if target == 0.0 && current < 0.00001 {
            return 0.0
        }
        return current + (target - current) * gainAlpha
    }

    private func synthesizeChime() -> (Float, Float) {
        if chimeElapsed >= chimeDuration {
            chimeActive = false
            return (0.0, 0.0)
        }

        chimePhase1 += twoPi * 528.0 * invSampleRate
        if chimePhase1 >= twoPi { chimePhase1 -= twoPi }
        chimePhase2 += twoPi * 1056.0 * invSampleRate
        if chimePhase2 >= twoPi { chimePhase2 -= twoPi }

        let attack = min(chimeElapsed / 0.012, 1.0)
        let tail = chimeElapsed > 1.65 ? max(0.0, (chimeDuration - chimeElapsed) / 0.15) : 1.0
        let fundDecay = exp(-chimeElapsed * 2.5)
        let overtoneDecay = exp(-chimeElapsed * 3.8)

        let fundamental = Float(sin(chimePhase1) * fundDecay)
        let overtone = Float(sin(chimePhase2) * overtoneDecay * 0.32)
        let env = Float(attack * tail) * 0.26

        chimeElapsed += invSampleRate

        let outL = (fundamental * 0.96 + overtone * 1.04) * env
        let outR = (fundamental * 1.04 + overtone * 0.96) * env
        return (outL, outR)
    }
}

// MARK: - SoundSynthesizerEngine

final class SoundSynthesizerEngine: NSObject {
    var onInterruptionBegan: (() -> Void)?
    var onInterruptionEnded: ((Bool) -> Void)?
    var onRouteHeadphonesChanged: ((Bool) -> Void)?

    var isRunning: Bool {
        audioEngine.isRunning
    }

    var isHeadphonesConnected: Bool {
        let headphonePorts: [AVAudioSession.Port] = [
            .headphones,
            .bluetoothA2DP,
            .bluetoothHFP,
            .bluetoothLE,
            .usbAudio
        ]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { output in
            headphonePorts.contains(output.portType)
        }
    }

    private let audioEngine = AVAudioEngine()
    private let sharedState = SharedAudioState()
    private var sourceNode: AVAudioSourceNode?
    private var isInterrupted: Bool = false
    private var shouldBeRunning: Bool = false

    // Recorded ambient loops (created lazily the first time a kind becomes audible).
    private var ambientPlayers: [SoundLayerKind: AmbientLoopPlayer] = [:]
    private var unavailableKinds: Set<SoundLayerKind> = []
    private var latestParams = AudioEngineRenderParams()
    private static let fadeInSeconds: TimeInterval = 1.5
    private static let changeRampSeconds: TimeInterval = 0.3

    override init() {
        super.init()
        registerNotifications()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        sharedState.setPlaying(false, resetEnvelope: true)
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        for player in ambientPlayers.values {
            player.stop()
        }
        if let node = sourceNode {
            audioEngine.detach(node)
            sourceNode = nil
        }
    }

    func configureAudioSession(mixWithOthers: Bool) throws {
        let session = AVAudioSession.sharedInstance()
        let options: AVAudioSession.CategoryOptions = mixWithOthers ? [.mixWithOthers] : []
        try session.setCategory(.playback, mode: .default, options: options)
        try session.setActive(true)
    }

    func start() throws {
        ensureEngineGraph()
        isInterrupted = false
        shouldBeRunning = true
        sharedState.setPlaying(true, resetEnvelope: !audioEngine.isRunning)

        if !audioEngine.isRunning {
            // A stopped engine drops queued segments: make sure the loops are scheduled afresh.
            for player in ambientPlayers.values {
                player.stop()
            }
            audioEngine.prepare()
            try audioEngine.start()
        }

        // Recorded loops: fade in from silence once the engine is running.
        applyAmbientVolumes(ramp: SoundSynthesizerEngine.fadeInSeconds, fromSilence: true)
    }

    func pause() {
        shouldBeRunning = false
        sharedState.setPlaying(false, resetEnvelope: true)
        for player in ambientPlayers.values {
            player.pause()
        }
        if audioEngine.isRunning {
            audioEngine.pause()
        }
    }

    func stop() {
        shouldBeRunning = false
        sharedState.setPlaying(false, resetEnvelope: true)
        for player in ambientPlayers.values {
            player.stop()
        }
        if audioEngine.isRunning {
            audioEngine.stop()
        }
    }

    func updateParameters(_ params: AudioEngineRenderParams) {
        var next = RenderTargets()
        next.pinkNoise = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.pinkNoise] ?? 0.0)
        next.brownNoise = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.brownNoise] ?? 0.0)

        next.brainwaveEnabled = params.brainwaveEnabled
        next.beatFrequencyHz = SoundSynthesizerEngine.clampFrequency(
            params.beatFrequencyHz,
            minVal: 0.5,
            maxVal: 60.0,
            fallback: 4.0
        )
        next.carrierFrequencyHz = SoundSynthesizerEngine.clampFrequency(
            params.carrierFrequencyHz,
            minVal: 60.0,
            maxVal: 1000.0,
            fallback: 200.0
        )
        next.brainwaveVolume = SoundSynthesizerEngine.clampUnit(params.brainwaveVolume)
        next.isIsochronic = (params.frequencyMode == .isochronic)

        next.masterVolume = SoundSynthesizerEngine.clampUnit(params.masterVolume)
        next.fadeMultiplier = SoundSynthesizerEngine.clampUnit(params.fadeMultiplier)

        sharedState.updateTargets(next)

        latestParams = params
        applyAmbientVolumes(ramp: SoundSynthesizerEngine.changeRampSeconds, fromSilence: false)
    }

    func triggerChime() {
        sharedState.triggerChime()
    }

    // MARK: - Recorded Ambient Loops

    private func ambientTargetVolume(for kind: SoundLayerKind) -> Float {
        let layer = SoundSynthesizerEngine.clampUnit(latestParams.layerVolumes[kind] ?? 0.0)
        let master = SoundSynthesizerEngine.clampUnit(latestParams.masterVolume)
        let fade = SoundSynthesizerEngine.clampUnit(latestParams.fadeMultiplier)
        return layer * master * fade
    }

    private func ambientPlayer(for kind: SoundLayerKind) -> AmbientLoopPlayer? {
        if let existing = ambientPlayers[kind] { return existing }
        guard kind.isRecorded, !unavailableKinds.contains(kind) else { return nil }
        guard let player = AmbientLoopPlayer(kind: kind) else {
            unavailableKinds.insert(kind) // missing resource: skip this layer silently
            return nil
        }
        audioEngine.attach(player.node)
        audioEngine.connect(player.node, to: audioEngine.mainMixerNode, format: player.format)
        ambientPlayers[kind] = player
        return player
    }

    /// Brings every recorded loop in line with the latest parameters.
    /// Players that are audible are (re)started while playback is active; silent ones are stopped after a ramp to 0.
    private func applyAmbientVolumes(ramp: TimeInterval, fromSilence: Bool) {
        let active = shouldBeRunning && audioEngine.isRunning

        for kind in SoundLayerKind.allCases where kind.isRecorded {
            let target = ambientTargetVolume(for: kind)
            let audible = target > 0.0005

            if audible {
                guard let player = ambientPlayer(for: kind) else { continue }
                guard active else { continue }
                if fromSilence {
                    player.setImmediateVolume(0.0)
                }
                if !player.isPlaying {
                    player.setImmediateVolume(0.0)
                    player.play()
                }
                player.setTargetVolume(target, ramp: ramp)
            } else if let player = ambientPlayers[kind], player.isPlaying {
                player.setTargetVolume(0.0, ramp: ramp) { [weak self, weak player] in
                    guard let self = self, let player = player else { return }
                    // Only stop if it is still meant to be silent.
                    if self.ambientTargetVolume(for: player.kind) <= 0.0005 {
                        player.stop()
                    }
                }
            }
        }
    }

    // MARK: - Private Audio Graph

    private func ensureEngineGraph() {
        guard sourceNode == nil else { return }

        let hwSampleRate = audioEngine.outputNode.outputFormat(forBus: 0).sampleRate
        let sampleRate = hwSampleRate > 0.0 ? hwSampleRate : 44100.0

        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 2,
            interleaved: false
        ) else {
            return
        }

        let kernel = DSPKernel(sampleRate: sampleRate)
        let state = sharedState

        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let requestedFrames = Int(frameCount)
            guard requestedFrames > 0, ablPointer.count > 0 else {
                return noErr
            }

            let leftBuffer = ablPointer[0]
            guard let leftRaw = leftBuffer.mData else {
                return noErr
            }
            let leftCapacity = Int(leftBuffer.mDataByteSize) / MemoryLayout<Float>.stride
            let leftPtr = leftRaw.assumingMemoryBound(to: Float.self)

            let safeFrames: Int
            let rightPtr: UnsafeMutablePointer<Float>?
            if ablPointer.count > 1, let rightRaw = ablPointer[1].mData {
                let rightCapacity = Int(ablPointer[1].mDataByteSize) / MemoryLayout<Float>.stride
                safeFrames = min(requestedFrames, min(leftCapacity, rightCapacity))
                rightPtr = rightRaw.assumingMemoryBound(to: Float.self)
            } else {
                safeFrames = min(requestedFrames, leftCapacity)
                rightPtr = nil
            }

            guard safeFrames > 0 else {
                return noErr
            }

            kernel.render(
                frameCount: safeFrames,
                left: leftPtr,
                right: rightPtr,
                sharedState: state
            )
            return noErr
        }

        audioEngine.attach(node)
        audioEngine.connect(node, to: audioEngine.mainMixerNode, format: format)
        sourceNode = node
    }

    // MARK: - Notifications

    private func registerNotifications() {
        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(handleAudioSessionInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance()
        )
        center.addObserver(
            self,
            selector: #selector(handleRouteChange(_:)),
            name: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance()
        )
        center.addObserver(
            self,
            selector: #selector(handleEngineConfigurationChange(_:)),
            name: .AVAudioEngineConfigurationChange,
            object: audioEngine
        )
    }

    @objc private func handleAudioSessionInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }

        switch type {
        case .began:
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.isInterrupted = true
                self.pause()
                self.onInterruptionBegan?()
            }
        case .ended:
            let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            let shouldResume = options.contains(.shouldResume)
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.isInterrupted = false
                self.onInterruptionEnded?(shouldResume)
            }
        @unknown default:
            break
        }
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        let connected = isHeadphonesConnected
        DispatchQueue.main.async { [weak self] in
            self?.onRouteHeadphonesChanged?(connected)
        }
    }

    @objc private func handleEngineConfigurationChange(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            guard !self.isInterrupted, self.shouldBeRunning, !self.audioEngine.isRunning else {
                return
            }
            self.sharedState.setPlaying(true, resetEnvelope: true)
            self.audioEngine.prepare()
            try? self.audioEngine.start()
            if self.audioEngine.isRunning {
                // The restart dropped every queued segment: re-play the recorded loops.
                for player in self.ambientPlayers.values {
                    player.stop()
                }
                self.applyAmbientVolumes(ramp: SoundSynthesizerEngine.changeRampSeconds, fromSilence: true)
            }
        }
    }

    // MARK: - Helpers

    private static func clampUnit(_ value: Float) -> Float {
        guard value.isFinite else { return 0.0 }
        return min(max(value, 0.0), 1.0)
    }

    private static func clampFrequency(
        _ value: Double,
        minVal: Double,
        maxVal: Double,
        fallback: Double
    ) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, minVal), maxVal)
    }
}
