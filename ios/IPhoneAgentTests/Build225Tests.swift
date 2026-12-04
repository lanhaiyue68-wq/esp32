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

    /// Only what the window told since a move counts: an older hover is no answer about where the move ended.
    func testHoverSinceAMove() {
        PointerHover.note(CGPoint(x: 0.35, y: 0.04), at: 100)
        XCTAssertNil(PointerHover.since(101), "told before the move")
        PointerHover.note(CGPoint(x: 0.5, y: 0.569), at: 102)
        XCTAssertEqual(PointerHover.since(101), CGPoint(x: 0.5, y: 0.569))
    }

    /// The button the sheet shows (the owner's screenshot 12-04 10:51: 「共享整个屏幕」 at 0.500, 0.568 of the screen, the
    /// row 0.546–0.590 tall, 0.32–0.68 wide): the place kept for it is inside it.
    func testTheSheetsButtonPlace() {
        let p = AppModel.shareWholeScreen
        XCTAssertTrue((0.546...0.590).contains(Double(p.y)))
        XCTAssertTrue((0.32...0.68).contains(Double(p.x)))
    }

    func testReshareWantedIsKeptInTheWatchsState() {
        var s = PaneWatchState()
        XCTAssertFalse(s.reshareWanted)
        s.reshareWanted = true
        XCTAssertTrue(s.reshareWanted)
    }
}
