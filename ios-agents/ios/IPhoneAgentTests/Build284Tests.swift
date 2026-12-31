import XCTest
@testable import IPhoneAgent

/// 284: the owner's own long video, sent into his private chat, is watched to its end.
@MainActor final class Build284Tests: XCTestCase {
    func testHowMuchOfAVideoIsWatched() {
        XCTAssertEqual(XiaoLanMediaFind.videoSpan(359, eligible: true, owner: true), 359, "the owner's: whole")
        XCTAssertEqual(XiaoLanMediaFind.videoSpan(723, eligible: true, owner: true), 600, "ten minutes at most")
        XCTAssertNil(XiaoLanMediaFind.videoSpan(359, eligible: true, owner: false), "another's: its cover, as before")
        XCTAssertEqual(XiaoLanMediaFind.videoSpan(83, eligible: true, owner: false), 83)
        XCTAssertEqual(XiaoLanMediaFind.videoSpan(120, eligible: true, owner: false), 120)
        XCTAssertNil(XiaoLanMediaFind.videoSpan(83, eligible: false, owner: false), "a group that is not studied")
        XCTAssertEqual(XiaoLanMediaFind.videoSpan(0, eligible: true, owner: true), 1)
    }

    func testPicturesTakenAsItPlays() {
        XCTAssertEqual(XiaoLanMediaFind.videoLooks(83), 2)
        XCTAssertEqual(XiaoLanMediaFind.videoLooks(120), 2)
        XCTAssertEqual(XiaoLanMediaFind.videoLooks(359), 6)
        XCTAssertEqual(XiaoLanMediaFind.videoLooks(600), 7)
    }

    func testWhatIsSaidOfItsLength() {
        XCTAssertEqual(XiaoLanMediaFind.videoWatched(359, span: 359, stoppedAt: nil), "时长 5:59")
        XCTAssertEqual(XiaoLanMediaFind.videoWatched(723, span: 600, stoppedAt: nil), "时长 12:03（只看了前 10 分钟）")
        XCTAssertEqual(XiaoLanMediaFind.videoWatched(359, span: 359, stoppedAt: 130), "时长 5:59（看到 2:10 有别的消息要发，先停了）")
        XCTAssertEqual(XiaoLanMediaFind.videoWatched(359, span: 359, stoppedAt: 357), "时长 5:59", "its last seconds")
    }

    func testAListenStopsWhenTold() async {
        let began = Date()
        _ = await ScreenListener.listen(seconds: 30, frame: { nil }, stop: { true })
        XCTAssertLessThan(Date().timeIntervalSince(began), 10)
    }
}
