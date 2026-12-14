import SwiftUI
import Charts

struct LibraryStatsView: View {
    @EnvironmentObject var player: AudioPlayerViewModel

    @State private var showingClearHistoryAlert = false

    private var hasListeningData: Bool {
        player.last7DaysStats.contains { $0.totalMinutes > 0.0 }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                statsSection
                savedMixesSection
                settingsSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 22)
        }
        .auraBackground(accentHexes: player.activeMode.gradientHexes)
        .navigationTitle("Thống kê & Thư viện")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(AuraTheme.tabBarBackground.opacity(0.95), for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .alert("Xóa lịch sử nghe?", isPresented: $showingClearHistoryAlert) {
            Button("Hủy", role: .cancel) {}
            Button("Xóa lịch sử", role: .destructive) {
                player.clearListeningHistory()
            }
        } message: {
            Text("Toàn bộ thống kê số phút nghe, chuỗi ngày và các phiên nghe đã lưu sẽ bị xóa vĩnh viễn.")
        }
    }

    // MARK: - 7-Day Stats

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Thống kê 7 ngày")
                .font(.headline.weight(.bold))
                .foregroundStyle(AuraTheme.textPrimary)

            summaryTilesRow
            weeklyChartCard
        }
    }

    private var summaryTilesRow: some View {
        HStack(spacing: 10) {
            StatTile(
                icon: "clock.fill",
                tint: AuraTheme.accent,
                value: "\(player.totalListeningMinutes)",
                unit: "phút",
                label: "Tổng nghe"
            )

            StatTile(
                icon: "flame.fill",
                tint: AuraTheme.warning,
                value: "\(player.currentStreakDays)",
                unit: "ngày",
                label: "Chuỗi ngày"
            )

            StatTile(
                icon: "headphones",
                tint: AuraTheme.accentSecondary,
                value: "\(player.sessions.count)",
                unit: "phiên",
                label: "Số phiên"
            )
        }
    }

    private var weeklyChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Thời lượng nghe mỗi ngày")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AuraTheme.textPrimary)

                Spacer()

                Text("Đơn vị: phút")
                    .font(.caption2)
                    .foregroundStyle(AuraTheme.textMuted)
            }

            if hasListeningData {
                Chart(player.last7DaysStats) { stat in
                    BarMark(
                        x: .value("Ngày", stat.dayLabel),
                        y: .value("Phút", stat.totalMinutes)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [AuraTheme.accent, AuraTheme.accentSecondary],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .cornerRadius(6)
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                            .foregroundStyle(Color.white.opacity(0.14))
                        AxisValueLabel()
                            .foregroundStyle(AuraTheme.textSecondary)
                    }
                }
                .chartXAxis {
                    AxisMarks { _ in
                        AxisValueLabel()
                            .foregroundStyle(AuraTheme.textSecondary)
                    }
                }
                .frame(height: 186)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(AuraTheme.accent.opacity(0.8))

                    Text("Chưa có dữ liệu nghe trong 7 ngày")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text("Hãy phát một chế độ âm thanh để bắt đầu theo dõi hành trình thư giãn và tập trung của bạn.")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            }
        }
        .glassCard(cornerRadius: 22, padding: 16)
    }

    // MARK: - Saved Mixes

    private var savedMixesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Bản phối đã lưu")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(AuraTheme.textPrimary)

                Spacer()

                Text("\(player.savedMixes.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(AuraTheme.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }

            if player.savedMixes.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(AuraTheme.accentSecondary.opacity(0.85))

                    Text("Chưa có bản phối nào")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text("Tùy chỉnh lớp âm thanh thiên nhiên và sóng não trong tab Bộ trộn, sau đó nhấn Lưu bản phối để mở lại nhanh.")
                        .font(.caption)
                        .foregroundStyle(AuraTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .glassCard(cornerRadius: 20, padding: 22)
            } else {
                VStack(spacing: 10) {
                    ForEach(player.savedMixes) { mix in
                        SavedMixRow(
                            mix: mix,
                            isActive: player.activeMixName == mix.name,
                            isPlaying: player.activeMixName == mix.name && player.isPlaying,
                            onSelect: {
                                player.loadSavedMix(mix, autoPlay: true)
                            },
                            onDelete: {
                                player.deleteSavedMix(mix)
                            }
                        )
                    }
                }
            }
        }
    }

    // MARK: - Audio Settings

    private var settingsSection: some View {
        let mixWithOthersBinding = Binding<Bool>(
            get: { player.mixWithOtherApps },
            set: { player.updateMixWithOtherApps($0) }
        )

        return VStack(alignment: .leading, spacing: 12) {
            Text("Cài đặt âm thanh")
                .font(.headline.weight(.bold))
                .foregroundStyle(AuraTheme.textPrimary)

            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: mixWithOthersBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Trộn với ứng dụng khác")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AuraTheme.textPrimary)
                        Text("Phát song song với Spotify, YouTube, sách nói")
                            .font(.caption)
                            .foregroundStyle(AuraTheme.textSecondary)
                    }
                }
                .tint(AuraTheme.accent)

                Divider()
                    .overlay(AuraTheme.cardBorder)

                Toggle(isOn: $player.autoSwitchIsochronicOnSpeaker) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tự chuyển Isochronic khi dùng loa ngoài")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AuraTheme.textPrimary)
                        Text("Giữ hiệu quả sóng não khi không kết nối tai nghe")
                            .font(.caption)
                            .foregroundStyle(AuraTheme.textSecondary)
                    }
                }
                .tint(AuraTheme.accent)

                Divider()
                    .overlay(AuraTheme.cardBorder)

                Toggle(isOn: $player.hapticsEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Phản hồi rung (Haptics)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AuraTheme.textPrimary)
                        Text("Rung nhẹ khi chuyển chế độ hoặc thao tác điều khiển")
                            .font(.caption)
                            .foregroundStyle(AuraTheme.textSecondary)
                    }
                }
                .tint(AuraTheme.accent)

                Divider()
                    .overlay(AuraTheme.cardBorder)

                Stepper(value: $player.fadeOutSeconds, in: 10...120, step: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Thời gian nhỏ dần khi hẹn giờ")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(AuraTheme.textPrimary)
                            Text("Âm lượng giảm mượt trước khi tắt")
                                .font(.caption)
                                .foregroundStyle(AuraTheme.textSecondary)
                        }

                        Spacer(minLength: 8)

                        Text("\(player.fadeOutSeconds)s")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(AuraTheme.accentSecondary)
                    }
                }

                Divider()
                    .overlay(AuraTheme.cardBorder)

                Button(role: .destructive) {
                    showingClearHistoryAlert = true
                } label: {
                    HStack {
                        Image(systemName: "trash")
                            .font(.subheadline.weight(.semibold))
                        Text("Xóa lịch sử nghe")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                    }
                    .foregroundStyle(AuraTheme.danger)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
            .glassCard(cornerRadius: 20, padding: 16)
        }
    }
}

