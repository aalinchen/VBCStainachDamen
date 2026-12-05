import ActivityKit
import SwiftUI
import WidgetKit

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
            .activityBackgroundTint(nil) // system default (Liquid Glass on iOS 26)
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
        FavoriteTeamsWidget()
        TeamLockScreenWidget()
        VBCStainachLiveActivity()
    }
}
