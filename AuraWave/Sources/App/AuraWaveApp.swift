import SwiftUI

@main
struct AuraWaveApp: App {
    @StateObject private var player = AudioPlayerViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .preferredColorScheme(.dark)
        }
    }
}
