import Combine
import Foundation
import UIKit

private final class TickTimerBox {
    var timer: Timer?

    deinit {
        timer?.invalidate()
    }
}

@MainActor
final class AudioPlayerViewModel: ObservableObject {
    // MARK: - Playback & Mixer State

    @Published var isPlaying: Bool
    @Published var activeMode: SoundMode
    @Published var activeMixName: String?
    @Published var layers: [SoundLayerState]
    @Published var brainwave: BrainwaveConfig
    @Published var currentEffectiveBeatHz: Double
    @Published var masterVolume: Double
    @Published var isHeadphonesConnected: Bool
    @Published var lastErrorMessage: String?

    // MARK: - Sleep Timer State

    @Published var sleepTimerTotalSeconds: Int?
    @Published var sleepTimerRemainingSeconds: Int?
    @Published var isSleepTimerActive: Bool

    // MARK: - Pomodoro State

    @Published var isPomodoroActive: Bool
    @Published var pomodoroPhase: PomodoroPhase
    @Published var pomodoroRemainingSeconds: Int
    @Published var pomodoroCompletedRounds: Int
    @Published var pomodoroSettings: PomodoroSettings {
        didSet {
            guard isInitialized, pomodoroSettings != oldValue else { return }
            persistPomodoroSettings(pomodoroSettings)
            if !isPomodoroActive {
                pomodoroRemainingSeconds = durationSeconds(for: pomodoroPhase, settings: pomodoroSettings)
            }
        }
    }

    // MARK: - Persistence & Preferences State

    @Published var hasCompletedOnboarding: Bool
    @Published var savedMixes: [SavedMix]
    @Published var sessions: [ListeningSession]
    @Published var mixWithOtherApps: Bool {
        didSet {
            guard isInitialized, mixWithOtherApps != oldValue else { return }
            defaults.set(mixWithOtherApps, forKey: DefaultsKey.mixWithOtherApps)
            reconfigureAudioSessionIfNeeded()
        }
    }
    @Published var autoSwitchIsochronicOnSpeaker: Bool {
        didSet {
            guard isInitialized, autoSwitchIsochronicOnSpeaker != oldValue else { return }
            defaults.set(autoSwitchIsochronicOnSpeaker, forKey: DefaultsKey.autoSwitchIsochronicOnSpeaker)
            applyHeadphoneAdaptation(headphonesConnected: isHeadphonesConnected)
        }
    }
    @Published var hapticsEnabled: Bool {
        didSet {
            guard isInitialized, hapticsEnabled != oldValue else { return }
            defaults.set(hapticsEnabled, forKey: DefaultsKey.hapticsEnabled)
        }
    }
    @Published var fadeOutSeconds: Int {
        didSet {
            guard isInitialized else { return }
            let clamped = min(max(fadeOutSeconds, 0), 300)
            if fadeOutSeconds != clamped {
                fadeOutSeconds = clamped
                return
            }
            defaults.set(clamped, forKey: DefaultsKey.fadeOutSeconds)
            recomputeFadeMultiplier()
            syncEngineParameters()
        }
    }

    // MARK: - Computed Properties

