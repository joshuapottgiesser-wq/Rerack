//
//  RestTimerLiveActivity.swift
//
//  Widget-Erweiterung: So sieht der Pausentimer auf dem Sperrbildschirm und in der Dynamic Island aus.
//  Die Farben sind hier fest eingetragen, weil die Erweiterung `Theme` aus der App nicht kennt.
//

import SwiftUI
import WidgetKit
import ActivityKit

/// Pausentimer auf dem Sperrbildschirm und in der Dynamic Island.
struct RestTimerLiveActivity: Widget {
    private let ember = Color(red: 1.0, green: 0.416, blue: 0.180)   // #FF6A2E
    private let gold = Color(red: 1.0, green: 0.761, blue: 0.278)    // #FFC247
    private let violet = Color(red: 0.612, green: 0.533, blue: 1.0)  // #9C88FF

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestTimerAttributes.self) { context in
            lockScreen(context)
                .activityBackgroundTint(Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(LinearGradient(colors: [gold, ember], startPoint: .top, endPoint: .bottom))
                        Text(context.attributes.pauseLabel)
                            .font(.system(size: 15, weight: .heavy))
                    }
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timerText(context.state)
                        .font(.system(size: 28, weight: .heavy).width(.condensed))
                        .foregroundStyle(ember)
                        .frame(maxWidth: 90, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        progress(context.state)
                        HStack {
                            Text(context.attributes.exerciseName)
                                .font(.system(size: 13, weight: .bold))
                            Spacer()
                            Text(context.state.nextUp)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: "flame.fill")
                    .foregroundStyle(ember)
            } compactTrailing: {
                timerText(context.state)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(ember)
                    .frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(ember)
            }
            .keylineTint(ember)
        }
    }

    // MARK: Sperrbildschirm

    private func lockScreen(_ context: ActivityViewContext<RestTimerAttributes>) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(ember.opacity(0.22))
                Image(systemName: "flame.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(LinearGradient(colors: [gold, ember], startPoint: .top, endPoint: .bottom))
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(context.attributes.pauseLabel) · \(context.attributes.exerciseName)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.85))
                        .lineLimit(1)
                    Spacer()
                    timerText(context.state)
                        .font(.system(size: 30, weight: .heavy).width(.condensed))
                        .foregroundStyle(.white)
                        .frame(maxWidth: 100, alignment: .trailing)
                }
                progress(context.state)
                Text(context.state.nextUp)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.7))
                    .lineLimit(1)
            }
        }
        .padding(16)
    }

    // MARK: Bausteine

    private func timerText(_ state: RestTimerAttributes.ContentState) -> some View {
        Text(timerInterval: state.startDate...max(state.startDate, state.endDate), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }

    private func progress(_ state: RestTimerAttributes.ContentState) -> some View {
        ProgressView(timerInterval: state.startDate...max(state.startDate, state.endDate), countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.linear)
        .tint(violet)
    }
}
