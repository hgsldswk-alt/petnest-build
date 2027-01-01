import Foundation
import XCTest
@testable import PetNest

final class PetLifeTests: XCTestCase {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private var start: Date { date(2025, 1, 1, 12) }

    func testLegacyJSONPreservesWalkMealAndPartialHour() throws {
        let data = Data("""
        {"mood":81,"rations":6,"meals":4,"lastCheck":4200,"carry":1800,"lastMeal":3800,
         "walk":{"id":"A1111111-2222-3333-4444-555555555555","started":3900}}
        """.utf8)
        var pet = try JSONDecoder().decode(PetState.self, from: data)
        XCTAssertEqual(pet.lastMeal, Date(timeIntervalSinceReferenceDate: 3800))
        XCTAssertEqual(pet.life.adoptedAt, pet.lastMeal)
        XCTAssertEqual(pet.life.careDays, 1)
        XCTAssertEqual(pet.life.interactions, 4)
        XCTAssertEqual(pet.life.temperament, .foodie)
        XCTAssertEqual(pet.life.memories.map(\.kind), [.island])
        XCTAssertEqual(pet.life.memories.first?.date, pet.walk?.started)
        XCTAssertEqual(pet.walk?.id.uuidString, "A1111111-2222-3333-4444-555555555555")
        XCTAssertEqual(pet.mood, 81)
        XCTAssertEqual(pet.rations, 6)
        XCTAssertEqual(pet.meals, 4)
        XCTAssertEqual(pet.settle(at: Date(timeIntervalSinceReferenceDate: 6000)), 1)
        XCTAssertEqual(pet.rations, 7)
        XCTAssertNil(pet.walk)
        XCTAssertEqual(try JSONDecoder().decode(PetState.self, from: JSONEncoder().encode(pet)), pet)
    }

