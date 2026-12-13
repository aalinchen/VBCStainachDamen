import SwiftUI

/// "Datenquellen & Rechte": which sources the app knows, what their terms of use are and what each delivers.
/// Everything here comes from `SourceCatalog`, so this page and the rest of the app cannot disagree.
struct SourcesView: View {
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                rules
                sourcesSection
                areasSection
                NavigationLink {
                    DataSourceView()
                } label: {
                    toolRow("Abruf prüfen", symbol: "stethoscope")
                }
                .buttonStyle(.plain)
                NavigationLink {
                    PageStructureView()
                } label: {
                    toolRow("Seitenaufbau prüfen", symbol: "doc.text.magnifyingglass")
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .background(ThemedBackground())
        .navigationTitle("Datenquellen & Rechte")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }

    private func toolRow(_ title: String, symbol: String) -> some View {
        HStack {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold))
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.bold))
        }
        .padding(14)
        .glassCard(cornerRadius: 18)
    }

    // Rules -------------------------------------------------------------------------

    private let ruleLines: [String] = [
        "Keine privaten Zugangsdaten und keine Sitzungen aus fremden Apps.",
        "Keine nicht dokumentierten Schnittstellen. Eine Anmeldung, die eine Quelle verlangt, wird nicht umgangen.",
        "Keine personenbezogenen Daten ohne Berechtigung. Bei Minderjährigen höchstens Name und Trikotnummer, und nur wenn die Quelle sie ausdrücklich veröffentlicht.",
        "Keine erfundenen Spieler, Mannschaften, Ergebnisse oder Statistiken.",
        "Fehlt eine offizielle Schnittstelle, steht der Bereich als „Noch nicht integriert“ da."
    ]

    private var rules: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "REGELN DER APP")
            VStack(alignment: .leading, spacing: 10) {
                ForEach(ruleLines, id: \.self) { line in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundStyle(palette.primary)
                            .padding(.top, 2)
                        Text(line)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .glassCard(cornerRadius: 22)
        }
    }

    // Sources -----------------------------------------------------------------------

    private var sourcesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "QUELLEN")
            ForEach(SourceCatalog.all) { source in
                sourceCard(source)
            }
        }
    }

    private func termsTint(_ terms: TermsStatus) -> Color {
        switch terms {
        case .granted: return .green
        case .unclarified: return .orange
        case .requested: return .blue
        case .ownEntry: return .blue
        case .partnerOnly, .notAuthorised: return .red
        }
    }

    private func sourceCard(_ source: SourceDescriptor) -> some View {
        let tint = termsTint(source.terms)
        let delivered = source.capabilities.filter { $0.availability != .notIntegrated }
        let missing = source.capabilities.filter { $0.availability == .notIntegrated }
        return VStack(alignment: .leading, spacing: 10) {
            Text(source.name).font(.headline)
            Text(source.operatorName).font(.caption).foregroundStyle(palette.textSecondary)
            Text(source.terms.title)
                .font(.caption2.weight(.bold))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(tint.opacity(0.18), in: Capsule())
                .foregroundStyle(tint)
            Text(source.termsNote)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Zugriff: " + source.accessMethod)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !delivered.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(delivered, id: \.capability) { entry in
                        HStack(spacing: 8) {
                            Text(entry.capability.title).font(.caption.weight(.semibold))
                            Spacer(minLength: 8)
                            AvailabilityBadge(availability: entry.availability)
                        }
                    }
                }
            }
            if !missing.isEmpty {
                Text("Noch nicht integriert: " + missing.map { $0.capability.title }.joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    // Areas -------------------------------------------------------------------------

    private var areasSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "BEREICHE")
            DataAreaList(capabilities: DataCapability.allCases)
        }
    }
}
