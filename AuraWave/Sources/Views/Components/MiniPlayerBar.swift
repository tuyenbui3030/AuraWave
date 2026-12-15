import SwiftUI

struct MiniPlayerBar: View {
    @EnvironmentObject var player: AudioPlayerViewModel

    /// Called when the body of the bar (not its buttons) is tapped.
    var onOpenPlayer: () -> Void = {}

    @ScaledMetric(relativeTo: .body) private var badgeSize: CGFloat = 42
    @ScaledMetric(relativeTo: .body) private var badgeIconSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var playIconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var nextIconSize: CGFloat = 14

    private var activeSymbol: String {
        if let mixName = player.activeMixName,
           let matchedMix = player.savedMixes.first(where: { $0.name == mixName }) {
            return matchedMix.symbolName
        }
        return player.activeMode.symbolName
    }

    private var statusDetailText: String {
        if player.isSleepTimerActive, let remaining = player.sleepTimerRemainingSeconds {
            let timerText = AuraFormat.formatDuration(seconds: remaining)
            if player.brainwave.isEnabled {
                return "\(player.brainwave.band.displayName) • \(AuraFormat.formatFrequency(player.currentEffectiveBeatHz)) • \(timerText)"
            }
            return "Hẹn giờ • \(timerText)"
        }

        if player.isPomodoroActive {
            let timerText = AuraFormat.formatDuration(seconds: player.pomodoroRemainingSeconds)
            return "\(player.pomodoroPhase.displayName) • \(timerText)"
        }

        if player.brainwave.isEnabled {
            return "\(player.brainwave.band.displayName) • \(AuraFormat.formatFrequency(player.currentEffectiveBeatHz))"
        }

        return "\(player.activeLayerCount) lớp âm thanh"
    }

    var body: some View {
        HStack(spacing: 8) {
            // Tappable body: opens the full-screen player.
            Button(action: onOpenPlayer) {
                HStack(spacing: 12) {
                    iconBadge
                    titleAndStatus
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Mở trình phát")

            controlsRow
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(hex: "141836").opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            AuraTheme.secondaryColor(from: player.activeMode.gradientHexes).opacity(0.55),
                            AuraTheme.cardBorder
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.42), radius: 14, x: 0, y: 8)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .padding(.top, 4)
    }

    private var iconBadge: some View {
        ZStack {
            Circle()
                .fill(AuraTheme.modeGradient(from: player.activeMode.gradientHexes))
                .frame(width: badgeSize, height: badgeSize)

            Image(systemName: activeSymbol)
                .font(.system(size: badgeIconSize, weight: .semibold))
                .foregroundStyle(Color.white)
        }
    }

    private var titleAndStatus: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(player.activeTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .lineLimit(1)

                if player.isPlaying {
                    Circle()
                        .fill(AuraTheme.accentSecondary)
                        .frame(width: 6, height: 6)
                }
            }

            HStack(spacing: 5) {
                if player.isSleepTimerActive || player.isPomodoroActive {
                    Image(systemName: "timer")
                        .font(.caption2)
                        .foregroundStyle(AuraTheme.accentSecondary)
                }

                Text(statusDetailText)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(AuraTheme.textSecondary)
                    .lineLimit(1)
            }
        }
    }

    private var controlsRow: some View {
        HStack(spacing: 4) {
            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: playIconSize, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(AuraTheme.accentGradient)
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "Tạm dừng" : "Phát")

            Button {
                player.nextMode()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: nextIconSize, weight: .semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chế độ tiếp theo")
        }
    }
}
