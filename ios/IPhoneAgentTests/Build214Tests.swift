import XCTest
import UIKit
@testable import IPhoneAgent

/// 214: what 213 on the iPad showed the night it was installed (12-01, the owner asleep): a picture of theirs that was
/// never sent reported and answered, a reply not sent after the chat was scrolled up, and a quote that went out
/// reported failed. The pictures are WeChat's window as it was each time (0–0.487 of the screen, its top 0.881).
@MainActor final class Build214Tests: XCTestCase {
    private func fixture(_ name: String) throws -> URL {
        try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
    }
    private func pixels(_ name: String) throws -> WatchOCR.Pixels {
        try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture(name))), name)
    }

    /// 00:39:50: WeCom's keyboard gone, WeChat's bar left up with a blank under it, WeCom's window — the front one —
    /// shadowing WeChat's right third: 213 told no bar (no row white edge to edge) and read the chat down to the
    /// window's bottom. The bar's top is told; so it is with the bar at the bottom (00:40:10), and a window in no
    /// shadow is told as it was.
    func testTheBarIsToldUnderTheOtherWindowsShadow() throws {
        let up = try pixels("echo213-bar-left-up")
        XCTAssertEqual(try XCTUnwrap(up.inputTop(from: 0.12), "the bar left up"), 0.782, accuracy: 0.008)
        XCTAssertEqual(try XCTUnwrap(up.inputTop(from: 0.3)), 0.782, accuracy: 0.008)
        let down = try pixels("echo213-bar-shadowed")
        XCTAssertEqual(try XCTUnwrap(down.inputTop(from: 0.3), "the bar at the bottom"), 0.938, accuracy: 0.008)
        let plain = try pixels("echo212-quotebar-nokeys")
        XCTAssertEqual(try XCTUnwrap(plain.inputTop(from: 0.3), "no shadow: as 213 told it"), 0.862, accuracy: 0.005)
        XCTAssertNil(try pixels("echo212-album-wechat").inputTop(from: 0.3), "an album has no bar")
    }

    /// The same window read: its bar and the blank under it are no line — 213 reported 「し[图片]」 from 蓝海乐 here
    /// (00:32, 00:39, 01:22), looked at 「the picture」 (「这是聊天界面的输入区域…」) and sent a reply to it.
    func testTheBarLeftUpIsNoPictureOfTheirs() throws {
        let data = try Data(contentsOf: fixture("echo213-bar-left-up"))
        let rows = CandidatePicker.rows(in: data, top: 0, bottom: 1)
        let read = try XCTUnwrap(WatchOCR.screen(data, title: "蓝海乐", rows: rows))
        XCTAssertFalse(read.lines.contains { !$0.mine && $0.text.contains("图片") },
                       "\(read.lines.map { ($0.mine ? "mine " : "theirs ") + $0.text })")
    }

    /// 00:15 and 01:23–01:26: WeChat's chat scrolled up (a back's click that missed, the quote's search), a bubble
    /// showing through the top of the bar: 213 refused the field at the bottom and took a file's card half way up
    /// (「微信的输入框没找准（找到的在聊天中间），没有点」) or found none (「微信里没找到输入框」). The field at the bottom
    /// is found in each; left up with the bar it is found where it is.
    func testTheFieldAtTheBottomIsFoundUnderATintedBar() throws {
        for name in ["echo213-field-under-card", "echo213-field-tinted", "echo213-field-midchat", "echo213-bar-shadowed"] {
            let field = try XCTUnwrap(XiaoLanPanes.inputField(try pixels(name)), name)
            XCTAssertEqual(Double(field.y), 0.962, accuracy: 0.008, name)
        }
        let up = try XCTUnwrap(XiaoLanPanes.inputField(try pixels("echo213-bar-left-up")))
        XCTAssertEqual(Double(up.y), 0.815, accuracy: 0.008, "0.717 of the screen, where the keyboard would hold it")
        let quoted = try XCTUnwrap(XiaoLanPanes.inputField(try pixels("echo212-quotebar-nokeys")))
        XCTAssertEqual(Double(quoted.y), 0.892, accuracy: 0.008, "over a quote bar: as 213 found it")
    }

    /// 00:37, WeCom, twice of two: the quote's reply went out and was read without its 的, in the chat and on the list;
    /// 「企业微信里没有发出去」 was reported. One inner letter not read is still that line; a digit, the first or the last
    /// letter not read is another.
    func testALetterNotReadIsStillTheLineSent() {
        let text = "十0136引用第10则的回复", sig = XiaoLanSelf.sendSignature(text)
        XCTAssertEqual(sig, "10则的回复")
        XCTAssertTrue(XiaoLanSelf.shows("十0136引用第10则回复", signature: sig, of: text), "as the chat was read")
        XCTAssertTrue(XiaoLanSelf.previewShowsSent("十0136引用第10则回复", text), "as the list was read")
        XCTAssertTrue(XiaoLanSelf.shows("十0136引用第10则的回复", signature: sig, of: text))
        XCTAssertFalse(XiaoLanSelf.shows("十0136引用第1则的回复", signature: sig, of: text), "a digit not read: another line")
        XCTAssertFalse(XiaoLanSelf.shows("十0136第10则：连发十则", signature: sig, of: text), "the line quoted")
        XCTAssertFalse(XiaoLanSelf.oneDropped("0则的回复", sig), "its first letter not read")
        XCTAssertFalse(XiaoLanSelf.oneDropped("引用第10则的回", sig), "its last letter not read")
        XCTAssertFalse(XiaoLanSelf.oneDropped("10则回", "10则回复"), "a signature under six letters is read whole")
        let other = "十0136引用第3则的回复", sig3 = XiaoLanSelf.sendSignature(other)
        XCTAssertTrue(XiaoLanSelf.shows("+0136引用第3则回复", signature: sig3, of: other), "01:38's reading")
        XCTAssertFalse(XiaoLanSelf.shows("十0136引用第10则回复", signature: sig3, of: other), "the reply before it")
    }

    private func rows(_ texts: [String]) -> [[CandidatePicker.Piece]] {
        texts.enumerated().map { i, t in [CandidatePicker.Piece(text: t, box: CGRect(x: 0.3, y: 0.30 + Double(i) * 0.05, width: 0.4, height: 0.02))] }
    }

    /// 00:57, WeCom: the pdf went out and its card was read 「ECholest218.paf」; 「【结果不明】选了文件，但聊天里没看到」
    /// was reported. One letter read as another is that file's card; a digit read otherwise is another file's.
    func testAFilesCardReadWithOneLetterWrongIsFound() {
        XCTAssertNotNil(XiaoLanGroups.findFile(rows(["ECholest218.paf"]), "EchoTest218", band: 0.1...0.95), "as it was read")
        XCTAssertNotNil(XiaoLanGroups.findFile(rows(["EChoTest218.docx"]), "EchoTest218", band: 0.1...0.95), "210's reading")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["EchoTest219.pdf"]), "EchoTest218", band: 0.1...0.95), "another file")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["ECholesl218.paf"]), "EchoTest218", band: 0.1...0.95), "two letters")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["报价单.pdf"]), "报价表", band: 0.1...0.95), "a short name is read whole")
    }

    /// 00:47, WeChat: the line to quote, the newest on the window, read with a 5 for its 引 (its first line; the 句
    /// under it): not found, the reply sent without its quote. It is found; a line that differs in a letter or a digit
    /// of the original's, or in more, is another line.
    func testALineReadWithOneCharacterWrongIsStillQuoted() throws {
        typealias F = XiaoLanMediaFind
        let quote = "Echo213回S1A4：引用用这句"
        XCTAssertNotNil(F.quoteSpot(rows(["Echo213回S1A4:5用用这句"]), quote: quote), "on one line")
        let wrapped = try XCTUnwrap(F.quoteSpot(rows(["你撤回了一条消息", "Echo213回S1A4:5用用这", "句"]), quote: quote), "as the bubble showed it")
        XCTAssertEqual(Double(wrapped.y), 0.36, accuracy: 0.001)
        XCTAssertNil(F.quoteSpot(rows(["Echo213回S1A6:5用回复"]), quote: quote), "the reply under it")
        XCTAssertNil(F.quoteSpot(rows(["Echo213回S1B4：引用用这句"]), quote: quote), "a letter of the original's")
        XCTAssertNil(F.quoteSpot(rows(["Echo213回S1A9：引用用这句"]), quote: quote), "a digit of the original's")
        XCTAssertFalse(F.oneHanMisread("5用用这句", "引用用这句"), "under eight characters")
        XCTAssertTrue(F.oneHanMisread("这个价格是含5费的吗", "这个价格是含运费的吗"))
    }

    /// 214 (user 12-01 「改」): after the short hop to the back arrow, clicked only with the pointer seen on it — within
    /// 0.012 across and 0.005 up or down of the hop's target; not seen, or seen farther off, nothing clicked.
    func testTheShortHopClicksOnlyWithThePointerSeenOnTheArrow() {
        let aim = CGPoint(x: 0.020, y: 0.044)
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(nil, aim: aim), "not seen")
        XCTAssertTrue(XiaoLanPanes.hopOnArrow(aim, aim: aim))
        XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.031, y: 0.048), aim: aim), "a little right and down, on the arrow")
        XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.010, y: 0.040), aim: aim), "a little left and up, on the arrow")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.020, y: 0.037), aim: aim), "0.007 up: toward the window's top")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.020, y: 0.051), aim: aim), "0.007 down")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.035, y: 0.044), aim: aim), "0.015 right")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.069, y: 0.122), aim: aim), "a far first stop's hop gone wrong")
    }
}
