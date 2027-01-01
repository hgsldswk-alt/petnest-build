import Foundation
import XCTest
@testable import PetNest

final class PetStateTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_735_718_400)
    private let hour: TimeInterval = 3600

    func testDailyReadOnlyWidget() {
        let pet = PetState(now: start)
        let shown = pet.projected(at: start)
        XCTAssertEqual(shown.mood, 70)
        XCTAssertEqual(shown.rations, 3)
        XCTAssertEqual(shown, pet)
        XCTAssertNil(shown.walk)
    }

    func testTimeOfDayBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let midnight = calendar.startOfDay(for: start)
        let checks: [(Int, PetState.Room)] = [
            (0, .blanket), (5, .blanket), (6, .window), (8, .window),
            (11, .window), (12, .cushion), (18, .cushion), (19, .blanket), (23, .blanket)
        ]
        for (h, room) in checks {
            XCTAssertEqual(PetState.Room.at(midnight.addingTimeInterval(Double(h) * hour),
                                            calendar: calendar), room)
        }
    }

    func testThirtyHoursAndTwoReadsDoNotDoubleCredit() {
        var pet = PetState(now: start)
        let later = start.addingTimeInterval(30 * hour)
        for date in [later, later.addingTimeInterval(1800)] {
            let projection = pet.projected(at: date)
            XCTAssertEqual(projection.mood, 46)
            XCTAssertEqual(projection.rations, 27)
        }
        XCTAssertEqual(pet.rations, 3)
        XCTAssertEqual(pet.settle(at: later), 24)
        XCTAssertEqual(pet.settle(at: later), 0)
        XCTAssertEqual(pet.settle(at: later.addingTimeInterval(1800)), 0)
        XCTAssertEqual(pet.rations, 27)
        XCTAssertEqual(pet.settle(at: later.addingTimeInterval(hour)), 1)
        XCTAssertEqual(pet.rations, 28)
    }

    func testExactlyOneDayAndVeryLongAbsence() {
        for hours in [24, 25, 24 * 365] {
            var pet = PetState(now: start)
            let now = start.addingTimeInterval(Double(hours) * hour)
            XCTAssertEqual(pet.settle(at: now), 24)
            XCTAssertEqual(pet.lastCheck, now)
            XCTAssertEqual(pet.mood, 46)
            XCTAssertEqual(pet.rations, 27)
        }
    }

    func testPartialHoursSurviveRepeatedVisitsAndRelaunch() throws {
        var pet = PetState(now: start)
        XCTAssertEqual(pet.settle(at: start.addingTimeInterval(2100)), 0)
        let data = try JSONEncoder().encode(pet)
        var restored = try JSONDecoder().decode(PetState.self, from: data)
        XCTAssertEqual(restored, pet)
        XCTAssertEqual(restored.settle(at: start.addingTimeInterval(3599)), 0)
        XCTAssertEqual(restored.settle(at: start.addingTimeInterval(3600)), 1)
        XCTAssertEqual(restored.rations, 4)
        XCTAssertEqual(restored.mood, 69)
    }

    func testClockRollbackDoesNotMintFood() {
        var pet = PetState(now: start)
        XCTAssertEqual(pet.settle(at: start.addingTimeInterval(-hour)), 0)
        XCTAssertEqual(pet.lastCheck, start)
        XCTAssertEqual(pet.settle(at: start), 0)
        XCTAssertEqual(pet.rations, 3)
    }

    func testEmptyPantryAfterRecallUsesFreeMeal() throws {
        var pet = PetState(now: start, rations: 0)
        try pet.leave(id: UUID(), at: start)
        pet.recall(at: start.addingTimeInterval(2))
        XCTAssertEqual(try pet.feed(at: start.addingTimeInterval(3)), .free)
        XCTAssertEqual(pet.mood, 82)
        XCTAssertEqual(pet.rations, 0)
        XCTAssertEqual(pet.meals, 1)
        XCTAssertNil(pet.walk)
    }

    func testFoodAndMoodAreBounded() throws {
        var pet = PetState(now: start, mood: 98, rations: 1)
        XCTAssertEqual(try pet.feed(at: start), .pantry)
        XCTAssertEqual(pet.rations, 0)
        XCTAssertEqual(pet.mood, 100)
        XCTAssertEqual(try pet.feed(at: start), .free)
        XCTAssertEqual(pet.rations, 0)
        var full = PetState(now: start, mood: 2, rations: 98)
        full.settle(at: start.addingTimeInterval(30 * hour))
        XCTAssertEqual(full.rations, 99)
        XCTAssertEqual(full.mood, 0)
        XCTAssertEqual(try full.feed(at: full.lastCheck), .pantry)
        XCTAssertEqual(full.mood, 12)
    }

    func testRepeatedIntentOnlyConsumesOneRation() throws {
        var pet = PetState(now: start)
        let id = UUID()
        try pet.leave(id: id, at: start)
        let request = MealRequest(walkID: id.uuidString, meals: 0)
        XCTAssertEqual(try pet.feed(at: start, from: request), .pantry)
        let once = pet
        XCTAssertThrowsError(try pet.feed(at: start.addingTimeInterval(5), from: request))
        XCTAssertEqual(pet, once)
        XCTAssertEqual(pet.mood, 82)
        XCTAssertEqual(pet.rations, 2)
        XCTAssertEqual(pet.walk?.id, id)
    }

    func testCannotStartTwoWalksOrFeedFromOldCard() throws {
        var pet = PetState(now: start)
        let oldID = UUID()
        try pet.leave(id: oldID, at: start)
        XCTAssertThrowsError(try pet.leave(id: UUID(), at: start))
        pet.recall(at: start)
        let newID = UUID()
        try pet.leave(id: newID, at: start)
        let request = MealRequest(walkID: oldID.uuidString, meals: 0)
        XCTAssertThrowsError(try pet.feed(at: start, from: request))
        XCTAssertEqual(pet.rations, 3)
        XCTAssertEqual(pet.walk?.id, newID)
    }

    func testDeadlineRejectsIntentAndProjectsReturn() throws {
        var pet = PetState(now: start)
        let id = UUID()
        try pet.leave(id: id, at: start)
        let end = try XCTUnwrap(pet.walk?.end)
        XCTAssertEqual(end.timeIntervalSince(start), 1800)
        XCTAssertNotNil(pet.projected(at: end.addingTimeInterval(-1)).walk)
        XCTAssertNil(pet.projected(at: end).walk)
        let before = pet
        XCTAssertThrowsError(try pet.feed(at: end, from: MealRequest(walkID: id.uuidString, meals: 0)))
        XCTAssertEqual(pet, before)
        pet.settle(at: end)
        XCTAssertNil(pet.walk)
    }

    func testActivitySnapshotStaysSmallAndRoundTrips() throws {
        var pet = PetState(now: start)
        let id = UUID()
        try pet.leave(id: id, at: start)
        try pet.feed(at: start)
        let state = WalkAttributes.ContentState(pet)
        let attrs = WalkAttributes(walk: try XCTUnwrap(pet.walk))
        let data = try JSONEncoder().encode(state)
        let attrData = try JSONEncoder().encode(attrs)
        XCTAssertLessThan(data.count + attrData.count, 4096)
        XCTAssertEqual(try JSONDecoder().decode(WalkAttributes.ContentState.self, from: data), state)
        XCTAssertEqual(try JSONDecoder().decode(WalkAttributes.self, from: attrData).walk.id, id)
    }
}
