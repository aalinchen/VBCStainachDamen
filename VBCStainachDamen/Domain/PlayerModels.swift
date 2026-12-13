import Foundation

// MARK: - Positions

enum PlayerPosition: String, Codable, CaseIterable, Hashable {
    case setter, outsideHitter, oppositeHitter, middleBlocker, libero, universal

    var title: String {
        switch self {
        case .setter: return "Zuspiel"
        case .outsideHitter: return "Außenangriff"
        case .oppositeHitter: return "Diagonalangriff"
        case .middleBlocker: return "Mittelblock"
        case .libero: return "Libero"
        case .universal: return "Universalspieler"
        }
    }
}

// MARK: - Personal data

/// What the source says about publishing a person's data. Without a clear statement nothing about a person is stored.
enum PublicationBasis: String, Codable, Hashable {
    /// The association or the club allowed the use of the data in writing.
    case explicitPermission
    /// The organiser shows the data openly on its public pages. The terms of use for apps are not clarified.
    case publishedByOrganiser
    /// Nothing is known.
    case unknown
}

enum AgeGroup: String, Codable, CaseIterable, Hashable {
    case adult, youth, unknown

    /// Youth competitions ("U20 weiblich", "Jugend") are treated as minors. When the text says nothing,
    /// the age group is unknown and the stricter rules apply.
    static func detect(in text: String) -> AgeGroup {
        let lower = text.lowercased()
        if text.range(of: "\\bU\\d{2}\\b", options: .regularExpression) != nil
            || lower.contains("jugend") || lower.contains("nachwuchs") || lower.contains("junior") { return .youth }
        if lower.contains("damen") || lower.contains("herren") || lower.contains("women") || lower.contains(" men") { return .adult }
        return .unknown
    }
}

enum PersonField: String, Codable, CaseIterable, Hashable {
    case displayName, jerseyNumber, position, statistics, photo, birthDate
}

/// The gate for everything about persons. Photos and birth dates are never allowed. Minors and unknown age groups
/// get name and jersey number at most, and only when the source publishes them.
enum PersonDataPolicy {
    static func allowedFields(basis: PublicationBasis, ageGroup: AgeGroup) -> Set<PersonField> {
        switch basis {
        case .unknown:
            return []
        case .publishedByOrganiser, .explicitPermission:
            if ageGroup == .adult {
                var fields: Set<PersonField> = [.displayName, .jerseyNumber, .position]
                if basis == .explicitPermission { fields.insert(.statistics) }
                return fields
            }
            return [.displayName, .jerseyNumber]
        }
    }

    static func isAllowed(_ field: PersonField, basis: PublicationBasis, ageGroup: AgeGroup) -> Bool {
        allowedFields(basis: basis, ageGroup: ageGroup).contains(field)
    }
}

// MARK: - Player, roster

/// A player. Nothing creates players yet: no source for rosters is approved (see `SourceCatalog`).
struct Player: Codable, Hashable, Identifiable {
    var id: String
    var displayName: String
    var jerseyNumber: Int?
    var position: PlayerPosition?
    var publication: PublicationBasis
    var ageGroup: AgeGroup
    var provenance: Provenance
}

/// A player in the roster of a team in one season.
struct RosterEntry: Codable, Hashable, Identifiable {
    var teamID: String
    var seasonID: String
    var playerID: String
    var jerseyNumber: Int?
    var provenance: Provenance

    var id: String { teamID + "|" + seasonID + "|" + playerID }
}
