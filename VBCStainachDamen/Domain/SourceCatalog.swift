import Foundation

// MARK: - Data areas

/// The data areas the app is built around. Each source says per area how much it delivers.
enum DataCapability: String, Codable, CaseIterable, Hashable, Identifiable {
    case clubDirectory
    case teamDirectory
    case competitionDirectory
    case fixtures
    case results
    case setScores
    case standings
    case rosters
    case playerStatistics
    case teamStatistics
    case liveScores
    case news
    case beachTournaments

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clubDirectory: return "Vereine"
        case .teamDirectory: return "Mannschaften"
        case .competitionDirectory: return "Wettbewerbe"
        case .fixtures: return "Spielpläne"
        case .results: return "Ergebnisse"
        case .setScores: return "Satzergebnisse"
        case .standings: return "Tabellen"
        case .rosters: return "Kader"
        case .playerStatistics: return "Spielerstatistiken"
        case .teamStatistics: return "Teamstatistiken"
        case .liveScores: return "Live-Ergebnisse"
        case .news: return "News"
        case .beachTournaments: return "Beach-Turniere"
        }
    }
}

// MARK: - Terms of use

/// The legal state of a source. It decides what the app may do with it.
enum TermsStatus: String, Codable, Hashable {
    /// Reachable without login, but the terms of use for automatic access are not clarified.
    case unclarified
    /// A request for permission has been sent.
    case requested
    /// Permission in writing.
    case granted
    /// Only for contract partners.
    case partnerOnly
    /// The source refuses access (for example HTTP 401). The refusal is respected.
    case notAuthorised
    /// The data comes from the user, not from a third party.
    case ownEntry

    var title: String {
        switch self {
        case .unclarified: return "Nutzungsbedingungen nicht geklärt"
        case .requested: return "Freigabe angefragt"
        case .granted: return "Freigegeben"
        case .partnerOnly: return "Nur für Partner"
        case .notAuthorised: return "Nicht autorisiert"
        case .ownEntry: return "Eigene Eingabe"
        }
    }
}

// MARK: - Descriptors

struct SourceCapability: Hashable {
    let capability: DataCapability
    let availability: DataAvailability
    let note: String
}

/// Documents one data source: who runs it, how the app reaches it, what its terms are, what it delivers.
struct SourceDescriptor: Identifiable, Hashable {
    let id: String
    let name: String
    let operatorName: String
    let website: String?
    let accessMethod: String
    let terms: TermsStatus
    let termsNote: String
    let capabilities: [SourceCapability]

    func availability(of capability: DataCapability) -> DataAvailability {
        capabilities.first { $0.capability == capability }?.availability ?? .notIntegrated
    }

    func note(for capability: DataCapability) -> String? {
        capabilities.first { $0.capability == capability }?.note
    }
}

// MARK: - Catalog