    var activeTitle: String {
        if let mixName = activeMixName {
            let trimmed = mixName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        return activeMode.title
    }

    var activeSubtitle: String {
        if brainwave.isEnabled {
            let hzText = String(format: "%.1f", currentEffectiveBeatHz)
            return "\(brainwave.band.displayName) \(hzText) Hz • \(brainwave.mode.shortName)"
        }
        let count = activeLayerCount
        if count > 0 {
            return "\(count) lớp âm thanh tự nhiên"
        }
        return activeMode.subtitle
    }

    var activeLayerCount: Int {
        layers.filter(\.isEnabled).count
    }

    var totalListeningMinutes: Int {
        let totalSeconds = sessions.reduce(0) { partial, session in
            partial + max(0, session.durationSeconds)
        }
        return totalSeconds / 60
    }

    var currentStreakDays: Int {
        storage.currentStreakDays(from: sessions)
    }

    var last7DaysStats: [DailyListeningStat] {
        storage.dailyStats(from: sessions, lastDays: 7)
    }

    var recommendedMode: SoundMode {
        SoundMode.recommendedMode()
    }

    /// Timer length (minutes) suggested by the active mode; 30 when unknown (also for saved mixes).
    var recommendedTimerMinutes: Int {
        activeMode.recommendedTimerMinutes ?? 30
    }

    // MARK: - Onboarding

    func completeOnboarding() {
        hasCompletedOnboarding = true
        defaults.set(true, forKey: DefaultsKey.hasCompletedOnboarding)
    }

    // MARK: - Private Dependencies & Internal Tracking

    private enum DefaultsKey {
        static let mixWithOtherApps = "aurawave.settings.mixWithOtherApps"
        static let autoSwitchIsochronicOnSpeaker = "aurawave.settings.autoSwitchIsochronicOnSpeaker"
        static let hapticsEnabled = "aurawave.settings.hapticsEnabled"
        static let fadeOutSeconds = "aurawave.settings.fadeOutSeconds"
        static let pomodoroSettings = "aurawave.settings.pomodoroSettings"
        static let hasCompletedOnboarding = "aura.hasCompletedOnboarding"
    }

    private let storage: MixStorageService
    private let defaults: UserDefaults
    private let engine: SoundSynthesizerEngine
    private let nowPlaying = NowPlayingController()
    private let timerBox = TickTimerBox()

    private var isInitialized: Bool = false
    private var activeSessionStartDate: Date?
    private var rampElapsedSeconds: Int = 0
    private var lastNowPlayingBeatHz: Double = 0.0
    private var currentFadeMultiplier: Float = 1.0
    private var wasPlayingBeforeInterruption: Bool = false
    private var preferredFrequencyMode: FrequencyMode = .binaural
    private var didAutoSwitchToIsochronic: Bool = false

    // MARK: - Initialization

    init(storage: MixStorageService = .shared) {
        self.storage = storage
        let userDefaults = UserDefaults.standard
        self.defaults = userDefaults
        let audioEngine = SoundSynthesizerEngine()
        self.engine = audioEngine

        let loadedMixWithOtherApps = userDefaults.object(forKey: DefaultsKey.mixWithOtherApps) as? Bool ?? false
        let loadedAutoSwitchIsochronic = userDefaults.object(forKey: DefaultsKey.autoSwitchIsochronicOnSpeaker) as? Bool ?? true
        let loadedHapticsEnabled = userDefaults.object(forKey: DefaultsKey.hapticsEnabled) as? Bool ?? true
        let loadedFadeOutSeconds: Int
        if let storedFade = userDefaults.object(forKey: DefaultsKey.fadeOutSeconds) as? Int {
            loadedFadeOutSeconds = min(max(storedFade, 0), 300)
        } else {
            loadedFadeOutSeconds = 30
        }
        let loadedPomodoroSettings = AudioPlayerViewModel.loadPomodoroSettings(from: userDefaults)

        let initialMode = SoundMode.recommendedMode()
        let initialHeadphonesConnected = audioEngine.isHeadphonesConnected
        var initialBrainwave = initialMode.defaultBrainwave
        let initialPreferredMode = initialBrainwave.mode
        var initialDidAutoSwitch = false

        if loadedAutoSwitchIsochronic && !initialHeadphonesConnected && initialBrainwave.mode == .binaural {
            initialBrainwave.mode = .isochronic
            initialDidAutoSwitch = true
        }

        let initialBeatHz = initialBrainwave.rampEnabled
            ? initialBrainwave.rampStartHz
            : initialBrainwave.frequencyHz

        self.isPlaying = false
        self.activeMode = initialMode
        self.activeMixName = nil
        self.layers = AudioPlayerViewModel.buildLayers(for: initialMode)
        self.brainwave = initialBrainwave
        self.currentEffectiveBeatHz = initialBeatHz
        self.masterVolume = 0.85
        self.isHeadphonesConnected = initialHeadphonesConnected
        self.lastErrorMessage = nil

        self.sleepTimerTotalSeconds = nil
        self.sleepTimerRemainingSeconds = nil
        self.isSleepTimerActive = false

        self.isPomodoroActive = false
        self.pomodoroPhase = .focus
        self.pomodoroRemainingSeconds = loadedPomodoroSettings.focusMinutes * 60
        self.pomodoroCompletedRounds = 0
        self.pomodoroSettings = loadedPomodoroSettings

        self.hasCompletedOnboarding = userDefaults.bool(forKey: DefaultsKey.hasCompletedOnboarding)
        self.savedMixes = storage.loadSavedMixes()
        self.sessions = storage.loadSessions()
        self.mixWithOtherApps = loadedMixWithOtherApps
        self.autoSwitchIsochronicOnSpeaker = loadedAutoSwitchIsochronic
        self.hapticsEnabled = loadedHapticsEnabled
        self.fadeOutSeconds = loadedFadeOutSeconds

        self.preferredFrequencyMode = initialPreferredMode
        self.didAutoSwitchToIsochronic = initialDidAutoSwitch
        self.lastNowPlayingBeatHz = initialBeatHz
        self.isInitialized = true

        setupEngineCallbacks()
        setupNowPlaying()
        syncEngineParameters()
    }

    // MARK: - Playback Controls

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        lastErrorMessage = nil

        do {
            try engine.configureAudioSession(mixWithOthers: mixWithOtherApps)
            recomputeFadeMultiplier()
            syncEngineParameters()
            try engine.start()

            isPlaying = true
            if activeSessionStartDate == nil {
                activeSessionStartDate = Date()
            }
            ensureTickTimerState()
            updateNowPlayingInfo()
            triggerImpact(.light)
        } catch {
            isPlaying = false
            lastErrorMessage = "Không thể khởi động âm thanh: \(error.localizedDescription)"
            ensureTickTimerState()
            updateNowPlayingInfo()
            triggerNotification(.error)
        }
    }

