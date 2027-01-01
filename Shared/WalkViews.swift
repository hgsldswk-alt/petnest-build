import Foundation
import SwiftUI

struct RemainingTime: View {
    let walk: PetState.Walk
    let complete: Bool

    var body: some View {
        Group {
            if complete {
                Text("结束")
            } else {
                Text(timerInterval: walk.started...walk.end, countsDown: true, showsHours: false)
            }
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
    }
}

struct WalkCard<Meal: View>: View {
    let walk: PetState.Walk
    let state: WalkAttributes.ContentState
    let complete: Bool
    let meal: Meal

    var body: some View {
        HStack(spacing: 10) {
            Kitten(happy: state.mood >= 80, stage: state.stage ?? .baby)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 5) {
                Text(complete ? String(localized: "\(state.displayName)散步结束") :
                        String(localized: "\(state.displayName)在散步"))
                    .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                WalkStats(state: state)
            }
            Spacer(minLength: 0)
            VStack(spacing: 3) {
                RemainingTime(walk: walk, complete: complete).font(.headline)
                    .frame(width: 78)
                if !complete { meal }
            }
        }
        .padding(14)
        .foregroundStyle(Color.nestInk)
    }
}

struct WalkStats: View {
    let state: WalkAttributes.ContentState
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("心情 \(state.mood) · 余粮 \(state.rations)")
                .contentTransition(.numericText())
            if let date = state.lastMeal {
                Text("上次喂食 \(date.formatted(date: .omitted, time: .shortened))")
            }
        }
        .font(.caption.weight(.medium)).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.72)
    }
}

struct MealLabel: View {
    var body: some View {
        Label("喂食", systemImage: "fish.fill")
            .font(.subheadline.bold())
            .lineLimit(1).minimumScaleFactor(0.75)
            .frame(minWidth: 78, minHeight: 44)
            .foregroundStyle(Color.nestInk)
            .background(Color.nestApricot, in: Capsule())
    }
}
