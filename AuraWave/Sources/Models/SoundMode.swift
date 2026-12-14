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
            subtitle: "Sóng Delta dịu êm cùng tiếng mưa đêm giúp chìm vào giấc ngủ sâu",
            symbolName: "moon.stars.fill",
            gradientHexes: ["1B1F4B", "3A2D7C"],
            defaultLayers: [
                .rain: 0.65,
                .brownNoise: 0.35,
                .wind: 0.20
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
            subtitle: "Sóng Alpha kết hợp lửa ấm và mưa nhẹ cho tâm trí thư thái",
            symbolName: "book.fill",
            gradientHexes: ["1D3557", "2A6F7B"],
            defaultLayers: [
                .fire: 0.45,
                .rain: 0.35,
                .pinkNoise: 0.15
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
            subtitle: "Sóng Beta tăng cường sự tỉnh táo, giảm xao nhãng khi làm việc",
            symbolName: "brain.head.profile",
            gradientHexes: ["0F2C59", "2563EB"],
            defaultLayers: [
                .pinkNoise: 0.45,
                .rain: 0.30,
                .stream: 0.25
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
            subtitle: "Sóng Theta hài hòa cùng tiếng suối và rừng đêm dẫn lối chánh niệm",
            symbolName: "sparkles",
            gradientHexes: ["2E1A47", "6D28D9"],
            defaultLayers: [
                .stream: 0.50,
                .forest: 0.40,
                .wind: 0.25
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
            subtitle: "Sóng biển nhịp nhàng và tần số Alpha xua tan căng thẳng cuối ngày",
            symbolName: "leaf.fill",
            gradientHexes: ["134E4A", "0D9488"],
            defaultLayers: [
                .waves: 0.60,
                .wind: 0.30,
                .forest: 0.25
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
            subtitle: "Nghỉ trưa 20 phút với sóng Theta phục hồi năng lượng tức thì",
            symbolName: "moon.zzz.fill",
            gradientHexes: ["312E81", "6366F1"],
            defaultLayers: [
                .waves: 0.45,
                .brownNoise: 0.40,
                .wind: 0.20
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
