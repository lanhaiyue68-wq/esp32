import XCTest
@testable import IPhoneAgent

/// 273 (小藍 268 on the iPad, the night to 12-28): the pointer read while it was still on its way, and pushed on from there.
@MainActor final class Build273Tests: XCTestCase {
    private func pointer(_ phone: SimPhone) -> Pointer {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let p = Pointer(device: phone, calibrationFile: file)
        p.finishCalibration(x: 200 / 494, y: 200 / 1110)
        return p
    }
    private func moves(_ phone: SimPhone) -> Int { phone.sent.filter { $0.hasPrefix("move") }.count }
    /// Half way to where it rests.
    private func onItsWay(_ phone: SimPhone) -> CGPoint { CGPoint(x: phone.at.x / 2, y: phone.at.y / 2) }

    func testAPointerReadOnItsWayIsNotPushedOn() async throws {
        let phone = SimPhone(w: 494, h: 1110), p = pointer(phone)
        var looks = 0
        p.finder = { _, _ in looks += 1; return looks == 1 ? self.onItsWay(phone) : phone.seen() }
        p.newerLook = { _, _ in (true, phone.seen()) }
        try await p.tap(0.85, 0.59, aim: true)
        XCTAssertEqual(moves(phone), 1, "it was on its way to the target: nothing to correct (\(phone.sent))")
        let hit = try XCTUnwrap(phone.clicks.last)
        XCTAssertEqual(hit.x, 0.85, accuracy: Pointer.aimTolerance); XCTAssertEqual(hit.y, 0.59, accuracy: Pointer.aimTolerance)
        XCTAssertTrue(p.aimSaw); XCTAssertFalse(p.stale)
    }

    /// What 268 did with the same looks: the rest of the way sent a second time.
    func testWithoutTheSecondLookItIsPushedPast() async throws {
        let phone = SimPhone(w: 494, h: 1110), p = pointer(phone)
        var looks = 0
        p.finder = { _, _ in looks += 1; return looks == 1 ? self.onItsWay(phone) : phone.seen() }
        _ = try? await p.tap(0.85, 0.59, aim: true)
        XCTAssertGreaterThan(moves(phone), 1)
    }

    func testAPointerThatStoppedShortIsStillCorrected() async throws {
        let phone = SimPhone(w: 600, h: 1400), p = pointer(phone)
        p.finder = { _, _ in phone.seen() }
        p.newerLook = { _, _ in (true, phone.seen()) }
        try await p.tap(0.85, 0.59, aim: true)
        let hit = try XCTUnwrap(phone.clicks.last)
        XCTAssertEqual(hit.x, 0.85, accuracy: Pointer.aimTolerance); XCTAssertEqual(hit.y, 0.59, accuracy: Pointer.aimTolerance)
        XCTAssertGreaterThan(moves(phone), 1)
    }

    func testNothingOnTheScreenMovesTheFirstLookStands() async throws {
        let phone = SimPhone(w: 600, h: 1400), p = pointer(phone)
        p.finder = { _, _ in phone.seen() }
        p.newerLook = { _, _ in (false, nil) }
        try await p.tap(0.85, 0.59, aim: true)
        XCTAssertEqual(try XCTUnwrap(phone.clicks.last).x, 0.85, accuracy: Pointer.aimTolerance)
    }

    func testSeenOnceAndThenNoMoreItIsNotPushedFromThere() async throws {
        let phone = SimPhone(w: 494, h: 1110), p = pointer(phone)
        p.finder = { _, _ in self.onItsWay(phone) }
        p.newerLook = { _, _ in (true, nil) }
        _ = try? await p.tap(0.85, 0.59, aim: true)  // clicked at the estimate, or withheld: never moved from the place read
        XCTAssertEqual(moves(phone), 1)
    }
}
