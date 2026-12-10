import XCTest
import UIKit
@testable import IPhoneAgent

/// 245: the 12-10 errors and the speed-ups, one build (the owner: 「先止錯，然后再提速，一次性做在一個APP里」).
/// - echo245-keyboard-row-handwriting / -pinyin: the bottom 128 px of the iPad's screen (y 1152–1280 of 1280) with WeCom's
///   简体手写 and 简体拼音 up over 企微测试群, 12-10 18:40 首爾 — the keyboard's row only, no chat in them.
@MainActor final class Build245Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// A piece as the test channel's /ocr gives it: 「text @midX,midY wxh」 (screen fractions).
    private func piece(_ text: String, _ midX: Double, _ midY: Double, _ w: Double, _ h: Double) -> CandidatePicker.Piece {
        CandidatePicker.Piece(text: text, box: CGRect(x: midX - w / 2, y: midY - h / 2, width: w, height: h))
    }

    // MARK: a system keyboard with no letter key is a keyboard (简体手写)

    /// 243 on the iPad, 12-10 09:11Z: 简体手写 up in WeCom after the install, 「no keyboard on screen to switch from」,
    /// twelve sends failed. Its lower half as /ocr read it on the iPad at 18:40 首爾 (12-10, 简体手写 brought up again).
    func testTheHandwritingKeyboardIsAKeyboard() {
        let rows = [[piece("←", 0.053, 0.652, 0.027, 0.022)],
                    [piece(".？123", 0.031, 0.980, 0.058, 0.017)],
                    [piece("•日我你在", 0.236, 0.654, 0.277, 0.022)],
                    [piece("这", 0.435, 0.651, 0.033, 0.020)],
                    [piece("不是", 0.548, 0.653, 0.105, 0.019)],
                    [piece("好他那", 0.789, 0.654, 0.202, 0.019)]]
        XCTAssertTrue(CandidatePicker.keyboardUp(rows: rows))
        XCTAssertEqual(CandidatePicker.numbersKey(rows)?.text, ".？123")
        // a chat's own 「123」 higher up, or right of the corner, is no numbers key (a row of digits may still count as
        // keys by 187's rule: what is told here is the numbers key alone)
        XCTAssertNil(CandidatePicker.numbersKey([[piece("123", 0.031, 0.80, 0.05, 0.02)], [piece("123", 0.5, 0.98, 0.05, 0.02)]]))
    }

    func testTheGlobeIsTheKeyRightOfTheNumbersKey() throws {
        // the row's y in the fixture: 0.980 of the screen → (1254 − 1152) / 128; 拼音's 0.966 → (1236 − 1152) / 128
        let hand = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo245-keyboard-row-handwriting")))
        let pinyin = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo245-keyboard-row-pinyin")))
        XCTAssertEqual(try XCTUnwrap(Vision.nextKeyCentre(hand, x: 0.031, y: 0.797)), 0.098, accuracy: 0.006)
        XCTAssertEqual(try XCTUnwrap(Vision.nextKeyCentre(pinyin, x: 0.046, y: 0.656)), 0.128, accuracy: 0.006)
        // the globe's own keys (measured on the frames): 手写 0.068–0.128, 拼音 0.093–0.163 — the click well inside;
        // the whole screen as the iPad's (960×1280), the row put back where it was
        let jpeg = try fixture("echo245-keyboard-row-handwriting")
        let row = try XCTUnwrap(UIImage(data: jpeg))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let screen = UIGraphicsImageRenderer(size: CGSize(width: 960, height: 1280), format: format).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: 960, height: 1280))
            row.draw(at: CGPoint(x: 0, y: 1152))
        }
        let px = try XCTUnwrap(screen.jpegData(compressionQuality: 0.95).flatMap { WatchOCR.Pixels($0) })
        let rows = [[piece(".？123", 0.031, 0.980, 0.058, 0.017)]]
        let spot = AppModel.globeSpot(rows, pad: true, px: px)
        XCTAssertTrue((0.078...0.118).contains(Double(spot.x)), "\(spot.x)")
        XCTAssertEqual(Double(spot.y), 0.980, accuracy: 0.001)
    }

    // MARK: WeChat opens a WeCom group to clear its mark last, and once in 3 minutes

    /// 12-10 03:29–10:10 on the iPad: 152 of WeChat's 222 opens were WeCom groups opened only to clear their marks.
    func testAWeComGroupsMarkIsClearedLastAndNotEveryTime() {
        XCTAssertTrue(XiaoLanPanes.weComClearDue(othersMarked: false, lastCleared: nil, now: 1000))
        XCTAssertFalse(XiaoLanPanes.weComClearDue(othersMarked: true, lastCleared: nil, now: 1000), "a chat of WeChat's own first")
        XCTAssertFalse(XiaoLanPanes.weComClearDue(othersMarked: false, lastCleared: 1000 - 179, now: 1000), "cleared 179 s ago")
        XCTAssertTrue(XiaoLanPanes.weComClearDue(othersMarked: false, lastCleared: 1000 - 180, now: 1000))
    }

    // MARK: the read after a media look takes the media looked at for no new ones

    private func line(_ text: String, mine: Bool = false) -> WatchReport.Line {
        WatchReport.Line(sender: mine ? "" : "蓝", text: text, mine: mine)
    }

    func testTheMediaLookedAtReadAnotherWayAreNotNew() {
        let found = [line("你好呀今天怎么样"), line("我很好", mine: true), line("[视频号] DEYKWS")]
        let after = [line("你好呀今天怎么样"), line("我很好", mine: true), line("[视频] 0:08")]
        XCTAssertEqual(XiaoLanBatch.theirsAfterMine(found), 1)
        XCTAssertTrue(XiaoLanBatch.sameAsLooked(after, fresh: [line("[视频] 0:08")], looked: 1))
        // one more of theirs under my line: something came in
        let more = after + [line("[图片]")]
        XCTAssertFalse(XiaoLanBatch.sameAsLooked(more, fresh: [line("[图片]")], looked: 1))
        // words of theirs among the new ones are never dropped so
        XCTAssertFalse(XiaoLanBatch.sameAsLooked(after, fresh: [line("在吗在吗")], looked: 1))
        // no line of mine on the window: not told
        XCTAssertFalse(XiaoLanBatch.sameAsLooked([line("[图片]")], fresh: [line("[图片]")], looked: nil))
        XCTAssertNil(XiaoLanBatch.theirsAfterMine([line("[图片]")]))
    }
}
