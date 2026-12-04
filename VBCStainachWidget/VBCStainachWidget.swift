import ActivityKit
import SwiftUI
import WidgetKit

private let widgetPink = Color(red: 0.96, green: 0.78, blue: 0.86)
private let widgetLavender = Color(red: 0.84, green: 0.81, blue: 0.94)

struct MatchEntry: TimelineEntry {
    let date: Date
    let match: VolleyballMatch
}

struct MatchProvider: TimelineProvider {
    func placeholder(in context: Context) -> MatchEntry {
        MatchEntry(date: .now, match: .nextMatch)
    }

    func getSnapshot(in context: Context, completion: @escaping (MatchEntry) -> Void) {
        completion(MatchEntry(date: .now, match: MatchStorage.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MatchEntry>) -> Void) {
        let entry = MatchEntry(date: .now, match: MatchStorage.load())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 60, to: .now) ?? .now.addingTimeInterval(3_600)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct NextMatchWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MatchEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            VStack(spacing: 2) {
                Image(systemName: "volleyball.fill")
                    .font(.system(size: 13, weight: .semibold))
                Text(entry.match.date, style: .date)
                    .font(.system(size: 9, weight: .bold))
                    .lineLimit(1)
            }
            .widgetAccentable()

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("VBC STAINACH DAMEN")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.4)
                Text("vs. \(entry.match.opponent)")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(entry.match.date, style: .date)
                    Text("·")
                    Text(entry.match.date, style: .time)
                }
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            }

        case .accessoryInline:
            Label {
                Text("VBC · vs. \(entry.match.opponent) · \(entry.match.date, style: .date)")
            } icon: {
                Image(systemName: "volleyball.fill")
            }

        case .systemSmall:
            VStack(alignment: .leading, spacing: 7) {
                Label("NEXT MATCH", systemImage: "volleyball.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text("VBC Stainach")
                    .font(.system(size: 14, weight: .bold))
                    .lineLimit(1)
                Text("vs. \(entry.match.opponent)")
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(2)
                Spacer(minLength: 0)
                Text(entry.match.date, style: .date)
                    .font(.system(size: 11, weight: .semibold))
                Text(entry.match.date, style: .time)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Text(entry.match.date, style: .relative)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.pink)
                    .lineLimit(1)
            }
            .padding(4)
            .containerBackground(for: .widget) { widgetPink.opacity(0.62) }

        case .systemLarge:
            VStack(alignment: .leading, spacing: 14) {
                widgetHeader
                Spacer(minLength: 4)
                teamVersusLayout
                Divider().overlay(.white.opacity(0.8))
                matchDetails
                Spacer(minLength: 2)
                scorePreview
            }
            .padding(8)
            .containerBackground(for: .widget) {
                LinearGradient(colors: [widgetPink.opacity(0.72), widgetLavender.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }

        default: // systemMedium
            VStack(alignment: .leading, spacing: 10) {
                widgetHeader
                Spacer(minLength: 0)
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("VBC Stainach")
                            .font(.headline.weight(.bold))
                        Text("vs. \(entry.match.opponent)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(entry.match.date, style: .date)
                            .font(.subheadline.weight(.semibold))
                        Text(entry.match.date, style: .time)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(entry.match.date, style: .relative)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.pink)
                    }
                }
                matchDetails
            }
            .padding(4)
            .containerBackground(for: .widget) {
                LinearGradient(colors: [widgetPink.opacity(0.72), widgetLavender.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }

    private var widgetHeader: some View {
        HStack {
            Label("VBC STAINACH DAMEN", systemImage: "volleyball.fill")
                .font(.caption.weight(.bold))
                .lineLimit(1)
            Spacer()
            Text(entry.match.isLive ? "LIVE" : "NEXT")
                .font(.system(size: 9, weight: .bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(entry.match.isLive ? Color.green.opacity(0.18) : .white.opacity(0.65), in: Capsule())
        }
    }

    private var teamVersusLayout: some View {
        HStack(alignment: .center) {
            teamBadge(name: "VBC Stainach", isVBC: true)
            Spacer()
            Text("VS")
                .font(.title2.bold())
                .foregroundStyle(.secondary)
            Spacer()
            teamBadge(name: entry.match.opponent, isVBC: false)
        }
    }

    private func teamBadge(name: String, isVBC: Bool) -> some View {
        VStack(spacing: 7) {
            Image(systemName: "volleyball.fill")
                .font(.title2)
                .foregroundStyle(isVBC ? Color.pink : Color.purple.opacity(0.75))
                .frame(width: 42, height: 42)
                .background(.white.opacity(0.62), in: Circle())
            Text(name)
                .font(.caption.weight(.bold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: 105)
    }

    private var matchDetails: some View {
        HStack(spacing: 7) {
            Label(entry.match.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), systemImage: "calendar")
            Spacer(minLength: 4)
            Label(entry.match.date.formatted(.dateTime.hour().minute()), systemImage: "clock")
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.secondary)
    }

    private var scorePreview: some View {
        HStack {
            Text(entry.match.isLive ? "LIVE SCORE" : "MATCH")
                .font(.caption.weight(.bold))
            Spacer()
            Text("\(entry.match.vbcSets) : \(entry.match.opponentSets)")
                .font(.title3.bold().monospacedDigit())
            Text("· \(entry.match.vbcPoints):\(entry.match.opponentPoints)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

struct VBCStainachWidget: Widget {
    let kind = "VBCStainachWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MatchProvider()) { entry in
            NextMatchWidgetView(entry: entry)
        }
        .configurationDisplayName("VBC Stainach Damen")
        .description("Nächstes Spiel und Spielstand der VBC Stainach Damen.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

struct VBCStainachLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MatchActivityAttributes.self) { context in
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("VBC STAINACH DAMEN")
                        .font(.caption.weight(.bold))
                    Text("vs. \(context.attributes.opponent)")
                        .font(.subheadline)
                        .lineLimit(1)
                    Text(context.state.isLive ? "LIVE · Satz \(context.state.currentSet)" : "Match")
                        .font(.caption2)
                        .foregroundStyle(context.state.isLive ? .green : .secondary)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(context.state.vbcSets) : \(context.state.opponentSets)")
                        .font(.title2.bold().monospacedDigit())
                    Text("\(context.state.vbcPoints) : \(context.state.opponentPoints)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
            .activityBackgroundTint(widgetPink.opacity(0.75))
            .activitySystemActionForegroundColor(.black)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("VBC")
                            .font(.caption.bold())
                        Text("\(context.state.vbcSets)")
                            .font(.title2.bold().monospacedDigit())
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(context.attributes.opponent)
                            .font(.caption)
                            .lineLimit(1)
                        Text("\(context.state.opponentSets)")
                            .font(.title2.bold().monospacedDigit())
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.isLive ? "LIVE · Satz \(context.state.currentSet)" : "Nächstes Spiel")
                        Spacer()
                        Text("\(context.state.vbcPoints) : \(context.state.opponentPoints)")
                            .monospacedDigit()
                    }
                    .font(.caption.weight(.semibold))
                }
            } compactLeading: {
                Text("VB \(context.state.vbcSets)")
                    .font(.caption2.bold())
            } compactTrailing: {
                Text("\(context.state.opponentSets)")
                    .font(.caption2.bold())
            } minimal: {
                Image(systemName: "volleyball.fill")
            }
        }
    }
}

@main
struct VBCStainachWidgetBundle: WidgetBundle {
    var body: some Widget {
        VBCStainachWidget()
        FavoriteTeamsWidget()
        TeamLockScreenWidget()
        VBCStainachLiveActivity()
    }
}
