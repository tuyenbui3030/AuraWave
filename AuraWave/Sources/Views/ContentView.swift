import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: AudioPlayerViewModel

    @State private var selectedTab: AuraTab = .modes

    private enum AuraTab: Int, Hashable {
        case modes
        case mixer
        case timer
        case stats
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                ModesView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        MiniPlayerBar()
                    }
            }
            .tabItem {
                Label("Chế độ", systemImage: "sparkles")
            }
            .tag(AuraTab.modes)

            NavigationStack {
                MixerView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        MiniPlayerBar()
                    }
            }
            .tabItem {
                Label("Bộ trộn", systemImage: "slider.horizontal.3")
            }
            .tag(AuraTab.mixer)

            NavigationStack {
                TimerView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        MiniPlayerBar()
                    }
            }
            .tabItem {
                Label("Hẹn giờ", systemImage: "timer")
            }
            .tag(AuraTab.timer)

            NavigationStack {
                LibraryStatsView()
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        MiniPlayerBar()
                    }
            }
            .tabItem {
                Label("Thống kê", systemImage: "chart.bar.fill")
            }
            .tag(AuraTab.stats)
        }
        .tint(AuraTheme.accent)
        .preferredColorScheme(.dark)
    }
}