    func testEmptyLegacyNestAndActivityDecodeWithoutNewFields() throws {
        let old = Data(#"{"mood":70,"rations":3,"meals":0,"lastCheck":900,"carry":0}"#.utf8)
        let pet = try JSONDecoder().decode(PetState.self, from: old)
        XCTAssertEqual(pet.life.adoptedAt, pet.lastCheck)
        XCTAssertEqual(pet.life.careDays, 0)
        XCTAssertTrue(pet.life.memories.isEmpty)
        let activity = Data(#"{"mood":70,"rations":3,"meals":0,"finished":false}"#.utf8)
        let content = try JSONDecoder().decode(WalkAttributes.ContentState.self, from: activity)
        XCTAssertNil(content.stage)
        XCTAssertNil(content.name)
        XCTAssertEqual(content.displayName, pet.displayName)
    }

    func testStageNeedsBothCareDaysAndInteractionsAtEachBoundary() throws {
        var pet = PetState(now: start, calendar: utc)
        for day in 0..<14 {
            let now = utc.date(byAdding: .day, value: day, to: start)!
            try pet.feed(at: now, calendar: utc)
            pet.play(.stroke, at: now, calendar: utc)
            if day == 2 {
                XCTAssertEqual(pet.life.interactions, 8)
                XCTAssertEqual(pet.life.stage, .baby)
            }
            if day == 13 {
                XCTAssertEqual(pet.life.interactions, 41)
                XCTAssertEqual(pet.life.stage, .junior)
            }
            pet.play(.ball, at: now, calendar: utc)
            XCTAssertEqual(pet.life.careDays, day + 1)
            if day < 2 { XCTAssertEqual(pet.life.stage, .baby) }
            else if day < 13 { XCTAssertEqual(pet.life.stage, .junior) }
            else { XCTAssertEqual(pet.life.stage, .adult) }
        }
        let restored = try JSONDecoder().decode(PetState.self, from: JSONEncoder().encode(pet))
        XCTAssertEqual(restored, pet)
        XCTAssertEqual(restored.life.stage, .adult)
    }

    func testTimeFullPantryAndRepeatedTapsCannotSkipCareDays() throws {
        var pet = PetState(now: start, rations: PetState.pantryLimit, calendar: utc)
        for _ in 0..<60 { try pet.feed(at: start, calendar: utc) }
        let future = date(2026, 1, 1)
        _ = pet.visit(at: future, calendar: utc)
        pet.edit(name: "Momo", birthday: PetLife.Birthday(date(2000, 1, 2), calendar: utc))
        XCTAssertEqual(pet.life.careDays, 1)
        XCTAssertEqual(pet.life.stage, .baby)
        pet.play(.sit, at: future, calendar: utc)
        pet.play(.ball, at: start, calendar: utc)
        pet.play(.stroke, at: future, calendar: utc)
        XCTAssertEqual(pet.life.careDays, 2)
        XCTAssertEqual(pet.life.stage, .baby)
        pet.play(.ball, at: date(2026, 1, 9), calendar: utc)
        XCTAssertEqual(pet.life.stage, .junior)
    }

    func testLocalMidnightAndShortDayCountOnceEach() throws {
        var calendar = utc
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let beforeMidnight = date(2025, 3, 9, 7)
        let midnight = date(2025, 3, 9, 8)
        let nextMidnight = date(2025, 3, 10, 7)
        var pet = PetState(now: beforeMidnight, calendar: calendar)
        for now in [beforeMidnight, midnight, nextMidnight.addingTimeInterval(-1), nextMidnight] {
            pet.play(.stroke, at: now, calendar: calendar)
        }
        XCTAssertEqual(pet.life.dayNumber(at: nextMidnight, calendar: calendar), 3)
        XCTAssertEqual(pet.life.careDays, 3)
        XCTAssertEqual(pet.life.interactions, 4)
        XCTAssertEqual(pet.life.stage, .baby)
    }

    func testRecentHabitsCanChangeTemperamentAndDialogue() throws {
        var pet = PetState(now: start, calendar: utc)
        for _ in 0..<2 { try pet.feed(at: start, calendar: utc) }
        XCTAssertEqual(pet.life.temperament, .curious)
        try pet.feed(at: start, calendar: utc)
        XCTAssertEqual(pet.life.temperament, .foodie)
        let foodie = pet.life.temperament.line
        for _ in 0..<3 { pet.play(.stroke, at: start, calendar: utc) }
        XCTAssertEqual(pet.life.temperament, .cuddly)
        XCTAssertNotEqual(pet.life.temperament.line, foodie)
        for _ in 0..<12 { pet.play(.ball, at: start, calendar: utc) }
        pet.play(.sit, at: start, calendar: utc)
        XCTAssertEqual(pet.life.temperament, .lively)
        for _ in 0..<7 { try pet.feed(at: start, calendar: utc) }
        XCTAssertEqual(pet.life.temperament, .foodie)
        XCTAssertEqual(pet.mood, 100)
    }

    func testFreeAndIntentMealsCountOnceAndDoNotOpenTheApp() throws {
        var pet = PetState(now: start, rations: 0, calendar: utc)
        XCTAssertEqual(pet.visit(at: start, calendar: utc), .adopted)
        let id = UUID()
        try pet.leave(id: id, at: start)
        let request = MealRequest(walkID: id.uuidString, meals: 0)
        let fed = start.addingTimeInterval(90)
        XCTAssertEqual(try pet.feed(at: fed, from: request, calendar: utc), .free)
        XCTAssertThrowsError(try pet.feed(at: fed, from: request, calendar: utc))
        XCTAssertFalse(pet.play(.sit, at: fed, calendar: utc))
        XCTAssertEqual(pet.life.lastVisit, start)
        XCTAssertEqual(pet.lastMeal, fed)
        XCTAssertEqual(pet.life.interactions, 1)
        XCTAssertEqual(pet.life.careDays, 1)
        XCTAssertEqual(pet.life.memories.map(\.kind), [.island])
    }

    func testMissedGreetingSurvivesProjectionAndRecoversOnReturn() throws {
        var pet = PetState(now: start, calendar: utc)
        XCTAssertEqual(pet.visit(at: start, calendar: utc), .adopted)
        var early = pet
        XCTAssertEqual(early.visit(at: start.addingTimeInterval(48 * 3600 - 1)), .back)
        let later = start.addingTimeInterval(48 * 3600)
        XCTAssertEqual(pet.projected(at: later).life.lastVisit, start)
        pet.settle(at: later)
        XCTAssertEqual(pet.visit(at: later), .missed)
        XCTAssertEqual(pet.visit(at: later.addingTimeInterval(1)), .back)
        XCTAssertEqual(pet.visit(at: date(2030, 1, 1)), .missed)
        XCTAssertEqual(pet.life.careDays, 0)
        XCTAssertEqual(pet.life.stage, .baby)
        XCTAssertTrue(pet.play(.ball, at: date(2030, 1, 1)))
        XCTAssertNoThrow(try pet.feed(at: date(2030, 1, 1)))
    }

    func testFirstsAndHundredthDayAreDatedOnceEvenAcrossRelaunch() throws {
        var pet = PetState(now: start, calendar: utc)
        pet.play(.sit, at: start, calendar: utc)
        pet.play(.sit, at: start.addingTimeInterval(1), calendar: utc)
        let firstWalk = start.addingTimeInterval(10)
        try pet.leave(id: UUID(), at: firstWalk)
        pet.recall(at: firstWalk.addingTimeInterval(1))
        try pet.leave(id: UUID(), at: firstWalk.addingTimeInterval(2))
        let hundredth = date(2025, 4, 10)
        pet.settle(at: hundredth.addingTimeInterval(-1), calendar: utc)
        XCTAssertEqual(pet.life.memories.map(\.date), [start, firstWalk])
        XCTAssertEqual(pet.projected(at: hundredth, calendar: utc).life.memories.last?.kind, .hundredDays)
        XCTAssertEqual(pet.life.memories.count, 2)
        let later = date(2025, 8, 1)
        pet.settle(at: later, calendar: utc)
        var restored = try JSONDecoder().decode(PetState.self, from: JSONEncoder().encode(pet))
        restored.settle(at: later, calendar: utc)
        XCTAssertEqual(restored.life.memories.map(\.kind), [.sit, .island, .hundredDays])
        XCTAssertEqual(restored.life.memories.map(\.date), [start, firstWalk, hundredth])
        XCTAssertEqual(restored.life.careDays, 1)
    }

    func testNamingBirthdayAnniversaryAndLocalBedtime() throws {
        var pet = PetState(now: start, calendar: utc)
        XCTAssertNil(pet.life.occasion(at: start, calendar: utc))
        let anniversary = date(2026, 1, 1)
        XCTAssertEqual(pet.life.occasion(at: anniversary, calendar: utc), .both)
        let leap = PetLife.Birthday(date(2000, 2, 29), calendar: utc)
        pet.edit(name: "   松子 🐈\n", birthday: leap)
        let restored = try JSONDecoder().decode(PetState.self, from: JSONEncoder().encode(pet))
        XCTAssertEqual(restored.displayName, "松子 🐈")
        XCTAssertEqual(WalkAttributes.ContentState(restored).name, "松子 🐈")
        XCTAssertEqual(restored.life.adoptedAt, start)
        XCTAssertEqual(restored.life.occasion(at: anniversary, calendar: utc), .anniversary)
        XCTAssertEqual(restored.life.occasion(at: date(2025, 2, 28), calendar: utc), .birthday)
        XCTAssertNil(restored.life.occasion(at: date(2028, 2, 28), calendar: utc))
        XCTAssertEqual(restored.life.occasion(at: date(2028, 2, 29), calendar: utc), .birthday)
        pet.edit(name: String(repeating: "猫", count: 20), birthday: leap)
        XCTAssertEqual(pet.displayName.count, 12)
        pet.edit(name: "  ", birthday: leap)
        XCTAssertNil(pet.life.name)
        for h in [0, 5, 6, 21, 22, 23] {
            XCTAssertEqual(PetLife.asleep(at: date(2025, 1, 1, h), calendar: utc), h < 6 || h >= 22)
        }
    }
}
