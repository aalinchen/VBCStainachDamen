import SwiftUI

// MARK: - Data areas (icons and plain-language descriptions)

extension DataCapability {
    var symbol: String {
        switch self {
        case .clubDirectory: return "building.2.fill"
        case .teamDirectory: return "person.3.fill"
        case .competitionDirectory: return "trophy.fill"
        case .fixtures: return "calendar"
        case .results: return "sportscourt.fill"
        case .setScores: return "number.square.fill"
        case .standings: return "list.number"
        case .rosters: return "person.2.fill"
        case .playerStatistics: return "chart.bar.xaxis"
        case .teamStatistics: return "chart.bar.fill"
        case .liveScores: return "dot.radiowaves.left.and.right"
        case .news: return "newspaper.fill"
        case .beachTournaments: return "sun.max.fill"
        }
    }

    /// What the area would show once a source delivers it.
    var summary: String {
        switch self {
        case .clubDirectory: return "Vereine mit Bundesland und Mannschaften."
        case .teamDirectory: return "Mannschaften mit Liga und Spielplan."
        case .competitionDirectory: return "Ligen, Cups und Nachwuchsbewerbe einer Saison."
        case .fixtures: return "Kommende Spiele mit Zeit und Ort."
        case .results: return "Endergebnisse gespielter Spiele."
        case .setScores: return "Punktestände der einzelnen Sätze."
        case .standings: return "Tabellen der Ligen mit Punkten und Satzverhältnis."
        case .rosters: return "Kader der Mannschaften mit Spielerinnen und Spielern."
        case .playerStatistics: return "Statistiken einzelner Spielerinnen und Spieler."
        case .teamStatistics: return "Statistiken von Mannschaften und Spielen."
        case .liveScores: return "Laufende Spiele mit Satz- und Punktestand."
        case .news: return "Meldungen von Verbänden und Vereinen."
        case .beachTournaments: return "Beach-Turniere und Touren mit Teilnehmenden."
        }
    }
}

// MARK: - One data area

/// Explains one data area: what it is, how much of it the app can read and from which source. For areas without a
/// source this is the honest "Noch nicht integriert" page.
struct DataAreaView: View {
    let capability: DataCapability
    @Environment(\.palette) private var palette

    private var availability: DataAvailability {
        SourceCatalog.availability(of: capability)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                sourcesSection
                if availability == .notIntegrated { missingSection }
            }
            .padding()
        }
        .background(ThemedBackground())
        .navigationTitle(capability.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(palette.primary.opacity(0.18)).frame(width: 52, height: 52)
                    Image(systemName: capability.symbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(palette.primary)
                }
                Text(capability.title)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                Spacer(minLength: 0)
            }
            AvailabilityBadge(availability: availability)
            Text(capability.summary)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCard(cornerRadius: 26)
    }

    private var sourcesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "QUELLEN")
            ForEach(SourceCatalog.all.filter { $0.terms != .ownEntry || $0.availability(of: capability) != .notIntegrated }) { source in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(source.name).font(.subheadline.weight(.bold))
                        Spacer(minLength: 8)
                    }
                    AvailabilityBadge(availability: source.availability(of: capability))
                    Text(source.note(for: capability) ?? "Keine Angabe.")
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .glassCard(cornerRadius: 20)
            }
        }
    }

    private var missingSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "WARUM FEHLT DAS?")
            Text("Für diesen Bereich ist keine geprüfte und freigegebene Quelle angebunden. VolleyPulse zeigt hier nichts Erfundenes und verwendet keine Zugangsdaten oder Schnittstellen, die nicht dafür vorgesehen sind. Sobald eine offizielle Schnittstelle oder eine schriftliche Freigabe vorliegt, kann der Bereich ergänzt werden.")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 22)
    }
}

// MARK: - Strip on the "Entdecken" tab

/// Horizontal strip with the areas the app is built around (players, tables, statistics, news, beach, live).
/// Each tile opens the page of its area, which says what is available and what is not.
struct DiscoverAreasSection: View {
    @Environment(\.palette) private var palette

    private let areas: [DataCapability] = [
        .rosters, .standings, .teamStatistics, .liveScores, .news, .beachTournaments
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "BEREICHE")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(areas) { area in
                        NavigationLink {
                            DataAreaView(capability: area)
                        } label: {
                            tile(area)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    private func tile(_ area: DataCapability) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Circle().fill(palette.primary.opacity(0.18)).frame(width: 38, height: 38)
                Image(systemName: area.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(palette.primary)
            }
            Text(area.title).font(.subheadline.weight(.bold)).lineLimit(1)
            Text(SourceCatalog.availability(of: area).title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(SourceCatalog.availability(of: area).tint(palette))
                .lineLimit(2)
        }
        .padding(14)
        .frame(width: 150, height: 120, alignment: .topLeading)
        .glassCard(cornerRadius: 22)
    }
}
