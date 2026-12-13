import Foundation

// MARK: - Provider layer
//
// `DataProviders` (DataProvider.swift) holds the providers that really deliver data. It stays as it is, because the
// widget extension compiles it too. This file adds what the app side needs on top of it: providers that are known but
// cannot be used yet, and a registry that describes all of them next to the source catalogue.
//
// Names of the project brief: VolleynetProvider (exists), ÖVVProvider (the ÖVV publishes its data on volleynet.at, so it
// is the same provider), VolleyStationProvider, BeachVolleyballProvider, RegionalAssociationProvider.

enum ProviderError: LocalizedError {
    /// The source has no approved interface. `reason` says why.
    case notIntegrated(reason: String)

    var errorDescription: String? {
        switch self {
        case .notIntegrated(let reason):
            return "Noch nicht integriert. " + reason
        }
    }
}

/// A provider without an approved interface. Every request answers "Noch nicht integriert" with the reason from the
/// source catalogue. Such a provider never contacts a server and never uses credentials.
protocol UnavailableProvider: VolleyballDataProvider {
    var source: SourceDescriptor { get }
}

extension UnavailableProvider {
    var id: String { source.id }
    var displayName: String { source.name }
    var verifiedLiveScores: Bool { false }

    func upcomingMatches(for team: Team) async throws -> [TeamMatch] {
        throw ProviderError.notIntegrated(reason: source.termsNote)
    }

    func match(id: String, team: Team) async throws -> TeamMatch? {
        throw ProviderError.notIntegrated(reason: source.termsNote)
    }

    func lastMatchID(for team: Team) async throws -> String? {
        throw ProviderError.notIntegrated(reason: source.termsNote)
    }

    func teams(in competition: Competition) async throws -> [Team] {
        throw ProviderError.notIntegrated(reason: source.termsNote)
    }
}

/// VolleyStation (live scores and widgets for partners). Not integrated: access is for contract partners only.
struct VolleyStationProvider: UnavailableProvider {
    var source: SourceDescriptor { SourceCatalog.volleyStation }
}

/// Beach volleyball tours and tournaments. Not integrated: no interface or permission has been checked.
struct BeachVolleyballProvider: UnavailableProvider {
    var source: SourceDescriptor { SourceCatalog.beach }
}

/// Regional associations without their own source (Burgenland, Kärnten, Tirol). Not integrated.
struct RegionalAssociationProvider: UnavailableProvider {
    var source: SourceDescriptor { SourceCatalog.regional }
}

// MARK: - Registry

/// Describes every provider of the project, usable or not, together with its source.
struct ProviderStatus: Identifiable {
    let providerID: String
    let displayName: String
    let source: SourceDescriptor
    /// The provider is in `DataProviders.all`, so the app really reads data through it.
    let isActive: Bool

    var id: String { providerID }

    /// The best availability this provider offers in any area.
    var availability: DataAvailability {
        isActive ? DataAvailability.best(of: source.capabilities.map { $0.availability }) : .notIntegrated
    }
}

enum ProviderRegistry {
    static var all: [ProviderStatus] {
        var list: [ProviderStatus] = []
        for provider in DataProviders.all {
            if let source = SourceCatalog.descriptor(id: provider.id) {
                list.append(ProviderStatus(providerID: provider.id, displayName: provider.displayName, source: source, isActive: true))
            }
        }
        let unavailable: [UnavailableProvider] = [VolleyStationProvider(), BeachVolleyballProvider(), RegionalAssociationProvider()]
        for provider in unavailable {
            list.append(ProviderStatus(providerID: provider.id, displayName: provider.displayName, source: provider.source, isActive: false))
        }
        return list
    }

    /// The provider for an ID: a usable one, or a provider that answers "Noch nicht integriert". nil for unknown IDs,
    /// so a team of an unknown source is never silently read through volleynet.
    static func provider(id: String) -> VolleyballDataProvider? {
        if let active = DataProviders.all.first(where: { $0.id == id }) { return active }
        switch id {
        case SourceCatalog.volleyStation.id: return VolleyStationProvider()
        case SourceCatalog.beach.id: return BeachVolleyballProvider()
        case SourceCatalog.regional.id: return RegionalAssociationProvider()
        default: return nil
        }
    }
}
