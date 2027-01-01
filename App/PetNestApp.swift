import SwiftUI

@main
@MainActor
struct PetNestApp: App {
    @StateObject private var model = NestModel.shared
    @Environment(\.scenePhase) private var phase
    @State private var needsWelcome = true

    var body: some Scene {
        WindowGroup {
            NestView(model: model)
                .onChange(of: phase, initial: true) { _, newPhase in
                    if newPhase == .background && !needsWelcome {
                        needsWelcome = true
                        model.endVisit()
                    } else if newPhase == .active {
                        let visiting = needsWelcome
                        needsWelcome = false
                        Task { await model.refresh(visiting: visiting) }
                    }
                }
                .task(id: model.pet.walk?.id) {
                    guard let walk = model.pet.walk else { return }
                    do {
                        try await Task.sleep(for: .seconds(max(0, walk.end.timeIntervalSinceNow)))
                        if !Task.isCancelled, model.pet.walk?.id == walk.id {
                            await model.refresh()
                        }
                    } catch { return }
                }
                .onOpenURL { url in
                    guard url == NestStore.homeURL else { return }
                    Task { await model.refresh(bringHome: true) }
                }
        }
    }
}
