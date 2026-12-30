import XCTest
@testable import IPhoneAgent

/// 277 (小藍 276 on the iPad, 12-29): a chat the desktop does not take; words told with the picture they came with.
@MainActor final class Build277Tests: XCTestCase {
    private func store(_ name: String) throws -> UserDefaults {
        let d = try XCTUnwrap(UserDefaults(suiteName: name)); d.removePersistentDomain(forName: name); return d
    }

    func testAChatTheDesktopDoesNotTakeIsReadAtOnce() throws {
        let d = try store("build277-mark")
        func list(at t: Double) {
            WatchSettings.keepCovered([["chat_name": "示例社群交流-1群", "lines": ["今天先这样吧"], "at": 100], ["chat_name": "乙", "lines": [String](), "at": 100]], at: t, in: d)
        }
        func mark(_ n: String, for s: Double, at t: Double) -> WatchSettings.DeskMark { WatchSettings.deskMark(n, preview: "这是个啥呀", markedFor: s, at: t, in: d) }
        WatchSettings.takeReadElsewhere(300, at: 1000, in: d)
        list(at: 1000)
        XCTAssertEqual(mark("小风", for: 12, at: 1012), .wait, "the list is from before its line can have come")
        list(at: 1015)
        XCTAssertEqual(mark("小风", for: 5, at: 1015), .wait, "it came a moment ago")
        XCTAssertEqual(mark("小风", for: 16, at: 1016), .read, "a list taken since has nothing of it")
        XCTAssertEqual(mark("示例社群交流-1群", for: 16, at: 1016), .wait, "one it takes: its line is on its way")
        XCTAssertEqual(mark("示例社群交不", for: 16, at: 1016), .wait, "the same, its name read badly")
        XCTAssertEqual(mark("乙", for: 16, at: 1016), .wait)
    }

    func testANameAsReadHere() throws {
        let d = try store("build277-names")
        WatchSettings.keepCovered([["chat_name": "示例样品 购买群"], ["chat_name": "Shu·D"], ["chat_name": "阿明"]], in: d)
        for n in ["示例样品购买群", "示例样品购买群（12", "Shu・D"] { XCTAssertTrue(WatchSettings.deskHas(n, in: d), n) }
        for n in ["清青", "阿明风铃", "示例"] { XCTAssertFalse(WatchSettings.deskHas(n, in: d), n) }
    }

    func testAGroupOnlyListenedToIsReadWhole() {
        func l(_ t: String, _ y: Double, mine: Bool = false) -> WatchReport.Line { WatchReport.Line(sender: mine ? "" : "甲", text: t, mine: mine, y: y) }
        let window = [l("先看第一句怎么说", 0.2), l("[图片]", 0.35), l("后来又补了一句话", 0.5), l("最后问的是这件事", 0.7)]
        let old = [l("三分钟前读过的那句", 0.7)]
        func pick(_ listen: Bool, _ history: [WatchReport.Line]?, seen: Set<String> = []) -> [String] {
            XiaoLanBatch.pick(window, history: history, opened: .mark(nil), seen: seen, listenOnly: listen).lines.map(\.text)
        }
        XCTAssertEqual(pick(true, old), ["先看第一句怎么说", "后来又补了一句话", "最后问的是这件事"], "an older picture is not opened for it")
        XCTAssertEqual(pick(true, old, seen: [XiaoLanSelf.plain("先看第一句怎么说")]), ["后来又补了一句话", "最后问的是这件事"], "one read here before is old")
        XCTAssertEqual(pick(false, old), ["最后问的是这件事"], "a chat answered in: as before")
        XCTAssertEqual(pick(true, nil), ["最后问的是这件事"], "never read here: as before")
        let mine = XiaoLanBatch.pick(window + [l("我回过了", 0.8, mine: true)], history: old, opened: .mark(nil), listenOnly: true)
        XCTAssertTrue(mine.lines.isEmpty, "nothing under my last line")
        XCTAssertEqual(XiaoLanBatch.pick(window, history: old, opened: .mark(nil), stale: true, listenOnly: true).lines.count, 1, "scrolled up: as before")
    }

    func testAnOrderThatNeverTypedGoesOnceMore() {
        XCTAssertTrue(ChatToolLink.worthAnotherTry("微信搜索框里小蓝输入法没有打出字，没有搜「甲」"))
        XCTAssertTrue(ChatToolLink.worthAnotherTry("没点到搜索框"))
        for why in ["微信里搜不到「甲」", "无法确认原群，已停止发送", OrderOutcome.unknownMark + "小蓝输入法没有打出字"] { XCTAssertFalse(ChatToolLink.worthAnotherTry(why), why) }
    }

