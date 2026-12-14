import Foundation

struct SavedMix: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var symbolName: String
    var createdAt: Date
    var layers: [SoundLayerState]
    var brainwave: BrainwaveConfig
    var masterVolume: Double

    static let availableSymbols: [String] = [
        "moon.stars.fill",
        "cloud.rain.fill",
        "water.waves",
        "flame.fill",
        "leaf.fill",
        "wind",
        "sparkles",
        "headphones",
        "waveform",
        "book.fill",
        "brain.head.profile",
        "sun.max.fill"
    ]

    init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "waveform",
        createdAt: Date = Date(),
        layers: [SoundLayerState],
        brainwave: BrainwaveConfig,
        masterVolume: Double = 0.8
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.createdAt = createdAt
        self.layers = layers
        self.brainwave = brainwave
        self.masterVolume = min(max(masterVolume, 0.0), 1.0)
    }
}