    func pause() {
        finalizeActiveListeningSessionIfNeeded()
        engine.pause()
        isPlaying = false
        ensureTickTimerState()
        updateNowPlayingInfo()
        triggerImpact(.light)
    }

    // MARK: - Mode Selection

    func selectMode(_ mode: SoundMode, autoPlay: Bool = true) {
        if isPlaying {
            finalizeActiveListeningSessionIfNeeded()
        }

        activeMode = mode
        activeMixName = nil
        layers = AudioPlayerViewModel.buildLayers(for: mode)

        var nextBrainwave = mode.defaultBrainwave
        preferredFrequencyMode = nextBrainwave.mode
        didAutoSwitchToIsochronic = false

        if autoSwitchIsochronicOnSpeaker && !isHeadphonesConnected && nextBrainwave.mode == .binaural {
            nextBrainwave.mode = .isochronic
            didAutoSwitchToIsochronic = true
        }

        brainwave = nextBrainwave
        rampElapsedSeconds = 0
        updateEffectiveBeatFrequency()
        recomputeFadeMultiplier()
        syncEngineParameters()

        if autoPlay {
            if isPlaying {
                activeSessionStartDate = Date()
                updateNowPlayingInfo()
                triggerImpact(.light)
            } else {
                play()
            }
        } else {
            if isPlaying {
                activeSessionStartDate = Date()
            }
            updateNowPlayingInfo()
            triggerImpact(.light)
        }
    }

    func nextMode() {
        let modes = SoundMode.allModes
        guard !modes.isEmpty else { return }
        if let currentIndex = modes.firstIndex(where: { $0.id == activeMode.id }) {
            let nextIndex = (currentIndex + 1) % modes.count
            selectMode(modes[nextIndex], autoPlay: true)
        } else {
            selectMode(modes[0], autoPlay: true)
        }
    }

    func previousMode() {
        let modes = SoundMode.allModes
        guard !modes.isEmpty else { return }
        if let currentIndex = modes.firstIndex(where: { $0.id == activeMode.id }) {
            let prevIndex = (currentIndex - 1 + modes.count) % modes.count
            selectMode(modes[prevIndex], autoPlay: true)
        } else {
            selectMode(modes[0], autoPlay: true)
        }
    }

    func resetCurrentMode() {
        selectMode(activeMode, autoPlay: isPlaying)
    }

    // MARK: - Sound Layer & Master Controls

    func setLayerEnabled(_ kind: SoundLayerKind, _ enabled: Bool) {
        guard let index = layers.firstIndex(where: { $0.kind == kind }) else { return }
        layers[index].isEnabled = enabled
        if enabled && layers[index].volume <= 0.01 {
            layers[index].volume = 0.4
        }
        syncEngineParameters()
        updateNowPlayingInfo()
        triggerImpact(.light)
    }