/// All sources the app knows, including those that are not usable. Nothing here is a promise: an area is only listed
/// as available when the app really reads it. The rules from the project brief apply: no private tokens, no
/// undocumented endpoints, no invented data. A source without an approved interface is marked "Noch nicht integriert".
enum SourceCatalog {
    static let volleynet = SourceDescriptor(
        id: "volleynet",
        name: "ÖVV volleynet.at",
        operatorName: "Österreichischer Volleyball Verband (ÖVV)",
        website: "https://www.volleynet.at",
        accessMethod: "Öffentliche Webseiten, nur lesend (GET), ohne Login",
        terms: .unclarified,
        termsNote: "Die Seiten sind öffentlich erreichbar. Die Nutzungsbedingungen für den automatischen Abruf sind nicht geklärt, die Freigabe des ÖVV steht aus (Anfrage: docs/LIVE_DATA_ACCESS.md). Bis dahin nur für den eigenen Gebrauch.",
        capabilities: [
            SourceCapability(capability: .clubDirectory, availability: .directoryOnly,
                             note: "Vereine werden aus den Teamnamen der Wettbewerbe abgeleitet. Eine Vereinsliste führt der ÖVV dort nicht."),
            SourceCapability(capability: .teamDirectory, availability: .partial,
                             note: "Nur Teams der Wettbewerbe im Katalog (Saison 2026/27)."),
            SourceCapability(capability: .competitionDirectory, availability: .partial,
                             note: "Katalog der Saison 2026/27 aus der volleynet.at-Navigation. Tirol, Kärnten und Burgenland fehlen dort. Die Wettbewerbs-IDs wechseln jede Saison."),
            SourceCapability(capability: .fixtures, availability: .partial,
                             note: "Spielplan je Team. Die Seitenstruktur wurde am 5. Dezember bestätigt."),
            SourceCapability(capability: .results, availability: .partial,
                             note: "Letztes Ergebnis je gefolgtem Team. Die Auswertung der Spielseite ist nur teilweise an echten Seiten geprüft."),
            SourceCapability(capability: .setScores, availability: .partial,
                             note: "Satzergebnisse aus der Spielseite, mit derselben Einschränkung wie die Ergebnisse."),
            SourceCapability(capability: .standings, availability: .notIntegrated,
                             note: "Die Tabellenseiten wurden noch nicht ausgewertet. Dafür fehlen gespeicherte Seitenquelltexte."),
            SourceCapability(capability: .rosters, availability: .notIntegrated,
                             note: "Keine geprüfte und freigegebene Quelle für Kader."),
            SourceCapability(capability: .playerStatistics, availability: .notIntegrated,
                             note: "Keine geprüfte Quelle."),
            SourceCapability(capability: .teamStatistics, availability: .notIntegrated,
                             note: "Keine geprüfte Quelle."),
            SourceCapability(capability: .liveScores, availability: .notIntegrated,
                             note: "Der Live-Ticker ist nicht autorisiert (siehe unten). Ein Live-Stand wird nicht geraten."),
            SourceCapability(capability: .news, availability: .notIntegrated,
                             note: "Keine geprüfte Quelle."),
            SourceCapability(capability: .beachTournaments, availability: .notIntegrated,
                             note: "Keine geprüfte Quelle.")
        ]
    )

    static let volleynetLiveTicker = SourceDescriptor(
        id: "volleynet-live",
        name: "ÖVV Live-Ticker (api.volleynet.cc)",
        operatorName: "Österreichischer Volleyball Verband (ÖVV)",
        website: nil,
        accessMethod: "Schnittstelle der volleynet-Apps, verlangt Anmeldung",
        terms: .notAuthorised,
        termsNote: "Antwortet mit 401 (nicht autorisiert). Die App verwendet keine Zugangsdaten und keine Sitzungen aus anderen Apps und umgeht die Anmeldung nicht. Der Test in „Datenquelle prüfen“ fragt nur, ob eine Freigabe besteht.",
        capabilities: [
            SourceCapability(capability: .liveScores, availability: .notIntegrated,
                             note: "Nicht autorisiert. Erst mit einer Freigabe des ÖVV möglich.")
        ]
    )

    static let volleyStation = SourceDescriptor(
        id: "volleystation",
        name: "VolleyStation Live Scores",
        operatorName: "VolleyStation",
        website: "https://score.volleystation.com",
        accessMethod: "Partner-Zugang des Anbieters",
        terms: .partnerOnly,
        termsNote: "Live-Scores und einbettbare Widgets stehen Partnern von VolleyStation zur Verfügung. Eine öffentliche Schnittstelle ist nicht bekannt. Ein Partner-Zugang wurde nicht beantragt.",
        capabilities: [
            SourceCapability(capability: .liveScores, availability: .notIntegrated,
                             note: "Nur mit Partner-Zugang.")
        ]
    )

