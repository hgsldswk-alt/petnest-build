import Foundation

struct PetLife: Codable, Equatable {
    enum Stage: String, Codable, Hashable {
        case baby, junior, adult

        var next: Stage? {
            switch self {
            case .baby: return .junior
            case .junior: return .adult
            case .adult: return nil
            }
        }

        var goals: (days: Int, actions: Int) {
            switch self {
            case .baby: return (0, 0)
            case .junior: return (3, 9)
            case .adult: return (14, 42)
            }
        }
    }

    enum Temperament { case curious, foodie, cuddly, lively }
    enum Favorite: String, Codable, Hashable { case food, stroking, ball }
    enum Welcome { case adopted, back, missed }
    enum Occasion { case birthday, anniversary, both }

    struct Birthday: Codable, Equatable {
        let month: Int
        let day: Int

        init(_ date: Date, calendar: Calendar = PetLife.calendar) {
            month = calendar.component(.month, from: date)
            day = calendar.component(.day, from: date)
        }

        func matches(_ date: Date, calendar: Calendar) -> Bool {
            let today = Birthday(date, calendar: calendar)
            if self == today { return true }
            return month == 2 && day == 29 && today.month == 2 && today.day == 28 &&
                calendar.range(of: .day, in: .month, for: date)?.count == 28
        }
    }

    struct Memory: Identifiable, Codable, Equatable {
        enum Kind: String, Codable, CaseIterable, Hashable { case island, sit, hundredDays }
        let kind: Kind
        let date: Date
        let stage: Stage
        var id: Kind { kind }
    }

    static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = .autoupdatingCurrent
        return value
    }

    let adoptedAt: Date
    private(set) var name: String?
    private(set) var birthday: Birthday
    private(set) var lastVisit: Date?
    private(set) var careDays = 0
    private(set) var interactions = 0
    private(set) var memories: [Memory] = []
    private var lastCareKey: Int?
    private var recent: [Favorite] = []
    private static let historyLimit = 12

    init(adoptedAt: Date, calendar: Calendar = PetLife.calendar) {
        self.adoptedAt = adoptedAt
        birthday = Birthday(adoptedAt, calendar: calendar)
    }

    static func migrated(lastCheck: Date, lastMeal: Date?, meals: Int, walk: PetState.Walk?) -> Self {
        let earliest = min(lastCheck, lastMeal ?? lastCheck, walk?.started ?? lastCheck)
        var life = Self(adoptedAt: earliest)
        life.lastVisit = lastCheck
        if let lastMeal { life.care(.food, at: lastMeal, calendar: calendar) }
        life.interactions = max(0, meals)
        life.recent = Array(repeating: .food, count: min(life.interactions, historyLimit))
        if let walk { life.remember(.island, at: walk.started) }
        return life
    }

    var stage: Stage {
        for candidate in [Stage.adult, .junior] {
            if careDays >= candidate.goals.days && interactions >= candidate.goals.actions {
                return candidate
            }
        }
        return .baby
    }

    var temperament: Temperament {
        let counts = Dictionary(grouping: recent, by: { $0 }).mapValues { $0.count }
        guard let best = counts.values.max(), best >= 3,
              let favorite = recent.last(where: { counts[$0] == best }) else { return .curious }
        switch favorite {
        case .food: return .foodie
        case .stroking: return .cuddly
        case .ball: return .lively
        }
    }

    mutating func edit(name: String, birthday: Birthday) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = trimmed.isEmpty ? nil : String(trimmed.prefix(12))
        self.birthday = birthday
    }

    mutating func care(_ favorite: Favorite?, at now: Date, calendar: Calendar) {
        if let favorite {
            recent.append(favorite)
            if recent.count > Self.historyLimit { recent.removeFirst() }
        }
        interactions += 1
        let key = calendar.component(.year, from: now) * 10000 +
            calendar.component(.month, from: now) * 100 + calendar.component(.day, from: now)
        if now >= adoptedAt && key > (lastCareKey ?? 0) {
            careDays += 1
            lastCareKey = key
        }
    }

    mutating func visit(at now: Date) -> Welcome {
        let previous = lastVisit
        lastVisit = max(previous ?? now, now)
        guard let previous else { return .adopted }
        return now.timeIntervalSince(previous) >= 48 * 3600 ? .missed : .back
    }

    func dayNumber(at now: Date, calendar: Calendar = PetLife.calendar) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: adoptedAt),
                                            to: calendar.startOfDay(for: now)).day ?? 0
        return max(1, days + 1)
    }

    func occasion(at now: Date, calendar: Calendar = PetLife.calendar) -> Occasion? {
        guard now > adoptedAt, !calendar.isDate(now, inSameDayAs: adoptedAt) else { return nil }
        let anniversary = Birthday(adoptedAt, calendar: calendar).matches(now, calendar: calendar)
        if birthday.matches(now, calendar: calendar) { return anniversary ? .both : .birthday }
        return anniversary ? .anniversary : nil
    }

    static func asleep(at now: Date, calendar: Calendar = PetLife.calendar) -> Bool {
        !(6..<22).contains(calendar.component(.hour, from: now))
    }

    mutating func remember(_ kind: Memory.Kind, at date: Date) {
        guard !memories.contains(where: { $0.kind == kind }) else { return }
        memories.append(Memory(kind: kind, date: date, stage: stage))
    }

    mutating func settle(at now: Date, calendar: Calendar) {
        guard !memories.contains(where: { $0.kind == .hundredDays }),
              let date = calendar.date(byAdding: .day, value: 99, to: calendar.startOfDay(for: adoptedAt)),
              now >= date else { return }
        remember(.hundredDays, at: date)
    }
}
