import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: AudioPlayerViewModel

    @State private var selectedTab: AuraTab = .modes
    @State private var isPlayerPresented = false

    private enum AuraTab: Int, Hashable {
        case modes
        case mixer
        case timer
        case library
    }

    private var onboardingBinding: Binding<Bool> {
        Binding(
            get: { !player.hasCompletedOnboarding },
            set: { _ in }
        )
    }

    private func miniPlayer() -> some View {
        MiniPlayerBar(onOpenPlayer: { isPlayerPresented = true })
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                ModesView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        miniPlayer()
                    }
            }
            .tabItem {
                Label("Chế độ", systemImage: "sparkles")
            }
            .tag(AuraTab.modes)

            NavigationStack {
                MixerView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        miniPlayer()
                    }
            }
            .tabItem {
                Label("Bộ trộn", systemImage: "slider.horizontal.3")
            }
            .tag(AuraTab.mixer)

            NavigationStack {
                TimerView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        miniPlayer()
                    }
            }
            .tabItem {
                Label("Hẹn giờ", systemImage: "timer")
            }
            .tag(AuraTab.timer)

            NavigationStack {
                LibraryStatsView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        miniPlayer()
                    }
            }
            .tabItem {
                Label("Thư viện", systemImage: "books.vertical.fill")
            }
            .tag(AuraTab.library)
        }
        .tint(AuraTheme.accent)
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $isPlayerPresented) {
            PlayerView()
                .environmentObject(player)
                .preferredColorScheme(.dark)
        }
        .background(
            // Separate host view so the two covers never compete on the same view.
            Color.clear
                .fullScreenCover(isPresented: onboardingBinding) {
                    OnboardingView()
                        .environmentObject(player)
                        .preferredColorScheme(.dark)
                }
        )
    }
}
