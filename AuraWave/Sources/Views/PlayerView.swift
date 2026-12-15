import SwiftUI

struct PlayerView: View {
    @EnvironmentObject var player: AudioPlayerViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showMixerSheet = false
    @State private var showTimerDialog = false

    @ScaledMetric(relativeTo: .title) private var playButtonSize: CGFloat = 72
    @ScaledMetric(relativeTo: .title) private var playIconSize: CGFloat = 30
    @ScaledMetric(relativeTo: .title3) private var skipButtonSize: CGFloat = 52
    @ScaledMetric(relativeTo: .title3) private var skipIconSize: CGFloat = 20

    private var activeSymbol: String {
        if let mixName = player.activeMixName,
           let matchedMix = player.savedMixes.first(where: { $0.name == mixName }) {
            return matchedMix.symbolName
        }
        return player.activeMode.symbolName
    }

    private var showHeadphoneHint: Bool {
        player.brainwave.isEnabled
            && player.brainwave.mode == .binaural
            && !player.isHeadphonesConnected
    }

    var body: some View {
        ZStack {
            AuraTheme.darkenedModeGradient(from: player.activeMode.gradientHexes, amount: 0.5)
                .ignoresSafeArea()
            AuraBackgroundView(accentHexes: player.activeMode.gradientHexes)
                .opacity(0.55)

            VStack(spacing: 0) {
                topBar

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        orbButton
                        titleBlock
                        layerSummaryPill
                        transportRow
                        secondaryRow

                        if showHeadphoneHint {
                            headphoneHint
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .sheet(isPresented: $showMixerSheet) {
            NavigationStack {
                MixerView() // MixerView shows its own "Xong" button when presented
            }
            .environmentObject(player)
            .preferredColorScheme(.dark)
        }
        .confirmationDialog(
            timerDialogTitle,
            isPresented: $showTimerDialog,
            titleVisibility: .visible
        ) {
            Button("Thêm 15 phút") {
                player.extendSleepTimer(minutes: 15)
            }
            Button("Hủy hẹn giờ", role: .destructive) {
                player.cancelSleepTimer()
            }
            Button("Đóng", role: .cancel) {}
        }
    }

    private var timerDialogTitle: String {
        if let remaining = player.sleepTimerRemainingSeconds {
            return "Còn lại \(AuraFormat.formatDuration(seconds: remaining))"
        }
        return "Hẹn giờ ngủ"
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.10)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng trình phát")

            Spacer()

            Text("Đang phát")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AuraTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            // Balances the close button so the title stays centred.
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: Orb

    private var orbButton: some View {
        Button {
            player.togglePlayPause()
        } label: {
            AuraOrbView(
                isPlaying: player.isPlaying,
                gradientHexes: player.activeMode.gradientHexes,
                bandName: player.brainwave.band.displayName,
                frequencyHz: player.currentEffectiveBeatHz,
                isBrainwaveEnabled: player.brainwave.isEnabled,
                symbolName: activeSymbol,
                size: 248
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.isPlaying ? "Tạm dừng" : "Phát")
    }

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text(player.activeTitle)
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(AuraTheme.textPrimary)
                .multilineTextAlignment(.center)

            Text(player.activeSubtitle)
                .font(.subheadline)
                .foregroundStyle(AuraTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
        }
        .padding(.horizontal, 8)
    }

    private var layerSummaryPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "square.stack.3d.up.fill")
                .font(.caption)
                .foregroundStyle(AuraTheme.accentSecondary)
            Text(layerSummaryText)
                .font(.caption.weight(.medium))
                .foregroundStyle(AuraTheme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.white.opacity(0.08)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8))
    }

    private var layerSummaryText: String {
        var parts: [String] = ["\(player.activeLayerCount) lớp âm"]
        if player.brainwave.isEnabled {
            parts.append("\(player.brainwave.band.displayName) \(AuraFormat.formatFrequency(player.currentEffectiveBeatHz))")
        }
        return parts.joined(separator: " • ")
    }

    // MARK: Transport

    private var transportRow: some View {
        HStack(spacing: 28) {
            Button {
                player.previousMode()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: skipIconSize, weight: .semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .frame(width: skipButtonSize, height: skipButtonSize)
                    .background(Circle().fill(Color.white.opacity(0.10)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chế độ trước")

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: playIconSize, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: playButtonSize, height: playButtonSize)
                    .background(Circle().fill(AuraTheme.accentGradient))
                    .shadow(color: AuraTheme.accent.opacity(0.5), radius: 16, x: 0, y: 8)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "Tạm dừng" : "Phát")

            Button {
                player.nextMode()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: skipIconSize, weight: .semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .frame(width: skipButtonSize, height: skipButtonSize)
                    .background(Circle().fill(Color.white.opacity(0.10)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chế độ tiếp theo")
        }
    }

    // MARK: Timer + mixer

    private var secondaryRow: some View {
        HStack(spacing: 12) {
            sleepTimerButton
            mixerButton
        }
    }

    private var sleepTimerButton: some View {
        Button {
            if player.isSleepTimerActive {
                showTimerDialog = true
            } else {
                player.startRecommendedSleepTimer()
                AuraHaptics.lightImpact(enabled: player.hapticsEnabled)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "moon.zzz.fill")
                    .font(.subheadline.weight(.semibold))

                if player.isSleepTimerActive, let remaining = player.sleepTimerRemainingSeconds {
                    Text(AuraFormat.formatDuration(seconds: remaining))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                } else {
                    Text("Hẹn giờ \(player.recommendedTimerMinutes) phút")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundStyle(player.isSleepTimerActive ? AuraTheme.accentSecondary : AuraTheme.textPrimary)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                Capsule().fill(
                    player.isSleepTimerActive
                        ? AuraTheme.accentSecondary.opacity(0.16)
                        : Color.white.opacity(0.10)
                )
            )
            .overlay(
                Capsule().strokeBorder(
                    player.isSleepTimerActive
                        ? AuraTheme.accentSecondary.opacity(0.4)
                        : Color.white.opacity(0.16),
                    lineWidth: 1
                )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            player.isSleepTimerActive ? "Hẹn giờ đang chạy" : "Hẹn giờ \(player.recommendedTimerMinutes) phút"
        )
        .accessibilityHint(player.isSleepTimerActive ? "Mở tùy chọn hẹn giờ" : "Bắt đầu hẹn giờ ngủ")
    }

    private var mixerButton: some View {
        Button {
            showMixerSheet = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                Text("Bộ trộn")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(AuraTheme.textPrimary)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Capsule().fill(Color.white.opacity(0.10)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Mở bộ trộn âm thanh")
    }

    private var headphoneHint: some View {
        HStack(spacing: 8) {
            Image(systemName: "headphones")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AuraTheme.warning)
            Text("Binaural hiệu quả nhất khi đeo tai nghe")
                .font(.footnote)
                .foregroundStyle(AuraTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(AuraTheme.warning.opacity(0.14)))
        .overlay(Capsule().strokeBorder(AuraTheme.warning.opacity(0.35), lineWidth: 0.8))
    }
}
