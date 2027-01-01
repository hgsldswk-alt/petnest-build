import ActivityKit
import Foundation

struct WalkAttributes: ActivityAttributes {
    let walk: PetState.Walk

    struct ContentState: Codable, Hashable {
        let mood: Int
        let rations: Int
        let meals: Int
        let lastMeal: Date?
        let finished: Bool
        let name: String?
        let stage: PetLife.Stage?
        var displayName: String { name ?? String(localized: "团子") }

        init(_ pet: PetState, finished: Bool = false) {
            mood = pet.mood
            rations = pet.rations
            meals = pet.meals
            lastMeal = pet.lastMeal
            self.finished = finished
            name = pet.life.name
            stage = pet.life.stage
        }
    }
}
