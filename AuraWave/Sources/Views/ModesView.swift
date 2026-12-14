import SwiftUI

struct ModesView: View {
    @EnvironmentObject var player: AudioPlayerViewModel

    private let gridColumns: [GridItem] = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private var activeSymbol: String {
        if let mixName = player.activeMixName,
           let matchedMix = player.savedMixes.first(where: { $0.name == mixName }) {
            return matchedMix.symbolName
        }
        return player.activeMode.symbolName
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                if let errorMessage = player.lastErrorMessage {
                    errorBanner(message: errorMessage)
                }

                headerSection
                heroOrbSection
                recommendedBannerSection

                if !player.savedMixes.isEmpty {
                    savedMixesCarouselSection
                }

                modesGridSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .auraBackground(accentHexes: player.activeMode.gradientHexes)
        .navigationTitle("AuraWave")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(AuraTheme.tabBarBackground.opacity(0.95), for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }

    private func errorBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AuraTheme.danger)
                .font(.subheadline)
                .padding(.top, 2)

            Text(message)
                .font(.footnote)
                .foregroundStyle(AuraTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            Button {
                player.lastErrorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AuraTheme.textSecondary)
                    .padding(6)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đóng thông báo lỗi")
        }
        .glassCard(
            cornerRadius: 16,
            padding: 12,
            fillColor: AuraTheme.danger.opacity(0.16),
            strokeColor: AuraTheme.danger.opacity(0.45)
        )
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(AuraFormat.greetingForCurrentHour())
                    .font(.title2.weight(.bold))
                    .foregroundStyle(AuraTheme.textPrimary)

