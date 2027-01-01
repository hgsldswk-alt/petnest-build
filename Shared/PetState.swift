import Foundation

struct PetState: Codable, Equatable {
    struct Walk: Codable, Hashable {
        let id: UUID
        let started: Date
        var end: Date { started.addingTimeInterval(30 * 60) }
    }

    enum Room: String {
        case window = "窗台"
        case cushion = "软垫"
        case blanket = "被窝"

        var title: String {
            switch self {
            case .window: return String(localized: "窗台")
            case .cushion: return String(localized: "软垫")
            case .blanket: return String(localized: "被窝")
            }
        }

        func location(of name: String) -> String {
            switch self {
            case .window: return String(localized: "\(name)在窗台")
            case .cushion: return String(localized: "\(name)在软垫")
            case .blanket: return String(localized: "\(name)在被窝")
            }
        }

        static func at(_ date: Date, calendar: Calendar = .current) -> Room {
            switch calendar.component(.hour, from: date) {
            case 6..<12: return .window
            case 12..<19: return .cushion
            default: return .blanket
            }
        }
    }

    enum Meal: Equatable { case pantry, free }
    enum Play { case stroke, ball, sit }
    enum Failure: Error { case alreadyOut, invalidMeal }

    static let hourlyLimit = 24
    static let pantryLimit = 99
    private(set) var mood: Int
    private(set) var rations: Int
    private(set) var walk: Walk?
    private(set) var lastCheck: Date
    private(set) var lastMeal: Date?
    private(set) var meals = 0
    private(set) var life: PetLife
    private var carry: TimeInterval = 0

    init(now: Date, mood: Int = 70, rations: Int = 3, calendar: Calendar = PetLife.calendar) {
        life = PetLife(adoptedAt: now, calendar: calendar)
        lastCheck = now
        self.mood = min(100, max(0, mood))
        self.rations = min(Self.pantryLimit, max(0, rations))
    }

    private enum CodingKeys: String, CodingKey {
        case mood, rations, walk, lastCheck, lastMeal, meals, carry, life
    }

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        mood = try data.decode(Int.self, forKey: .mood)
        rations = try data.decode(Int.self, forKey: .rations)
        walk = try data.decodeIfPresent(Walk.self, forKey: .walk)
        lastCheck = try data.decode(Date.self, forKey: .lastCheck)
        lastMeal = try data.decodeIfPresent(Date.self, forKey: .lastMeal)
        meals = try data.decode(Int.self, forKey: .meals)
        carry = try data.decode(TimeInterval.self, forKey: .carry)
        if let saved = try data.decodeIfPresent(PetLife.self, forKey: .life) {
            life = saved
        } else {
            life = PetLife.migrated(lastCheck: lastCheck, lastMeal: lastMeal, meals: meals, walk: walk)
        }
    }

    var displayName: String { life.name ?? String(localized: "团子") }

    mutating func edit(name: String, birthday: PetLife.Birthday) {
        life.edit(name: name, birthday: birthday)
    }

    mutating func visit(at now: Date, calendar: Calendar = PetLife.calendar) -> PetLife.Welcome {
        settle(at: now, calendar: calendar)
        return life.visit(at: now)
    }

    var feeling: String {
        switch mood {
        case 85...: return String(localized: "很开心")
        case 55...: return String(localized: "悠闲")
        default: return String(localized: "想陪伴")
        }
    }

    @discardableResult
    mutating func settle(at now: Date, calendar: Calendar = PetLife.calendar) -> Int {
        life.settle(at: now, calendar: calendar)
        if let walk, now >= walk.end { self.walk = nil }
        guard now > lastCheck else { return 0 }
        let elapsed = min(now.timeIntervalSince(lastCheck), Double(Self.hourlyLimit) * 3600)
        let total = elapsed + carry
        let hours = min(Int(total / 3600), Self.hourlyLimit)
        carry = total - Double(hours) * 3600
        lastCheck = now
        rations = min(Self.pantryLimit, rations + hours)
        mood = max(0, mood - hours)
        return hours
    }

    func projected(at now: Date, calendar: Calendar = PetLife.calendar) -> Self {
        var copy = self
        copy.settle(at: now, calendar: calendar)
        return copy
    }

    mutating func leave(id: UUID, at now: Date) throws {
        settle(at: now)
        guard walk == nil else { throw Failure.alreadyOut }
        walk = Walk(id: id, started: now)
        life.remember(.island, at: now)
    }

    mutating func recall(at now: Date) {
        settle(at: now)
        walk = nil
    }

    @discardableResult
    mutating func play(_ action: Play, at now: Date, calendar: Calendar = PetLife.calendar) -> Bool {
        settle(at: now, calendar: calendar)
        guard walk == nil else { return false }
        switch action {
        case .stroke: life.care(.stroking, at: now, calendar: calendar)
        case .ball: life.care(.ball, at: now, calendar: calendar)
        case .sit:
            life.care(nil, at: now, calendar: calendar)
            life.remember(.sit, at: now)
        }
        mood = min(100, mood + 6)
        return true
    }

    @discardableResult
    mutating func feed(at now: Date, from request: MealRequest? = nil,
                       calendar: Calendar = PetLife.calendar) throws -> Meal {
        if let request {
            guard let walk, request.walkID == walk.id.uuidString,
                  request.meals == meals, now >= walk.started, now < walk.end else {
                throw Failure.invalidMeal
            }
        }
        settle(at: now, calendar: calendar)
        let meal: Meal = rations == 0 ? .free : .pantry
        if meal == .pantry { rations -= 1 }
        mood = min(100, mood + 12)
        lastMeal = now
        meals += 1
        life.care(.food, at: now, calendar: calendar)
        return meal
    }
}

struct MealRequest: Equatable {
    let walkID: String
    let meals: Int
}
