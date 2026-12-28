import XCTest
@testable import IPhoneAgent

/// 275 (小藍 274 on the iPad, 12-28): the look at a picture from before the move, the pointer not drawn in it yet.
@MainActor final class Build275Tests: XCTestCase {
    private func pointer() -> Pointer {
        Pointer(device: SimPhone(w: 494, h: 1110),
                calibrationFile: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
    }

    func testThePointerDrawnInTheNextPictureIsSeen() async {
        let p = pointer(), at = CGPoint(x: 0.056, y: 0.070)
        var looks = 0
        p.newerLook = { _, _ in looks += 1; return (true, at) }
        let seen = await p.lateLook(0.021, 0.049)
        XCTAssertEqual(seen, at)
        XCTAssertEqual(looks, 1, "seen, it is not looked for again")
    }

    func testOneMorePictureWhenTheNextStillHasNone() async {
        let p = pointer(), at = CGPoint(x: 0.056, y: 0.070)
        var looks = 0
        p.newerLook = { _, _ in looks += 1; return (true, looks == 1 ? nil : at) }
        let seen = await p.lateLook(0.021, 0.049)
        XCTAssertEqual(seen, at)
    }

    /// Red on red (227): not seen however often it is looked at; the nudge's turn, after two pictures.
    func testNotSeenAtAllIsLeftToTheNudge() async {
        let p = pointer()
        var looks = 0
        p.newerLook = { _, _ in looks += 1; return (true, nil) }
        let seen = await p.lateLook(0.021, 0.049)
        XCTAssertNil(seen)
        XCTAssertEqual(looks, Pointer.lateLooks)
    }

    func testNoNewerPictureIsNoLongWait() async {
        let p = pointer()
        var looks = 0
        p.newerLook = { _, _ in looks += 1; return (false, nil) }
        let seen = await p.lateLook(0.021, 0.049)
        XCTAssertNil(seen)
        XCTAssertEqual(looks, 1)
    }
}
