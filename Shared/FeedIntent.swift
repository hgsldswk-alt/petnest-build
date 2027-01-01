import AppIntents
import Foundation

struct FeedIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "喂食"
    static var openAppWhenRun: Bool { false }
    static var isDiscoverable: Bool { false }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }

    @Parameter(title: "本次散步") var walkID: String
    @Parameter(title: "已喂次数") var meals: Int

    init() {}

    init(walkID: UUID, meals: Int) {
        self.walkID = walkID.uuidString
        self.meals = meals
    }

    func perform() async throws -> some IntentResult {
        #if WIDGET_EXTENSION
        try rejectExtensionWrite()
        #else
        let request = MealRequest(walkID: walkID, meals: meals)
        try await NestModel.shared.feed(from: request)
        #endif
        return .result()
    }

    #if WIDGET_EXTENSION
    private func rejectExtensionWrite() throws {
        throw PetState.Failure.invalidMeal
    }
    #endif
}
