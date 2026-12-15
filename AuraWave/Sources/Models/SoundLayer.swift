import Foundation

enum SoundLayerCategory: String, CaseIterable, Identifiable {
    case rain, nature, ambience, noise

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rain: return "Mưa"
        case .nature: return "Thiên nhiên"
        case .ambience: return "Không gian"
        case .noise: return "Tiếng ồn màu"
        }
    }
}

enum SoundLayerKind: String, CaseIterable, Identifiable, Codable, Hashable {
    // Declaration order = display order.
    case rain, rainWindow, heavyRain, thunder
    case wind, windTrees, waves, river, birds, crickets
    case fire, cafe, chimes, train, vinyl
    case pinkNoise, brownNoise

    var id: String { rawValue }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "stream":
            self = .river
        case "forest":
            self = .crickets
        default:
            guard let kind = SoundLayerKind(rawValue: raw) else {
                throw DecodingError.dataCorrupted(
                    DecodingError.Context(
                        codingPath: decoder.codingPath,
                        debugDescription: "Unknown SoundLayerKind: \(raw)"
                    )
                )
            }
            self = kind
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    var displayName: String {
        switch self {
        case .rain: return "Mưa nhẹ"
        case .rainWindow: return "Mưa bên cửa sổ"
        case .heavyRain: return "Mưa lớn"
        case .thunder: return "Giông bão"
        case .wind: return "Gió"
        case .windTrees: return "Gió qua tán cây"
        case .waves: return "Sóng biển"
        case .river: return "Suối chảy"
        case .birds: return "Chim hót"
        case .crickets: return "Dế đêm"
        case .fire: return "Lửa trại"
        case .cafe: return "Quán cà phê"
        case .chimes: return "Chuông gió"
        case .train: return "Tàu hỏa"
        case .vinyl: return "Đĩa than"
        case .pinkNoise: return "Tiếng ồn hồng"
        case .brownNoise: return "Tiếng ồn nâu"
        }
    }

    var subtitle: String {
        switch self {
        case .rain: return "Mưa rơi đều trên mái hiên"
        case .rainWindow: return "Hạt mưa gõ nhẹ lên ô cửa kính"
        case .heavyRain: return "Cơn mưa rào dày hạt, át mọi tiếng ồn"
        case .thunder: return "Sấm rền xa xa giữa cơn mưa"
        case .wind: return "Gió nhẹ thổi qua khoảng trống"
        case .windTrees: return "Gió xào xạc qua tán lá"
        case .waves: return "Sóng vỗ nhịp nhàng vào bờ"
        case .river: return "Dòng suối róc rách trong trẻo"
        case .birds: return "Tiếng chim buổi sớm trong rừng"
        case .crickets: return "Dế kêu rả rích trong đêm tĩnh lặng"
        case .fire: return "Tiếng củi tí tách ấm áp"
        case .cafe: return "Tiếng trò chuyện khe khẽ trong quán"
        case .chimes: return "Chuông gió ngân nhẹ theo gió"
        case .train: return "Nhịp bánh tàu đều đặn trên đường ray"
        case .vinyl: return "Tiếng kim đĩa than lạo xạo hoài niệm"
        case .pinkNoise: return "Cân bằng tần số, dễ tập trung"
        case .brownNoise: return "Trầm sâu, dịu trí óc và giấc ngủ"
        }
    }

    var symbolName: String {
        switch self {
        case .rain: return "cloud.rain.fill"
        case .rainWindow: return "cloud.drizzle.fill"
        case .heavyRain: return "cloud.heavyrain.fill"
        case .thunder: return "cloud.bolt.rain.fill"
        case .wind: return "wind"
        case .windTrees: return "tree.fill"
        case .waves: return "water.waves"
        case .river: return "drop.fill"
        case .birds: return "bird.fill"
        case .crickets: return "moon.stars.fill"
        case .fire: return "flame.fill"
        case .cafe: return "cup.and.saucer.fill"
        case .chimes: return "bell.fill"
        case .train: return "tram.fill"
        case .vinyl: return "record.circle"
        case .pinkNoise: return "waveform"
        case .brownNoise: return "waveform.circle.fill"
        }
    }

    var accentHex: String {
        switch self {
        case .rain: return "4EA8DE"
        case .rainWindow: return "74C0FC"
        case .heavyRain: return "3A86FF"
        case .thunder: return "9D8CFF"
        case .wind: return "72EFDD"
        case .windTrees: return "80ED99"
        case .waves: return "00B4D8"
        case .river: return "48CAE4"
        case .birds: return "FFD166"
        case .crickets: return "52B788"
        case .fire: return "F77F00"
        case .cafe: return "C98B5B"
        case .chimes: return "E9C46A"
        case .train: return "ADB5BD"
        case .vinyl: return "E76F51"
        case .pinkNoise: return "F15BB5"
        case .brownNoise: return "B08968"
        }
    }

    var category: SoundLayerCategory {
        switch self {
        case .rain, .rainWindow, .heavyRain, .thunder:
            return .rain
        case .wind, .windTrees, .waves, .river, .birds, .crickets:
            return .nature
        case .fire, .cafe, .chimes, .train, .vinyl:
            return .ambience
        case .pinkNoise, .brownNoise:
            return .noise
        }
    }

    /// Bundled `.m4a` resource name; nil for synthesized kinds (pink / brown noise).
    var fileName: String? {
        switch self {
        case .rain: return "rain"
        case .rainWindow: return "rain-window"
        case .heavyRain: return "heavy-rain"
        case .thunder: return "thunder"
        case .wind: return "wind"
        case .windTrees: return "wind-trees"
        case .waves: return "waves"
        case .river: return "river"
        case .birds: return "birds"
        case .crickets: return "crickets"
        case .fire: return "fire"
        case .cafe: return "cafe"
        case .chimes: return "chimes"
        case .train: return "train"
        case .vinyl: return "vinyl"
        case .pinkNoise, .brownNoise: return nil
        }
    }

    var isRecorded: Bool { fileName != nil }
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
