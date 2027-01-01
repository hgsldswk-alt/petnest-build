import ActivityKit
import Combine
import Foundation
import WidgetKit

@MainActor
final class NestModel: ObservableObject {
    typealias WalkActivity = Activity<WalkAttributes>
    static let shared = NestModel()

    @Published private(set) var pet = PetState(now: Date())
    @Published private(set) var ready = false
    @Published private(set) var message: String?
    @Published private(set) var busy = false
    @Published private(set) var reaction: PetReaction?
    private var pendingHome = false
    private var pendingRefresh = false
    private var pendingVisit = false

    private init() {}

    private func finishOperation() {
        busy = false
        if pendingHome || pendingRefresh {
            let bringHome = pendingHome
            let visiting = pendingVisit
            pendingHome = false
            pendingRefresh = false
            pendingVisit = false
            Task { await refresh(bringHome: bringHome, visiting: visiting) }
        }
    }

    private var activities: [WalkActivity] {
        NestStore.localOnly ? [] : WalkActivity.activities
    }

    private func currentActivity(for state: PetState) -> WalkActivity? {
        guard let walk = state.walk else { return nil }
        return activities.first {
            $0.attributes.walk.id == walk.id && $0.activityState == .active
        }
    }

    private func commit(_ value: PetState) throws {
        try NestStore.save(value)
        pet = value
        ready = true
        if !NestStore.localOnly {
            WidgetCenter.shared.reloadTimelines(ofKind: NestStore.kind)
        }
    }

    private func storageFailure() {
        ready = false
        message = String(localized: "小窝暂时无法读写。请检查共享容器或解锁后重试。")
    }

    func refresh(bringHome: Bool = false, visiting: Bool = false) async {
        guard !busy else {
            pendingHome = pendingHome || bringHome
            pendingVisit = pendingVisit || visiting
            pendingRefresh = true
            return
        }
        busy = true
        defer { finishOperation() }
        let now = Date()
        do {
            var restored = PetState(now: now)
            if ready || !NestStore.takingScreenshots {
                restored = try NestStore.load() ?? restored
            }
            let previous = restored.walk
            let welcome = visiting ? restored.visit(at: now) : nil
            if !visiting { restored.settle(at: now) }
            let live = bringHome ? nil : currentActivity(for: restored)
            if bringHome || (!NestStore.localOnly && live == nil) { restored.recall(at: now) }
            try commit(restored)
            if let welcome { react(.welcome(welcome)) }
            if previous != nil && restored.walk == nil && welcome != .missed {
                message = bringHome ? String(localized: "\(restored.displayName)回到小窝了。") :
                    String(localized: "散步结束，\(restored.displayName)回来了。")
                if welcome == nil { react(.welcome(.back)) }
            } else {
                message = nil
            }
            for activity in activities where activity.id != live?.id {
                await close(activity, state: restored)
            }
            if let live { await update(live, with: restored) }
        } catch {
            storageFailure()
        }
    }

    func endVisit() {
        guard ready else { return }
        var next = pet
        _ = next.visit(at: Date())
        do { try commit(next) } catch { storageFailure() }
    }

    private func react(_ kind: PetReaction.Kind) {
        let event = PetReaction(kind: kind, started: Date())
        reaction = event
        guard !NestStore.takingScreenshots else { return }
        Task {
            try? await Task.sleep(for: .seconds(5))
            guard reaction?.started == event.started else { return }
            reaction = nil
            if ready && pet.walk == nil { message = nil }
        }
    }

    func play(_ action: PetState.Play) {
        guard ready, !busy else { return }
        var next = pet
        guard next.play(action, at: Date()) else { return }
        do {
            try commit(next)
            message = nil
            react(.play(action))
        } catch { storageFailure() }
    }

    func edit(name: String, birthday: PetLife.Birthday) async -> Bool {
        guard ready, !busy else { return false }
        busy = true
        defer { finishOperation() }
        var next = pet
        next.edit(name: name, birthday: birthday)
        do {
            try commit(next)
            message = nil
            if let live = currentActivity(for: next) { await update(live, with: next) }
            return true
        } catch {
            storageFailure()
            return false
        }
    }

    func leave() async {
        guard ready, !busy, pet.walk == nil else { return }
        guard NestStore.localOnly || ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = String(localized: "实时活动已关闭。开启后再试。")
            return
        }
        busy = true
        defer { finishOperation() }
        var next = pet
        do {
            try next.leave(id: UUID(), at: Date())
            guard let walk = next.walk else { return }
            let activity: WalkActivity?
            if NestStore.localOnly {
                activity = nil
            } else {
                activity = try WalkActivity.request(
                    attributes: WalkAttributes(walk: walk),
                    content: ActivityContent(state: WalkAttributes.ContentState(next), staleDate: walk.end),
                    pushType: nil
                )
            }
            do {
                try commit(next)
                reaction = nil
                message = nil
            } catch {
                if let activity { await close(activity, state: pet) }
                storageFailure()
            }
        } catch {
            message = String(localized: "这次没能出门，稍后可以再试。")
        }
    }

    func feed(from request: MealRequest? = nil) async throws {
        guard !busy else { throw PetState.Failure.invalidMeal }
        busy = true
        defer { finishOperation() }
        let now = Date()
        do {
            guard var next = try NestStore.load() else { throw PetState.Failure.invalidMeal }
            let live = currentActivity(for: next)
            if request != nil && live == nil { throw PetState.Failure.invalidMeal }
            let meal = try next.feed(at: now, from: request)
            if !NestStore.localOnly && live == nil { next.recall(at: now) }
            try commit(next)
            message = meal == .free ? String(localized: "吃到了免费基础粮。") :
                String(localized: "\(next.displayName)吃饱了！")
            if next.walk == nil { react(.meal) }
            if let live {
                if next.walk == nil { await close(live, state: next) }
                else { await update(live, with: next) }
            }
        } catch let error as PetState.Failure {
            message = String(localized: "这次喂食已失效，请查看最新状态。")
            throw error
        } catch {
            storageFailure()
            throw error
        }
    }

    private func update(_ activity: WalkActivity, with state: PetState) async {
        await activity.update(ActivityContent(
            state: WalkAttributes.ContentState(state), staleDate: activity.attributes.walk.end
        ))
    }

    private func close(_ activity: WalkActivity, state: PetState) async {
        await activity.end(
            ActivityContent(state: WalkAttributes.ContentState(state, finished: true), staleDate: nil),
            dismissalPolicy: .immediate
        )
    }
}
