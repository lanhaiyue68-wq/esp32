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
}