    func setLayerVolume(_ kind: SoundLayerKind, _ volume: Double) {
        guard let index = layers.firstIndex(where: { $0.kind == kind }) else { return }
        let clamped = min(max(volume, 0.0), 1.0)
        layers[index].volume = clamped
        if clamped > 0.001 && !layers[index].isEnabled {
            layers[index].isEnabled = true
        } else if clamped <= 0.001 && layers[index].isEnabled {
            layers[index].isEnabled = false
        }
        syncEngineParameters()
    }

    func setMasterVolume(_ volume: Double) {
        masterVolume = min(max(volume, 0.0), 1.0)
        syncEngineParameters()
    }

    // MARK: - Brainwave Controls

    func updateBrainwave(_ transform: (inout BrainwaveConfig) -> Void) {
        var updated = brainwave
        let previousMode = updated.mode
        let previousRampEnabled = updated.rampEnabled
        let previousRampStart = updated.rampStartHz
        let previousRampTarget = updated.rampTargetHz
        let previousRampDuration = updated.rampDurationMinutes

        transform(&updated)

        updated.volume = min(max(updated.volume, 0.0), 1.0)
        updated.frequencyHz = min(max(updated.frequencyHz, 0.5), 60.0)
        updated.carrierHz = min(max(updated.carrierHz, 60.0), 1000.0)
        updated.rampStartHz = min(max(updated.rampStartHz, 0.5), 60.0)
        updated.rampTargetHz = min(max(updated.rampTargetHz, 0.5), 60.0)
        updated.rampDurationMinutes = max(updated.rampDurationMinutes, 1)

        if updated.mode != previousMode {
            preferredFrequencyMode = updated.mode
            didAutoSwitchToIsochronic = false
        }

        let rampChanged = updated.rampEnabled != previousRampEnabled
            || updated.rampStartHz != previousRampStart
            || updated.rampTargetHz != previousRampTarget
            || updated.rampDurationMinutes != previousRampDuration

        if rampChanged {
            rampElapsedSeconds = 0
        }

        brainwave = updated
        updateEffectiveBeatFrequency()
        syncEngineParameters()
        updateNowPlayingInfo()
    }

    func selectBrainwaveBand(_ band: BrainwaveBand) {
        let defaultsForBand = BrainwaveConfig.default(for: band)
        updateBrainwave { config in
            config.band = band
            config.frequencyHz = band.defaultFrequency
            config.carrierHz = defaultsForBand.carrierHz
            if config.rampEnabled {
                config.rampTargetHz = band.defaultFrequency
            }
        }
        triggerImpact(.light)
    }

    // MARK: - Sleep Timer

    func startSleepTimer(minutes: Int) {
        let totalSeconds = max(1, minutes) * 60
        sleepTimerTotalSeconds = totalSeconds
        sleepTimerRemainingSeconds = totalSeconds
        isSleepTimerActive = true
        currentFadeMultiplier = 1.0
        recomputeFadeMultiplier()
        syncEngineParameters()
        ensureTickTimerState()
        updateNowPlayingInfo()
        triggerImpact(.medium)
    }

    func startRecommendedSleepTimer() {
        if !isPlaying {
            play()
        }
        startSleepTimer(minutes: recommendedTimerMinutes)
    }

    func extendSleepTimer(minutes: Int) {
        let extra = max(1, minutes) * 60
        guard isSleepTimerActive,
              let total = sleepTimerTotalSeconds,
              let remaining = sleepTimerRemainingSeconds else {
            startSleepTimer(minutes: minutes)
            return
        }
        sleepTimerTotalSeconds = total + extra
        sleepTimerRemainingSeconds = remaining + extra
        recomputeFadeMultiplier()
        syncEngineParameters()
        updateNowPlayingInfo()
        triggerImpact(.light)
    }

    func cancelSleepTimer() {
        sleepTimerTotalSeconds = nil
        sleepTimerRemainingSeconds = nil
        isSleepTimerActive = false
        currentFadeMultiplier = 1.0
        syncEngineParameters()
        ensureTickTimerState()
        updateNowPlayingInfo()
        triggerImpact(.light)
    }

    // MARK: - Pomodoro Timer

