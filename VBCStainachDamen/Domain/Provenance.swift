import Foundation

// MARK: - Availability

/// How much of a data area a source delivers. The four titles are fixed wording that the app shows to the user.
enum DataAvailability: String, Codable, CaseIterable, Hashable {
    case complete
    case partial
    case directoryOnly
    case notIntegrated

    var title: String {
        switch self {
        case .complete: return "Vollständig verfügbar"
        case .partial: return "Teilweise verfügbar"
        case .directoryOnly: return "Nur Verzeichnisdaten verfügbar"
        case .notIntegrated: return "Noch nicht integriert"
        }
    }

    /// Order for "which source is best": higher is better.
    var rank: Int {
        switch self {
        case .complete: return 3
        case .partial: return 2
        case .directoryOnly: return 1
        case .notIntegrated: return 0
        }
    }

    static func best(of values: [DataAvailability]) -> DataAvailability {
        var best = DataAvailability.notIntegrated
        for value in values where value.rank > best.rank {
            best = value
        }
        return best
    }
}

// MARK: - Status of a record

/// Freshness of a record: loaded recently, too old, last attempt failed, or never loaded.
enum DataStatus: String, Codable, CaseIterable, Hashable {
    case current
    case outdated
    case failed
    case unknown

    var title: String {
        switch self {
        case .current: return "Aktuell"
        case .outdated: return "Veraltet"
        case .failed: return "Abruf fehlgeschlagen"
        case .unknown: return "Stand unbekannt"
        }
    }

    /// `lastError` is the error of the most recent attempt (nil when that attempt worked).
    static func evaluate(lastUpdated: Date?, lastError: String?, lifetime: TimeInterval, now: Date = Date()) -> DataStatus {
        if lastError != nil { return .failed }
        guard let lastUpdated else { return .unknown }
        return now.timeIntervalSince(lastUpdated) <= lifetime ? .current : .outdated
    }
}

// MARK: - Provenance

/// Where a record comes from and how far it can be trusted. Every domain record carries one of these,
/// so the interface can say "Teilweise verfügbar" or "Stand unbekannt" instead of guessing.
struct Provenance: Codable, Hashable {
    /// ID of the source ("volleynet", "manual", ...), see `SourceCatalog`.
    var dataSource: String
    /// ID of the record inside the source (for example the volleynet team number).
    var externalID: String?
    var lastUpdated: Date?
    var seasonID: String?
    var dataAvailability: DataAvailability
    var dataStatus: DataStatus

    init(dataSource: String,
         externalID: String? = nil,
         lastUpdated: Date? = nil,
         seasonID: String? = nil,
         dataAvailability: DataAvailability = .partial,
         dataStatus: DataStatus = .unknown) {
        self.dataSource = dataSource
        self.externalID = externalID
        self.lastUpdated = lastUpdated
        self.seasonID = seasonID
        self.dataAvailability = dataAvailability
        self.dataStatus = dataStatus
    }
}

// MARK: - IDs

enum EntityKind: String, Codable, CaseIterable, Hashable {
    case club, team, competition, season, match, player, tournament, article
}

/// Identifier in the form `quelle:typ:externeID` ("volleynet:team:72616").
/// Teams that the app already stores use the older form `ovv-72616`; both are understood, and the old form stays
/// the stored one, because widget configurations refer to it.
struct EntityID: Hashable {
    let source: String
    let kind: EntityKind
    let external: String

    init(source: String, kind: EntityKind, external: String) {
        self.source = source
        self.kind = kind
        self.external = external
    }

    var rawValue: String {
        source + ":" + kind.rawValue + ":" + external
    }

    init?(rawValue: String) {
        if rawValue.hasPrefix("ovv-") {
            let number = String(rawValue.dropFirst(4))
            guard !number.isEmpty, number.allSatisfy({ $0.isNumber }) else { return nil }
            self.init(source: "volleynet", kind: .team, external: number)
            return
        }
        let parts = rawValue.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false).map { String($0) }
        guard parts.count == 3, !parts[0].isEmpty, !parts[2].isEmpty, let kind = EntityKind(rawValue: parts[1]) else {
            return nil
        }
        self.init(source: parts[0], kind: kind, external: parts[2])
    }

    /// The ID the app stores for a volleynet team.
    static func legacyTeamID(volleynetTeamID: String) -> String {
        "ovv-" + volleynetTeamID
    }
}