    static let beach = SourceDescriptor(
        id: "beach",
        name: "Beach-Volleyball (ÖVV Beach Tour, Junior Tour, Amateur Tour)",
        operatorName: "Österreichischer Volleyball Verband (ÖVV)",
        website: "https://www.volleynet.at",
        accessMethod: "Keine geprüfte Schnittstelle",
        terms: .unclarified,
        termsNote: "Der ÖVV führt Beach-Touren auf volleynet.at. Eine Schnittstelle oder Erlaubnis für den Abruf ist nicht geprüft.",
        capabilities: [
            SourceCapability(capability: .beachTournaments, availability: .notIntegrated,
                             note: "Noch nicht integriert. Für die Auswertung wird eine Turnierseite als gespeicherter Quelltext benötigt.")
        ]
    )

    static let regional = SourceDescriptor(
        id: "regional",
        name: "Landesverbände",
        operatorName: "Regionale Volleyballverbände",
        website: nil,
        accessMethod: "Keine geprüfte Schnittstelle",
        terms: .unclarified,
        termsNote: "Für Burgenland, Kärnten und Tirol gibt es in der ÖVV-Navigation keine Wettbewerbe. Eigene Quellen der Verbände sind nicht geprüft.",
        capabilities: [
            SourceCapability(capability: .competitionDirectory, availability: .notIntegrated,
                             note: "Noch nicht integriert.")
        ]
    )

    static let manual = SourceDescriptor(
        id: "manual",
        name: "Eigene Eingabe in der App",
        operatorName: "Du",
        website: nil,
        accessMethod: "Manuelle Live-Erfassung für ein Team",
        terms: .ownEntry,
        termsNote: "Der Spielstand wird von dir eingegeben. Es werden keine Daten Dritter verwendet.",
        capabilities: [
            SourceCapability(capability: .liveScores, availability: .partial,
                             note: "Nur das Spiel, das du selbst erfasst.")
        ]
    )

    static let all: [SourceDescriptor] = [volleynet, volleynetLiveTicker, volleyStation, beach, regional, manual]

    static func descriptor(id: String) -> SourceDescriptor? {
        all.first { $0.id == id }
    }

    /// The best availability any third-party source offers for an area. Data the user enters by hand
    /// (`TermsStatus.ownEntry`) only counts when `includingOwnEntry` is true, so "Live-Ergebnisse" does not look
    /// available just because one match can be scored by hand.
    static func availability(of capability: DataCapability, includingOwnEntry: Bool = false) -> DataAvailability {
        let relevant = all.filter { includingOwnEntry || $0.terms != .ownEntry }
        return DataAvailability.best(of: relevant.map { $0.availability(of: capability) })
    }

    /// The sources that actually deliver something for an area.
    static func sources(for capability: DataCapability) -> [SourceDescriptor] {
        all.filter { $0.availability(of: capability) != .notIntegrated }
    }

    /// Rules the catalog has to obey. Returns the violations; an empty list means all is well.
    /// A source the owner refuses or that is partner-only cannot deliver anything, and a source with unclear terms
    /// cannot be "vollständig".
    static func violations() -> [String] {
        var found: [String] = []
        var seen = Set<String>()
        for source in all {
            if !seen.insert(source.id).inserted {
                found.append("Quelle \(source.id) kommt doppelt vor")
            }
            for entry in source.capabilities {
                if (source.terms == .notAuthorised || source.terms == .partnerOnly), entry.availability != .notIntegrated {
                    found.append("\(source.id): \(entry.capability.rawValue) darf nicht verfügbar sein (\(source.terms.rawValue))")
                }
                if source.terms == .unclarified, entry.availability == .complete {
                    found.append("\(source.id): \(entry.capability.rawValue) darf bei ungeklärten Bedingungen nicht vollständig sein")
                }
                if entry.note.isEmpty {
                    found.append("\(source.id): \(entry.capability.rawValue) hat keine Erklärung")
                }
            }
        }
        return found
    }
}
