import Foundation

final class MixStorageService {
    static let shared = MixStorageService()

    private let baseDirectory: URL
    private let fileManager: FileManager
    private let lock = NSLock()

    private let mixesFileName = "aurawave_mixes.json"
    private let sessionsFileName = "aurawave_sessions.json"

    init(directory: URL? = nil) {
        let manager = FileManager.default
        self.fileManager = manager

        if let directory = directory {
            self.baseDirectory = directory
        } else if let documentsURL = manager.urls(for: .documentDirectory, in: .userDomainMask).first {
            self.baseDirectory = documentsURL
        } else {
            self.baseDirectory = manager.temporaryDirectory
        }
    }

    func loadSavedMixes() -> [SavedMix] {
        lock.lock()
        defer { lock.unlock() }
        return decodeArray(from: mixesFileURL)
    }

    func saveSavedMixes(_ mixes: [SavedMix]) {
        lock.lock()
        defer { lock.unlock() }
        encodeArray(mixes, to: mixesFileURL)
    }

    func loadSessions() -> [ListeningSession] {
        lock.lock()
        defer { lock.unlock() }
        return decodeArray(from: sessionsFileURL)
    }

    func saveSessions(_ sessions: [ListeningSession]) {
        lock.lock()
        defer { lock.unlock() }
        encodeArray(sessions, to: sessionsFileURL)
    }

    func appendSession(_ session: ListeningSession) {
        lock.lock()
        defer { lock.unlock() }
        var current: [ListeningSession] = decodeArray(from: sessionsFileURL)
        current.append(session)
        encodeArray(current, to: sessionsFileURL)
    }

    func clearSessions() {
        lock.lock()
        defer { lock.unlock() }
        let url = sessionsFileURL
        if fileManager.fileExists(atPath: url.path) {
            do {
                try fileManager.removeItem(at: url)
            } catch {
                encodeArray([ListeningSession](), to: url)
            }
        }
    }

    func dailyStats(from sessions: [ListeningSession], lastDays: Int = 7) -> [DailyListeningStat] {
        guard lastDays > 0 else { return [] }

        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())

        var secondsByDay: [Date: Int] = [:]
        for session in sessions where session.durationSeconds > 0 {
            let dayStart = calendar.startOfDay(for: session.startedAt)
            secondsByDay[dayStart, default: 0] += session.durationSeconds
        }

        var stats: [DailyListeningStat] = []
        stats.reserveCapacity(lastDays)

        for offset in stride(from: lastDays - 1, through: 0, by: -1) {
            guard let dayDate = calendar.date(byAdding: .day, value: -offset, to: todayStart) else {
                continue
            }
            let totalSeconds = secondsByDay[dayDate] ?? 0
            let totalMinutes = Double(totalSeconds) / 60.0
            let label = shortWeekdayLabel(for: dayDate, calendar: calendar)
            stats.append(
                DailyListeningStat(
                    date: dayDate,
                    dayLabel: label,
                    totalMinutes: totalMinutes
                )
            )
        }

        return stats
    }

    func currentStreakDays(from sessions: [ListeningSession], referenceDate: Date = Date()) -> Int {
        let calendar = Calendar.current
        let activeDays: Set<Date> = Set(
            sessions
                .filter { $0.durationSeconds > 0 }
                .map { calendar.startOfDay(for: $0.startedAt) }
        )

        guard !activeDays.isEmpty else { return 0 }

        let referenceStart = calendar.startOfDay(for: referenceDate)
        let startDay: Date
        if activeDays.contains(referenceStart) {
            startDay = referenceStart
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: referenceStart),
                  activeDays.contains(yesterday) {
            startDay = yesterday
        } else {
            return 0
        }

        var streak = 0
        var cursor = startDay
        while activeDays.contains(cursor) {
            streak += 1
            guard let previousDay = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previousDay
        }

        return streak
    }

    // MARK: - Private Helpers

    private var mixesFileURL: URL {
        baseDirectory.appendingPathComponent(mixesFileName)
    }

    private var sessionsFileURL: URL {
        baseDirectory.appendingPathComponent(sessionsFileName)
    }

    private func decodeArray<T: Decodable>(from url: URL) -> [T] {
        guard fileManager.fileExists(atPath: url.path) else {
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            guard !data.isEmpty else { return [] }
            let decoder = JSONDecoder()
            return try decoder.decode([T].self, from: data)
        } catch {
            return []
        }
    }

    private func encodeArray<T: Encodable>(_ items: [T], to url: URL) {
        do {
            try fileManager.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(items)
            try data.write(to: url, options: [.atomic])
        } catch {
            // Resilient persistence: ignore write errors rather than crashing the app
        }
    }

    private func shortWeekdayLabel(for date: Date, calendar: Calendar) -> String {
        let weekday = calendar.component(.weekday, from: date)
        switch weekday {
        case 1:
            return "CN"
        case 2:
            return "T2"
        case 3:
            return "T3"
        case 4:
            return "T4"
        case 5:
            return "T5"
        case 6:
            return "T6"
        case 7:
            return "T7"
        default:
            return ""
        }
    }
}
