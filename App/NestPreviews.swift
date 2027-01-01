import Foundation
import SwiftUI

struct WidgetPreview: View {
    @Environment(\.dismiss) private var dismiss
    let pet: PetState
    let date: Date

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Text("小组件预览").font(.title2.bold())
                Spacer()
                Button("完成") { dismiss() }
                    .font(.headline)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("widgets.done")
            }
            .foregroundStyle(Color.nestPaper)

            ScrollView {
                VStack(spacing: 30) {
                    preview(medium: false, title: "小号")
                    preview(medium: true, title: "中号")
                }
                .padding(.vertical, 15)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(20)
        .background(Color.nestTeal.ignoresSafeArea())
    }

    private func preview(medium: Bool, title: LocalizedStringKey) -> some View {
        VStack(spacing: 12) {
            RoomView(date: date, pet: pet, medium: medium)
                .padding(16)
                .frame(maxWidth: medium ? 354 : 166, minHeight: 166)
                .background(Color.nestPaper, in: RoundedRectangle(cornerRadius: 26))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(medium ? "widgets.medium" : "widgets.small")
            Text(title).font(.headline).foregroundStyle(Color.nestPaper)
        }
    }
}

struct WalkPreview: View {
    let pet: PetState
    let walk: PetState.Walk
    let feed: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 70) {
                Kitten(happy: pet.mood >= 80, tiny: true)
                    .frame(width: 23, height: 23)
                RemainingTime(walk: walk, complete: false)
                    .font(.caption.bold()).foregroundStyle(Color.nestApricot)
                    .frame(width: 44)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.black, in: Capsule())
            .accessibilityHidden(true)
            WalkCard(walk: walk, state: WalkAttributes.ContentState(pet), complete: false,
                     meal: Button(action: feed) { MealLabel() }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("walk.feed"))
                .background(Color.nestPaper, in: RoundedRectangle(cornerRadius: 22))
                .shadow(color: Color.nestInk.opacity(0.18), radius: 10, y: 6)
            Text("\(walk.end.formatted(date: .omitted, time: .shortened)) 回家")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Color.nestTeal, in: Capsule())
                .accessibilityIdentifier("walk.return")
        }
    }
}