private struct StatTile: View {
    let icon: String
    let tint: Color
    let value: String
    let unit: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tint.opacity(0.18)))

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(AuraTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(unit)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(AuraTheme.textSecondary)
            }

            Text(label)
                .font(.caption2)
                .foregroundStyle(AuraTheme.textMuted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18, padding: 12)
    }
}

private struct SavedMixRow: View {
    let mix: SavedMix
    let isActive: Bool
    let isPlaying: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void

    private var summaryText: String {
        let enabledCount = mix.layers.filter(\.isEnabled).count
        if mix.brainwave.isEnabled {
            return "\(enabledCount) lớp • \(mix.brainwave.band.displayName) \(AuraFormat.formatFrequency(mix.brainwave.frequencyHz))"
        }
        return "\(enabledCount) lớp âm thanh tự nhiên"
    }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onSelect) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(
                                isActive
                                    ? AuraTheme.accentGradient
                                    : LinearGradient(
                                        colors: [Color.white.opacity(0.14), Color.white.opacity(0.07)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                            )
                            .frame(width: 42, height: 42)

                        Image(systemName: mix.symbolName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(mix.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AuraTheme.textPrimary)
                                .lineLimit(1)

                            if isActive {
                                Text(isPlaying ? "Đang phát" : "Đang chọn")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(AuraTheme.accentSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(AuraTheme.accentSecondary.opacity(0.18)))
                            }
                        }

                        Text(summaryText)
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(AuraTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .font(.subheadline)
                    .foregroundStyle(AuraTheme.danger.opacity(0.88))
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(AuraTheme.danger.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Xóa bản phối \(mix.name)")
        }
        .glassCard(
            cornerRadius: 18,
            padding: 12,
            fillColor: isActive ? AuraTheme.accent.opacity(0.16) : AuraTheme.cardFill,
            strokeColor: isActive ? AuraTheme.accentSecondary.opacity(0.55) : AuraTheme.cardBorder
        )
    }
}
