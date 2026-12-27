import XCTest
@testable import IPhoneAgent

/// 224: the screen sharing gone while a hand's pause held (Echo 223 on the iPad, 12-04 00:32Z), and Echo brought to the
/// front by its own banner when the Dock is down (user 12-04: 「同意，點橫幅」).
@MainActor final class Build224Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// With no picture a hand's pause cannot be judged still: it waits for nothing, and the sharing's steps run.
    func testHandPauseWaitsOnlyWithAPicture() {
        XCTAssertTrue(XiaoLanPanes.handPauseJudged(picture: true))
        XCTAssertFalse(XiaoLanPanes.handPauseJudged(picture: false), "223: the pause never ended, nothing told, nothing shared again")
    }

    /// The banner's spot: on another app's banner across both windows' tops (12-02 21:46, the iPad 9), between its words'
    /// left and right ends and its first and last lines; clear of the top edge and the corners.
    func testBannerSpotIsOnABanner() throws {
        let p = XiaoLanPanes.reshareBanner
        let rows = CandidatePicker.rows(in: try fixture("echo218-other-apps-banner-over-both"), top: 0, bottom: 0.1)
        let words = rows.joined().filter { $0.box.minX > 0.15 && $0.box.maxX < 0.85 && $0.text.count >= 6 }
        let read = words.map { String(format: "「%@」%.3f-%.3f,%.3f-%.3f", $0.text, Double($0.box.minX), Double($0.box.maxX), Double($0.box.minY), Double($0.box.maxY)) }
        XCTAssertGreaterThanOrEqual(words.count, 2, "\(read)")
        XCTAssertLessThan(words.map { Double($0.box.minX) }.min()!, Double(p.x), "\(read)")
        XCTAssertGreaterThan(words.map { Double($0.box.maxX) }.max()!, Double(p.x), "\(read)")
        XCTAssertLessThan(words.map { Double($0.box.minY) }.min()!, Double(p.y), "\(read)")
        XCTAssertGreaterThan(words.map { Double($0.box.maxY) }.max()!, Double(p.y), "\(read)")
        XCTAssertGreaterThan(Double(p.y), 0.02, "no push on the top edge")
        XCTAssertTrue((0.1...0.9).contains(Double(p.x)), "no corner")
    }

    /// A held drag goes at its own small step (the article read 12-04: at the board's 60 the page went four times as far
    /// as the pointer and two sections went by unread), and is made as long as the table says at that step.
    func testHeldDragsGoAtTheirOwnStep() throws {
        XCTAssertEqual(CommandChannel.padHeldStep, 16)
        XCTAssertLessThan(CommandChannel.padHeldStep, CommandChannel.padStep)
        let held = try XCTUnwrap(CommandChannel.padHeldStroke("stroke 0 -572 0 -572 0 -572 0 -572"))
        let v = held.split(separator: " ").dropFirst().compactMap { Int($0) }
        let pieces = stride(from: 0, to: v.count, by: 2).map { PadPlan.Piece(x: v[$0], y: v[$0 + 1]) }
        let chop = PadPlan.chop(pieces, step: CommandChannel.padHeldStep)
        XCTAssertGreaterThanOrEqual(chop.reports.count, 20, "a slow drag: many small reports, not 3 or 4 big ones")
    }

    /// A move that went 2.83 times what was reckoned (the speed put back to its fastest, 12-04): its corrections go at its
    /// inverse, not as the table says; one within a quarter of what was reckoned changes nothing; a short one says nothing.
    func testCorrectionsGoAsTheMoveWent() throws {
        let r = try XCTUnwrap(PadPlan.along(predicted: (x: 0, y: 200), observed: (x: 10, y: 566)))
        XCTAssertEqual(r, 2.83, accuracy: 0.01)
        XCTAssertEqual(PadPlan.correctionScale(r), 1 / 2.83, accuracy: 0.01)
        XCTAssertEqual(PadPlan.correctionScale(0.43), 1 / 0.43, accuracy: 0.01, "the speed put to the middle")
        XCTAssertEqual(PadPlan.correctionScale(1.1), 1)
        XCTAssertEqual(PadPlan.correctionScale(0.79), 1, "a move's own noise")
        XCTAssertEqual(PadPlan.correctionScale(1.21), 1, "a move's own noise")
        XCTAssertEqual(PadPlan.correctionScale(0.1), 3, "kept within 0.3…3")
        XCTAssertEqual(PadPlan.correctionScale(nil), 1)
        XCTAssertNil(PadPlan.along(predicted: (x: 20, y: 10), observed: (x: 60, y: 30)))
        XCTAssertTrue(Pointer.clicksUnseen(.onTarget, seenOnly: true, pad: true, unseenUnits: 5000))
        XCTAssertFalse(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true, unseenUnits: 5000), "the test channel's taps since 224")
    }

    /// The article's screens: one that shares a line with the one before joins; one that shares none is told.
    func testScreensOverlap() {
        let a = ["看到一个好软件或者好功能", "想搬进自己的项目", "这三个开源工具，一个管看懂"]
        XCTAssertTrue(XiaoLanMediaFind.scrollOverlaps(a, ["想搬进自己的项目", "这三个开源工具，一个管看懂", "三件工具，各管一摊"]))
        XCTAssertFalse(XiaoLanMediaFind.scrollOverlaps(a, ["第3步，核证据", "这步最容易被跳过"]))
    }

    /// WeCom's field in the twenty-at-once run (Echo 223, 12-04 00:58:45Z, the frame kept with the one message not sent):
    /// its middle had been taken at 0.8525, the field 0.847–0.884 — on the whole screen, 0.865; a stop just over it finds
    /// it too; the chat's bubbles are no field. WeChat's on the left the same way.
    func testFieldMiddleOnTheWholeScreen() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo223-wecom-field-burst")))
        let wecom = [0.50, 0.66].map { 0.487 + $0 * 0.513 }
        XCTAssertEqual(try XCTUnwrap(XiaoLanPanes.fieldMiddle(px, xs: wecom, y: 0.8525)), 0.865, accuracy: 0.004)
        XCTAssertEqual(try XCTUnwrap(XiaoLanPanes.fieldMiddle(px, xs: wecom, y: 0.845)), 0.865, accuracy: 0.004)
        XCTAssertNil(XiaoLanPanes.fieldMiddle(px, xs: wecom, y: 0.60))
        XCTAssertNil(XiaoLanPanes.fieldMiddle(px, xs: wecom, y: 0.70))
        let wechat = [0.50, 0.66].map { $0 * 0.474 }
        XCTAssertEqual(try XCTUnwrap(XiaoLanPanes.fieldMiddle(px, xs: wechat, y: 0.86)), 0.859, accuracy: 0.004)
        XCTAssertNil(XiaoLanPanes.fieldMiddle(px, xs: wechat, y: 0.50))
    }
}
