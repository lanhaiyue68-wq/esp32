import XCTest
@testable import IPhoneAgent

/// 288 (01-01 08:09): a phone's screenshot of a 视频号 page, opened from a group, was taken for the page itself; its
/// "back arrow" clicked nine times, then the window left so for four hours with the watch on.
@MainActor final class Build288Tests: XCTestCase {
    private func p(_ text: String, x: Double, y: Double, wide: Double = 0.1) -> CandidatePicker.Piece {
        CandidatePicker.Piece(text: text, box: CGRect(x: x - wide / 2, y: y - 0.01, width: wide, height: 0.02))
    }

    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg")))
    }

    /// The window as it was that morning: 451 x 1155, the screenshot from 86 to 1045 down, black above and under it.
    private func window(picture: ClosedRange<Double> = 86...1045, ground: UIColor = .black, button: Bool = false) throws -> WatchOCR.Pixels {
        let size = CGSize(width: 451, height: 1155), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.8) { ctx in
            ground.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(red: 0.55, green: 0.4, blue: 0.25, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: picture.lowerBound, width: 451, height: picture.upperBound - picture.lowerBound))
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 5, y: 52, width: 22, height: 22))  // the pointer, where the arrow would be
            if button { ctx.fill(CGRect(x: 385, y: 50, width: 16, height: 16)) }
        }
        return try XCTUnwrap(WatchOCR.Pixels(jpeg))
    }

    func testAScreenshotOfAChannelsPageIsAPicture() {
        let shot = [[p("06:41", x: 0.18, y: 0.106)], [p("稍后看", x: 0.15, y: 0.622), p("06:26", x: 0.74, y: 0.622)], [p("作者提示: 含AI生成内容", x: 0.24, y: 0.703)]]
        XCTAssertTrue(XiaoLanMediaFind.phoneClock(shot))
        XCTAssertFalse(XiaoLanMediaFind.channelsPlayer(shot, author: nil), "285 took it for a page 401 s long")
        XCTAssertTrue(XiaoLanMediaFind.channelsPlayer(Array(shot.dropFirst()), author: nil), "the page itself has no clock inside the window")
        XCTAssertTrue(XiaoLanMediaFind.channelsPlayer(shot, author: nil, jobText: "[视频号] 某某"), "a card is a card")
        XCTAssertFalse(XiaoLanMediaFind.phoneClock([[p("11:03", x: 0.2, y: 0.016)]]), "the iPad's own clock")
        XCTAssertFalse(XiaoLanMediaFind.phoneClock([[p("14:19", x: 0.85, y: 0.15)]]), "a length at the right")
        XCTAssertFalse(XiaoLanMediaFind.phoneClock([[p("65:00", x: 0.2, y: 0.15)]]), "no time of day")
        XCTAssertFalse(XiaoLanMediaFind.phoneClock([[p("06:41 开会通知", x: 0.2, y: 0.15)]]), "a line of words")
    }

    func testAPictureOverTheWindowIsTold() throws {
        XCTAssertTrue(XiaoLanPanes.pictureOpen(try window(), []), "the pointer on the arrow's place does not hide it")
        XCTAssertFalse(XiaoLanPanes.pictureOpen(try window(button: true), []), "a page with a button at its top right")
        XCTAssertFalse(XiaoLanPanes.pictureOpen(try window(ground: UIColor(white: 0.93, alpha: 1)), []), "a chat's ground")
        XCTAssertFalse(XiaoLanPanes.pictureOpen(try window(ground: UIColor(white: 0.1, alpha: 1)), []), "a dark page's ground")
        XCTAssertFalse(XiaoLanPanes.pictureOpen(try window(picture: 0...1155), []), "nothing black at its ends")
        XCTAssertFalse(XiaoLanPanes.pictureOpen(try window(), [[p("邀请你视频通话", x: 0.5, y: 0.35)]]), "a call is never clicked")
    }

    func testOnTheIPadsOwnFrames() throws {
        func side(_ name: String, _ i: Int) throws -> WatchOCR.Pixels {
            let frame = try fixture(name), wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(frame)))
            XCTAssertEqual(wins.count, 2, name)
            return try XCTUnwrap(WatchOCR.Pixels(try XCTUnwrap(XiaoLanPanes.crop(frame, wins[i]))))
        }
        XCTAssertTrue(XiaoLanPanes.pictureOpen(try side("echo218-wecom-viewer-open", 1), []), "WeCom's picture")
        XCTAssertFalse(XiaoLanPanes.pictureOpen(try side("echo218-wecom-viewer-open", 0), []), "the list beside it")
        for name in ["echo218-wecom-viewer-closed", "echo218-wecom-viewer-dark"] {
            for i in 0...1 { XCTAssertFalse(XiaoLanPanes.pictureOpen(try side(name, i), []), "\(name) \(i)") }
        }
    }

    func testClosedByAClickOnItThenByTheArrowByTurns() {
        XCTAssertTrue(XiaoLanPanes.pictureTurn(last: nil, now: 100))
        XCTAssertFalse(XiaoLanPanes.pictureTurn(last: (picture: true, at: 90), now: 100))
        XCTAssertTrue(XiaoLanPanes.pictureTurn(last: (picture: false, at: 90), now: 100))
        XCTAssertTrue(XiaoLanPanes.pictureTurn(last: (picture: true, at: 90), now: 700), "ten minutes on, the picture first again")
        let wechat = XiaoLanPanes.pictureShut(wework: false, width: 0.47)
        XCTAssertEqual(Double(wechat.x), 0.5, accuracy: 0.001)
        XCTAssertEqual(Double(wechat.y), 0.45, accuracy: 0.001)
    }

    func testAPageIsNeverLeftForGood() {
        XCTAssertFalse(XiaoLanPanes.pageBackDue(tries: 0, sinceLast: 9))
        XCTAssertTrue(XiaoLanPanes.pageBackDue(tries: 0, sinceLast: .infinity))
        XCTAssertTrue(XiaoLanPanes.pageBackDue(tries: 5, sinceLast: 10))
        XCTAssertFalse(XiaoLanPanes.pageBackDue(tries: 6, sinceLast: 300))
        XCTAssertTrue(XiaoLanPanes.pageBackDue(tries: 6, sinceLast: 600), "it was six and no more")
        XCTAssertTrue(XiaoLanPanes.pageBackDue(tries: 90, sinceLast: 600))
        XCTAssertFalse(XiaoLanPanes.pageStuck(tries: 5))
        XCTAssertTrue(XiaoLanPanes.pageStuck(tries: 6), "the server told")
    }
}
