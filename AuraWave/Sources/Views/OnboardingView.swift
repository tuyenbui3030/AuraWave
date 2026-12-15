import SwiftUI

// MARK: - Shared safety copy

private enum SafetyCopy {
    static let intro = "AuraWave hỗ trợ thư giãn và tập trung, không phải thiết bị y tế và không dùng để chẩn đoán hay điều trị."

    static let bullets: [(icon: String, text: String)] = [
        ("cross.case.fill", "Không dùng để chẩn đoán hay điều trị bất kỳ bệnh lý nào."),
        ("car.fill", "Không nghe khi lái xe hoặc vận hành máy móc, nhất là các chế độ Ngủ, Chợp mắt và Thiền."),
        ("heart.text.square.fill", "Người bị động kinh, rối loạn co giật, đang mang thai, có bệnh tim hoặc máy tạo nhịp nên hỏi ý kiến bác sĩ trước khi nghe sóng não."),
        ("speaker.wave.2.fill", "Giữ âm lượng vừa phải để bảo vệ thính giác."),
        ("exclamationmark.triangle.fill", "Ngừng nghe nếu thấy chóng mặt, đau đầu hoặc khó chịu.")
    ]

    static let sourceNote = "Bản thu âm thiên nhiên từ Moodist và Blanket (CC0 / Public domain / Pixabay License)."
}

private struct SafetyBulletList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(SafetyCopy.bullets.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: item.icon)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AuraTheme.accentSecondary)
                        .frame(width: 28)
                        .accessibilityHidden(true)

                    Text(item.text)
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Safety notice (also used from Settings)

struct SafetyNoticeView: View {
    init() {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(SafetyCopy.intro)
                    .font(.body)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                SafetyBulletList()
                    .glassCard(cornerRadius: 20, padding: 16)

                VStack(alignment: .leading, spacing: 8) {
                    Label("Nguồn âm thanh", systemImage: "leaf.fill")
                        .font(.headline)
                        .foregroundStyle(AuraTheme.textPrimary)

                    Text(SafetyCopy.sourceNote)
                        .font(.subheadline)
                        .foregroundStyle(AuraTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 20, padding: 16)
            }
            .padding(16)
        }
        .auraBackground()
        .navigationTitle("An toàn khi nghe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}

// MARK: - Onboarding

struct OnboardingView: View {
    @EnvironmentObject var player: AudioPlayerViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var page: Int = 0

    private let lastPage = 2

    init() {}

    var body: some View {
        ZStack {
            AuraBackgroundView(accentHexes: ["4338CA", "38D0E0"])

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    if page < lastPage {
                        Button("Bỏ qua") {
                            goToPage(lastPage)
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AuraTheme.textSecondary)
                        .minTapTarget()
                    } else {
                        Color.clear.frame(width: 44, height: 44)
                    }
                }
                .padding(.horizontal, 16)

                TabView(selection: $page) {
                    welcomePage.tag(0)
                    headphonesPage.tag(1)
                    safetyPage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .never))

                bottomButton
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
            }
        }
    }

    private func goToPage(_ index: Int) {
        if reduceMotion {
            page = index
        } else {
            withAnimation(.easeInOut(duration: 0.3)) { page = index }
        }
    }

    private var bottomButton: some View {
        Button {
            if page < lastPage {
                goToPage(page + 1)
            } else {
                player.completeOnboarding()
            }
        } label: {
            Text(page < lastPage ? "Tiếp tục" : "Tôi đã hiểu, bắt đầu")
                .font(.headline)
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(AuraTheme.accentGradient)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func pageScaffold<Content: View>(
        icon: String,
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ScrollView {
            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(AuraTheme.accentGradient)
                        .frame(width: 112, height: 112)
                        .shadow(color: AuraTheme.accent.opacity(0.5), radius: 24, x: 0, y: 10)
                    Image(systemName: icon)
                        .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                        .foregroundStyle(Color.white)
                }
                .padding(.top, 24)
                .accessibilityHidden(true)

                Text(title)
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .foregroundStyle(AuraTheme.textPrimary)
                    .multilineTextAlignment(.center)

                content()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
        }
    }

    private var welcomePage: some View {
        pageScaffold(icon: "waveform.path", title: "Chào mừng đến AuraWave") {
            VStack(spacing: 14) {
                Text("Hòa âm thiên nhiên và sóng não giúp bạn ngủ ngon, tập trung và thư giãn.")
                    .font(.body)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 12) {
                    featureRow(icon: "hand.tap.fill", text: "Chọn một chế độ là âm thanh phát ngay.")
                    featureRow(icon: "lock.fill", text: "Tiếp tục phát khi khóa máy hoặc chuyển sang ứng dụng khác.")
                    featureRow(icon: "slider.horizontal.3", text: "Tự trộn âm thanh và lưu bản phối yêu thích.")
                }
                .glassCard(cornerRadius: 20, padding: 16)
            }
        }
    }

    private var headphonesPage: some View {
        pageScaffold(icon: "headphones", title: "Đeo tai nghe để có hiệu quả tốt nhất") {
            VStack(spacing: 14) {
                Text("Mỗi kiểu sóng não phù hợp với một cách nghe khác nhau.")
                    .font(.body)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 12) {
                    featureRow(icon: "headphones", text: "Binaural: cần đeo tai nghe, mỗi tai nghe một tần số khác nhau.")
                    featureRow(icon: "speaker.wave.2.fill", text: "Dùng loa ngoài? Hãy chọn Isochronic, ứng dụng cũng có thể tự chuyển giúp bạn.")
                }
                .glassCard(cornerRadius: 20, padding: 16)
            }
        }
    }

    private var safetyPage: some View {
        pageScaffold(icon: "heart.text.square.fill", title: "An toàn khi nghe") {
            VStack(alignment: .leading, spacing: 14) {
                Text(SafetyCopy.intro)
                    .font(.subheadline)
                    .foregroundStyle(AuraTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                SafetyBulletList()
                    .glassCard(cornerRadius: 20, padding: 16)
            }
        }
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(AuraTheme.accentSecondary)
                .frame(width: 28)
                .accessibilityHidden(true)

            Text(text)
                .font(.subheadline)
                .foregroundStyle(AuraTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
