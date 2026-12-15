import SwiftUI
import Charts

struct LibraryStatsView: View {
    @EnvironmentObject var player: AudioPlayerViewModel

    @State private var showingSettings = false
    @State private var mixPendingDelete: SavedMix?
    @ScaledMetric(relativeTo: .largeTitle) private var emptyIconSize: CGFloat = 32

    private var hasListeningData: Bool {
        player.last7DaysStats.contains { $0.totalMinutes > 0.0 }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                statsSection
                savedMixesSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 22)
        }
        .auraBackground(accentHexes: player.activeMode.gradientHexes)
        .navigationTitle("Thư viện")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(AuraTheme.tabBarBackground.opacity(0.95), for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .foregroundStyle(AuraTheme.textPrimary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Cài đặt")
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
                .environmentObject(player)
        }
        .confirmationDialog(
            "Xóa bản phối “\(mixPendingDelete?.name ?? "")”?",
            isPresented: Binding<Bool>(
                get: { mixPendingDelete != nil },
                set: { if !$0 { mixPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Xóa", role: .destructive) {
                if let mix = mixPendingDelete {
                    player.deleteSavedMix(mix)
                }
                mixPendingDelete = nil
            }
            Button("Hủy", role: .cancel) {
                mixPendingDelete = nil
            }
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
                        .font(.system(size: emptyIconSize, weight: .light))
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
                        .font(.system(size: emptyIconSize, weight: .light))
                        .foregroundStyle(AuraTheme.accentSecondary.opacity(0.85))

                    Text("Chưa có bản phối nào")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text("Tùy chỉnh các lớp âm thanh và sóng não trong tab Bộ trộn, sau đó nhấn Lưu bản phối để mở lại nhanh.")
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
                                mixPendingDelete = mix
                            }
                        )
                    }
                }
            }
        }
    }
}

private struct StatTile: View {
    let icon: String
    let tint: Color
    let value: String
    let unit: String
    let label: String

    @ScaledMetric(relativeTo: .subheadline) private var iconBox: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: iconBox, height: iconBox)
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

    @ScaledMetric(relativeTo: .body) private var iconCircle: CGFloat = 44

    private var summaryText: String {
        let enabledCount = mix.layers.filter(\.isEnabled).count
        if mix.brainwave.isEnabled {
            return "\(enabledCount) lớp • \(mix.brainwave.band.displayName) \(AuraFormat.formatFrequency(mix.brainwave.frequencyHz))"
        }
        return "\(enabledCount) lớp âm thanh"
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
                            .frame(width: iconCircle, height: iconCircle)

                        Image(systemName: mix.symbolName)
                            .font(.callout.weight(.semibold))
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
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(mix.name)
            .accessibilityHint("Nhấn đúp để phát")

            Menu {
                Button {
                    onSelect()
                } label: {
                    Label("Phát", systemImage: "play.fill")
                }

                Button(role: .destructive, action: onDelete) {
                    Label("Xóa bản phối", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AuraTheme.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Tùy chọn cho \(mix.name)")
        }
        .contextMenu {
            Button {
                onSelect()
            } label: {
                Label("Phát", systemImage: "play.fill")
            }

            Button(role: .destructive, action: onDelete) {
                Label("Xóa bản phối", systemImage: "trash")
            }
        }
        .glassCard(
            cornerRadius: 18,
            padding: 12,
            fillColor: isActive ? AuraTheme.accent.opacity(0.16) : AuraTheme.cardFill,
            strokeColor: isActive ? AuraTheme.accentSecondary.opacity(0.55) : AuraTheme.cardBorder
        )
    }
}
