import SwiftUI

private enum TimerSegment: String, CaseIterable, Identifiable {
    case sleep
    case pomodoro

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sleep:
            return "Hẹn giờ ngủ"
        case .pomodoro:
            return "Pomodoro"
        }
    }
}

struct TimerView: View {
    @EnvironmentObject var player: AudioPlayerViewModel

    @State private var selectedSegment: TimerSegment = .sleep
    @State private var selectedSleepMinutes: Int = 30

    @ScaledMetric(relativeTo: .largeTitle) private var ringScaled: CGFloat = 224

    private var ringSize: CGFloat { min(ringScaled, 300) }

    private let sleepPresets: [Int] = [15, 30, 45, 60, 90]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                segmentPicker

                switch selectedSegment {
                case .sleep:
                    sleepTimerContent
                case .pomodoro:
                    pomodoroContent
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 22)
        }
        .onAppear {
            if !player.isSleepTimerActive {
                selectedSleepMinutes = min(max(player.recommendedTimerMinutes, 5), 180)
            }
        }
        .auraBackground(accentHexes: player.activeMode.gradientHexes)
        .navigationTitle("Hẹn giờ")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(AuraTheme.tabBarBackground.opacity(0.95), for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }

    private var segmentPicker: some View {
        Picker("Loại hẹn giờ", selection: $selectedSegment) {
            ForEach(TimerSegment.allCases) { segment in
                Text(segment.title).tag(segment)
            }
        }
        .pickerStyle(.segmented)
    }

    // MARK: - Sleep Timer

    private var sleepProgress: Double {
        guard player.isSleepTimerActive,
              let total = player.sleepTimerTotalSeconds,
              let remaining = player.sleepTimerRemainingSeconds,
              total > 0 else {
            return 1.0
        }
        return min(max(Double(remaining) / Double(total), 0.0), 1.0)
    }

    private var sleepDisplayedSeconds: Int {
        if player.isSleepTimerActive, let remaining = player.sleepTimerRemainingSeconds {
            return remaining
        }
        return selectedSleepMinutes * 60
    }

    private var sleepTimerContent: some View {
        VStack(spacing: 18) {
            sleepRingCard
            sleepPresetsCard
            sleepFadeNoteBanner
            sleepActionButtons
        }
    }

    private var sleepRingCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 14)
                    .frame(width: ringSize, height: ringSize)

                Circle()
                    .trim(from: 0, to: CGFloat(sleepProgress))
                    .stroke(
                        AngularGradient(
                            colors: [
                                AuraTheme.accent,
                                AuraTheme.accentSecondary,
                                AuraTheme.accent
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 14, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: ringSize, height: ringSize)
                    .opacity(player.isSleepTimerActive ? 1.0 : 0.42)
                    .animation(.easeInOut(duration: 0.35), value: sleepProgress)

                VStack(spacing: 6) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.title3)
                        .foregroundStyle(AuraTheme.accentSecondary)

                    Text(AuraFormat.formatDuration(seconds: sleepDisplayedSeconds))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text(player.isSleepTimerActive ? "Đang đếm ngược" : "Sẵn sàng hẹn giờ")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(player.isSleepTimerActive ? AuraTheme.accentSecondary : AuraTheme.textSecondary)
                }
            }
            .padding(.vertical, 8)

            if player.isSleepTimerActive {
                Text("Âm thanh sẽ tự động dừng sau khi hết giờ")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.textSecondary)
            } else {
                Text("Chọn thời lượng phù hợp để tự động tắt khi bạn đã ngủ sâu")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 26, padding: 20)
    }

    private var sleepPresetsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Chọn nhanh thời gian")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AuraTheme.textPrimary)

            HStack(spacing: 8) {
                ForEach(sleepPresets, id: \.self) { minutes in
                    let isSelected = selectedSleepMinutes == minutes
                    Button {
                        selectedSleepMinutes = minutes
                        AuraHaptics.lightImpact(enabled: player.hapticsEnabled)
                    } label: {
                        Text("\(minutes)p")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .frame(minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isSelected ? AuraTheme.accent.opacity(0.45) : Color.white.opacity(0.07))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(
                                        isSelected ? AuraTheme.accentSecondary : AuraTheme.cardBorder,
                                        lineWidth: isSelected ? 1.5 : 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()
                .overlay(AuraTheme.cardBorder)

            Stepper(value: $selectedSleepMinutes, in: 5...180, step: 5) {
                HStack {
                    Text("Tùy chỉnh")
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.textPrimary)
                    Spacer()
                    Text("\(selectedSleepMinutes) phút")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.accentSecondary)
                }
            }
        }
        .glassCard(cornerRadius: 20, padding: 16)
    }

    private var sleepFadeNoteBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "speaker.wave.1.fill")
                .font(.subheadline)
                .foregroundStyle(AuraTheme.accentSecondary)

            Text("Giảm dần âm lượng trong \(player.fadeOutSeconds) giây cuối để tránh giật mình.")
                .font(.caption)
                .foregroundStyle(AuraTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .glassCard(
            cornerRadius: 16,
            padding: 12,
            fillColor: AuraTheme.accent.opacity(0.12),
            strokeColor: AuraTheme.accent.opacity(0.3)
        )
    }

    private var sleepActionButtons: some View {
        HStack(spacing: 12) {
            if player.isSleepTimerActive {
                Button {
                    player.cancelSleepTimer()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.bold))
                        Text("Hủy hẹn giờ")
                            .font(.headline.weight(.semibold))
                    }
                    .foregroundStyle(AuraTheme.danger)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AuraTheme.danger.opacity(0.16))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(AuraTheme.danger.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    player.startSleepTimer(minutes: selectedSleepMinutes)
                } label: {
                    Text("Đặt \(selectedSleepMinutes)p")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 50)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(AuraTheme.accentGradient)
                        )
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    player.startSleepTimer(minutes: selectedSleepMinutes)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                            .font(.subheadline.weight(.bold))
                        Text("Bắt đầu hẹn giờ (\(selectedSleepMinutes) phút)")
                            .font(.headline.weight(.semibold))
                    }
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AuraTheme.accentGradient)
                    )
                    .shadow(color: AuraTheme.accent.opacity(0.36), radius: 12, x: 0, y: 6)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Pomodoro

    private var pomodoroPhaseTotalSeconds: Int {
        switch player.pomodoroPhase {
        case .focus:
            return max(player.pomodoroSettings.focusMinutes * 60, 1)
        case .shortBreak:
            return max(player.pomodoroSettings.breakMinutes * 60, 1)
        }
    }

    private var pomodoroDisplayedSeconds: Int {
        if player.isPomodoroActive {
            return player.pomodoroRemainingSeconds
        }
        switch player.pomodoroPhase {
        case .focus:
            return player.pomodoroSettings.focusMinutes * 60
        case .shortBreak:
            return player.pomodoroSettings.breakMinutes * 60
        }
    }

    private var pomodoroProgress: Double {
        guard player.isPomodoroActive else { return 1.0 }
        return min(max(Double(player.pomodoroRemainingSeconds) / Double(pomodoroPhaseTotalSeconds), 0.0), 1.0)
    }

    private var pomodoroPhaseAccent: Color {
        switch player.pomodoroPhase {
        case .focus:
            return AuraTheme.accent
        case .shortBreak:
            return AuraTheme.success
        }
    }

    private var pomodoroRoundDisplay: Int {
        let target = max(player.pomodoroSettings.roundsTarget, 1)
        if player.isPomodoroActive {
            return min(player.pomodoroCompletedRounds + 1, target)
        }
        return min(player.pomodoroCompletedRounds, target)
    }

    private var pomodoroContent: some View {
        VStack(spacing: 18) {
            pomodoroRingCard
            pomodoroActionButtons
            pomodoroSettingsCard
        }
    }

    private var pomodoroRingCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 14)
                    .frame(width: ringSize, height: ringSize)

                Circle()
                    .trim(from: 0, to: CGFloat(pomodoroProgress))
                    .stroke(
                        LinearGradient(
                            colors: [pomodoroPhaseAccent, AuraTheme.accentSecondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 14, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: ringSize, height: ringSize)
                    .opacity(player.isPomodoroActive ? 1.0 : 0.45)
                    .animation(.easeInOut(duration: 0.35), value: pomodoroProgress)

                VStack(spacing: 6) {
                    Text(player.pomodoroPhase.displayName)
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(pomodoroPhaseAccent.opacity(0.35)))
                        .overlay(Capsule().strokeBorder(pomodoroPhaseAccent.opacity(0.7), lineWidth: 1))

                    Text(AuraFormat.formatDuration(seconds: pomodoroDisplayedSeconds))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text("Vòng \(pomodoroRoundDisplay) / \(player.pomodoroSettings.roundsTarget)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.textSecondary)
                }
            }
            .padding(.vertical, 8)

            HStack(spacing: 8) {
                ForEach(0..<min(player.pomodoroSettings.roundsTarget, 12), id: \.self) { index in
                    let isDone = index < player.pomodoroCompletedRounds
                    let isCurrent = player.isPomodoroActive && index == player.pomodoroCompletedRounds
                    Circle()
                        .fill(
                            isDone
                                ? AuraTheme.success
                                : (isCurrent ? pomodoroPhaseAccent : Color.white.opacity(0.18))
                        )
                        .frame(width: isCurrent ? 10 : 8, height: isCurrent ? 10 : 8)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 26, padding: 20)
    }

    private var pomodoroActionButtons: some View {
        HStack(spacing: 12) {
            if player.isPomodoroActive {
                Button {
                    player.stopPomodoro()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "stop.fill")
                            .font(.subheadline)
                        Text("Dừng")
                            .font(.headline.weight(.semibold))
                    }
                    .foregroundStyle(AuraTheme.danger)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AuraTheme.danger.opacity(0.16))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(AuraTheme.danger.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    player.skipPomodoroPhase()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "forward.fill")
                            .font(.subheadline)
                        Text("Chuyển pha")
                            .font(.headline.weight(.semibold))
                    }
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AuraTheme.accentGradient)
                    )
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    player.startPomodoro()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                            .font(.subheadline.weight(.bold))
                        Text("Bắt đầu Pomodoro")
                            .font(.headline.weight(.semibold))
                    }
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(AuraTheme.accentGradient)
                    )
                    .shadow(color: AuraTheme.accent.opacity(0.36), radius: 12, x: 0, y: 6)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var pomodoroSettingsCard: some View {
        let focusBinding = Binding<Int>(
            get: { player.pomodoroSettings.focusMinutes },
            set: { newValue in
                var updated = player.pomodoroSettings
                updated.focusMinutes = newValue
                player.updatePomodoroSettings(updated)
            }
        )

        let breakBinding = Binding<Int>(
            get: { player.pomodoroSettings.breakMinutes },
            set: { newValue in
                var updated = player.pomodoroSettings
                updated.breakMinutes = newValue
                player.updatePomodoroSettings(updated)
            }
        )

        let roundsBinding = Binding<Int>(
            get: { player.pomodoroSettings.roundsTarget },
            set: { newValue in
                var updated = player.pomodoroSettings
                updated.roundsTarget = newValue
                player.updatePomodoroSettings(updated)
            }
        )

        let autoSwitchBinding = Binding<Bool>(
            get: { player.pomodoroSettings.autoSwitch },
            set: { newValue in
                var updated = player.pomodoroSettings
                updated.autoSwitch = newValue
                player.updatePomodoroSettings(updated)
            }
        )

        return VStack(alignment: .leading, spacing: 14) {
            Text("Cài đặt Pomodoro")
                .font(.headline.weight(.bold))
                .foregroundStyle(AuraTheme.textPrimary)

            Stepper(value: focusBinding, in: 5...90, step: 5) {
                HStack {
                    Text("Thời gian tập trung")
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.textPrimary)
                    Spacer()
                    Text("\(player.pomodoroSettings.focusMinutes) phút")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.accentSecondary)
                }
            }

            Divider()
                .overlay(AuraTheme.cardBorder)

            Stepper(value: breakBinding, in: 1...30, step: 1) {
                HStack {
                    Text("Thời gian nghỉ ngắn")
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.textPrimary)
                    Spacer()
                    Text("\(player.pomodoroSettings.breakMinutes) phút")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.success)
                }
            }

            Divider()
                .overlay(AuraTheme.cardBorder)

            Stepper(value: roundsBinding, in: 1...12, step: 1) {
                HStack {
                    Text("Số vòng mục tiêu")
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.textPrimary)
                    Spacer()
                    Text("\(player.pomodoroSettings.roundsTarget) vòng")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.textPrimary)
                }
            }

            Divider()
                .overlay(AuraTheme.cardBorder)

            Toggle(isOn: autoSwitchBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tự động chuyển pha")
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.textPrimary)
                    Text("Tự chuyển giữa Tập trung và Nghỉ ngắn kèm chế độ âm thanh phù hợp")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.textSecondary)
                }
            }
            .tint(AuraTheme.accent)
        }
        .glassCard(cornerRadius: 20, padding: 16)
    }
}
