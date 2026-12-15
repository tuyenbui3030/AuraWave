import Foundation

enum SoundModeID: String, CaseIterable, Identifiable, Codable, Hashable {
    case sleep
    case reading
    case deepFocus
    case meditation
    case relax
    case powerNap

    var id: String { rawValue }
}

struct SoundMode: Identifiable, Equatable {
    let id: SoundModeID
    let title: String
    let subtitle: String
    let symbolName: String
    let gradientHexes: [String]
    let defaultLayers: [SoundLayerKind: Double]
    let defaultBrainwave: BrainwaveConfig
    let recommendedTimerMinutes: Int?

    static let allModes: [SoundMode] = [
        SoundMode(
            id: .sleep,
            title: "Ngủ sâu",
            subtitle: "Sóng Delta dịu êm cùng mưa rơi, gió nhẹ và tiếng ồn nâu giúp chìm vào giấc ngủ sâu",
            symbolName: "moon.stars.fill",
            gradientHexes: ["1E1B4B", "4338CA"],
            defaultLayers: [
                .rain: 0.55,
                .brownNoise: 0.30,
                .wind: 0.15
            ],
            defaultBrainwave: BrainwaveConfig(
                isEnabled: true,
                band: .delta,
                frequencyHz: 2.0,
                carrierHz: 140.0,
                volume: 0.28,
                mode: .binaural,
                rampEnabled: true,
                rampStartHz: 8.0,
                rampTargetHz: 2.0,
                rampDurationMinutes: 20
            ),
            recommendedTimerMinutes: 45
        ),
        SoundMode(
            id: .reading,
            title: "Đọc sách",
            subtitle: "Sóng Alpha cùng lửa trại, mưa nhẹ và đĩa than cho tâm trí thư thái",
            symbolName: "book.fill",
            gradientHexes: ["7C2D12", "D97706"],
            defaultLayers: [
                .fire: 0.90,
                .rain: 0.25,
                .vinyl: 0.15
            ],
            defaultBrainwave: BrainwaveConfig(
                isEnabled: true,
                band: .alpha,
                frequencyHz: 10.0,
                carrierHz: 200.0,
                volume: 0.22,
                mode: .binaural,
                rampEnabled: false,
                rampStartHz: 10.0,
                rampTargetHz: 10.0,
                rampDurationMinutes: 15
            ),
            recommendedTimerMinutes: 30
        ),
        SoundMode(
            id: .deepFocus,
            title: "Tập trung sâu",
            subtitle: "Sóng Beta cùng quán cà phê và mưa nhẹ giúp tỉnh táo, giảm xao nhãng",
            symbolName: "brain.head.profile",
            gradientHexes: ["0C4A6E", "0284C7"],
            defaultLayers: [
                .cafe: 0.40,
                .rain: 0.25,
                .pinkNoise: 0.20
            ],
            defaultBrainwave: BrainwaveConfig(
                isEnabled: true,
                band: .beta,
                frequencyHz: 16.0,
                carrierHz: 220.0,
                volume: 0.24,
                mode: .isochronic,
                rampEnabled: false,
                rampStartHz: 14.0,
                rampTargetHz: 18.0,
                rampDurationMinutes: 15
            ),
            recommendedTimerMinutes: 25
        ),
        SoundMode(
            id: .meditation,
            title: "Thiền định",
            subtitle: "Sóng Theta hài hòa cùng suối chảy, dế đêm và chuông gió dẫn lối chánh niệm",
            symbolName: "sparkles",
            gradientHexes: ["4C1D95", "8B5CF6"],
            defaultLayers: [
                .river: 0.45,
                .crickets: 0.30,
                .chimes: 0.15
            ],
            defaultBrainwave: BrainwaveConfig(
                isEnabled: true,
                band: .theta,
                frequencyHz: 6.0,
                carrierHz: 174.0,
                volume: 0.26,
                mode: .binaural,
                rampEnabled: true,
                rampStartHz: 10.0,
                rampTargetHz: 6.0,
                rampDurationMinutes: 10
            ),
            recommendedTimerMinutes: 20
        ),
        SoundMode(
            id: .relax,
            title: "Thư giãn",
            subtitle: "Sóng biển, gió qua tán cây và chim hót cùng tần số Alpha xua tan căng thẳng",
            symbolName: "leaf.fill",
            gradientHexes: ["134E4A", "14B8A6"],
            defaultLayers: [
                .waves: 0.55,
                .windTrees: 0.20,
                .birds: 0.20
            ],
            defaultBrainwave: BrainwaveConfig(
                isEnabled: true,
                band: .alpha,
                frequencyHz: 9.0,
                carrierHz: 185.0,
                volume: 0.24,
                mode: .binaural,
                rampEnabled: false,
                rampStartHz: 11.0,
                rampTargetHz: 9.0,
                rampDurationMinutes: 15
            ),
            recommendedTimerMinutes: 30
        ),
        SoundMode(
            id: .powerNap,
            title: "Chợp mắt nhanh",
            subtitle: "Nghỉ trưa 20 phút với mưa bên cửa sổ và sóng Theta phục hồi năng lượng",
            symbolName: "moon.zzz.fill",
            gradientHexes: ["831843", "DB2777"],
            defaultLayers: [
                .rainWindow: 0.45,
                .brownNoise: 0.30
            ],
            defaultBrainwave: BrainwaveConfig(
                isEnabled: true,
                band: .theta,
                frequencyHz: 5.5,
                carrierHz: 160.0,
                volume: 0.26,
                mode: .binaural,
                rampEnabled: true,
                rampStartHz: 9.0,
                rampTargetHz: 4.5,
                rampDurationMinutes: 15
            ),
            recommendedTimerMinutes: 20
        )
    ]

    static func mode(for id: SoundModeID) -> SoundMode {
        if let match = allModes.first(where: { $0.id == id }) {
            return match
        }
        return allModes[0]
    }

    static func recommendedMode(for date: Date = Date()) -> SoundMode {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5...11:
            return mode(for: .deepFocus)
        case 12...13:
            return mode(for: .powerNap)
        case 14...17:
            return mode(for: .reading)
        case 18...21:
            return mode(for: .relax)
        default:
            return mode(for: .sleep)
        }
    }
}
