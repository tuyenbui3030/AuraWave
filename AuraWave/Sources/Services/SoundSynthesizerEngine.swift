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
    var rain: Float = 0.0
    var wind: Float = 0.0
    var waves: Float = 0.0
    var fire: Float = 0.0
    var stream: Float = 0.0
    var forest: Float = 0.0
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

private struct OnePoleLowpass {
    private var z1: Float = 0.0

    mutating func process(_ input: Float, alpha: Float) -> Float {
        z1 += (input - z1) * alpha
        return z1
    }
}

private struct OnePoleHighpass {
    private var prevInput: Float = 0.0
    private var prevOutput: Float = 0.0

    mutating func process(_ input: Float, coeff: Float) -> Float {
        let output = coeff * (prevOutput + input - prevInput)
        prevInput = input
        prevOutput = output
        return output
    }
}

/// Andy Simper's TPT State Variable Filter — unconditionally stable across all cutoffs & smooth under LFO modulation.
private struct StateVariableFilter {
    private var ic1eq: Float = 0.0
    private var ic2eq: Float = 0.0
    private var a1: Float = 0.0
    private var a2: Float = 0.0
    private var a3: Float = 0.0

    mutating func setCoefficients(cutoffHz: Float, q: Float, sampleRate: Float) {
        let maxCutoff = sampleRate * 0.42
        let clampedCutoff = min(max(cutoffHz, 20.0), maxCutoff)
        let clampedQ = min(max(q, 0.5), 10.0)
        let g = tanf(Float.pi * clampedCutoff / sampleRate)
        let k = 1.0 / clampedQ
        a1 = 1.0 / (1.0 + g * (g + k))
        a2 = g * a1
        a3 = g * a2
    }

    mutating func processLowpass(_ v0: Float) -> Float {
        let v3 = v0 - ic2eq
        let v1 = a1 * ic1eq + a2 * v3
        let v2 = ic2eq + a2 * ic1eq + a3 * v3
        ic1eq = 2.0 * v1 - ic1eq
        ic2eq = 2.0 * v2 - ic2eq
        return v2
    }

    mutating func processBandpass(_ v0: Float) -> Float {
        let v3 = v0 - ic2eq
        let v1 = a1 * ic1eq + a2 * v3
        let v2 = ic2eq + a2 * ic1eq + a3 * v3
        ic1eq = 2.0 * v1 - ic1eq
        ic2eq = 2.0 * v2 - ic2eq
        return v1
    }

    mutating func processLowAndBand(_ v0: Float) -> (low: Float, band: Float) {
        let v3 = v0 - ic2eq
        let v1 = a1 * ic1eq + a2 * v3
        let v2 = ic2eq + a2 * ic1eq + a3 * v3
        ic1eq = 2.0 * v1 - ic1eq
        ic2eq = 2.0 * v2 - ic2eq
        return (v2, v1)
    }
}

/// Stochastic resonant water droplet ping voice for the rain layer.
private struct RaindropVoice {
    var active: Bool = false
    var phase: Float = 0.0
    var phaseInc: Float = 0.0
    var pitchDecay: Float = 0.9997
    var envelope: Float = 0.0
    var envDecay: Float = 0.995
    var gainL: Float = 0.0
    var gainR: Float = 0.0

    mutating func trigger(rng: inout Xorshift64, sampleRate: Float) {
        let freqHz = 950.0 + rng.nextUnitFloat() * 2100.0
        let durationSec = 0.014 + rng.nextUnitFloat() * 0.022
        let pan = 0.15 + rng.nextUnitFloat() * 0.70
        let amp = 0.045 + rng.nextUnitFloat() * 0.065

        active = true
        phase = 0.0
        phaseInc = (2.0 * Float.pi * freqHz) / sampleRate
        pitchDecay = 1.0 - (0.35 / (durationSec * sampleRate))
        envelope = amp
        envDecay = expf(-4.5 / (durationSec * sampleRate))
        gainL = cosf(pan * Float.pi * 0.5)
        gainR = sinf(pan * Float.pi * 0.5)
    }

