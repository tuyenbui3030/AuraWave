import Foundation

enum SoundLayerKind: String, CaseIterable, Identifiable, Codable, Hashable {
    case rain
    case wind
    case waves
    case fire
    case stream
    case forest
    case pinkNoise
    case brownNoise

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rain:
            return "Tiếng mưa"
        case .wind:
            return "Tiếng gió"
        case .waves:
            return "Sóng biển"
        case .fire:
            return "Lửa cháy"
        case .stream:
            return "Suối chảy"
        case .forest:
            return "Rừng đêm"
        case .pinkNoise:
            return "Tiếng ồn hồng"
        case .brownNoise:
            return "Tiếng ồn nâu"
        }
    }

    var subtitle: String {
        switch self {
        case .rain:
            return "Mưa rơi đều trên mái hiên"
        case .wind:
            return "Gió nhẹ thổi qua tán lá"
        case .waves:
            return "Sóng vỗ nhịp nhàng ngoài khơi"
        case .fire:
            return "Tiếng củi tí tách ấm áp"
        case .stream:
            return "Dòng suối róc rách trong trẻo"
        case .forest:
            return "Tiếng dế và không gian tĩnh lặng"
        case .pinkNoise:
            return "Cân bằng tần số, dễ tập trung"
        case .brownNoise:
            return "Trầm sâu, dịu trí óc và giấc ngủ"
        }
    }

    var symbolName: String {
        switch self {
        case .rain:
            return "cloud.rain.fill"
        case .wind:
            return "wind"
        case .waves:
            return "water.waves"
        case .fire:
            return "flame.fill"
        case .stream:
            return "drop.fill"
        case .forest:
            return "leaf.fill"
        case .pinkNoise:
            return "waveform"
        case .brownNoise:
            return "waveform.circle.fill"
        }
    }

    var accentHex: String {
        switch self {
        case .rain:
            return "4EA8DE"
        case .wind:
            return "72EFDD"
        case .waves:
            return "00B4D8"
        case .fire:
            return "F77F00"
        case .stream:
            return "48CAE4"
        case .forest:
            return "52B788"
        case .pinkNoise:
            return "F15BB5"
        case .brownNoise:
            return "B08968"
        }
    }
}

struct SoundLayerState: Identifiable, Codable, Equatable {
    let kind: SoundLayerKind
    var isEnabled: Bool
    var volume: Double // 0.0 ... 1.0

    var id: SoundLayerKind { kind }

    init(kind: SoundLayerKind, isEnabled: Bool = false, volume: Double = 0.5) {
        self.kind = kind
        self.isEnabled = isEnabled
        self.volume = min(max(volume, 0.0), 1.0)
    }
}
