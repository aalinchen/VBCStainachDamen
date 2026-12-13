import Foundation

/// A sporting season. Assumption: a season runs from 1 August to 31 July (the Austrian leagues play from autumn
/// to spring). Competition IDs on volleynet.at change every season, which is why seasons are a type of their own.
struct Season: Codable, Hashable, Identifiable, Comparable {
    let startYear: Int

    /// "2026-27"
    var id: String { String(startYear) + "-" + Season.twoDigits(startYear + 1) }
    /// "2026/27"
    var title: String { String(startYear) + "/" + Season.twoDigits(startYear + 1) }

    private static func twoDigits(_ year: Int) -> String {
        let value = year % 100
        return value < 10 ? "0" + String(value) : String(value)
    }

    static func < (lhs: Season, rhs: Season) -> Bool {
        lhs.startYear < rhs.startYear
    }

    static let viennaCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Vienna") ?? TimeZone.current
        return calendar
    }()

    /// The season a date belongs to.
    static func containing(_ date: Date, calendar: Calendar = Season.viennaCalendar) -> Season {
        let year = calendar.component(.year, from: date)
        let month = calendar.component(.month, from: date)
        return Season(startYear: month >= 8 ? year : year - 1)
    }

    static var current: Season {
        containing(Date())
    }

    func startDate(calendar: Calendar = Season.viennaCalendar) -> Date? {
        DateComponents(calendar: calendar, year: startYear, month: 8, day: 1).date
    }

    func endDate(calendar: Calendar = Season.viennaCalendar) -> Date? {
        DateComponents(calendar: calendar, year: startYear + 1, month: 7, day: 31, hour: 23, minute: 59, second: 59).date
    }
}

extension Season {
    /// Reads "2026-27" or "2026/27".
    init?(id: String) {
        let parts = id.split(whereSeparator: { $0 == "-" || $0 == "/" }).map { String($0) }
        guard parts.count == 2, parts[0].count == 4, let start = Int(parts[0]), let end = Int(parts[1]) else { return nil }
        guard (start + 1) % 100 == end % 100 else { return nil }
        self.init(startYear: start)
    }
}

// MARK: - Phases

enum LeaguePhaseKind: String, Codable, CaseIterable, Hashable {
    case regular, group, playoff, playdown, knockout, final

    var title: String {
        switch self {
        case .regular: return "Grunddurchgang"
        case .group: return "Gruppenphase"
        case .playoff: return "Play-off"
        case .playdown: return "Play-down"
        case .knockout: return "K.-o.-Runde"
        case .final: return "Finale"
        }
    }
}

/// A stage of a competition in one season (regular season, play-offs, ...).
struct LeaguePhase: Codable, Hashable, Identifiable {
    var id: String
    var competitionID: String
    var seasonID: String
    var name: String
    var kind: LeaguePhaseKind
    var order: Int
    var provenance: Provenance?
}
