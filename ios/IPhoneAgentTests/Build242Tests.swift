import XCTest
import UIKit
@testable import IPhoneAgent

/// 242: what Echo 241 got wrong on the iPad, 12-10, and the owner's own lines by hand.
/// - echo241-wecom-long-bubble-assistive: WeCom's window (企微测试群) at 05:26:27, 辅助触控's grey button over the right
///   end of 【阴影测试长3】's white bubble — taken for a card's picture (the group owner's name in the subtitle painted over);
/// - echo241-wechat-miniprogram-halfsheet: WeChat's window at 05:55, a mini-program (an advertisement) open as a sheet
///   over a private chat, its ⊙ at the sheet's top right.
@MainActor final class Build242Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    private func drawn(_ size: CGSize, _ draw: (CGContext) -> Void) throws -> WatchOCR.Pixels {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            draw(ctx.cgContext)
        }
        return try XCTUnwrap(image.jpegData(compressionQuality: 0.9).flatMap { WatchOCR.Pixels($0) })
    }

    // MARK: 辅助触控's button over a bubble is no card's picture

    func testAssistiveTouchOverALongBubbleIsNoPicture() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo241-wecom-long-bubble-assistive")))
        // 长3's bubble, the button over its right end; 长4's, clear of it (both read as words before 242 too: 长4)
        XCTAssertFalse(XiaoLanMediaFind.pictureBlock(px, in: (370.0 / 1280)...(570.0 / 1280), from: 0.15), "长3 under the button")
        XCTAssertFalse(XiaoLanMediaFind.pictureBlock(px, in: (705.0 / 1280)...(905.0 / 1280), from: 0.15), "长4")
    }

    func testARunToTheWindowsEdgeIsNoPictureButACardsIs() throws {
        let size = CGSize(width: 400, height: 800)
        let span = 0.30...0.42
        let edge = try drawn(size) { c in
            c.setFillColor(UIColor(white: 0.55, alpha: 1).cgColor)
            c.fill(CGRect(x: 328, y: 250, width: 72, height: 60))  // 0.82 to the window's right edge
        }
        XCTAssertFalse(XiaoLanMediaFind.pictureBlock(edge, in: span, from: 0.2))
        let card = try drawn(size) { c in
            c.setFillColor(UIColor(white: 0.15, alpha: 1).cgColor)
            c.fill(CGRect(x: 268, y: 250, width: 52, height: 60))  // 0.67–0.80, white after it
        }
        XCTAssertTrue(XiaoLanMediaFind.pictureBlock(card, in: span, from: 0.2))
        let both = try drawn(size) { c in
            c.setFillColor(UIColor(white: 0.15, alpha: 1).cgColor)
            c.fill(CGRect(x: 268, y: 250, width: 52, height: 60))
            c.setFillColor(UIColor(white: 0.55, alpha: 1).cgColor)
            c.fill(CGRect(x: 340, y: 250, width: 60, height: 60))
        }
        XCTAssertTrue(XiaoLanMediaFind.pictureBlock(both, in: span, from: 0.2), "a card's picture with the button beside it")
    }

    // MARK: a long line read again a little differently

    private func line(_ text: String, mine: Bool = false, sender: String = "蓝") -> WatchReport.Line {
        WatchReport.Line(sender: mine ? "" : sender, text: text, mine: mine)
    }

    func testALongLineReadAgainALittleDifferentlyIsTheSame() {
        let first = "【阴影测试长2】这是一条比较长的测试消息，用来看小蓝在企微那边被微信窗口的阴影压着时，能不能把字读成文字而不是图片"
        let again = "【阴影测试长2】这是一条比较长的测试消息，用来看小蓝在企微那边被微信窗口的阴影压看时，能不能把字读成文字而不是图片："
        let history = [line("【阴影测试短1】收到请忽略"), line(first)]
        let window = [line("【阴影测试短1】收到请忽略"), line(again), line("【阴影测试短2】收到请忽略")]
        XCTAssertNil(XiaoLanBatch.readEnd(window, history: history), "as before: only as it was read")
        XCTAssertEqual(XiaoLanBatch.readEnd(window, history: history, readAgain: true), 2)
        let pick = XiaoLanBatch.pick(window, history: history, opened: .live, justRead: true)
        XCTAssertEqual(pick.lines.map(\.text), ["【阴影测试短2】收到请忽略"])
    }

    func testNumberedOrShortLinesAreNeverTakenForEachOther() {
        let two = line("【阴影测试长2】这是一条比较长的测试消息，用来看小蓝在企微那边")
        let three = line("【阴影测试长3】这是一条比较长的测试消息，用来看小蓝在企微那边")
        XCTAssertFalse(XiaoLanBatch.readAlike(two, three))
        XCTAssertFalse(XiaoLanBatch.readAlike(line("收到请忽略"), line("收到请忽咯")))
        XCTAssertFalse(XiaoLanBatch.readAlike(line("这是一条比较长的测试消息用来看小蓝"), line("这是一条比较长的测试消息用来看小蓝", mine: true)))
        XCTAssertTrue(XiaoLanBatch.readAlike(line("这是一条比较长的测试消息用来看小蓝"), line("这是一条比较长的测试消息用来看小篮")))
        // 一 read as a dash is one character read another way, not a number
        XCTAssertTrue(XiaoLanBatch.readAlike(line("一二三四五六七八九十，甲乙丙丁戊己庚辛壬癸"), line("—二三四五六七八九十，甲乙丙丁戊己庚辛壬癸")))
    }

    // MARK: the owner's own lines by hand

    private let friend = "测试好友甲"

    private func sent(_ text: String, _ at: Double, app: XiaoLanOrders.App = .wechat, chat: String? = nil) -> XiaoLanSelf.Sent {
        XiaoLanSelf.Sent(app: app, chat: chat ?? friend, text: text, at: at)
    }

    private func byHand(_ text: String, typed: [XiaoLanSelf.Sent] = [], other: [XiaoLanSelf.Sent] = [], theirs: [String] = [],
                        now: Double = 1000) -> Bool {
        XiaoLanSelf.handTyped(text, chat: friend, app: .wechat, typed: typed, otherOrders: other, theirs: theirs, now: now)
    }

    func testWhat小藍TypedIsNotTheOwners() {
        let typed = [sent("好的，我晚点回你", 900), sent("嗯", 950)]
        XCTAssertFalse(byHand("好的，我晚点回你", typed: typed))
        XCTAssertFalse(byHand("好的,我晚点回你", typed: typed), "punctuation read another way")
        XCTAssertFalse(byHand("好旳，我晚点回你", typed: typed), "a character read another way")
        XCTAssertFalse(byHand("嗯", typed: typed))
    }

    func testALineOfMineNotTypedBy小藍IsTheOwners() {
        let typed = [sent("好的，我晚点回你", 900)]
        XCTAssertTrue(byHand("今晚七点老地方见", typed: typed))
        XCTAssertTrue(byHand("好", typed: typed))
        XCTAssertTrue(byHand("好的，我晚点回你", typed: [sent("好的，我晚点回你", 900, app: .wework)]), "typed in the other app")
        XCTAssertTrue(byHand("好的，我晚点回你", typed: [sent("好的，我晚点回你", 900, chat: "周末爬山群")]), "typed to someone else (a name one character off is the same chat: OCR)")
        XCTAssertTrue(byHand("好的，我晚点回你", typed: [sent("好的，我晚点回你", 1000 - XiaoLanSelf.typedWindow - 1)]), "typed long ago")
    }

    func testNoWordsTheirWordsOrAnotherOrderAreNotTheOwners() {
        XCTAssertFalse(byHand("[图片]"))
        XCTAssertFalse(byHand("[文件] 报价单.pdf"))
        XCTAssertFalse(byHand("明天几点开会", theirs: ["明天几点开会"]), "their quote under my line")
        XCTAssertFalse(byHand("蓝海乐：明天几点开会", theirs: ["明天几点开会"]))
        XCTAssertFalse(byHand("这个你看一下", other: [sent("", 900)]), "a forward 100 s ago")
        XCTAssertTrue(byHand("这个你看一下", other: [sent("", 700)]), "a forward 300 s ago")
    }

    func testTheOwnersLineGoesToTheKernelAsTheOwners() {
        var dm = ReadMessage(chat: friend, group: false, sender: "me", text: "今晚七点老地方见")
        dm.ownerManual = true
        dm.preceding = ["\(friend): 今晚有空吗"]
        let b = ChatToolLink.qaBody(dm)
        XCTAssertEqual(b["receivedName"] as? String, friend, "the kernel's chat with that person")
        XCTAssertEqual(b["isOwnerManual"] as? String, "1")
        XCTAssertEqual(b["preceding"] as? [String], ["\(friend): 今晚有空吗"])
        XCTAssertNil(b["ownerHere"])
        var group = ReadMessage(chat: "测试群", group: true, sender: "me", text: "这个方案我晚点细看")
        group.ownerManual = true
        XCTAssertEqual(ChatToolLink.qaBody(group)["receivedName"] as? String, "我")
        XCTAssertNil(ChatToolLink.qaBody(group)["preceding"])
        var theirs = ReadMessage(chat: "测试群", group: true, sender: "路人丙", text: "大家觉得呢")
        theirs.ownerHere = true
        XCTAssertEqual(ChatToolLink.qaBody(theirs)["ownerHere"] as? String, "1")
        XCTAssertEqual(ChatToolLink.qaBody(theirs)["receivedName"] as? String, "路人丙")
        let plain = ChatToolLink.qaBody(ReadMessage(chat: "测试群", group: true, sender: "路人丙", text: "大家觉得呢"))
        XCTAssertNil(plain["isOwnerManual"])
        XCTAssertNil(plain["ownerHere"])
        XCTAssertTrue(JSONSerialization.isValidJSONObject(b))
    }

    // MARK: the list's preview is no one's new line when it shows a line of mine

    func testAPreviewOfMyOwnLineIsNoOnesNewLine() {
        // 06:03:44: nothing new on the window; the preview, 小藍's own reply sent seconds before
        let window = [line("我又没去", sender: friend), line("[语音] 5\"", mine: true), line("我哪知道你要去啊", mine: true)]
        XCTAssertNil(WatchReport.markedLine(window, fresh: [], preview: "我哪知道你要去啊", sender: nil))
        // as before: a preview of the friend's that the window does not show is the friend's line
        let theirs = WatchReport.markedLine(window, fresh: [], preview: "那你下次早点说", sender: nil)
        XCTAssertEqual(theirs?.text, "那你下次早点说")
        XCTAssertEqual(theirs?.mine, false)
        // a short line of mine holds back no one's; a long preview cut with 「…」 is still mine
        XCTAssertEqual(WatchReport.markedLine(window + [line("好", mine: true)], fresh: [], preview: "好的明天见", sender: nil)?.text, "好的明天见")
        XCTAssertNil(WatchReport.markedLine(window + [line("我临时决定的，走得急没来得及说", mine: true)], fresh: [], preview: "我临时决定的，走得急没…", sender: nil))
        // and one the window shows is that line
        XCTAssertEqual(WatchReport.markedLine(window, fresh: [], preview: "我又没去", sender: nil)?.sender, friend)
    }

    // MARK: a mini-program's ⊙

    func testAMiniProgramsCloseIsFound() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo241-wechat-miniprogram-halfsheet")))
        let p = try XCTUnwrap(XiaoLanPanes.miniClose(px, frameWidth: 960))
        XCTAssertEqual(Double(p.x), 412.0 / 456, accuracy: 0.012)
        XCTAssertEqual(Double(p.y), 224.0 / 1150, accuracy: 0.008)
    }

    func testNoCloseOnWeComsChatOrAnyKeptFrame() throws {
        let wecom = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo241-wecom-long-bubble-assistive")))
        XCTAssertNil(XiaoLanPanes.miniClose(wecom, frameWidth: 960), "WeCom's ring at its chat's top right")
        let urls = Bundle(for: Self.self).urls(forResourcesWithExtension: "jpg", subdirectory: nil) ?? []
        var looked = 0
        for url in urls where !url.lastPathComponent.contains("miniprogram") {
            let frame = try Data(contentsOf: url)
            guard let px = WatchOCR.Pixels(frame), px.w == 960, px.h == 1280 else { continue }
            for r in XiaoLanPanes.windows(px) {
                guard let crop = XiaoLanPanes.crop(frame, r), let w = WatchOCR.Pixels(crop) else { continue }
                looked += 1
                XCTAssertNil(XiaoLanPanes.miniClose(w, frameWidth: 960), "\(url.lastPathComponent) window at \(r.minX)")
            }
        }
        XCTAssertGreaterThan(looked, 20)
    }
}