    mutating func nextSample() -> (Float, Float) {
        guard active else { return (0.0, 0.0) }
        let sample = sinf(phase) * envelope
        phase += phaseInc
        if phase >= 2.0 * Float.pi {
            phase -= 2.0 * Float.pi
        }
        phaseInc *= pitchDecay
        envelope *= envDecay
        if envelope < 0.0001 {
            active = false
            envelope = 0.0
        }
        return (sample * gainL, sample * gainR)
    }
}

/// Stochastic crackle/pop transient voice for the fire layer.
private struct FireCrackleVoice {
    var active: Bool = false
    var envelope: Float = 0.0
    var envDecay: Float = 0.985
    var popPhase: Float = 0.0
    var popInc: Float = 0.0
    var gainL: Float = 0.0
    var gainR: Float = 0.0
    var hpFilter: OnePoleHighpass = OnePoleHighpass()

    mutating func trigger(rng: inout Xorshift64, sampleRate: Float) {
        let durationSec = 0.003 + rng.nextUnitFloat() * 0.008
        let pan = 0.22 + rng.nextUnitFloat() * 0.56
        let amp = 0.12 + rng.nextUnitFloat() * 0.22
        let popFreq = 520.0 + rng.nextUnitFloat() * 680.0

        active = true
        envelope = amp
        envDecay = expf(-5.0 / (durationSec * sampleRate))
        popPhase = 0.0
        popInc = (2.0 * Float.pi * popFreq) / sampleRate
        gainL = cosf(pan * Float.pi * 0.5)
        gainR = sinf(pan * Float.pi * 0.5)
    }