    func startPomodoro() {
        if pomodoroRemainingSeconds <= 0 {
            pomodoroRemainingSeconds = durationSeconds(for: pomodoroPhase, settings: pomodoroSettings)
        }
        isPomodoroActive = true
        if !isPlaying {
            play()
        } else {
            triggerImpact(.medium)
        }
        ensureTickTimerState()
        updateNowPlayingInfo()
    }

    func stopPomodoro() {
        isPomodoroActive = false
        pomodoroPhase = .focus
        pomodoroRemainingSeconds = durationSeconds(for: .focus, settings: pomodoroSettings)
        ensureTickTimerState()
        updateNowPlayingInfo()
        triggerImpact(.light)
    }

    func skipPomodoroPhase() {
        switch pomodoroPhase {
        case .focus:
            pomodoroPhase = .shortBreak
            pomodoroRemainingSeconds = durationSeconds(for: .shortBreak, settings: pomodoroSettings)
        case .shortBreak:
            pomodoroPhase = .focus
            pomodoroRemainingSeconds = durationSeconds(for: .focus, settings: pomodoroSettings)
        }
        updateNowPlayingInfo()
        triggerImpact(.light)
    }

    func updatePomodoroSettings(_ settings: PomodoroSettings) {
        let sanitized = PomodoroSettings(
            focusMinutes: settings.focusMinutes,
            breakMinutes: settings.breakMinutes,
            roundsTarget: settings.roundsTarget,
            autoSwitch: settings.autoSwitch
        )
        pomodoroSettings = sanitized
        persistPomodoroSettings(sanitized)
        if !isPomodoroActive {
            pomodoroRemainingSeconds = durationSeconds(for: pomodoroPhase, settings: sanitized)
        }
        updateNowPlayingInfo()
    }

    // MARK: - Saved Mixes & Listening History

    func saveCurrentMix(name: String, symbolName: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty ? "Bản trộn \(savedMixes.count + 1)" : trimmedName
        let trimmedSymbol = symbolName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedSymbol = trimmedSymbol.isEmpty ? "waveform" : trimmedSymbol

        let mix = SavedMix(
            name: resolvedName,
            symbolName: resolvedSymbol,
            layers: layers,
            brainwave: brainwave,
            masterVolume: masterVolume
        )

        savedMixes.insert(mix, at: 0)
        storage.saveSavedMixes(savedMixes)
        activeMixName = mix.name
        updateNowPlayingInfo()
        triggerNotification(.success)
    }

    func loadSavedMix(_ mix: SavedMix, autoPlay: Bool = true) {
        if isPlaying {
            finalizeActiveListeningSessionIfNeeded()
        }

        activeMixName = mix.name

        let layerMap = Dictionary(
            mix.layers.map { ($0.kind, $0) },
            uniquingKeysWith: { _, latest in latest }
        )
        layers = AudioPlayerViewModel.normalizedLayers(Array(layerMap.values))

        var nextBrainwave = mix.brainwave
        preferredFrequencyMode = nextBrainwave.mode
        didAutoSwitchToIsochronic = false

        if autoSwitchIsochronicOnSpeaker && !isHeadphonesConnected && nextBrainwave.mode == .binaural {
            nextBrainwave.mode = .isochronic
            didAutoSwitchToIsochronic = true
        }

        brainwave = nextBrainwave
        masterVolume = min(max(mix.masterVolume, 0.0), 1.0)
        rampElapsedSeconds = 0
        updateEffectiveBeatFrequency()
        recomputeFadeMultiplier()
        syncEngineParameters()

        if autoPlay {
            if isPlaying {
                activeSessionStartDate = Date()
                updateNowPlayingInfo()
                triggerImpact(.light)
            } else {
                play()
            }
        } else {
            if isPlaying {
                activeSessionStartDate = Date()
            }
            updateNowPlayingInfo()
            triggerImpact(.light)
        }
    }

    func deleteSavedMix(_ mix: SavedMix) {
        savedMixes.removeAll { $0.id == mix.id }
        storage.saveSavedMixes(savedMixes)
        if activeMixName == mix.name {
            activeMixName = nil
            updateNowPlayingInfo()
        }
        triggerImpact(.light)
    }

    func clearListeningHistory() {
        storage.clearSessions()
        sessions = []
        triggerImpact(.medium)
    }

