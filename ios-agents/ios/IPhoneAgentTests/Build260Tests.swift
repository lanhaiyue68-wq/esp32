import XCTest
@testable import IPhoneAgent

/// 260: Echo 258 on the owner's iPad, 12-17 18:58–19:07 (北京 17:58–18:07): three calibrations failed. The numbers are
/// that evening's log and frames.
@MainActor final class Build260Tests: XCTestCase {
    private func close(_ a: Double?, _ b: Double, _ within: Double, file: StaticString = #filePath, line: UInt = #line) {
        guard let a else { return XCTFail("nil, \(b) expected", file: file, line: line) }
        XCTAssertEqual(a, b, accuracy: within, file: file, line: line)
    }

    /// A calibration's moves go by the speed table, as every move does; only with the planned moves off are they sent raw.
    func testACalibrationMovesByTheTable() {
        let span = CommandChannel.padSpan, aspect = CommandChannel.padAspect
        let off = UserDefaults.standard.bool(forKey: CommandChannel.padPlanOffKey)
        defer {
            CommandChannel.padSpan = span
            CommandChannel.padAspect = aspect
            CommandChannel.padCalibrating = false
            UserDefaults.standard.set(off, forKey: CommandChannel.padPlanOffKey)
        }
        CommandChannel.padSpan = (5854, 7626)
        CommandChannel.padAspect = 0.75
        UserDefaults.standard.set(false, forKey: CommandChannel.padPlanOffKey)
        let everyday = CommandChannel.padGainNow
        XCTAssertLessThan(everyday.x, 0.9, "a span of 5854 is not what is sent")
        CommandChannel.padCalibrating = true
        XCTAssertEqual(CommandChannel.padGainNow.x, everyday.x, accuracy: 1e-9)
        XCTAssertEqual(CommandChannel.padGainNow.y, everyday.y, accuracy: 1e-9)
        UserDefaults.standard.set(true, forKey: CommandChannel.padPlanOffKey)
        XCTAssertEqual(CommandChannel.padGainNow.x, 1)
        XCTAssertEqual(CommandChannel.padGainNow.y, 1)
    }

    /// The nudge that finds the pointer is the same share of the screen on any span.
    func testTheNudgeIsAShareOfTheSpan() {
        let span = CommandChannel.padSpan
        defer { CommandChannel.padSpan = span }
        CommandChannel.padSpan = (5854, 7626)
        XCTAssertEqual(Pointer.padSpotNudge, 351)
        CommandChannel.padSpan = (1750, 2330)
        XCTAssertEqual(Pointer.padSpotNudge, 105)
        CommandChannel.padSpan = (400, 500)
        XCTAssertEqual(Pointer.padSpotNudge, 60)
    }

    /// The pointer went 0.177 with the nudge, past the 0.06 looked in: it is the pointer, not the screen's own red.
    func testAPointerGoneFurtherThanTheWindowIsThePointer() {
        let red = CGPoint(x: 0.3583, y: 0.4188)
        XCTAssertTrue(Pointer.wentWithNudge(red, CGPoint(x: 0.5354, y: 0.4172), nudge: 350))
        XCTAssertFalse(Pointer.wentWithNudge(red, CGPoint(x: 0.5354, y: 0.4172), nudge: -350), "the other way")
        XCTAssertFalse(Pointer.wentWithNudge(red, CGPoint(x: 0.5354, y: 0.60), nudge: 350), "another row")
        XCTAssertFalse(Pointer.wentWithNudge(red, red, nudge: 350))
    }

    /// With the planned moves off: moves that end on an edge still bring down a span four times too big.
    func testAMoveStoppedByAnEdgeBoundsTheSpan() {
        // the log's four moves: -1182 → -0.902, 2914 → 0.983, -2841 → -0.983, 2914 → 0.985; the span stayed 5854
        let w = Pointer.padSpanSeen(5854, units: -1182, moved: -0.902, stopped: true)
        XCTAssertEqual(w, 5854.0 / 3, accuracy: 0.1, "a third at most in one step")
        XCTAssertEqual(Pointer.padSpanSeen(w, units: -1182, moved: -0.902, stopped: true), 1182 / 0.902, accuracy: 0.1)
        XCTAssertEqual(Pointer.padSpanSeen(1409, units: 2914, moved: 0.983, stopped: true), 1409, "never up from an edge")
        XCTAssertEqual(Pointer.padSpanSeen(7626, units: 1784, moved: 0.915, stopped: false), 7626.0 / 3, accuracy: 0.1)
        XCTAssertEqual(Pointer.padSpanSeen(1409, units: 30, moved: 0.02, stopped: false), 1409, "too short to say")
    }

    func testTheRightEdgeIsNotTheMiddle() {
        XCTAssertTrue(Pointer.padByEdge(CGPoint(x: 0.988, y: 0.494)))
        XCTAssertTrue(Pointer.padByEdge(CGPoint(x: 0.5, y: 0.05)))
        XCTAssertFalse(Pointer.padByEdge(CGPoint(x: 0.42, y: 0.53)))
    }

    /// The 跟踪速度 drawn since the table was learned: the home's own moves put the table right.
    func testTheHomeTakesAChangedSpeed() {
        close(PadPlan.homeSpeed(predicted: (200, 100), observed: (420, 210), stopped: (false, false)), 2.1, 0.001)
        close(PadPlan.homeSpeed(predicted: (-200, 100), observed: (-90, 45), stopped: (false, false)), 0.45, 0.001)
        XCTAssertNil(PadPlan.homeSpeed(predicted: (200, 100), observed: (214, 95), stopped: (false, false)), "the everyday learning's")
        // stopped by the right edge: at least that far; the free axis says it better
        close(PadPlan.homeSpeed(predicted: (240, 10), observed: (930, 30), stopped: (true, false)), 3.875, 0.001)
        close(PadPlan.homeSpeed(predicted: (240, 100), observed: (470, 400), stopped: (true, false)), 4, 0.001)
        XCTAssertNil(PadPlan.homeSpeed(predicted: (240, 10), observed: (200, 10), stopped: (true, false)), "short of it and stopped: nothing")
        XCTAssertNil(PadPlan.homeSpeed(predicted: (20, 10), observed: (60, 30), stopped: (false, false)), "too short to say")
        XCTAssertNil(PadPlan.homeSpeed(predicted: (200, 0), observed: (-150, 0), stopped: (false, false)), "another thing seen")
    }

    /// The table put back as it was after a calibration that failed.
    func testTheTableIsPutBack() {
        let before = PadPlan.learner, kept = UserDefaults.standard.array(forKey: PadPlan.tableKey)
        defer {
            PadPlan.learner = before
            UserDefaults.standard.set(kept, forKey: PadPlan.tableKey)
        }
        PadPlan.put(PadPlan.Learner(table: PadPlan.fastest))
        PadPlan.rescale(0.5)
        XCTAssertEqual(PadPlan.learner.table[7], PadPlan.fastest[7] / 2, accuracy: 1e-9)
        PadPlan.put(PadPlan.Learner(table: PadPlan.fastest))
        XCTAssertEqual(PadPlan.learner.table, PadPlan.fastest)
        XCTAssertEqual(UserDefaults.standard.array(forKey: PadPlan.tableKey) as? [Double], PadPlan.fastest)
    }
}