    mutating func nextSample(white: Float, hpCoeff: Float) -> (Float, Float) {
        guard active else { return (0.0, 0.0) }
        let crispNoise = hpFilter.process(white, coeff: hpCoeff)
        let woodPop = sinf(popPhase) * 0.35
        popPhase += popInc
        if popPhase >= 2.0 * Float.pi {
            popPhase -= 2.0 * Float.pi
        }
        let sample = (crispNoise * 0.85 + woodPop) * envelope
        envelope *= envDecay
        if envelope < 0.00015 {
            active = false
            envelope = 0.0
        }
        return (sample * gainL, sample * gainR)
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
    private var smoothRain: Float = 0.0
    private var smoothWind: Float = 0.0
    private var smoothWaves: Float = 0.0
    private var smoothFire: Float = 0.0
    private var smoothStream: Float = 0.0
    private var smoothForest: Float = 0.0
    private var smoothPink: Float = 0.0
    private var smoothBrown: Float = 0.0
    private var smoothBrainwaveGain: Float = 0.0
    private var smoothIsoMix: Float = 0.0
    private var smoothMaster: Float = 1.0
    private var smoothFade: Float = 1.0
    private var smoothPlayEnv: Float = 0.0
    private var smoothCarrierHz: Double = 200.0
    private var smoothBeatHz: Double = 4.0

    // Fixed filter constants derived from sampleRate
    private let rainLpAlpha: Float
    private let rainHpCoeff: Float
    private let waveFoamHpCoeff: Float
    private let waveFoamLpAlpha: Float
    private let fireRumbleLpAlpha: Float
    private let fireCrackleHpCoeff: Float
    private let forestBedLpAlpha: Float
    private let forestBedHpCoeff: Float
    private let raindropTriggerProb: Float
    private let fireCrackleTriggerProb: Float

    // Independent stereo PRNGs
    private var rngL: Xorshift64 = Xorshift64(seed: 0x1A2B3C4D5E6F7789)
    private var rngR: Xorshift64 = Xorshift64(seed: 0x987654321FEDCBA3)
    private var rngEvents: Xorshift64 = Xorshift64(seed: 0x517CC1B727220A95)

    // Layer 1: Rain
    private var rainPinkL = PinkNoiseFilter()
    private var rainPinkR = PinkNoiseFilter()
    private var rainLpL = OnePoleLowpass()
    private var rainLpR = OnePoleLowpass()
    private var rainHpL = OnePoleHighpass()
    private var rainHpR = OnePoleHighpass()
    private var rainLfoPhase: Double = 0.0
    private var drop0 = RaindropVoice()
    private var drop1 = RaindropVoice()
    private var drop2 = RaindropVoice()
    private var drop3 = RaindropVoice()
    private var dropRoundRobin: Int = 0

    // Layer 2: Wind
    private var windPinkL = PinkNoiseFilter()
    private var windPinkR = PinkNoiseFilter()
    private var windBrownL: Float = 0.0
    private var windBrownR: Float = 0.0
    private var windSvfL = StateVariableFilter()
    private var windSvfR = StateVariableFilter()
    private var windLfo1: Double = 0.0
    private var windLfo2: Double = 1.1

    // Layer 3: Ocean Waves
    private var wavePinkL = PinkNoiseFilter()
    private var wavePinkR = PinkNoiseFilter()
    private var waveSvfL = StateVariableFilter()
    private var waveSvfR = StateVariableFilter()
    private var waveFoamHpL = OnePoleHighpass()
    private var waveFoamHpR = OnePoleHighpass()
    private var waveFoamLpL = OnePoleLowpass()
    private var waveFoamLpR = OnePoleLowpass()
    private var wavePrimaryPhase: Double = 0.0
    private var waveSecondaryPhase: Double = 0.7

    // Layer 4: Fire
    private var fireBrownL: Float = 0.0
    private var fireBrownR: Float = 0.0
    private var fireRumbleLpL = OnePoleLowpass()
    private var fireRumbleLpR = OnePoleLowpass()
    private var fireFlickerPhase1: Double = 0.0
    private var fireFlickerPhase2: Double = 0.9
    private var crackle0 = FireCrackleVoice()
    private var crackle1 = FireCrackleVoice()
    private var crackleRoundRobin: Int = 0

    // Layer 5: Stream
    private var streamPinkL = PinkNoiseFilter()
    private var streamPinkR = PinkNoiseFilter()
    private var streamSvfAL = StateVariableFilter()
    private var streamSvfAR = StateVariableFilter()
    private var streamSvfBL = StateVariableFilter()
    private var streamSvfBR = StateVariableFilter()
    private var streamBedLpL = OnePoleLowpass()
    private var streamBedLpR = OnePoleLowpass()
    private var streamBedHpL = OnePoleHighpass()
    private var streamBedHpR = OnePoleHighpass()
    private var streamLfo1: Double = 0.0
    private var streamLfo2: Double = 1.4
    private var streamLfo3: Double = 2.3
    private var streamLfo4: Double = 0.6

    // Layer 6: Night Forest
    private var forestPinkL = PinkNoiseFilter()
    private var forestPinkR = PinkNoiseFilter()
    private var forestLpL = OnePoleLowpass()
    private var forestLpR = OnePoleLowpass()
    private var forestHpL = OnePoleHighpass()
    private var forestHpR = OnePoleHighpass()
    private var forestBreezePhase: Double = 0.0
    private var cricketCarrier1: Double = 0.0
    private var cricketCarrier2: Double = 0.0
    private var cricketPulse1: Double = 0.0
    private var cricketPulse2: Double = 1.2
    private var cricketChirp1: Double = 0.0
    private var cricketChirp2: Double = 2.7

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

    // Control-rate divider for updating slow LFO-modulated filter coefficients every 16 samples
    private var controlCounter: Int = 0

    init(sampleRate: Double) {
        let validSR = sampleRate > 0.0 ? sampleRate : 44100.0
        self.sampleRateF = Float(validSR)
        self.invSampleRate = 1.0 / validSR

        self.gainAlpha = Float(1.0 - exp(-1.0 / (0.020 * validSR)))
        self.freqAlpha = 1.0 - exp(-1.0 / (0.030 * validSR))

        self.rainLpAlpha = DSPKernel.onePoleLowpassAlpha(cutoffHz: 4500.0, sampleRate: validSR)
        self.rainHpCoeff = DSPKernel.onePoleHighpassCoeff(cutoffHz: 250.0, sampleRate: validSR)
        self.waveFoamHpCoeff = DSPKernel.onePoleHighpassCoeff(cutoffHz: 1800.0, sampleRate: validSR)
        self.waveFoamLpAlpha = DSPKernel.onePoleLowpassAlpha(cutoffHz: 6500.0, sampleRate: validSR)
        self.fireRumbleLpAlpha = DSPKernel.onePoleLowpassAlpha(cutoffHz: 110.0, sampleRate: validSR)
        self.fireCrackleHpCoeff = DSPKernel.onePoleHighpassCoeff(cutoffHz: 2200.0, sampleRate: validSR)
        self.forestBedLpAlpha = DSPKernel.onePoleLowpassAlpha(cutoffHz: 620.0, sampleRate: validSR)
        self.forestBedHpCoeff = DSPKernel.onePoleHighpassCoeff(cutoffHz: 120.0, sampleRate: validSR)

        self.raindropTriggerProb = Float(14.0 / validSR)
        self.fireCrackleTriggerProb = Float(9.0 / validSR)

        // Initialize SVF coefficients so first buffer is immediately valid
        windSvfL.setCoefficients(cutoffHz: 320.0, q: 2.5, sampleRate: sampleRateF)
        windSvfR.setCoefficients(cutoffHz: 340.0, q: 2.5, sampleRate: sampleRateF)
        waveSvfL.setCoefficients(cutoffHz: 420.0, q: 0.8, sampleRate: sampleRateF)
        waveSvfR.setCoefficients(cutoffHz: 420.0, q: 0.8, sampleRate: sampleRateF)
        streamSvfAL.setCoefficients(cutoffHz: 850.0, q: 2.2, sampleRate: sampleRateF)
        streamSvfAR.setCoefficients(cutoffHz: 910.0, q: 2.2, sampleRate: sampleRateF)
        streamSvfBL.setCoefficients(cutoffHz: 1320.0, q: 2.8, sampleRate: sampleRateF)
        streamSvfBR.setCoefficients(cutoffHz: 1380.0, q: 2.8, sampleRate: sampleRateF)
    }

    private static func onePoleLowpassAlpha(cutoffHz: Double, sampleRate: Double) -> Float {
        let clamped = min(max(cutoffHz, 10.0), sampleRate * 0.45)
        let alpha = 1.0 - exp(-2.0 * Double.pi * clamped / sampleRate)
        return Float(min(max(alpha, 0.0001), 0.999))
    }

    private static func onePoleHighpassCoeff(cutoffHz: Double, sampleRate: Double) -> Float {
        let clamped = min(max(cutoffHz, 10.0), sampleRate * 0.45)
        let coeff = exp(-2.0 * Double.pi * clamped / sampleRate)
        return Float(min(max(coeff, 0.001), 0.9995))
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
            smoothRain = smoothGain(current: smoothRain, target: targets.rain)
            smoothWind = smoothGain(current: smoothWind, target: targets.wind)
            smoothWaves = smoothGain(current: smoothWaves, target: targets.waves)
            smoothFire = smoothGain(current: smoothFire, target: targets.fire)
            smoothStream = smoothGain(current: smoothStream, target: targets.stream)
            smoothForest = smoothGain(current: smoothForest, target: targets.forest)
            smoothPink = smoothGain(current: smoothPink, target: targets.pinkNoise)
            smoothBrown = smoothGain(current: smoothBrown, target: targets.brownNoise)

            smoothBrainwaveGain = smoothGain(current: smoothBrainwaveGain, target: targetBrainwaveGain)
            smoothIsoMix += (targetIsoMix - smoothIsoMix) * gainAlpha
            smoothMaster = smoothGain(current: smoothMaster, target: targets.masterVolume)
            smoothFade = smoothGain(current: smoothFade, target: targets.fadeMultiplier)
            smoothPlayEnv = smoothGain(current: smoothPlayEnv, target: targetPlayEnv)

            smoothCarrierHz += (targets.carrierFrequencyHz - smoothCarrierHz) * freqAlpha
            smoothBeatHz += (targets.beatFrequencyHz - smoothBeatHz) * freqAlpha

            let updateControl = (controlCounter == 0)
            controlCounter = (controlCounter + 1) & 15

            var natureL: Float = 0.0
            var natureR: Float = 0.0

            // 1. Rain
            if smoothRain > 0.0 {
                let (rL, rR) = synthesizeRain()
                natureL += rL * smoothRain
                natureR += rR * smoothRain
            }

            // 2. Wind
            if smoothWind > 0.0 {
                let (wL, wR) = synthesizeWind(updateFilter: updateControl)
                natureL += wL * smoothWind
                natureR += wR * smoothWind
            }

            // 3. Ocean Waves
            if smoothWaves > 0.0 {
                let (oL, oR) = synthesizeWaves(updateFilter: updateControl)
                natureL += oL * smoothWaves
                natureR += oR * smoothWaves
            }

            // 4. Fire
            if smoothFire > 0.0 {
                let (fL, fR) = synthesizeFire()
                natureL += fL * smoothFire
                natureR += fR * smoothFire
            }

            // 5. Stream
            if smoothStream > 0.0 {
                let (sL, sR) = synthesizeStream(updateFilter: updateControl)
                natureL += sL * smoothStream
                natureR += sR * smoothStream
            }

            // 6. Night Forest
            if smoothForest > 0.0 {
                let (nL, nR) = synthesizeForest()
                natureL += nL * smoothForest
                natureR += nR * smoothForest
            }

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

    // MARK: - Layer Synthesizers

    private func synthesizeRain() -> (Float, Float) {
        let wL = rngL.nextBipolarFloat()
        let wR = rngR.nextBipolarFloat()
        let pL = rainPinkL.process(wL)
        let pR = rainPinkR.process(wR)

        // Blend pink and white noise, then shape ~250 Hz – 4.5 kHz
        let mixL = pL * 0.72 + wL * 0.14
        let mixR = pR * 0.72 + wR * 0.14
        let bedL = rainHpL.process(rainLpL.process(mixL, alpha: rainLpAlpha), coeff: rainHpCoeff)
        let bedR = rainHpR.process(rainLpR.process(mixR, alpha: rainLpAlpha), coeff: rainHpCoeff)

        // Subtle organic rain swell (~0.08 Hz)
        rainLfoPhase += twoPi * 0.08 * invSampleRate
        if rainLfoPhase >= twoPi { rainLfoPhase -= twoPi }
        let rainSwell = Float(0.92 + 0.08 * sin(rainLfoPhase))

        // Stochastic soft raindrop pings
        if rngEvents.nextUnitFloat() < raindropTriggerProb {
            switch dropRoundRobin {
            case 0: drop0.trigger(rng: &rngEvents, sampleRate: sampleRateF)
            case 1: drop1.trigger(rng: &rngEvents, sampleRate: sampleRateF)
            case 2: drop2.trigger(rng: &rngEvents, sampleRate: sampleRateF)
            default: drop3.trigger(rng: &rngEvents, sampleRate: sampleRateF)
            }
            dropRoundRobin = (dropRoundRobin + 1) & 3
        }

        let d0 = drop0.nextSample()
        let d1 = drop1.nextSample()
        let d2 = drop2.nextSample()
        let d3 = drop3.nextSample()
        let dropsL = d0.0 + d1.0 + d2.0 + d3.0
        let dropsR = d0.1 + d1.1 + d2.1 + d3.1

        return (bedL * rainSwell * 0.78 + dropsL, bedR * rainSwell * 0.78 + dropsR)
    }

    private func synthesizeWind(updateFilter: Bool) -> (Float, Float) {
        let wL = rngL.nextBipolarFloat()
        let wR = rngR.nextBipolarFloat()
        let pL = windPinkL.process(wL)
        let pR = windPinkR.process(wR)
        windBrownL = (windBrownL + 0.02 * wL) / 1.02
        windBrownR = (windBrownR + 0.02 * wR) / 1.02

        windLfo1 += twoPi * 0.071 * invSampleRate
        if windLfo1 >= twoPi { windLfo1 -= twoPi }
        windLfo2 += twoPi * 0.137 * invSampleRate
        if windLfo2 >= twoPi { windLfo2 -= twoPi }

        let modL = Float(0.5 + 0.30 * sin(windLfo1) + 0.20 * sin(windLfo2))
        let modR = Float(0.5 + 0.30 * sin(windLfo1 + 0.75) + 0.20 * sin(windLfo2 + 1.15))

        if updateFilter {
            let cutoffL = 180.0 + modL * 340.0
            let cutoffR = 180.0 + modR * 340.0
            windSvfL.setCoefficients(cutoffHz: cutoffL, q: 2.5, sampleRate: sampleRateF)
            windSvfR.setCoefficients(cutoffHz: cutoffR, q: 2.5, sampleRate: sampleRateF)
        }

        let srcL = windBrownL * 1.45 + pL * 0.55
        let srcR = windBrownR * 1.45 + pR * 0.55

        let outL = windSvfL.processLowAndBand(srcL)
        let outR = windSvfR.processLowAndBand(srcR)

        let gustL = 0.52 + 0.48 * modL
        let gustR = 0.52 + 0.48 * modR

        let sampleL = (outL.band * 0.65 + outL.low * 0.35) * gustL * 0.85
        let sampleR = (outR.band * 0.65 + outR.low * 0.35) * gustR * 0.85
        return (sampleL, sampleR)
    }

    private func synthesizeWaves(updateFilter: Bool) -> (Float, Float) {
        let wL = rngL.nextBipolarFloat()
        let wR = rngR.nextBipolarFloat()
        let pL = wavePinkL.process(wL)
        let pR = wavePinkR.process(wR)

        wavePrimaryPhase += twoPi * 0.11 * invSampleRate
        if wavePrimaryPhase >= twoPi { wavePrimaryPhase -= twoPi }
        waveSecondaryPhase += twoPi * 0.043 * invSampleRate
        if waveSecondaryPhase >= twoPi { waveSecondaryPhase -= twoPi }

        let setMod = Float(0.74 + 0.26 * sin(waveSecondaryPhase))
        let baseL = Float(0.5 + 0.5 * sin(wavePrimaryPhase))
        let baseR = Float(0.5 + 0.5 * sin(wavePrimaryPhase + 0.32))
        let swellL = baseL * baseL * setMod
        let swellR = baseR * baseR * setMod

        if updateFilter {
            let cutoffL = 220.0 + swellL * 1180.0
            let cutoffR = 220.0 + swellR * 1180.0
            waveSvfL.setCoefficients(cutoffHz: cutoffL, q: 0.78, sampleRate: sampleRateF)
            waveSvfR.setCoefficients(cutoffHz: cutoffR, q: 0.78, sampleRate: sampleRateF)
        }

        let bodyL = waveSvfL.processLowpass(pL) * (0.28 + 0.72 * swellL) * 0.95
        let bodyR = waveSvfR.processLowpass(pR) * (0.28 + 0.72 * swellR) * 0.95

        // Gentle surf foam hiss concentrated on wave crests
        let foamEnvL = swellL * swellL * 0.24
        let foamEnvR = swellR * swellR * 0.24
        let foamNoiseL = waveFoamLpL.process(waveFoamHpL.process(wL * 0.55 + pL * 0.45, coeff: waveFoamHpCoeff), alpha: waveFoamLpAlpha)
        let foamNoiseR = waveFoamLpR.process(waveFoamHpR.process(wR * 0.55 + pR * 0.45, coeff: waveFoamHpCoeff), alpha: waveFoamLpAlpha)

        return (bodyL + foamNoiseL * foamEnvL, bodyR + foamNoiseR * foamEnvR)
    }

    private func synthesizeFire() -> (Float, Float) {
        let wL = rngL.nextBipolarFloat()
        let wR = rngR.nextBipolarFloat()

        fireBrownL = (fireBrownL + 0.02 * wL) / 1.02
        fireBrownR = (fireBrownR + 0.02 * wR) / 1.02

        fireFlickerPhase1 += twoPi * 1.65 * invSampleRate
        if fireFlickerPhase1 >= twoPi { fireFlickerPhase1 -= twoPi }
        fireFlickerPhase2 += twoPi * 0.43 * invSampleRate
        if fireFlickerPhase2 >= twoPi { fireFlickerPhase2 -= twoPi }

        let flicker = Float(0.84 + 0.10 * sin(fireFlickerPhase1) + 0.06 * sin(fireFlickerPhase2))
        let rumbleL = fireRumbleLpL.process(fireBrownL * 2.8, alpha: fireRumbleLpAlpha) * flicker
        let rumbleR = fireRumbleLpR.process(fireBrownR * 2.8, alpha: fireRumbleLpAlpha) * flicker

        if rngEvents.nextUnitFloat() < fireCrackleTriggerProb {
            if crackleRoundRobin == 0 {
                crackle0.trigger(rng: &rngEvents, sampleRate: sampleRateF)
            } else {
                crackle1.trigger(rng: &rngEvents, sampleRate: sampleRateF)
            }
            crackleRoundRobin = 1 - crackleRoundRobin
        }

        let c0 = crackle0.nextSample(white: wL, hpCoeff: fireCrackleHpCoeff)
        let c1 = crackle1.nextSample(white: wR, hpCoeff: fireCrackleHpCoeff)

        return (rumbleL + c0.0 + c1.0, rumbleR + c0.1 + c1.1)
    }

    private func synthesizeStream(updateFilter: Bool) -> (Float, Float) {
        let pL = streamPinkL.process(rngL.nextBipolarFloat())
        let pR = streamPinkR.process(rngR.nextBipolarFloat())

        streamLfo1 += twoPi * 0.31 * invSampleRate
        if streamLfo1 >= twoPi { streamLfo1 -= twoPi }
        streamLfo2 += twoPi * 0.47 * invSampleRate
        if streamLfo2 >= twoPi { streamLfo2 -= twoPi }
        streamLfo3 += twoPi * 0.53 * invSampleRate
        if streamLfo3 >= twoPi { streamLfo3 -= twoPi }
        streamLfo4 += twoPi * 0.79 * invSampleRate
        if streamLfo4 >= twoPi { streamLfo4 -= twoPi }

        if updateFilter {
            let cutAL = Float(860.0 + 260.0 * sin(streamLfo1))
            let cutAR = Float(900.0 + 260.0 * sin(streamLfo2))
            let cutBL = Float(1320.0 + 280.0 * sin(streamLfo3))
            let cutBR = Float(1360.0 + 280.0 * sin(streamLfo4))
            streamSvfAL.setCoefficients(cutoffHz: cutAL, q: 2.2, sampleRate: sampleRateF)
            streamSvfAR.setCoefficients(cutoffHz: cutAR, q: 2.2, sampleRate: sampleRateF)
            streamSvfBL.setCoefficients(cutoffHz: cutBL, q: 2.8, sampleRate: sampleRateF)
            streamSvfBR.setCoefficients(cutoffHz: cutBR, q: 2.8, sampleRate: sampleRateF)
        }

        let bandAL = streamSvfAL.processBandpass(pL)
        let bandAR = streamSvfAR.processBandpass(pR)
        let bandBL = streamSvfBL.processBandpass(pL)
        let bandBR = streamSvfBR.processBandpass(pR)

        // Soft continuous flowing water bed underneath the sparkling babble
        let bedL = streamBedHpL.process(streamBedLpL.process(pL, alpha: rainLpAlpha), coeff: rainHpCoeff) * 0.28
        let bedR = streamBedHpR.process(streamBedLpR.process(pR, alpha: rainLpAlpha), coeff: rainHpCoeff) * 0.28

        let outL = (bandAL * 0.55 + bandBL * 0.45) * 0.85 + bedL
        let outR = (bandAR * 0.55 + bandBR * 0.45) * 0.85 + bedR
        return (outL, outR)
    }

    private func synthesizeForest() -> (Float, Float) {
        let pL = forestPinkL.process(rngL.nextBipolarFloat())
        let pR = forestPinkR.process(rngR.nextBipolarFloat())

        forestBreezePhase += twoPi * 0.09 * invSampleRate
        if forestBreezePhase >= twoPi { forestBreezePhase -= twoPi }
        let breezeMod = Float(0.75 + 0.25 * sin(forestBreezePhase))

        let bedL = forestHpL.process(forestLpL.process(pL, alpha: forestBedLpAlpha), coeff: forestBedHpCoeff) * breezeMod * 0.52
        let bedR = forestHpR.process(forestLpR.process(pR, alpha: forestBedLpAlpha), coeff: forestBedHpCoeff) * breezeMod * 0.52

        // Gentle rhythmic night cricket chirps (~4100 Hz left-leaning, ~4300 Hz right-leaning)
        cricketCarrier1 += twoPi * 4100.0 * invSampleRate
        if cricketCarrier1 >= twoPi { cricketCarrier1 -= twoPi }
        cricketCarrier2 += twoPi * 4300.0 * invSampleRate
        if cricketCarrier2 >= twoPi { cricketCarrier2 -= twoPi }

        cricketPulse1 += twoPi * 28.0 * invSampleRate
        if cricketPulse1 >= twoPi { cricketPulse1 -= twoPi }
        cricketPulse2 += twoPi * 26.5 * invSampleRate
        if cricketPulse2 >= twoPi { cricketPulse2 -= twoPi }

        cricketChirp1 += twoPi * 0.60 * invSampleRate
        if cricketChirp1 >= twoPi { cricketChirp1 -= twoPi }
        cricketChirp2 += twoPi * 0.52 * invSampleRate
        if cricketChirp2 >= twoPi { cricketChirp2 -= twoPi }

        let gate1Raw = max(0.0, sin(cricketChirp1) - 0.35) / 0.65
        let gate2Raw = max(0.0, sin(cricketChirp2) - 0.40) / 0.60
        let gate1 = Float(gate1Raw * gate1Raw)
        let gate2 = Float(gate2Raw * gate2Raw)

        let pulse1 = Float(0.5 + 0.5 * sin(cricketPulse1))
        let pulse2 = Float(0.5 + 0.5 * sin(cricketPulse2))

        let c1 = Float(sin(cricketCarrier1)) * pulse1 * gate1 * 0.038
        let c2 = Float(sin(cricketCarrier2)) * pulse2 * gate2 * 0.034

        let outL = bedL + c1 * 0.78 + c2 * 0.30
        let outR = bedR + c1 * 0.30 + c2 * 0.78
        return (outL, outR)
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
            audioEngine.prepare()
            try audioEngine.start()
        }
    }

    func pause() {
        shouldBeRunning = false
        sharedState.setPlaying(false, resetEnvelope: true)
        if audioEngine.isRunning {
            audioEngine.pause()
        }
    }

    func stop() {
        shouldBeRunning = false
        sharedState.setPlaying(false, resetEnvelope: true)
        if audioEngine.isRunning {
            audioEngine.stop()
        }
    }

    func updateParameters(_ params: AudioEngineRenderParams) {
        var next = RenderTargets()
        next.rain = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.rain] ?? 0.0)
        next.wind = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.wind] ?? 0.0)
        next.waves = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.waves] ?? 0.0)
        next.fire = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.fire] ?? 0.0)
        next.stream = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.stream] ?? 0.0)
        next.forest = SoundSynthesizerEngine.clampUnit(params.layerVolumes[.forest] ?? 0.0)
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
    }

    func triggerChime() {
        sharedState.triggerChime()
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
