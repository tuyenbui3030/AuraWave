import Foundation

enum BrainwaveBand: String, CaseIterable, Identifiable, Codable, Hashable {
    case delta
    case theta
    case alpha
    case beta
    case gamma

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .delta:
            return "Delta"
        case .theta:
            return "Theta"
        case .alpha:
            return "Alpha"
        case .beta:
            return "Beta"
        case .gamma:
            return "Gamma"
        }
    }

    var purposeLabel: String {
        switch self {
        case .delta:
            return "Ngủ sâu & phục hồi"
        case .theta:
            return "Thiền định & thư giãn sâu"
        case .alpha:
            return "Đọc sách & thả lỏng tỉnh táo"
        case .beta:
            return "Tập trung & làm việc hiệu quả"
        case .gamma:
            return "Tư duy đỉnh cao & sáng tạo"
        }
    }

    var frequencyRange: ClosedRange<Double> {
        switch self {
        case .delta:
            return 0.5...4.0
        case .theta:
            return 4.0...8.0
        case .alpha:
            return 8.0...13.0
        case .beta:
            return 13.0...30.0
        case .gamma:
            return 30.0...45.0
        }
    }

    var defaultFrequency: Double {
        switch self {
        case .delta:
            return 2.0
        case .theta:
            return 6.0
        case .alpha:
            return 10.0
        case .beta:
            return 16.0
        case .gamma:
            return 40.0
        }
    }

    var accentHex: String {
        switch self {
        case .delta:
            return "5E60CE"
        case .theta:
            return "7B2CBF"
        case .alpha:
            return "2EC4B6"
        case .beta:
            return "3A86FF"
        case .gamma:
            return "FF9F1C"
        }
    }
}

enum FrequencyMode: String, CaseIterable, Identifiable, Codable, Hashable {
    case binaural
    case isochronic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .binaural:
            return "Sóng hai tai (Binaural)"
        case .isochronic:
            return "Xung đều (Isochronic)"
        }
    }

    var shortName: String {
        switch self {
        case .binaural:
            return "Binaural"
        case .isochronic:
            return "Isochronic"
        }
    }

    var requiresHeadphones: Bool {
        switch self {
        case .binaural:
            return true
        case .isochronic:
            return false
        }
    }
}

struct BrainwaveConfig: Codable, Equatable {
    var isEnabled: Bool
    var band: BrainwaveBand
    var frequencyHz: Double
    var carrierHz: Double
    var volume: Double
    var mode: FrequencyMode
    var rampEnabled: Bool
    var rampStartHz: Double
    var rampTargetHz: Double
    var rampDurationMinutes: Int

    init(
        isEnabled: Bool,
        band: BrainwaveBand,
        frequencyHz: Double,
        carrierHz: Double,
        volume: Double,
        mode: FrequencyMode,
        rampEnabled: Bool,
        rampStartHz: Double,
        rampTargetHz: Double,
        rampDurationMinutes: Int
    ) {
        self.isEnabled = isEnabled
        self.band = band
        self.frequencyHz = frequencyHz
        self.carrierHz = carrierHz
        self.volume = min(max(volume, 0.0), 1.0)
        self.mode = mode
        self.rampEnabled = rampEnabled
        self.rampStartHz = rampStartHz
        self.rampTargetHz = rampTargetHz
        self.rampDurationMinutes = max(rampDurationMinutes, 1)
    }

    static func `default`(for band: BrainwaveBand) -> BrainwaveConfig {
        let freq = band.defaultFrequency
        let carrier: Double
        switch band {
        case .delta:
            carrier = 140.0
        case .theta:
            carrier = 174.0
        case .alpha:
            carrier = 200.0
        case .beta:
            carrier = 220.0
        case .gamma:
            carrier = 250.0
        }

        return BrainwaveConfig(
            isEnabled: true,
            band: band,
            frequencyHz: freq,
            carrierHz: carrier,
            volume: 0.25,
            mode: .binaural,
            rampEnabled: false,
            rampStartHz: freq,
            rampTargetHz: freq,
            rampDurationMinutes: 15
        )
    }
}
