import ActivityKit
import SwiftUI
import WidgetKit

// MARK: - Live Activity

/// Lock Screen presentation. The system draws the card container; the only supported lever is
/// activityBackgroundTint. `nil` renders solid black on current iOS versions (the cause of the black card), so the
/// tint is `.clear`: the wallpaper shows through and iOS applies its own treatment. Content uses adaptive foreground
/// styles so it stays readable on light and dark wallpapers.
struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<MatchActivityAttributes>
    @Environment(\.colorScheme) private var scheme

    private var palette: ThemePalette { ThemeCatalog.palette(ThemeStore.load().themeID, dark: scheme == .dark) }
    private var state: MatchActivityAttributes.ContentState { context.state }
    private var ownName: String { context.attributes.teamName ?? "VBC Stainach" }
    private var status: String { state.status ?? (state.isLive ? "live" : "upcoming") }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("VOLLEYPULSE")
                    .font(.caption2.weight(.bold)).tracking(1.2)
                    .foregroundStyle(.secondary)
                Spacer()
                statusLabel
            }
            HStack(alignment: .center, spacing: 8) {
                teamColumn(name: ownName, sets: state.vbcSets, accent: palette.primary, alignment: .leading)
                Spacer(minLength: 4)
                centre
                Spacer(minLength: 4)
                teamColumn(name: context.attributes.opponent, sets: state.opponentSets,
                           accent: palette.secondary, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        // Very light top highlight for depth; fully translucent, no card or border.
        .background {
            LinearGradient(colors: [Color.white.opacity(0.10), Color.clear], startPoint: .top, endPoint: .center)
        }
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch status {
        case "live":
            HStack(spacing: 5) {
                Circle().fill(Color.green).frame(width: 6, height: 6)
                Text("LIVE · Satz \(state.currentSet)")
            }
            .font(.caption2.weight(.bold))
        case "finished":
            Text("BEENDET").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
        default:
            Text("DEMNÄCHST").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
        }
    }

    private func teamColumn(name: String, sets: Int, accent: Color, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            HStack(spacing: 6) {
                if alignment == .leading { Capsule().fill(accent).frame(width: 3, height: 14) }
                Text(name).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                if alignment == .trailing { Capsule().fill(accent).frame(width: 3, height: 14) }
            }
            Text("\(sets)")
                .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(status == "upcoming" ? Color.secondary : Color.primary)
        }
    }

    @ViewBuilder
    private var centre: some View {
        VStack(spacing: 3) {
            switch status {
            case "live":
                Text("\(state.vbcPoints) : \(state.opponentPoints)")
                    .font(.title3.weight(.semibold).monospacedDigit())
                Text("Satz \(state.currentSet)").font(.caption2).foregroundStyle(.secondary)
            case "finished":
                Text("Endstand").font(.caption2).foregroundStyle(.secondary)
            default:
                Text(context.attributes.matchDate.formatted(.dateTime.day().month(.abbreviated)))
                    .font(.subheadline.weight(.semibold))
                Text(context.attributes.matchDate.formatted(.dateTime.hour().minute()))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let sets = state.completedSets, !sets.isEmpty {
                Text(sets.map { "\($0.first ?? 0):\($0.last ?? 0)" }.joined(separator: " · "))
                    .font(.system(size: 10).monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
}

struct VBCStainachLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MatchActivityAttributes.self) { context in
            LockScreenLiveActivityView(context: context)
                .activityBackgroundTint(Color.clear)
                .activitySystemActionForegroundColor(Color.primary)
        } dynamicIsland: { context in
            let accent = ThemeCatalog.palette(ThemeStore.load().themeID, dark: true).primary
            let own = context.attributes.teamName ?? "VBC Stainach"
            let ownInitials = Team(id: "", name: own, league: "", volleynetTeamID: nil).initials
            let oppInitials = Team(id: "", name: context.attributes.opponent, league: "", volleynetTeamID: nil).initials
            let status = context.state.status ?? (context.state.isLive ? "live" : "upcoming")

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(own).font(.caption.weight(.semibold)).lineLimit(1)
                        Text("\(context.state.vbcSets)")
                            .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(accent)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.attributes.opponent).font(.caption.weight(.semibold)).lineLimit(1)
                        Text("\(context.state.opponentSets)")
                            .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(status == "live" ? "LIVE · Satz \(context.state.currentSet)" : (status == "finished" ? "BEENDET" : "DEMNÄCHST"))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(status == "live" ? Color.green : Color.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 3) {
                    HStack {
                        if status == "upcoming" {
                            Text(context.attributes.matchDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                        } else {
                            Text("Punkte \(context.state.vbcPoints) : \(context.state.opponentPoints)").monospacedDigit()
                            Spacer()
                            if let sets = context.state.completedSets, !sets.isEmpty {
                                Text(sets.map { "\($0.first ?? 0):\($0.last ?? 0)" }.joined(separator: " · ")).monospacedDigit()
                            }
                        }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    if let place = [context.attributes.venue, context.attributes.competition]
                        .compactMap({ $0 }).filter({ !$0.isEmpty }).joined(separator: " · ") as String?, !place.isEmpty {
                        Text(place).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    }
                }
            } compactLeading: {
                HStack(spacing: 3) {
                    Text(ownInitials).font(.caption2.weight(.bold)).foregroundStyle(accent)
                    Text("\(context.state.vbcSets)").font(.caption.weight(.bold).monospacedDigit())
                }
            } compactTrailing: {
                HStack(spacing: 3) {
                    Text("\(context.state.opponentSets)").font(.caption.weight(.bold).monospacedDigit())
                    Text(oppInitials).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                }
            } minimal: {
                Image(systemName: "volleyball.fill").foregroundStyle(accent)
            }
            .keylineTint(accent)
        }
    }
}

@main
struct VBCStainachWidgetBundle: WidgetBundle {
    var body: some Widget {
        FavoriteTeamsWidget()
        SimpleTeamsWidget()
        TeamLockScreenWidget()
        VBCStainachLiveActivity()
    }
}