    func testWordsAreToldWithWhatCameWithThem() {
        XCTAssertTrue(XiaoLanMediaFind.wordsWait(group: false, jobs: 2, byHand: false))
        XCTAssertFalse(XiaoLanMediaFind.wordsWait(group: false, jobs: 0, byHand: false), "nothing to look at: told at once, as before")
        XCTAssertFalse(XiaoLanMediaFind.wordsWait(group: true, jobs: 2, byHand: false))
        XCTAssertFalse(XiaoLanMediaFind.wordsWait(group: false, jobs: 1, byHand: true))
        func m(_ t: String) -> ReadMessage { ReadMessage(chat: "小风", group: false, sender: "小风", text: t, atMe: false) }
        var held = [m("123123"), m("这是个啥")]
        held = XiaoLanMediaFind.seenBeforeWords(held, m("[链接] 群聊的聊天记录"))
        held = XiaoLanMediaFind.seenBeforeWords(held, m("[图片]\n图片内容：一个人"))
        XCTAssertEqual(held.map(\.text), ["[链接] 群聊的聊天记录", "[图片]\n图片内容：一个人", "123123", "这是个啥"], "the question last")
    }

    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name))
    }

    // 277 (12-30 06:36Z: words for one group typed into another): still the chat that was opened
    func testATitleBarTellsItsPage() throws {
        let chat = XiaoLanPanes.titleMark(try XCTUnwrap(WatchOCR.Pixels(fixture("echo277-title-chat"))))
        let list = XiaoLanPanes.titleMark(try XCTUnwrap(WatchOCR.Pixels(fixture("echo277-title-list"))))
        XCTAssertTrue(XiaoLanPanes.sameTitleMark(chat, chat))
        XCTAssertFalse(XiaoLanPanes.sameTitleMark(chat, list), "the chat was closed, its window back on the list")
        XCTAssertFalse(XiaoLanPanes.sameTitleMark([], []), "nothing known: the title is read")
        var worn = chat
        for i in stride(from: 0, to: worn.count, by: 200) { worn[i] = 255 - worn[i] }
        XCTAssertTrue(XiaoLanPanes.sameTitleMark(chat, worn), "a point here and there is the picture's own noise")
    }

    // 277: 「@」 for real. The sheet as it stood in 测试群 on 12-30, its members' names made up.
    private func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double = 0.16) -> CandidatePicker.Piece {
        CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02))
    }

    func testWhoToMentionIsFoundOnTheSheet() throws {
        let rows = [[piece("测试群(5)", 0.40, 0.058)], [piece("选择提醒的人", 0.38, 0.217), piece("多选", 0.87, 0.217, 0.08)], [piece("搜索", 0.49, 0.277, 0.1)],
                    [piece("C", 0.04, 0.341, 0.03)], [piece("陈小宝", 0.20, 0.398)], [piece("老王", 0.20, 0.518)], [piece("王总", 0.20, 0.705)], [piece("昵称：阿亮 🐰", 0.20, 0.733, 0.3)]]
        let sheet = try XCTUnwrap(XiaoLanPanes.mentionSheet(rows))
        XCTAssertEqual(sheet.title, 0.217, accuracy: 0.001)
        XCTAssertEqual(Double(sheet.search.y), 0.277, accuracy: 0.001)
        XCTAssertGreaterThan(sheet.search.x, 0.6, "right of the magnifier: a click on it brought no keyboard")
        func y(_ n: String, _ r: [[CandidatePicker.Piece]]) -> Double? { XiaoLanPanes.mentionRow(n, r, under: sheet.title).map { Double($0.y) } }
        XCTAssertEqual(try XCTUnwrap(y("陈小宝", rows)), 0.398, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(y("阿亮🐰", rows)), 0.718, accuracy: 0.001, "by the name under the owner's own name for him")
        XCTAssertNil(y("陈小", rows), "part of a name is nobody's")
        XCTAssertNil(y("群成员", rows))
        XCTAssertNil(y("老王", rows + [[piece("老王", 0.20, 0.82)]]), "two of that name: not guessed")
        XCTAssertNil(XiaoLanPanes.mentionSheet([[piece("测试群(5)", 0.40, 0.058)], [piece("选择提醒的人", 0.2, 0.8)]]), "words in a chat are no sheet")
    }

    func testTheWordsAfterAMention() {
        XCTAssertEqual(XiaoLanPanes.withoutMentions("大家好 @陈小宝", ["陈小宝"]), "大家好")
        XCTAssertEqual(XiaoLanPanes.withoutMentions("@陈小宝 @老王 晚上开会", ["老王", "陈小宝"]), "晚上开会")
        XCTAssertEqual(XiaoLanPanes.withoutMentions("@陈小宝", ["陈小宝"]), "", "the selected name is already in the field")
        XCTAssertEqual(XiaoLanPanes.withoutMentions("大家好", ["陈小宝"]), "大家好")
    }

    func testTheFieldMayHoldPickedMentionsBeforeTheWords() {
        let gap = "\u{2005}"
        XCTAssertTrue(KeyboardLink.fieldMatches("晚上开会", before: "@陈小宝" + gap + "@老王" + gap + "晚上开会", after: nil))
        XCTAssertTrue(KeyboardLink.fieldMatches("晚上开会", before: "@阿亮 🐰" + gap + "晚上开会", after: nil), "a name with a space in it")
        XCTAssertFalse(KeyboardLink.fieldMatches("晚上开会", before: "@陈小宝" + gap + "看看我" + "晚上开会", after: nil), "words left behind are not sent")
        XCTAssertFalse(KeyboardLink.fieldMatches("晚上开会", before: "看看我晚上开会", after: nil))
    }
}
