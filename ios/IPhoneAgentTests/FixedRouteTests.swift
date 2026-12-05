import XCTest
import UIKit
@testable import IPhoneAgent

/// 231 (user 12-05, after the hell round: 「學習了過後要走固定路綫」): a finished run's whole way is kept as the fixed
/// route of its task's shape and followed on the next such task without the model.
@MainActor final class FixedRouteTests: XCTestCase {
    /// The goal the server gives 大藍 to send a result home (gateway.py reply_home).
    private func replyGoal(_ chat: String, _ words: String) -> String {
        "在微信「\(chat)」里发这句话，原文照发：\(words)　没有这个聊天就回答“找不到「\(chat)」”，不要发给别人。"
    }

    private func solid(_ white: CGFloat) -> Data {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let size = CGSize(width: 300, height: 650)
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(white: white, alpha: 1).setFill(); ctx.fill(CGRect(origin: .zero, size: size))
        }.jpegData(compressionQuality: 0.8)!
    }

    /// A reply as the model did it in round 8 (18:38): open WeChat, the chat, the input box, the words, enter.
    private func replyRun(_ words: String) -> [JObject] {
        [["action": .str("plan")],
         ["action": .str("open"), "app": .str("WeChat")],
         ["action": .str("tap"), "x": .num(269), "y": .num(477), "changed": .bool(true)],
         ["action": .str("stale plan")],
         ["action": .str("tap"), "x": .num(449), "y": .num(925), "changed": .bool(true)],
         ["action": .str("type"), "text": .str(words)],
         ["action": .str("waiting approval")],
         ["action": .str("key"), "combo": .str("enter")],
         ["action": .str("done"), "answer": .str("已发")]]
    }

    func testRepliesIntoAnyChatShareOneShape() {
        let a = RouteBook.shape(replyGoal("测试群", "【大蓝】在京东搜「Switch 2」看价格 → 京东¥3688"))
        let b = RouteBook.shape(replyGoal("蓝海乐", "【大蓝】看天气 → 首尔10°C"))
        XCTAssertEqual(a.shape, b.shape)
        XCTAssertEqual(a.slots, ["测试群"], "a name inside the words is no slot; the chat named twice is one")
        XCTAssertEqual(b.words, "【大蓝】看天气 → 首尔10°C")
        XCTAssertEqual(RouteBook.fill(RouteBook.wordsSlot, slots: b.slots, words: b.words), b.words)
        XCTAssertEqual(RouteBook.fill("⟦1⟧", slots: b.slots, words: b.words), "蓝海乐")
        XCTAssertNil(RouteBook.fill("⟦2⟧", slots: b.slots, words: b.words), "nothing to fill it with")
        XCTAssertNotEqual(RouteBook.shape("在企业微信「企微测试群」里发这句话，原文照发：好").shape, a.shape, "another app, another way")
    }

    func testAReplysWholeWayIsKeptWithTheChatAndTheWordsAsSlots() throws {
        let task = replyGoal("测试群", "【大蓝】好的，明天见")
        let s = RouteBook.shape(task)
        let shot = solid(0.9)
        let route = try XCTUnwrap(RouteBook.fixedRoute(steps: replyRun("【大蓝】好的，明天见"), shots: [2: shot, 4: shot],
                                                       shape: s.shape, slots: s.slots, words: s.words) { _, p in
            p.y < 0.6 ? (text: "测试群", centre: CGPoint(x: 0.3, y: 0.47)) : nil
        })
        XCTAssertEqual(route.map(\.action), ["open", "tap", "tap", "type", "key"], "typing and the send are kept")
        XCTAssertEqual(route[0].text, "WeChat")
        XCTAssertEqual(route[1].anchor, "⟦1⟧", "the chat's name is the goal's, whichever chat it is next time")
        XCTAssertNil(route[2].anchor)
        XCTAssertEqual(route[3].text, RouteBook.wordsSlot)
        XCTAssertEqual(route[4].text, "enter")
    }

    func testWordsNotTypedAsGivenAreNoStepToRepeat() {
        let s = RouteBook.shape(replyGoal("测试群", "【大蓝】好的，明天见"))
        XCTAssertEqual(RouteBook.template("【大蓝】好的， 明天见", slots: s.slots, words: s.words, shape: s.shape), RouteBook.wordsSlot,
                       "spaces aside, as given")
        XCTAssertNil(RouteBook.template("【大蓝】好的明天见吧", slots: s.slots, words: s.words, shape: s.shape),
                     "typed otherwise: the old words would go into the next chat")
        XCTAssertEqual(RouteBook.template("测试群", slots: s.slots, words: s.words, shape: s.shape), "⟦1⟧")
        XCTAssertNil(RouteBook.template("switch2", slots: s.slots, words: s.words, shape: s.shape), "a search the model made up")
        let shot = solid(0.9)
        let route = try? XCTUnwrap(RouteBook.fixedRoute(steps: replyRun("【大蓝】好的明天见吧"), shots: [2: shot, 4: shot],
                                                        shape: s.shape, slots: s.slots, words: s.words) { _, _ in nil })
        XCTAssertEqual(route?.map(\.action), ["open", "tap", "tap"], "the route stops before typing what it cannot repeat")
    }

    func testARouteEndsAtTheFirstNoteAndBeforeAPurchase() throws {
        let s = RouteBook.shape("在京东搜「Switch 2」看第一个商品的价格")
        let shot = solid(0.9)
        let look: [JObject] = [
            ["action": .str("open"), "app": .str("京东")],
            ["action": .str("tap"), "x": .num(500), "y": .num(80), "changed": .bool(true)],
            ["action": .str("type"), "text": .str("Switch 2")],
            ["action": .str("key"), "combo": .str("enter")],
            ["action": .str("note"), "text": .str("京东¥3688")],
            ["action": .str("tap"), "x": .num(500), "y": .num(600), "changed": .bool(true)],
            ["action": .str("done")]]
        let route = try XCTUnwrap(RouteBook.fixedRoute(steps: look, shots: [1: shot, 5: shot], shape: s.shape, slots: s.slots,
                                                       words: s.words) { _, _ in (text: "搜索", centre: CGPoint(x: 0.5, y: 0.08)) })
        XCTAssertEqual(route.map(\.action), ["open", "tap", "type", "key"], "what a run reads and tells is the model's")
        XCTAssertEqual(route[2].text, "⟦1⟧")
        let buy: [JObject] = [["action": .str("open"), "app": .str("京东")],
                              ["action": .str("tap"), "x": .num(500), "y": .num(900), "changed": .bool(true)],
                              ["action": .str("done")]]
        XCTAssertNil(RouteBook.fixedRoute(steps: buy, shots: [1: shot], shape: s.shape, slots: s.slots, words: s.words) { _, _ in
            (text: "立即购买", centre: CGPoint(x: 0.5, y: 0.9))
        }, "a tap that costs money is never kept, and an app opened alone is no route")
        var stuck = replyRun("好")
        stuck.insert(["action": .str("part stalled")], at: 3)
        XCTAssertNil(RouteBook.fixedRoute(steps: stuck, shots: [2: shot, 5: shot], shape: s.shape, slots: s.slots, words: s.words) { _, _ in nil },
                     "a run that went round is no way to follow")
    }

    func testTheWayIntoOneChatIsFollowedIntoAnother() async throws {
        let book = RouteBook(file: nil)
        let shot = solid(0.9)
        await book.learnFixed(task: replyGoal("测试群", "【大蓝】好"), steps: replyRun("【大蓝】好"), shots: [2: shot, 4: shot],
                              aspect: 0.46, followed: nil, whole: false)
        let found = try XCTUnwrap(book.fixedRoute(for: replyGoal("蓝海乐", "【大蓝】明天见"), aspect: 0.46))
        XCTAssertEqual(found.slots, ["蓝海乐"])
        XCTAssertEqual(found.words, "【大蓝】明天见")
        XCTAssertEqual(found.route.steps.map(\.action), ["open", "tap", "tap", "type", "key"])
        XCTAssertNil(book.fixedRoute(for: replyGoal("蓝海乐", "【大蓝】明天见"), aspect: 0.75), "another screen shape")
        XCTAssertNil(book.fixedRoute(for: "打开设置看电量", aspect: 0.46))
        let id = found.route.id
        for _ in 0..<3 { book.fixedMissed(id) }
        XCTAssertNil(book.fixedRoute(for: replyGoal("测试群", "x"), aspect: 0.46), "left three times and never finished: dropped")
    }

    func testAChatsNameIsTappedOnlyWhole() {
        let rows: [[CandidatePicker.Piece]] = [
            [.init(text: "企微测试群", box: CGRect(x: 0.2, y: 0.30, width: 0.2, height: 0.03))],
            [.init(text: "测试群(5)", box: CGRect(x: 0.2, y: 0.45, width: 0.15, height: 0.03))]]
        let spot = AgentLoop.fixedLabel("测试群", exact: true, near: CGPoint(x: 0.3, y: 0.31), rows: rows)
        XCTAssertEqual(spot?.y ?? 0, 0.465, accuracy: 0.001, "测试群, not 企微测试群 nearer to where it was")
        XCTAssertNil(AgentLoop.fixedLabel("蓝海乐", exact: true, near: .zero, rows: rows))
        XCTAssertEqual(AgentLoop.fixedLabel("测试群", exact: false, near: CGPoint(x: 0.3, y: 0.31), rows: rows)?.y ?? 0, 0.315,
                       accuracy: 0.001, "a label of the app's own is found where it says so")
        XCTAssertTrue(AgentLoop.sameChatName("测试群(5)", "测试群"))
        XCTAssertTrue(AgentLoop.sameChatName("蓝海乐", "蓝海乐"))
        XCTAssertFalse(AgentLoop.sameChatName("企微测试群", "测试群"))
        XCTAssertTrue(AgentLoop.sameChatName("主人蓝海乐", "蓝海乐"), "a person's chat with the owner's remark before the name")
        XCTAssertFalse(AgentLoop.sameChatName("137测试群", "测试群"), "a group's name only whole")
    }

    func testTheWordsAreTypedAndSentOnlyInTheChatTheGoalNames() {
        let scene = [UInt8](repeating: 9, count: 64)
        let route = [RouteBook.FixedStep(action: "type", text: "⟦1⟧"), RouteBook.FixedStep(action: "key", text: "enter"),
                     RouteBook.FixedStep(action: "type", text: RouteBook.wordsSlot), RouteBook.FixedStep(action: "key", text: "enter")]
        XCTAssertFalse(AgentLoop.fixedSends(route, at: 1), "a chat's name entered in WeChat's search is no message")
        XCTAssertTrue(AgentLoop.fixedSends(route, at: 3))
        func act(_ k: Int, _ inChat: Bool) -> JObject? {
            AgentLoop.fixedAct(route[k], here: scene, rows: [], slots: ["测试群"], words: "【大蓝】好", inGoalChat: inChat,
                               sending: AgentLoop.fixedSends(route, at: k))
        }
        XCTAssertEqual(act(0, false)?["text"]?.str, "测试群", "the name is typed anywhere (a search)")
        XCTAssertNotNil(act(1, false))
        XCTAssertNil(act(2, false), "the words only in the goal's chat")
        XCTAssertEqual(act(2, true)?["text"]?.str, "【大蓝】好")
        XCTAssertNil(act(3, false))
        XCTAssertEqual(act(3, true)?["combo"]?.str, "enter")
        XCTAssertEqual((0..<4).map { AgentLoop.fixedNeedsChat(route, at: $0) }, [false, false, true, true],
                       "a banner over the title is waited out before the words and the send only")
    }

    // 231 (round 9, 20:33: 首爾's numbers noted as 東京's from 首爾's own page; no screen had shown 東京)
    func testANoteAboutWhatNoScreenShowedIsRefusedOnce() {
        let goal = "查首尔、东京明天的最高和最低气温，哪边温差大，再去小红书搜那座城市加「穿搭」，第一篇笔记标题是什么"
        let seoulPage = AgentLoop.hanPairs("首爾特別市 10° 最高10° 最低5° 下雨 10日預報 週日 13° 10°")
        XCTAssertEqual(AgentLoop.noteSubject("東京明天（12月6日星期日）：最高13°，最低10°"), "东京明天")
        XCTAssertTrue(AgentLoop.subjectUnseen("东京明天", goal: goal, seen: seoulPage), "東京 never on a screen")
        XCTAssertFalse(AgentLoop.subjectUnseen("首尔明天", goal: goal, seen: seoulPage), "首爾's own page")
        XCTAssertFalse(AgentLoop.subjectUnseen("第一篇笔记标题", goal: goal, seen: AgentLoop.hanPairs("首尔穿搭 笔记 冬季小韩怎么穿")),
                       "a word of the page itself")
        XCTAssertFalse(AgentLoop.subjectUnseen("明天", goal: goal, seen: []), "a word of time alone names nothing")
        XCTAssertNil(AgentLoop.noteSubject("13° / 10°"), "no subject")
    }

    // 231 (round 9, 20:42: 「抢券后¥2969」 on a red tag read 「29695」; the right price was told 未能核实)
    func testAPriceReadWithAStrayDigitIsRead() {
        let answer = "拼多多抢券后¥2969，京东¥3199"
        XCTAssertEqual(AgentLoop.ungroundedNumbers(answer, seen: ["29695", "3199"], goal: ""), [])
        XCTAssertEqual(AgentLoop.ungroundedNumbers(answer, seen: ["3199"], goal: ""), ["2969"], "not read at all")
        XCTAssertFalse(AgentLoop.readWithStrayDigit("13", seen: ["135"]), "two digits are too few to tell")
        XCTAssertFalse(AgentLoop.readWithStrayDigit("2969", seen: ["296955"]), "one stray digit only")
    }

    // 231 (round 9, 20:55: 「电量：约80%（状态栏绿色电池图标）」 with the phone at 100%; an 80 read elsewhere let it pass)
    func testAValueJudgedFromAnIconIsAGuess() {
        XCTAssertEqual(AgentLoop.guessedFromLooks("电量：约80%（状态栏绿色电池图标）"), "约80%")
        XCTAssertNotNil(AgentLoop.guessedFromLooks("電量：大約 80%（狀態列電池圖示）"))
        XCTAssertNotNil(AgentLoop.guessedFromLooks("信号满格，电量70%左右（看电池图标）"))
        XCTAssertNil(AgentLoop.guessedFromLooks("电量：100%（设定›电池）"), "read off its page")
        XCTAssertNil(AgentLoop.guessedFromLooks("距离约3.2公里，步行约40分钟"), "an estimate the page itself gives")
    }

    // 231 (round 9, 21:18: the same words sent a minute before; the check took the new bubble for the old one)
    func testNotSentWithTheBoxEmptyIsTheSendItself() {
        XCTAssertTrue(AgentLoop.notSentButBoxEmpty("NO: the typed message was never sent; the input box is still empty and the draft only shows the first line."))
        XCTAssertTrue(AgentLoop.notSentButBoxEmpty("NO: the message was never sent; the green bubble is an earlier message, and the input box is still empty."))
        XCTAssertTrue(AgentLoop.notSentButBoxEmpty("NO：消息没有发送，输入框是空的"))
        XCTAssertFalse(AgentLoop.notSentButBoxEmpty("NO: the message was never sent; it is still in the input box."), "words held")
        XCTAssertFalse(AgentLoop.notSentButBoxEmpty("NO: the input box is empty but the answer names the wrong chat."), "not about the send")
    }

    // 231 (round 9, 21:22: the planner left 「主人蓝海乐」 as "not the exact 蓝海乐" and failed)
    func testAFriendsChatUnderARemarkIsTheChatTheGoalNames() {
        let goal = "在微信「蓝海乐」里发这句话，原文照发：【大蓝】在App Store搜「小红书」，告诉我它的评分和评分人数 → 4.9分"
        let line = AgentLoop.chatPlaceLine("主人蓝海乐", after: nil, task: goal, steps: [])
        XCTAssertTrue(line?.contains("is 蓝海乐's") ?? false, line ?? "nil")
        XCTAssertNil(AgentLoop.chatPlaceLine("蓝海乐", after: nil, task: goal, steps: []), "the name itself needs no line")
        XCTAssertNil(AgentLoop.chatPlaceLine("我的蓝海乐粉丝群", after: nil, task: goal, steps: []), "a group is never a remark")
        XCTAssertNil(AgentLoop.chatPlaceLine("文件传输助手", after: nil, task: goal, steps: []))
    }

    // 231 (user 12-05: 大藍's swipes went straight, 「為什么不是貝塞爾曲線？」「改，放進 231」)
    func testThePhonesSwipeAtTheLeftMarginBendsInward() {
        let mid: (ClosedRange<Double>) -> Double = { ($0.lowerBound + $0.upperBound) / 2 }
        let span = (w: 700, h: 1500)
        let phone = PadCurve.thumbEnd(from: (0.04, 0.3), to: (0.04, 0.8), span: span, turnWhenNoRoom: true, random: mid)
        XCTAssertNotNil(phone)
        XCTAssertGreaterThan(phone?.x ?? 0, 0.1, "no room to the left: it bends right, a curve to see")
        XCTAssertEqual(phone?.y ?? 0, 0.8, accuracy: 1e-9, "up and down as far as asked")
        let pad = PadCurve.thumbEnd(from: (0.04, 0.3), to: (0.04, 0.8), span: span, random: mid)
        XCTAssertLessThanOrEqual(pad?.x ?? 1, 0.04, "the iPad's as it was")
        let roomy = PadCurve.thumbEnd(from: (0.3, 0.3), to: (0.3, 0.8), span: span, turnWhenNoRoom: true, random: mid)
        XCTAssertLessThan(roomy?.x ?? 1, 0.3, "room enough: toward the hand as before")
        let pieces = PadCurve.thumbPieces(from: (28, 450), toward: (28, 1200), end: (Int(((phone?.x) ?? 0) * 700), 1200), step: 20)
        XCTAssertGreaterThan(pieces.count, 4, "a curve of many pieces, not one straight move")
        XCTAssertTrue(pieces.contains { $0.0 != 0 } && pieces.contains { $0.1 != 0 })
    }

    // 232 (round 10 23:36: 「测试群」 left in WeChat's search box, 「蓝海乐」 typed into its middle)
    func testASearchBoxAtTheTopIsEmptiedBeforeTyping() {
        let top = CGPoint(x: 0.336, y: 0.098)
        XCTAssertTrue(AgentLoop.clearsTopField(tap: top, typedAfter: nil, sends: false))
        XCTAssertFalse(AgentLoop.clearsTopField(tap: top, typedAfter: top, sends: false), "a second type after the same tap adds")
        XCTAssertFalse(AgentLoop.clearsTopField(tap: CGPoint(x: 0.5, y: 0.9), typedAfter: nil, sends: false), "a chat's box")
        XCTAssertFalse(AgentLoop.clearsTopField(tap: top, typedAfter: nil, sends: true))
        let c = KeyboardLink.clearing(before: "测试群", after: "藍海樂")
        XCTAssertEqual(c?.right, 3)
        XCTAssertEqual(c?.delete, 6)
        XCTAssertNil(KeyboardLink.clearing(before: "", after: nil), "nothing to clear")
        XCTAssertNil(KeyboardLink.clearing(before: "第一行\n第二行", after: ""), "a note's lines are left alone")
        XCTAssertNil(KeyboardLink.clearing(before: String(repeating: "字", count: 61), after: ""))
    }

    // 231 hotfix (user 12-05 23:41: a swipe that went down opened the App Library's list; only its 取消 gets out)
    func testTheAppLibrarysListIsClosedByItsCancel() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02))
        }
        let list = [[piece("Q App資料庫", 0.1, 0.113, 0.4), piece("取消", 0.85, 0.113, 0.09)],
                    [piece("小紅書", 0.22, 0.216, 0.13)], [piece("天氣", 0.22, 0.305, 0.08)]]
        XCTAssertTrue(AppPlaces.inLibrary(list))
        XCTAssertEqual(Double(AppPlaces.libraryCancel(in: list)?.x ?? 0), 0.895, accuracy: 0.001)
        let grid = [[piece("App資料庫", 0.4, 0.113, 0.25)], [piece("社交", 0.23, 0.25, 0.07), piece("工具程式", 0.67, 0.25, 0.13)]]
        XCTAssertTrue(AppPlaces.inLibrary(grid))
        XCTAssertNil(AppPlaces.libraryCancel(in: grid), "the grid itself: swiped right as before")
    }

    // 231 hotfix (round 10: stuck in the App Library, the swipe back to the pages rising 45° at its start)
    func testThePhonesSidewaysSwipeSetsOffSideways() {
        let mid: (ClosedRange<Double>) -> Double = { ($0.lowerBound + $0.upperBound) / 2 }
        let span = (w: 700, h: 1500)
        guard let e = PadCurve.thumbEnd(from: (0.03, 0.5), to: (0.85, 0.5), span: span, turnWhenNoRoom: true, random: mid) else {
            return XCTFail("a sideways swipe bends")
        }
        XCTAssertEqual(e.x, 0.85, accuracy: 1e-9)
        XCTAssertGreaterThan(e.y, 0.5, "it bends down, toward the hand")
        let pieces = PadCurve.thumbPieces(from: (21, 750), toward: (595, 750), end: (595, Int(e.y * 1500)), step: 200)
        XCTAssertGreaterThanOrEqual(pieces.count, 4, "still a curve of pieces")
        let first = pieces[0]
        XCTAssertGreaterThan(first.0, 0)
        XCTAssertLessThan(abs(Double(first.1)) / Double(first.0), 0.1, "it sets off sideways (under 6°), not rising as a scroll")
        XCTAssertEqual(pieces.reduce(0) { $0 + $1.0 }, 574)
    }

    // 231 (round 9, 21:27: 【问题9-1】 read past five times, 测试群 scrolled to its top for 15 minutes)
    func testReadingUpFindsItsTagReadWithOtherMarks() {
        let t = AgentLoop.readUpTargets("【问题9-1】")
        XCTAssertTrue(AgentLoop.readUpHits("【问题9-1】App Store里「抖音」的评分是多少？", t))
        XCTAssertTrue(AgentLoop.readUpHits("[问题9-1] App Store里「抖音」的评分是多少?", t), "brackets read as [ ]")
        XCTAssertTrue(AgentLoop.readUpHits("「问題9–1」App Store里", t), "another dash, 題")
        XCTAssertTrue(AgentLoop.readUpHits("问题9一1 App Store里", t), "the dash read as 一")
        XCTAssertTrue(AgentLoop.readUpHits("【问题9-l】App Store里", t), "the 1 read as l")
        XCTAssertFalse(AgentLoop.readUpHits("【问题9-10】首尔明天最低气温几度？", t), "9-1 is not 9-10")
        XCTAssertFalse(AgentLoop.readUpHits("【问题9-4】首尔明天最低气温几度？", t))
        XCTAssertFalse(AgentLoop.readUpHits("【夜测9-1】压力测试", t), "another tag")
    }

    // 231 (round 9, 21:43: began in 测试群 after a run that opened 「WeChat」; refused 「never went into 微信」 three times)
    func testARunThatBeganInWeChatByItsEnglishNameWentIntoIt() {
        let goal = "在微信「测试群」里发这句话，原文照发：【大蓝】看微信「测试群」里【问题9-1】问的是什么，查出答案 → 失败：没有结果"
        let steps: [JObject] = [["action": .str("tap")], ["action": .str("type"), "text": .str("【大蓝】…")],
                                ["action": .str("key"), "combo": .str("enter")]]
        XCTAssertNotNil(AgentLoop.unvisitedReason(task: goal, steps: steps, answer: "已按原文发到「测试群」", startedIn: nil))
        XCTAssertNil(AgentLoop.unvisitedReason(task: goal, steps: steps, answer: "已按原文发到「测试群」", startedIn: "WeChat"))
        XCTAssertNil(AgentLoop.unvisitedReason(task: goal, steps: steps, answer: "已按原文发到「测试群」", startedIn: "微信"))
        XCTAssertTrue(AgentLoop.sameGoalApp("微信", "WeChat"))
        XCTAssertFalse(AgentLoop.sameGoalApp("微信", "Safari"))
    }

    // 231 (user 12-05, round 10: WeChat's banner over 京东's search box; 「讓他把那個微信消息直接上滑，給它關閉掉」)
    func testABannerOverTheTopIsSeenByItsNow() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.008, width: w, height: 0.016))
        }
        let banner = [[piece("企微测试群", 0.19, 0.076, 0.2), piece("現在", 0.86, 0.076, 0.07)],
                      [piece("范兆磊：【夜测10-15】压力测试 23:14:24", 0.19, 0.099, 0.7)],
                      [piece("12.12低价热卖", 0.03, 0.138, 0.24), piece("京东物流", 0.33, 0.138, 0.15)]]
        XCTAssertEqual(AgentLoop.liveBanner(banner) ?? 0, 0.076, accuracy: 0.001)
        let jdTop = [[piece("戴森吹风机", 0.2, 0.09, 0.3), piece("搜索", 0.85, 0.09, 0.08)],
                     [piece("综合", 0.2, 0.125, 0.08), piece("销量", 0.35, 0.125, 0.08)]]
        XCTAssertNil(AgentLoop.liveBanner(jdTop), "京东's own search bar: no 现在")
        XCTAssertFalse(AgentLoop.meansBanner(["thought": .str("京东已打开，顶部有微信通知横幅。我先点击顶部搜索框激活它")]))
        XCTAssertTrue(AgentLoop.meansBanner(["thought": .str("点击顶部的微信通知横幅打开测试群")]))
    }

    func testAStepWithoutALabelNeedsItsScreenAsItWas() {
        let was = [UInt8](repeating: 100, count: 64)
        let tap = RouteBook.FixedStep(action: "tap", values: [449, 925], scene: was)
        XCTAssertEqual(AgentLoop.fixedAct(tap, here: was, rows: [], slots: [], words: nil, inGoalChat: false, sending: false)?["x"]?.double, 449)
        XCTAssertNil(AgentLoop.fixedAct(tap, here: [UInt8](repeating: 200, count: 64), rows: [], slots: [], words: nil,
                                        inGoalChat: false, sending: false), "another screen")
        let open = RouteBook.FixedStep(action: "open", text: "WeChat")
        XCTAssertEqual(AgentLoop.fixedAct(open, here: [UInt8](repeating: 200, count: 64), rows: [], slots: [], words: nil,
                                          inGoalChat: false, sending: false)?["app"]?.str, "WeChat", "an app opens from anywhere")
    }
}
