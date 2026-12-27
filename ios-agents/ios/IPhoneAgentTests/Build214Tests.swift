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

    /// The same window read: its bar and the blank under it are no line — 213 reported 「し[图片]」 from 主人 here
    /// (00:32, 00:39, 01:22), looked at 「the picture」 (「这是聊天界面的输入区域…」) and sent a reply to it.
    func testTheBarLeftUpIsNoPictureOfTheirs() throws {
        let data = try Data(contentsOf: fixture("echo213-bar-left-up"))
        let rows = CandidatePicker.rows(in: data, top: 0, bottom: 1)
        let read = try XCTUnwrap(WatchOCR.screen(data, title: "主人", rows: rows))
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

    /// 214 (12-01, the test records' lines each tried against every other): a shorter line that begins as the original
    /// does and differs at its own last character is another message, not the original's first line; a first line with
    /// a character inside it read wrong, and the whole line with its last character read wrong, still are.
    func testAShorterLineDifferingAtItsEndIsNotTheLineToQuote() {
        typealias F = XiaoLanMediaFind
        XCTAssertFalse(F.oneHanMisread(F.plain("【模拟服务器】收到：嗨"), F.plain("【模拟服务器】收到：OWNER_WECHAT_REMARK：你好")))
        XCTAssertFalse(F.oneHanMisread(F.plain("Echo建群测试2"), F.plain("Echo建群测试 外部｜你已经解散群聊，所有群成员被移出了群聊")))
        XCTAssertFalse(F.oneHanMisread(F.plain("【第三方测试】185企微群1"), F.plain("【第三方测试】185企微群分工")))
        XCTAssertTrue(F.oneHanMisread(F.plain("这是挪瓦咖啡约订单页面，显示您有深烘美式"),
                                      F.plain("这是挪瓦咖啡的订单页面，显示您有深烘美式周卡3次卡（已用1次）")), "a first line, a character inside it read wrong")
        XCTAssertTrue(F.oneHanMisread(F.plain("Echo213回S1A4:5用用这"), F.plain("Echo213回S1A4：引用用这句")), "the night's own reading")
        XCTAssertTrue(F.oneHanMisread("这个价格是含运费的5", "这个价格是含运费的吗"), "the whole line, its last character read wrong")
    }

    /// 214 (user 12-01 「改」): after the short hop to the back arrow, clicked only with the pointer seen on it. The spots
    /// are where the pointer was seen after that hop on the iPad (12-01 20:10–20:17, 213, the two test chats): clicked
    /// there, every one went back; the two not clicked rested over the box. Then 205's and 202's measured spots.
    func testTheShortHopClicksOnlyWithThePointerSeenOnTheArrow() {
        let wechat = CGPoint(x: 0.030, y: 0.051), wework = CGPoint(x: 0.531, y: 0.051)
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(nil, arrow: wechat), "not seen")
        let back: [(Double, Double, CGPoint)] = [
            (0.0292, 0.0500, wechat), (0.0292, 0.0531, wechat), (0.0250, 0.0453, wechat), (0.0208, 0.0563, wechat),
            (0.0396, 0.0437, wechat), (0.0271, 0.0531, wechat), (0.0292, 0.0516, wechat), (0.0187, 0.0484, wechat),
            (0.5375, 0.0469, wework), (0.5229, 0.0563, wework), (0.5167, 0.0469, wework), (0.5229, 0.0531, wework),
            (0.5292, 0.0531, wework), (0.5208, 0.0469, wework), (0.5250, 0.0531, wework), (0.5188, 0.0453, wework),
            (0.5375, 0.0437, wework)]
        for (x, y, arrow) in back {
            XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: x, y: y), arrow: arrow), "\(x), \(y): clicked there, it went back")
        }
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.5188, y: 0.0391), arrow: wework), "rested over the arrow, toward the window's buttons")
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.5229, y: 0.0422), arrow: wework), "rested over the arrow")
        // 205 (11-29 16:12, WeChat's arrow): seen there, the click went back — and did nothing
        XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.019, y: 0.061), arrow: wechat))
        XCTAssertTrue(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.044, y: 0.061), arrow: wechat))
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.033, y: 0.066), arrow: wechat))
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.029, y: 0.072), arrow: wechat))
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.062, y: 0.058), arrow: wechat))
        // 202 (11-28 21:03): clicked with the pointer seen there, WeChat's window came out narrower
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.015, y: 0.041), arrow: wechat))
        XCTAssertFalse(XiaoLanPanes.hopOnArrow(CGPoint(x: 0.069, y: 0.122), arrow: wechat), "a first stop: the hop did not go")
    }

    /// 214: the frames at rest after two of those hops (12-01 20:17, WeChat in 测试群 and WeCom in 企微测试群; everything
    /// under the windows' tops painted out): Echo's own eye sees the pointer by the arrow, about where the copy of it
    /// used that night did (a ring's tip wanders along its edge), and it is on the arrow.
    func testThePointerAtRestAfterAShortHopIsSeenOnTheArrow() throws {
        let cases: [(String, CGPoint, CGPoint)] = [
            ("echo213-hop-wechat-on", CGPoint(x: 0.030, y: 0.051), CGPoint(x: 0.027, y: 0.053)),
            ("echo213-hop-wework-on", CGPoint(x: 0.531, y: 0.051), CGPoint(x: 0.525, y: 0.053))]
        for (name, arrow, was) in cases {
            let frame = try Data(contentsOf: fixture(name))
            let aim = CGPoint(x: arrow.x - 0.0115, y: arrow.y - 0.0075)
            let seen = try XCTUnwrap(Vision.seenPointer(frame, near: aim, window: 0.08), name)
            XCTAssertEqual(Double(seen.x), Double(was.x), accuracy: 0.006, name)
            XCTAssertEqual(Double(seen.y), Double(was.y), accuracy: 0.006, name)
            XCTAssertTrue(XiaoLanPanes.hopOnArrow(seen, arrow: arrow), name)
        }
    }
}
