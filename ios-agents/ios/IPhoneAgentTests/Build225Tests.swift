import XCTest
@testable import IPhoneAgent

/// 225: the sharing started again by Echo itself, as 224 did it on the iPad 12-04 02:47Z — brought to the front by its
/// banner, then the system's 「共享整个屏幕」 clicked 0.05 under it (an unseen long move down went 9% too far) and no try
/// after that one: the pointer put on the button by Echo's own window (PointerHover), and all three tries kept.
@MainActor final class Build225Tests: XCTestCase {
    /// A hover's place on the window as a fraction of the screen (the iPad 9: 810 × 1080 points).
    func testHoverAsAFractionOfTheScreen() throws {
        let f = try XCTUnwrap(PointerHover.fraction(CGPoint(x: 405, y: 614.5), screen: CGSize(width: 810, height: 1080)))
        XCTAssertEqual(Double(f.x), 0.5, accuracy: 0.0001)
        XCTAssertEqual(Double(f.y), 0.569, accuracy: 0.0001)
        XCTAssertNil(PointerHover.fraction(CGPoint(x: 1, y: 1), screen: .zero))
    }

    /// A red spot seen at the same place though the pointer was moved 0.02 or more is the screen's own (224, 12-04
    /// 03:11Z: an article's red-ringed icon at (0.277, 0.194) seen there after corrections of 0.26 and 0.18 of the
    /// screen); a small move, or a spot that moved, says nothing. (The article's frame: Fixtures/echo224-article-red-icons.)
    func testARedThatStaysPutIsNotThePointer() {
        let span = (w: 5854, h: 7626)
        let icon = CGPoint(x: 0.277, y: 0.194)
        XCTAssertTrue(Pointer.stayedPut(icon, CGPoint(x: 0.2785, y: 0.1950), from: (1772, 1754), to: (113, 373), span: span))
        XCTAssertFalse(Pointer.stayedPut(icon, icon, from: (1772, 1754), to: (1800, 1760), span: span), "moved under 0.02")
        XCTAssertFalse(Pointer.stayedPut(icon, CGPoint(x: 0.10, y: 0.06), from: (1772, 1754), to: (113, 373), span: span))
        XCTAssertFalse(Pointer.stayedPut(icon, icon, from: (0, 0), to: (500, 500), span: (w: 0, h: 0)))
        XCTAssertTrue(Pointer.samePlace(icon, CGPoint(x: 0.279, y: 0.196)))
        XCTAssertFalse(Pointer.samePlace(icon, CGPoint(x: 0.285, y: 0.194)))
    }

    /// 226: the nudge that shows what moves is one the pointer really goes with at the fastest speed (measured 12-04:
    /// 60 units nothing, 200 units 0.0125–0.0135 of the screen — three times what tells a moved red from a still one).
    func testTheNudgeMovesThePointer() {
        let span = CommandChannel.padSpan
        defer { CommandChannel.padSpan = span }
        CommandChannel.padSpan = (5854, 7626)  // the span it was measured on; 260: a share of the span in use
        XCTAssertGreaterThanOrEqual(Pointer.padSpotNudge, 200)
        XCTAssertFalse(Pointer.samePlace(CGPoint(x: 0.178, y: 0.403), CGPoint(x: 0.178 + 0.0125, y: 0.403)))
    }

    /// Only what the window told since a move counts: an older hover is no answer about where the move ended.
    func testHoverSinceAMove() {
        PointerHover.note(CGPoint(x: 0.35, y: 0.04), at: 100)
        XCTAssertNil(PointerHover.since(101), "told before the move")
        PointerHover.note(CGPoint(x: 0.5, y: 0.569), at: 102)
        XCTAssertEqual(PointerHover.since(101), CGPoint(x: 0.5, y: 0.569))
    }

    /// 227: the hover's first move is one the pointer goes with (0.02 of the screen or more); a move of nothing, or a
    /// few units, gets the nudge instead (226 sent 「move 0 0」 with the pointer reckoned on the target: nothing told).
    func testTheHoversFirstMoveIsAMove() {
        let span = (w: 5854, h: 7626)
        XCTAssertFalse(Pointer.hoverMoveIsOne((0, 0), span: span))
        XCTAssertFalse(Pointer.hoverMoveIsOne((60, 60), span: span))
        XCTAssertTrue(Pointer.hoverMoveIsOne((878, 4034), span: span))
        XCTAssertTrue(Pointer.hoverMoveIsOne((0, 160), span: span))
        XCTAssertFalse(Pointer.hoverMoveIsOne((500, 500), span: (w: 0, h: 0)))
    }

    /// 227: a test channel tap is strict — no unseen click at any distance (218's withhold is for long moves only).
    func testStrictWithholdsShortUnseenClicks() {
        XCTAssertTrue(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true, unseenUnits: 40), "218: a short unseen move clicks")
        XCTAssertFalse(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true, unseenUnits: Int.max), "227: strict, as the test channel")
    }
}
