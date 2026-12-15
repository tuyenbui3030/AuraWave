import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var player: AudioPlayerViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showingClearHistoryAlert = false

    private var appVersionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    playbackSection
                    feedbackSection
                    dataSection
                    infoSection
                    creditsSection
                    versionFooter
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }
            .auraBackground(accentHexes: player.activeMode.gradientHexes)
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Xong") {
                        dismiss()
                    }
                    .font(.headline.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(AuraTheme.accentSecondary)
                }
            }
            .alert("Xóa lịch sử nghe?", isPresented: $showingClearHistoryAlert) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa lịch sử", role: .destructive) {
                    player.clearListeningHistory()
                }
            } message: {
                Text("Toàn bộ thống kê số phút nghe, chuỗi ngày và các phiên nghe đã lưu sẽ bị xóa vĩnh viễn.")
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Sections

    private var playbackSection: some View {
        let mixWithOthersBinding = Binding<Bool>(
            get: { player.mixWithOtherApps },
            set: { player.updateMixWithOtherApps($0) }
        )

        return sectionContainer(title: "Phát âm thanh") {
            Toggle(isOn: mixWithOthersBinding) {
                rowLabel(
                    title: "Trộn với ứng dụng khác",
                    detail: "Phát song song với Spotify, YouTube, sách nói"
                )
            }
            .tint(AuraTheme.accent)
            .frame(minHeight: 44)

            divider

            Toggle(isOn: $player.autoSwitchIsochronicOnSpeaker) {
                rowLabel(
                    title: "Tự chuyển Isochronic khi dùng loa ngoài",
                    detail: "Giữ hiệu quả sóng não khi không kết nối tai nghe"
                )
            }
            .tint(AuraTheme.accent)
            .frame(minHeight: 44)

            divider

            Stepper(value: $player.fadeOutSeconds, in: 10...120, step: 10) {
                HStack {
                    rowLabel(
                        title: "Thời gian nhỏ dần khi hẹn giờ",
                        detail: "Âm lượng giảm mượt trước khi tắt"
                    )

                    Spacer(minLength: 8)

                    Text("\(player.fadeOutSeconds)s")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(AuraTheme.accentSecondary)
                }
            }
            .frame(minHeight: 44)
        }
    }

    private var feedbackSection: some View {
        sectionContainer(title: "Phản hồi") {
            Toggle(isOn: $player.hapticsEnabled) {
                rowLabel(
                    title: "Phản hồi rung (Haptics)",
                    detail: "Rung nhẹ khi chuyển chế độ hoặc thao tác điều khiển"
                )
            }
            .tint(AuraTheme.accent)
            .frame(minHeight: 44)
        }
    }

    private var dataSection: some View {
        sectionContainer(title: "Dữ liệu") {
            Button(role: .destructive) {
                showingClearHistoryAlert = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "trash")
                        .font(.subheadline.weight(.semibold))
                    Text("Xóa lịch sử nghe")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                }
                .foregroundStyle(AuraTheme.danger)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var infoSection: some View {
        sectionContainer(title: "An toàn & thông tin") {
            NavigationLink {
                SafetyNoticeView()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "heart.text.square.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.warning)

                    rowLabel(
                        title: "An toàn khi nghe",
                        detail: "Lưu ý quan trọng trước khi dùng sóng não"
                    )

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AuraTheme.textMuted)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var creditsSection: some View {
        sectionContainer(title: "Nguồn âm thanh") {
            VStack(alignment: .leading, spacing: 6) {
                Text("Bản thu âm thiên nhiên từ Moodist và Blanket.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AuraTheme.textPrimary)

                Text("Giấy phép: CC0 / Public domain / Pixabay License. Sóng não, tiếng ồn hồng và tiếng ồn nâu được tổng hợp ngay trong ứng dụng.")
                    .font(.caption)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var versionFooter: some View {
        HStack {
            Spacer()
            Text("AuraWave • Phiên bản \(appVersionText)")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(AuraTheme.textMuted)
            Spacer()
        }
        .padding(.top, 4)
    }

    // MARK: - Helpers

    private var divider: some View {
        Divider()
            .overlay(AuraTheme.cardBorder)
    }

    private func rowLabel(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AuraTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(.caption)
                .foregroundStyle(AuraTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sectionContainer<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(AuraTheme.textPrimary)

            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .glassCard(cornerRadius: 20, padding: 16)
        }
    }
}