    func updateMixWithOtherApps(_ enabled: Bool) {
        if mixWithOtherApps != enabled {
            mixWithOtherApps = enabled
        } else {
            defaults.set(enabled, forKey: DefaultsKey.mixWithOtherApps)
            reconfigureAudioSessionIfNeeded()
        }
    }

    // MARK: - Tick Timer & Timed Features

    private func ensureTickTimerState() {
        let shouldRunTimer = isPlaying || isSleepTimerActive || isPomodoroActive

        if shouldRunTimer {
            if timerBox.timer == nil {
                let timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                    guard let strongSelf = self else { return }
                    Task { @MainActor in
                        strongSelf.handleTick()
                    }
                }
                RunLoop.main.add(timer, forMode: .common)
                timerBox.timer = timer
            }
        } else {
            timerBox.timer?.invalidate()
            timerBox.timer = nil
        }
    }

    private func handleTick() {
        var needsEngineSync = false

        // 1. Frequency Ramp progression while playing
        if isPlaying && brainwave.isEnabled && brainwave.rampEnabled {
            let totalRampSeconds = max(1, brainwave.rampDurationMinutes) * 60
            if rampElapsedSeconds < totalRampSeconds {
                rampElapsedSeconds += 1
                updateEffectiveBeatFrequency()
                needsEngineSync = true

                if abs(currentEffectiveBeatHz - lastNowPlayingBeatHz) >= 0.1 {
                    lastNowPlayingBeatHz = currentEffectiveBeatHz
                    updateNowPlayingInfo()
                }
            }
        }

        // 2. Sleep Timer countdown & smooth fade-out
        if isSleepTimerActive, let remaining = sleepTimerRemainingSeconds {
            let nextRemaining = max(0, remaining - 1)
            sleepTimerRemainingSeconds = nextRemaining

            if nextRemaining == 0 {
                completeSleepTimer()
                return
            } else {
                let previousFade = currentFadeMultiplier
                recomputeFadeMultiplier()
                if abs(currentFadeMultiplier - previousFade) > 0.0001 {
                    needsEngineSync = true
                }
            }
        }

        // 3. Pomodoro Timer countdown
        if isPomodoroActive {
            let nextRemaining = max(0, pomodoroRemainingSeconds - 1)
            pomodoroRemainingSeconds = nextRemaining

            if nextRemaining == 0 {
                handlePomodoroPhaseCompleted()
            }
        }

        if needsEngineSync {
            syncEngineParameters()
        }
    }

    private func completeSleepTimer() {
        finalizeActiveListeningSessionIfNeeded()
        engine.stop()
        isPlaying = false
        sleepTimerTotalSeconds = nil
        sleepTimerRemainingSeconds = nil
        isSleepTimerActive = false
        currentFadeMultiplier = 1.0
        syncEngineParameters()
        ensureTickTimerState()
        updateNowPlayingInfo()
        triggerNotification(.success)
    }

    private func handlePomodoroPhaseCompleted() {
        engine.triggerChime()
        triggerNotification(.success)

        switch pomodoroPhase {
        case .focus:
            pomodoroCompletedRounds += 1
            pomodoroPhase = .shortBreak
            pomodoroRemainingSeconds = durationSeconds(for: .shortBreak, settings: pomodoroSettings)
        case .shortBreak:
            pomodoroPhase = .focus
            pomodoroRemainingSeconds = durationSeconds(for: .focus, settings: pomodoroSettings)
        }

        if !pomodoroSettings.autoSwitch {
            isPomodoroActive = false
            ensureTickTimerState()
        }

        updateNowPlayingInfo()
    }

    // MARK: - Audio Engine & Headphone Integration

    private func setupEngineCallbacks() {
        engine.onInterruptionBegan = { [weak self] in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                strongSelf.handleAudioInterruptionBegan()
            }
        }

        engine.onInterruptionEnded = { [weak self] shouldResume in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                strongSelf.handleAudioInterruptionEnded(shouldResume: shouldResume)
            }
        }

        engine.onRouteHeadphonesChanged = { [weak self] connected in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                strongSelf.handleHeadphonesRouteChanged(connected: connected)
            }
        }
    }

    private func handleAudioInterruptionBegan() {
        wasPlayingBeforeInterruption = isPlaying
        if isPlaying {
            finalizeActiveListeningSessionIfNeeded()
            isPlaying = false
            ensureTickTimerState()
            updateNowPlayingInfo()
        }
    }

    private func handleAudioInterruptionEnded(shouldResume: Bool) {
        let resume = shouldResume && wasPlayingBeforeInterruption
        wasPlayingBeforeInterruption = false
        if resume {
            play()
        }
    }

    private func handleHeadphonesRouteChanged(connected: Bool) {
        isHeadphonesConnected = connected
        applyHeadphoneAdaptation(headphonesConnected: connected)
    }

    private func applyHeadphoneAdaptation(headphonesConnected: Bool) {
        if !headphonesConnected {
            if autoSwitchIsochronicOnSpeaker && brainwave.mode == .binaural {
                preferredFrequencyMode = .binaural
                didAutoSwitchToIsochronic = true
                brainwave.mode = .isochronic
                syncEngineParameters()
                updateNowPlayingInfo()
            }
        } else {
            if didAutoSwitchToIsochronic && preferredFrequencyMode == .binaural && brainwave.mode == .isochronic {
                didAutoSwitchToIsochronic = false
                brainwave.mode = .binaural
                syncEngineParameters()
                updateNowPlayingInfo()
            }
        }
    }

    private func reconfigureAudioSessionIfNeeded() {
        guard isPlaying else { return }
        do {
            try engine.configureAudioSession(mixWithOthers: mixWithOtherApps)
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Không thể cập nhật chế độ âm thanh nền: \(error.localizedDescription)"
        }
    }

    private func syncEngineParameters() {
        let layerVolumes: [SoundLayerKind: Float] = Dictionary(
            layers.map { layer in
                (layer.kind, layer.isEnabled ? Float(layer.volume) : 0.0)
            },
            uniquingKeysWith: { _, latest in latest }
        )

        let params = AudioEngineRenderParams(
            layerVolumes: layerVolumes,
            brainwaveEnabled: brainwave.isEnabled,
            beatFrequencyHz: currentEffectiveBeatHz,
            carrierFrequencyHz: brainwave.carrierHz,
            brainwaveVolume: Float(brainwave.volume),
            frequencyMode: brainwave.mode,
            masterVolume: Float(masterVolume),
            fadeMultiplier: currentFadeMultiplier
        )
        engine.updateParameters(params)
    }

    private func updateEffectiveBeatFrequency() {
        if brainwave.rampEnabled {
            let totalSeconds = Double(max(1, brainwave.rampDurationMinutes) * 60)
            let progress = min(max(Double(rampElapsedSeconds) / totalSeconds, 0.0), 1.0)
            currentEffectiveBeatHz = brainwave.rampStartHz
                + (brainwave.rampTargetHz - brainwave.rampStartHz) * progress
        } else {
            currentEffectiveBeatHz = brainwave.frequencyHz
        }
    }

    private func recomputeFadeMultiplier() {
        guard isSleepTimerActive, let remaining = sleepTimerRemainingSeconds else {
            currentFadeMultiplier = 1.0
            return
        }

        if fadeOutSeconds > 0 && remaining <= fadeOutSeconds {
            currentFadeMultiplier = Float(remaining) / Float(max(1, fadeOutSeconds))
        } else {
            currentFadeMultiplier = 1.0
        }
    }

    // MARK: - NowPlaying Integration

    private func setupNowPlaying() {
        nowPlaying.onPlay = { [weak self] in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                guard !strongSelf.isPlaying else { return }
                strongSelf.play()
            }
        }

        nowPlaying.onPause = { [weak self] in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                guard strongSelf.isPlaying else { return }
                strongSelf.pause()
            }
        }

        nowPlaying.onTogglePlayPause = { [weak self] in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                strongSelf.togglePlayPause()
            }
        }

        nowPlaying.onNextMode = { [weak self] in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                strongSelf.nextMode()
            }
        }

        nowPlaying.onPreviousMode = { [weak self] in
            guard let strongSelf = self else { return }
            Task { @MainActor in
                strongSelf.previousMode()
            }
        }

        nowPlaying.setupRemoteCommands()
    }

    private func updateNowPlayingInfo() {
        let subtitle: String
        if isPomodoroActive {
            subtitle = "Pomodoro: \(pomodoroPhase.displayName) • \(activeSubtitle)"
        } else if isSleepTimerActive {
            subtitle = "Hẹn giờ ngủ • \(activeSubtitle)"
        } else {
            subtitle = activeSubtitle
        }

        let elapsedSeconds: TimeInterval?
        let totalSeconds: TimeInterval?

        if isSleepTimerActive,
           let total = sleepTimerTotalSeconds,
           let remaining = sleepTimerRemainingSeconds,
           total > 0 {
            totalSeconds = TimeInterval(total)
            elapsedSeconds = TimeInterval(max(0, total - remaining))
        } else if isPomodoroActive {
            let total = durationSeconds(for: pomodoroPhase, settings: pomodoroSettings)
            totalSeconds = TimeInterval(total)
            elapsedSeconds = TimeInterval(max(0, total - pomodoroRemainingSeconds))
        } else {
            totalSeconds = nil
            elapsedSeconds = activeSessionStartDate.map { max(0.0, Date().timeIntervalSince($0)) }
        }

        lastNowPlayingBeatHz = currentEffectiveBeatHz
        nowPlaying.updateNowPlaying(
            title: activeTitle,
            subtitle: subtitle,
            isPlaying: isPlaying,
            elapsedSeconds: elapsedSeconds,
            totalSeconds: totalSeconds
        )
    }

    // MARK: - Session Logging & Helpers

    private func finalizeActiveListeningSessionIfNeeded() {
        guard let startedAt = activeSessionStartDate else { return }
        activeSessionStartDate = nil

        let elapsedSeconds = Int(Date().timeIntervalSince(startedAt))
        guard elapsedSeconds >= 30 else { return }

        let sessionSymbol: String
        if let mixName = activeMixName,
           let matchedMix = savedMixes.first(where: { $0.name == mixName }) {
            sessionSymbol = matchedMix.symbolName
        } else {
            sessionSymbol = activeMode.symbolName
        }

        let session = ListeningSession(
            modeTitle: activeTitle,
            modeSymbol: sessionSymbol,
            startedAt: startedAt,
            durationSeconds: elapsedSeconds
        )
        storage.appendSession(session)
        sessions.append(session)
    }

    private func durationSeconds(for phase: PomodoroPhase, settings: PomodoroSettings) -> Int {
        switch phase {
        case .focus:
            return max(1, settings.focusMinutes) * 60
        case .shortBreak:
            return max(1, settings.breakMinutes) * 60
        }
    }

    private func persistPomodoroSettings(_ settings: PomodoroSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: DefaultsKey.pomodoroSettings)
        }
    }

    private static func loadPomodoroSettings(from defaults: UserDefaults) -> PomodoroSettings {
        guard let data = defaults.data(forKey: DefaultsKey.pomodoroSettings),
              let decoded = try? JSONDecoder().decode(PomodoroSettings.self, from: data) else {
            return .defaultSettings
        }
        return PomodoroSettings(
            focusMinutes: decoded.focusMinutes,
            breakMinutes: decoded.breakMinutes,
            roundsTarget: decoded.roundsTarget,
            autoSwitch: decoded.autoSwitch
        )
    }

    /// Returns every `SoundLayerKind` exactly once, in `allCases` order.
    /// Missing kinds are added disabled at 0.5; duplicates keep the first entry.
    static func normalizedLayers(_ input: [SoundLayerState]) -> [SoundLayerState] {
        var byKind: [SoundLayerKind: SoundLayerState] = [:]
        for state in input where byKind[state.kind] == nil {
            byKind[state.kind] = state
        }
        return SoundLayerKind.allCases.map { kind in
            byKind[kind] ?? SoundLayerState(kind: kind, isEnabled: false, volume: 0.5)
        }
    }

    private static func buildLayers(for mode: SoundMode) -> [SoundLayerState] {
        SoundLayerKind.allCases.map { kind in
            if let defaultVolume = mode.defaultLayers[kind] {
                return SoundLayerState(kind: kind, isEnabled: true, volume: defaultVolume)
            }
            return SoundLayerState(kind: kind, isEnabled: false, volume: 0.5)
        }
    }

    // MARK: - Haptics

    private func triggerImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard hapticsEnabled else { return }
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    private func triggerNotification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard hapticsEnabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }
}
