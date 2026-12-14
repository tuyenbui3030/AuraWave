import Foundation

struct ListeningSession: Identifiable, Codable, Equatable {
    let id: UUID
    let modeTitle: String
    let modeSymbol: String
    let startedAt: Date
    let durationSeconds: Int

    init(
        id: UUID = UUID(),
        modeTitle: String,
        modeSymbol: String,
        startedAt: Date = Date(),
        durationSeconds: Int
    ) {
        self.id = id
        self.modeTitle = modeTitle
        self.modeSymbol = modeSymbol
        self.startedAt = startedAt
        self.durationSeconds = max(durationSeconds, 0)
    }
}

enum PomodoroPhase: String, Codable, Equatable {
    case focus
    case shortBreak

    var displayName: String {
        switch self {
        case .focus:
            return "Tập trung"
        case .shortBreak:
            return "Nghỉ ngắn"
        }
    }
}

struct PomodoroSettings: Codable, Equatable {
    var focusMinutes: Int
    var breakMinutes: Int
    var roundsTarget: Int
    var autoSwitch: Bool

    static let defaultSettings = PomodoroSettings(
        focusMinutes: 25,
        breakMinutes: 5,
        roundsTarget: 4,
        autoSwitch: true
    )

    init(
        focusMinutes: Int = 25,
        breakMinutes: Int = 5,
        roundsTarget: Int = 4,
        autoSwitch: Bool = true
    ) {
        self.focusMinutes = max(focusMinutes, 1)
        self.breakMinutes = max(breakMinutes, 1)
        self.roundsTarget = max(roundsTarget, 1)
        self.autoSwitch = autoSwitch
    }
}

struct DailyListeningStat: Identifiable, Equatable {
    let date: Date
    let dayLabel: String
    let totalMinutes: Double

    var id: Date { date }
}