                Text("Hòa âm thiên nhiên & sóng não")
                    .font(.subheadline)
                    .foregroundStyle(AuraTheme.textSecondary)
            }

            Spacer()

            outputDeviceBadge
        }
    }

    private var outputDeviceBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: player.isHeadphonesConnected ? "headphones" : "speaker.wave.2.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(player.isHeadphonesConnected ? AuraTheme.accentSecondary : AuraTheme.warning)

            Text(player.isHeadphonesConnected ? "Tai nghe" : "Loa ngoài")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AuraTheme.textPrimary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(AuraTheme.cardFillElevated)
        )
        .overlay(
            Capsule()
                .strokeBorder(
                    player.isHeadphonesConnected
                        ? AuraTheme.accentSecondary.opacity(0.35)
                        : AuraTheme.warning.opacity(0.35),
                    lineWidth: 1
                )
        )
    }

    private var heroOrbSection: some View {
        VStack(spacing: 14) {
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
                    size: 204
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.isPlaying ? "Tạm dừng phát âm thanh" : "Phát âm thanh")

            VStack(spacing: 5) {
                Text(player.activeTitle)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text(player.activeSubtitle)
                    .font(.footnote)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 12)
            }

            heroStatusPills
            heroPlaybackControls
        }
        .frame(maxWidth: .infinity)
        .glassCard(
            cornerRadius: 28,
            padding: 18,
            fillColor: Color.white.opacity(0.05),
            strokeColor: AuraTheme.cardBorder
        )
    }

    private var heroStatusPills: some View {
        HStack(spacing: 8) {
            statusPill(
                icon: "square.stack.3d.up.fill",
                text: "\(player.activeLayerCount) lớp âm",
                tint: AuraTheme.accent
            )

            if player.isSleepTimerActive, let remaining = player.sleepTimerRemainingSeconds {
                Button {
                    player.cancelSleepTimer()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.caption2)
                        Text(AuraFormat.formatDuration(seconds: remaining))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                            .opacity(0.75)
                    }
                    .foregroundStyle(AuraTheme.accentSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(AuraTheme.accentSecondary.opacity(0.16)))
                    .overlay(Capsule().strokeBorder(AuraTheme.accentSecondary.opacity(0.35), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hủy hẹn giờ ngủ")
            } else if player.isPomodoroActive {
                statusPill(
                    icon: "timer",
                    text: "\(player.pomodoroPhase.displayName) \(AuraFormat.formatDuration(seconds: player.pomodoroRemainingSeconds))",
                    tint: AuraTheme.success
                )
            }
        }
    }

    private func statusPill(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(tint)
            Text(text)
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(AuraTheme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(0.07)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
    }

    private var heroPlaybackControls: some View {
        HStack(spacing: 18) {
            Button {
                player.previousMode()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.09)))
                    .overlay(Circle().strokeBorder(AuraTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chế độ trước")

            Button {
                player.togglePlayPause()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold))
                    Text(player.isPlaying ? "Tạm dừng" : "Phát ngay")
                        .font(.headline.weight(.semibold))
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 28)
                .frame(height: 48)
                .background(
                    Capsule()
                        .fill(AuraTheme.accentGradient)
                )
                .shadow(color: AuraTheme.accent.opacity(0.42), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(.plain)

            Button {
                player.nextMode()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.09)))
                    .overlay(Circle().strokeBorder(AuraTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chế độ tiếp theo")
        }
        .padding(.top, 4)
    }

    private var recommendedBannerSection: some View {
        let recommended = player.recommendedMode
        let isCurrentlyActive = player.activeMixName == nil && player.activeMode.id == recommended.id

        return Button {
            player.selectMode(recommended, autoPlay: true)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AuraTheme.modeGradient(from: recommended.gradientHexes))
                        .frame(width: 50, height: 50)

                    Image(systemName: recommended.symbolName)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(AuraTheme.accentSecondary)
                        Text("Gợi ý lúc này")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AuraTheme.accentSecondary)
                    }

                    Text(recommended.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text(recommended.subtitle)
                        .font(.caption)
                        .foregroundStyle(AuraTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                Text(isCurrentlyActive && player.isPlaying ? "Đang phát" : "Chọn")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(
                                isCurrentlyActive && player.isPlaying
                                    ? AuraTheme.success.opacity(0.35)
                                    : AuraTheme.accent.opacity(0.55)
                            )
                    )
            }
            .glassCard(
                cornerRadius: 20,
                padding: 14,
                fillColor: AuraTheme.cardFillElevated,
                strokeColor: AuraTheme.secondaryColor(from: recommended.gradientHexes).opacity(0.45)
            )
        }
        .buttonStyle(.plain)
    }

    private var savedMixesCarouselSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Bản phối đã lưu")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(AuraTheme.textPrimary)

                Spacer()

                Text("\(player.savedMixes.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AuraTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(player.savedMixes) { mix in
                        savedMixChip(mix)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func savedMixChip(_ mix: SavedMix) -> some View {
        let isSelected = player.activeMixName == mix.name
        let enabledCount = mix.layers.filter(\.isEnabled).count

        return Button {
            player.loadSavedMix(mix, autoPlay: true)
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(
                            isSelected
                                ? AuraTheme.accentGradient
                                : LinearGradient(
                                    colors: [Color.white.opacity(0.14), Color.white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                        )
                        .frame(width: 36, height: 36)

                    Image(systemName: mix.symbolName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(mix.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.textPrimary)
                        .lineLimit(1)

                    Text(
                        mix.brainwave.isEnabled
                            ? "\(mix.brainwave.band.displayName) • \(enabledCount) lớp"
                            : "\(enabledCount) lớp âm"
                    )
                    .font(.caption2)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .lineLimit(1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? AuraTheme.accent.opacity(0.22) : AuraTheme.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        isSelected ? AuraTheme.accentSecondary.opacity(0.75) : AuraTheme.cardBorder,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var modesGridSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Chế độ âm thanh")
                .font(.headline.weight(.bold))
                .foregroundStyle(AuraTheme.textPrimary)

            LazyVGrid(columns: gridColumns, spacing: 14) {
                ForEach(SoundMode.allModes) { mode in
                    let isSelected = player.activeMixName == nil && player.activeMode.id == mode.id
                    SoundModeCard(
                        mode: mode,
                        isSelected: isSelected,
                        isPlaying: isSelected && player.isPlaying
                    ) {
                        player.selectMode(mode, autoPlay: true)
                    }
                }
            }
        }
    }
}

private struct SoundModeCard: View {
    let mode: SoundMode
    let isSelected: Bool
    let isPlaying: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 40, height: 40)

                        Image(systemName: mode.symbolName)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.white)
                    }

                    Spacer()

                    if isSelected {
                        Image(systemName: isPlaying ? "waveform" : "checkmark.circle.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color.white)
                            .padding(6)
                            .background(Circle().fill(Color.white.opacity(0.22)))
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)

                    Text(mode.subtitle)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.80))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                HStack(spacing: 6) {
                    Text("\(mode.defaultBrainwave.band.displayName) \(String(format: "%.1f", mode.defaultBrainwave.frequencyHz))Hz")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.92))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.24)))

                    if let minutes = mode.recommendedTimerMinutes {
                        Text("\(minutes)p")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.white.opacity(0.86))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(AuraTheme.modeGradient(from: mode.gradientHexes))
                    .opacity(isSelected ? 0.96 : 0.78)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.white.opacity(0.85) : Color.white.opacity(0.16),
                        lineWidth: isSelected ? 2 : 1
                    )
            )
            .shadow(
                color: isSelected
                    ? AuraTheme.secondaryColor(from: mode.gradientHexes).opacity(0.45)
                    : Color.black.opacity(0.24),
                radius: isSelected ? 14 : 6,
                x: 0,
                y: 6
            )
        }
        .buttonStyle(.plain)
    }
}
