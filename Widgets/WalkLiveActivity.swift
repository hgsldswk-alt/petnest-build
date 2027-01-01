import ActivityKit
import AppIntents
import Foundation
import SwiftUI
import WidgetKit

private typealias WalkContext = ActivityViewContext<WalkAttributes>

struct WalkLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WalkAttributes.self) { context in
            WalkCard(walk: context.attributes.walk, state: context.state,
                     complete: complete(context), meal: MealButton(context: context))
                .activityBackgroundTint(Color.nestPaper)
                .activitySystemActionForegroundColor(Color.nestInk)
                .widgetURL(NestStore.homeURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 5) {
                        Kitten(happy: context.state.mood >= 80, stage: context.state.stage ?? .baby)
                            .frame(width: 35, height: 35)
                        Text(complete(context) ? String(localized: "回家了") :
                                String(localized: "\(context.state.displayName)散步"))
                            .foregroundStyle(Color.nestPaper)
                            .lineLimit(1).minimumScaleFactor(0.65)
                    }
                    .font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RemainingTime(walk: context.attributes.walk, complete: complete(context))
                        .font(.title3.bold()).foregroundStyle(Color.nestApricot)
                        .frame(maxWidth: 85)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) {
                        WalkStats(state: context.state)
                            .foregroundStyle(Color.nestPaper)
                        Spacer(minLength: 4)
                        if !complete(context) { MealButton(context: context) }
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Kitten(happy: context.state.mood >= 80, tiny: true)
                    .frame(width: 23, height: 23)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: context.state.displayName))
            } compactTrailing: {
                RemainingTime(walk: context.attributes.walk, complete: complete(context))
                    .font(.caption.bold()).foregroundStyle(Color.nestApricot)
                    .frame(width: 44)
            } minimal: {
                if complete(context) {
                    Image(systemName: "house.fill")
                        .foregroundStyle(Color.nestApricot)
                        .accessibilityLabel("散步结束")
                } else {
                    Kitten(tiny: true).frame(width: 22, height: 22)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(context.state.displayName)散步中")
                }
            }
            .widgetURL(NestStore.homeURL)
            .keylineTint(Color.nestApricot)
        }
    }
}

private func complete(_ context: WalkContext) -> Bool {
    context.isStale || context.state.finished || Date() >= context.attributes.walk.end
}

private struct MealButton: View {
    let context: WalkContext

    var body: some View {
        Button(intent: FeedIntent(walkID: context.attributes.walk.id, meals: context.state.meals)) {
            MealLabel()
        }
        .buttonStyle(.plain)
        .accessibilityHint("喂一次，没有余粮时使用免费基础粮")
    }
}
