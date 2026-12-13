import SwiftUI

// MARK: - Availability (labels and colours for the four data states)

extension DataAvailability {
    /// System colours, so the meaning of a state is the same in every theme.
    func tint(_ palette: ThemePalette) -> Color {
        switch self {
        case .complete: return .green
        case .partial: return .orange
        case .directoryOnly: return .blue
        case .notIntegrated: return palette.textSecondary
        }
    }

    var symbol: String {
        switch self {
        case .complete: return "checkmark.circle.fill"
        case .partial: return "circle.lefthalf.filled"
        case .directoryOnly: return "list.bullet.rectangle"
        case .notIntegrated: return "hourglass"
        }
    }
}

extension CompetitionCategory {
    var symbol: String {
        switch self {
        case .league: return "list.number"
        case .cup: return "trophy.fill"
        case .youth: return "person.2.fill"
        case .beach: return "sun.max.fill"
        case .tournament: return "flag.checkered"
        case .other: return "square.grid.2x2.fill"
        }
    }
}

/// Small pill with the state of a data area ("Vollständig verfügbar", "Teilweise verfügbar", ...).
struct AvailabilityBadge: View {
    let availability: DataAvailability
    @Environment(\.palette) private var palette

    var body: some View {
        let tint = availability.tint(palette)
        HStack(spacing: 5) {
            Image(systemName: availability.symbol)
            Text(availability.title)
        }
        .font(.caption2.weight(.bold))
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(tint.opacity(0.18), in: Capsule())
        .foregroundStyle(tint)
        .accessibilityElement(children: .combine)
    }
}

/// A data area without data: says that it is not available and why. Nothing is invented to fill the space.
struct UnavailableCard: View {
    let title: String
    let symbol: String
    let reason: String
    var availability: DataAvailability = .notIntegrated
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(palette.primary)
                Text(title).font(.headline)
                Spacer(minLength: 8)
            }
            AvailabilityBadge(availability: availability)
            Text(reason)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 22)
    }
}

extension UnavailableCard {
    /// Takes state and reason from the source catalogue.
    init(capability: DataCapability, title: String, symbol: String) {
        self.init(title: title, symbol: symbol,
                  reason: SourceCatalog.volleynet.note(for: capability) ?? "Keine geprüfte Quelle.",
                  availability: SourceCatalog.availability(of: capability))
    }
}

/// Rounded filter chip (same look as the chips of the team search).
struct FilterChip: View {
    let title: String
    var symbol: String? = nil
    var selected: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol) }
            Text(title)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(selected ? palette.primary : palette.card.opacity(0.6), in: Capsule())
        .overlay(Capsule().strokeBorder(palette.border.opacity(selected ? 0 : 0.8), lineWidth: 0.5))
        .foregroundStyle(selected ? palette.onPrimary : palette.text)
    }
}

/// "Quelle: ... · Stand ..." line under a block of data.
struct ProvenanceFooter: View {
    let source: String
    var updated: Date? = nil
    var note: String? = nil
    @Environment(\.palette) private var palette

    private var line: String {
        guard let updated else { return "Quelle: " + source + " · noch nicht abgerufen" }
        return "Quelle: " + source + " · Stand " + updated.formatted(.dateTime.day().month(.defaultDigits).hour().minute())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(line)
            if let note { Text(note) }
        }
        .font(.caption2)
        .foregroundStyle(palette.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Compact list of data areas, each with its state. A tap opens the page of the area with the reasons.
struct DataAreaList: View {
    let capabilities: [DataCapability]
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            ForEach(capabilities) { capability in
                NavigationLink {
                    DataAreaView(capability: capability)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: capability.symbol)
                            .frame(width: 24)
                            .foregroundStyle(palette.primary)
                        Text(capability.title).font(.subheadline.weight(.semibold))
                        Spacer(minLength: 8)
                        AvailabilityBadge(availability: SourceCatalog.availability(of: capability))
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)
                }
                .buttonStyle(.plain)
                if capability != capabilities.last {
                    Divider().overlay(palette.border.opacity(0.5))
                }
            }
        }
        .glassCard(cornerRadius: 22)
    }
}
