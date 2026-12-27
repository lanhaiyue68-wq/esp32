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
        let b = RouteBook.shape(replyGoal("主人", "【大蓝】看天气 → 首尔10°C"))
        XCTAssertEqual(a.shape, b.shape)
        XCTAssertEqual(a.slots, ["测试群"], "a name inside the words is no slot; the chat named twice is one")
        XCTAssertEqual(b.words, "【大蓝】看天气 → 首尔10°C")
        XCTAssertEqual(RouteBook.fill(RouteBook.wordsSlot, slots: b.slots, words: b.words), b.words)
        XCTAssertEqual(RouteBook.fill("⟦1⟧", slots: b.slots, words: b.words), "主人")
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
        let found = try XCTUnwrap(book.fixedRoute(for: replyGoal("主人", "【大蓝】明天见"), aspect: 0.46))
        XCTAssertEqual(found.slots, ["主人"])
        XCTAssertEqual(found.words, "【大蓝】明天见")
        XCTAssertEqual(found.route.steps.map(\.action), ["open", "tap", "tap", "type", "key"])
        XCTAssertNil(book.fixedRoute(for: replyGoal("主人", "【大蓝】明天见"), aspect: 0.75), "another screen shape")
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
        XCTAssertNil(AgentLoop.fixedLabel("主人", exact: true, near: .zero, rows: rows))
        XCTAssertEqual(AgentLoop.fixedLabel("测试群", exact: false, near: CGPoint(x: 0.3, y: 0.31), rows: rows)?.y ?? 0, 0.315,
                       accuracy: 0.001, "a label of the app's own is found where it says so")
        XCTAssertTrue(AgentLoop.sameChatName("测试群(5)", "测试群"))
        XCTAssertTrue(AgentLoop.sameChatName("蓝星河", "蓝星河"))
        XCTAssertFalse(AgentLoop.sameChatName("企微测试群", "测试群"))
        XCTAssertTrue(AgentLoop.sameChatName("同学蓝星河", "蓝星河"), "a person's chat with the owner's remark before the name")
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

    // 231 (round 9, 21:22: the planner left 「OWNER_WECHAT_REMARK」 as "not the exact 主人" and failed)
    func testAFriendsChatUnderARemarkIsTheChatTheGoalNames() {
        let goal = "在微信「蓝星河」里发这句话，原文照发：【大蓝】在App Store搜「小红书」，告诉我它的评分和评分人数 → 4.9分"
        let line = AgentLoop.chatPlaceLine("同学蓝星河", after: nil, task: goal, steps: [])
        XCTAssertTrue(line?.contains("is 蓝星河's") ?? false, line ?? "nil")
        XCTAssertNil(AgentLoop.chatPlaceLine("蓝星河", after: nil, task: goal, steps: []), "the name itself needs no line")
        XCTAssertNil(AgentLoop.chatPlaceLine("我的蓝星河粉丝群", after: nil, task: goal, steps: []), "a group is never a remark")
        XCTAssertNil(AgentLoop.chatPlaceLine("文件传输助手", after: nil, task: goal, steps: []))
    }

    // 231 (user 12-05: 大藍's swipes went straight, 「為什么不是貝塞爾曲線？」「改，放進 231」)
    func testThePhonesSwipeAtTheLeftMarginBendsInward() {
        let mid: (ClosedRange<Double>) -> Double = { ($0.lowerBound + $0.upperBound) / 2 }
        let most: (ClosedRange<Double>) -> Double = { $0.upperBound }
        let span = (w: 300, h: 602)  // 233 (Gemini review 12-06): the phone's own span, as 大藍 reports it
        // 大藍 12-05: up the left margin ended at x 0.346, a third of the screen: the iPad's least bend on the phone
        let phone = PadCurve.thumbEnd(from: (0.04, 0.8), to: (0.04, 0.35), span: span, turnWhenNoRoom: true, phone: true,
                                      random: mid)
        XCTAssertNotNil(phone)
        XCTAssertGreaterThan(phone?.x ?? 0, 0.04, "no room to the left: it bends right, still a curve")
        XCTAssertLessThanOrEqual(phone?.x ?? 1, 0.1, "a few percent of the width, not a third")
        XCTAssertEqual(phone?.y ?? 0, 0.35, accuracy: 1e-9, "up and down as far as asked")
        let widest = PadCurve.thumbEnd(from: (0.04, 0.8), to: (0.04, 0.35), span: span, turnWhenNoRoom: true, phone: true,
                                       random: most)
        XCTAssertLessThanOrEqual(widest?.x ?? 1, 0.1 + 1e-9, "at its widest 6 % of the width")
        let old = PadCurve.thumbEnd(from: (0.04, 0.8), to: (0.04, 0.35), span: span, turnWhenNoRoom: true, random: mid)
        XCTAssertGreaterThan(old?.x ?? 0, 0.3, "232's way (the iPad's numbers) went a third across")
        let roomy = PadCurve.thumbEnd(from: (0.3, 0.3), to: (0.3, 0.8), span: span, turnWhenNoRoom: true, phone: true, random: mid)
        XCTAssertLessThan(roomy?.x ?? 1, 0.3, "room enough: toward the hand as before")
        XCTAssertGreaterThan(roomy?.x ?? 0, 0.24)
        let pieces = PadCurve.thumbPieces(from: (12, 482), toward: (12, 210), end: (Int(((phone?.x) ?? 0) * 300), 210), step: 20)
        XCTAssertGreaterThan(pieces.count, 4, "a curve of many pieces, not one straight move")
        XCTAssertTrue(pieces.contains { $0.0 != 0 } && pieces.contains { $0.1 != 0 })
        // the iPad's as it was: its least bend 70–110 of its units
        let pad = PadCurve.thumbEnd(from: (0.04, 0.3), to: (0.04, 0.8), span: (w: 3900, h: 5270), random: mid)
        XCTAssertLessThanOrEqual(pad?.x ?? 1, 0.04)
        let padFlick = PadCurve.thumbEnd(from: (0.5, 0.1), to: (0.5, 0.08), span: (w: 3900, h: 5270), random: mid)
        XCTAssertEqual(padFlick?.x ?? 0, 0.5 + 90.0 / 3900, accuracy: 1e-9)
    }

    // 233 (Gemini review 12-06: a banner's flick up, 34 of the phone's units, went ~90 units sideways)
    func testThePhonesShortFlickBarelyBends() {
        let span = (w: 300, h: 602)
        let ways: [(ClosedRange<Double>) -> Double] = [{ $0.lowerBound }, { $0.upperBound }]
        for random in ways {
            guard let e = PadCurve.thumbEnd(from: (0.5, 0.076), to: (0.5, 0.02), span: span, turnWhenNoRoom: true, phone: true,
                                            random: random) else { return XCTFail("a flick bends too") }
            let side = abs(e.x - 0.5) * 300, len = (0.076 - 0.02) * 602
            XCTAssertGreaterThan(side, 0, "still a curve")
            XCTAssertLessThanOrEqual(atan(side / len) * 180 / .pi, 12, "up, as the banner is swiped away, not across")
            XCTAssertEqual(e.y, 0.02, accuracy: 1e-9)
        }
    }

    // 232 (round 10 23:36: 「测试群」 left in WeChat's search box, 「主人」 typed into its middle)
    func testASearchBoxAtTheTopIsEmptiedBeforeTyping() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02))
        }
        let top = CGPoint(x: 0.336, y: 0.098)
        let search = [[piece("Q 测试群", 0.06, 0.098, 0.5), piece("取消", 0.86, 0.098, 0.08)], [piece("联系人", 0.05, 0.2, 0.15)]]
        XCTAssertTrue(AgentLoop.clearsTopField(tap: top, typedSinceTap: false, sends: false, rows: search))
        XCTAssertFalse(AgentLoop.clearsTopField(tap: top, typedSinceTap: true, sends: false, rows: search),
                       "a second type after the same tap adds")
        XCTAssertFalse(AgentLoop.clearsTopField(tap: CGPoint(x: 0.5, y: 0.9), typedSinceTap: false, sends: false, rows: search),
                       "a chat's box")
        XCTAssertFalse(AgentLoop.clearsTopField(tap: top, typedSinceTap: false, sends: true, rows: search))
        let placeholder = [[piece("Q 搜索", 0.06, 0.13, 0.3)]]
        XCTAssertTrue(AgentLoop.clearsTopField(tap: CGPoint(x: 0.3, y: 0.13), typedSinceTap: false, sends: false, rows: placeholder))
        // 233 (Gemini review 12-06): a note's title, a mail's subject at the top are no search box
        let note = [[piece("〈 備忘錄", 0.03, 0.07, 0.25), piece("完成", 0.86, 0.07, 0.08)], [piece("購物清單", 0.05, 0.12, 0.3)]]
        XCTAssertFalse(AgentLoop.clearsTopField(tap: CGPoint(x: 0.2, y: 0.12), typedSinceTap: false, sends: false, rows: note))
        let mail = [[piece("取消", 0.04, 0.07, 0.08), piece("新郵件", 0.4, 0.07, 0.2)], [piece("主旨：", 0.04, 0.15, 0.12)]]
        XCTAssertFalse(AgentLoop.clearsTopField(tap: CGPoint(x: 0.4, y: 0.15), typedSinceTap: false, sends: false, rows: mail),
                       "取消 on another line")
        let c = KeyboardLink.clearing(before: "测试群", after: "蓝星河")
        XCTAssertEqual(c?.selection, false)
        XCTAssertEqual(c?.right, 3)
        XCTAssertEqual(c?.delete, 6)
        // 233: words the field selected go first, then the rest around them
        let picked = KeyboardLink.clearing(before: "测试", after: "", selected: "群")
        XCTAssertEqual(picked?.selection, true)
        XCTAssertEqual(picked?.right, 0)
        XCTAssertEqual(picked?.delete, 2)
        let all = KeyboardLink.clearing(before: nil, after: nil, selected: "测试群")
        XCTAssertEqual(all?.selection, true)
        XCTAssertEqual(all?.delete, 0)
        XCTAssertNil(KeyboardLink.clearing(before: "", after: nil), "nothing to clear")
        XCTAssertNil(KeyboardLink.clearing(before: "第一行\n第二行", after: ""), "a note's lines are left alone")
        XCTAssertNil(KeyboardLink.clearing(before: String(repeating: "字", count: 61), after: ""))
    }

    // 233 (Gemini review 12-06: typedAfterTap outlived a task; the next task's tap on the same spot typed into old words)
    func testEveryTapAndEveryRunStartsTheFieldAgain() {
        let agent = AgentLoop(phone: nil, screen: nil, actor: nil, planner: nil, trace: nil)
        let spot = CGPoint(x: 0.336, y: 0.098)
        agent.markTap(spot)
        XCTAssertFalse(agent.typedSinceTap)
        agent.markTyped()
        XCTAssertTrue(agent.typedSinceTap, "a second type after the same tap adds")
        agent.clearRunMarks()
        XCTAssertFalse(agent.typedSinceTap, "the next task starts again")
        agent.markTyped()
        agent.markTap(spot)
        XCTAssertFalse(agent.typedSinceTap, "a new tap on the same spot (a retry) clears again")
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
        let most: (ClosedRange<Double>) -> Double = { $0.upperBound }
        let span = (w: 300, h: 602)  // 233: the phone's own span
        guard let e = PadCurve.thumbEnd(from: (0.03, 0.5), to: (0.85, 0.5), span: span, turnWhenNoRoom: true, phone: true,
                                        random: mid) else {
            return XCTFail("a sideways swipe bends")
        }
        XCTAssertEqual(e.x, 0.85, accuracy: 1e-9)
        XCTAssertGreaterThan(e.y, 0.5, "it bends down, toward the hand")
        // 233 (user 12-05 「突然間會下滑」: 232 dropped 0.09–0.11 of the height at its end)
        XCTAssertLessThanOrEqual(e.y - 0.5, 0.03, "a drop of a few percent")
        let deepest = PadCurve.thumbEnd(from: (0.03, 0.5), to: (0.85, 0.5), span: span, turnWhenNoRoom: true, phone: true,
                                        random: most)
        XCTAssertLessThanOrEqual((deepest?.y ?? 1) - 0.5, 0.03 + 1e-9)
        let pieces = PadCurve.thumbPieces(from: (9, 301), toward: (255, 301), end: (255, Int(e.y * 602)), step: Pointer.swipeStrokeStep)
        XCTAssertGreaterThanOrEqual(pieces.count, 4, "still a curve of pieces")
        let first = pieces[0]
        XCTAssertGreaterThan(first.0, 0)
        XCTAssertLessThan(abs(Double(first.1)) / Double(first.0), 0.1, "it sets off sideways (under 6°), not rising as a scroll")
        XCTAssertEqual(pieces.reduce(0) { $0 + $1.0 }, 246)
        XCTAssertGreaterThan(pieces.reduce(0) { $0 + $1.1 }, 0, "and ends a little lower: a curve")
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

    // 233 (Gemini review 12-06: WeChat's chat list, its first chat 刚刚 at the right, read as a banner and swiped at)
    func testAChatListsJustNowIsNoBanner() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.008, width: w, height: 0.016))
        }
        let list = [[piece("微信", 0.45, 0.075, 0.1)], [piece("Q 搜索", 0.4, 0.12, 0.2)],
                    [piece("测试群", 0.19, 0.165, 0.15), piece("刚刚", 0.86, 0.165, 0.07)],
                    [piece("范兆磊：【夜测10-15】压力测试", 0.19, 0.19, 0.6)]]
        XCTAssertNil(AgentLoop.liveBanner(list), "a list's first row is under the banner's place")
        let apart = [[piece("刚刚", 0.86, 0.09, 0.07)], [piece("测试群", 0.19, 0.115, 0.15)],
                     [piece("范兆磊：【夜测10-15】压力测试", 0.19, 0.14, 0.6)]]
        XCTAssertNil(AgentLoop.liveBanner(apart), "the time is on the title's line, or it is no banner's")
    }

    // 233 (Gemini review 12-06: 显示更多 on a chat or a web page read as Search's; the way home pressed Esc there)
    func testShowMoreIsSearchsOnlyWithItsFieldOrKeyboard() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02))
        }
        let chat = [[piece("测试群", 0.4, 0.075, 0.2)], [piece("一段很长的公众号文章摘要……", 0.2, 0.4, 0.6)],
                    [piece("显示更多", 0.2, 0.45, 0.15)]]
        XCTAssertFalse(AppPlaces.inSearch(chat))
        let spotlight = [[piece("Siri建議", 0.05, 0.2, 0.2)], [piece("WeChat", 0.1, 0.28, 0.15)]]
        XCTAssertTrue(AppPlaces.inSearch(spotlight))
        let results = [[piece("Q WeChat", 0.06, 0.08, 0.5), piece("取消", 0.86, 0.08, 0.08)],
                       [piece("顯示較多", 0.75, 0.3, 0.2)], [piece("WeChat", 0.2, 0.35, 0.2)]]
        XCTAssertTrue(AppPlaces.inSearch(results), "its field at the top")
    }

    // 233 (Gemini review 12-06: a friend under a remark — 主人 shown as OWNER_WECHAT_REMARK — was learned as the remark itself)
    func testAFriendUnderARemarkIsLearnedAsTheGoalsChat() throws {
        let task = replyGoal("蓝星河", "【大蓝】看天气 → 首尔10°C")
        let s = RouteBook.shape(task)
        let shot = solid(0.9)
        let route = try XCTUnwrap(RouteBook.fixedRoute(steps: replyRun("【大蓝】看天气 → 首尔10°C"), shots: [2: shot, 4: shot],
                                                       shape: s.shape, slots: s.slots, words: s.words) { _, p in
            p.y < 0.6 ? (text: "同学蓝星河", centre: CGPoint(x: 0.3, y: 0.47)) : nil
        })
        XCTAssertEqual(route[1].anchor, "⟦1⟧", "the remark is the goal's chat: next time whichever chat is asked")
        let group = RouteBook.shape(replyGoal("测试群", "【大蓝】好的"))
        let other = RouteBook.fixedRoute(steps: replyRun("【大蓝】好的"), shots: [2: shot, 4: shot],
                                         shape: group.shape, slots: group.slots, words: group.words) { _, p in
            p.y < 0.6 ? (text: "我的测试群", centre: CGPoint(x: 0.3, y: 0.47)) : nil
        }
        XCTAssertNotEqual(other?[1].anchor, "⟦1⟧", "a group is never a remark: another group is not the goal's")
        // 233 (Gemini review 12-06, 2nd look): and the replay finds it the same way
        let piece = { (t: String, y: Double) in CandidatePicker.Piece(text: t, box: CGRect(x: 0.2, y: y - 0.015, width: 0.2, height: 0.03)) }
        let list = [[piece("企微测试群", 0.2)], [piece("同学蓝星河", 0.4)], [piece("测试群", 0.6)]]
        XCTAssertEqual(AgentLoop.fixedLabel("蓝星河", exact: true, near: CGPoint(x: 0.3, y: 0.6), rows: list)?.y ?? 0, 0.4,
                       accuracy: 0.001, "the friend under its remark")
        let both = [[piece("同学蓝星河", 0.4)], [piece("蓝星河", 0.8)]]
        XCTAssertEqual(AgentLoop.fixedLabel("蓝星河", exact: true, near: CGPoint(x: 0.3, y: 0.4), rows: both)?.y ?? 0, 0.8,
                       accuracy: 0.001, "the name whole goes first, nearer or not")
        XCTAssertEqual(AgentLoop.fixedLabel("测试群", exact: true, near: CGPoint(x: 0.3, y: 0.2), rows: list)?.y ?? 0, 0.6,
                       accuracy: 0.001, "a group only whole: not 企微测试群")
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

    // 234 (R11 04:37 & R12 05:42: banner swipe 0.076 -> 0.020 was ~34 units and tapped the banner into Pilot foreground)
    func testBannerSwipeMovesFarEnoughToDismissNotTap() {
        let s = AgentLoop.bannerSwipe(0.076)
        XCTAssertEqual(s.fromY, 0.111, accuracy: 0.001)
        XCTAssertEqual(s.toY, 0.005, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(s.fromY - s.toY, 0.10, "at least ~60 units on iPhone so iOS never treats it as a tap")
        let lower = AgentLoop.bannerSwipe(0.13)
        XCTAssertLessThanOrEqual(lower.fromY, 0.14, "still starts inside the banner")
    }

    // 234 (R9, R11 791s, R12 1069s: readup swiped 0.32 -> 0.78 over WeChat's keyboard, skipping messages every swipe)
    func testReadUpSwipeStaysAboveKeyboardWhenKeyboardIsUp() {
        let up = AgentLoop.readUpSwipe(keyboardUp: true)
        XCTAssertLessThan(up.fromY, up.toY)
        XCTAssertLessThan(up.toY, 0.55, "stays inside the visible chat viewport above the keyboard")
        let normal = AgentLoop.readUpSwipe(keyboardUp: false)
        XCTAssertEqual(normal.fromY, 0.32, accuracy: 0.001)
        XCTAssertEqual(normal.toY, 0.78, accuracy: 0.001)
    }

    // 234 (R11 82s & R12 99s: unvisitedApps rejected valid answers when an optional conditional branch was not triggered)
    func testConditionalBranchAppsAreNotRequiredByUnvisitedApps() {
        let r11 = "在京东搜索「Switch 2」看第一个商品的价格；如果价格超过2500元就再去淘宝和拼多多搜「Switch 2」做三家比价，如果不超过2500元就只报京东的价格，只看不买"
        let jdOnly: [JObject] = [["action": .str("open"), "app": .str("京东")]]
        XCTAssertEqual(AgentLoop.unvisitedApps(task: r11, steps: jdOnly), [], "淘宝/拼多多 are conditional only")
        XCTAssertEqual(AgentLoop.unvisitedApps(task: r11, steps: []), ["京东"], "unconditional 京东 stays required")

        let r12 = "在淘宝搜「Switch OLED」看第一个非广告商品价格，再去拼多多搜「Switch OLED」看第一个商品价格，如果两边差价超过200元就再去京东搜一次「Switch OLED」做三家对比，只看不买"
        let tbPdd: [JObject] = [["action": .str("open"), "app": .str("淘宝")], ["action": .str("open"), "app": .str("拼多多")]]
        XCTAssertEqual(AgentLoop.unvisitedApps(task: r12, steps: tbPdd), [], "京东 is conditional only")
        XCTAssertEqual(AgentLoop.unvisitedApps(task: r12, steps: [["action": .str("open"), "app": .str("淘宝")]]), ["拼多多"])

        let withComma = "查首尔明天天气，如果明天下雨，就去淘宝看雨伞，否则去京东看墨镜"
        XCTAssertEqual(AgentLoop.unvisitedApps(task: withComma, steps: [["action": .str("open"), "app": .str("天气")]]), [])

        let unconditional = "先去京东搜戴森吹风机，再去淘宝搜戴森吹风机，对比价格"
        XCTAssertEqual(AgentLoop.unvisitedApps(task: unconditional, steps: jdOnly), ["淘宝"], "unconditional second app still required")
    }

    // 234 (大藍 real WeChat search screen ws.jpg: no 取消/搜索 when old text is inside, only '<' + old text + '×' + 最常使用/群組/聊天記錄)
    func testClearsTopFieldMatchesRealWeChatSearchScreen() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double = 0.2) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02))
        }
        let wechatSearch = [[piece("测试群", 0.14, 0.09, 0.2)],
                            [piece("最常使用", 0.05, 0.17)],
                            [piece("群組", 0.05, 0.28)],
                            [piece("聊天記錄", 0.05, 0.45)]]
        XCTAssertTrue(AgentLoop.clearsTopField(tap: CGPoint(x: 0.4, y: 0.09), typedSinceTap: false, sends: false, rows: wechatSearch),
                      "real WeChat search screen with existing text and section headers")
        let withClearX = [[piece("测试群", 0.14, 0.09, 0.2), piece("×", 0.88, 0.09, 0.05)]]
        XCTAssertTrue(AgentLoop.clearsTopField(tap: CGPoint(x: 0.4, y: 0.09), typedSinceTap: false, sends: false, rows: withClearX),
                      "clear button on the right of the search bar")
        let note = [[piece("備忘錄", 0.05, 0.07), piece("完成", 0.86, 0.07)],
                    [piece("購物清單", 0.08, 0.14)],
                    [piece("群組", 0.08, 0.25)]]
        XCTAssertFalse(AgentLoop.clearsTopField(tap: CGPoint(x: 0.2, y: 0.14), typedSinceTap: false, sends: false, rows: note),
                       "Notes is excluded even if body mentions 群組")
        let mail = [[piece("新郵件", 0.4, 0.08)], [piece("主旨：群組通知", 0.08, 0.14)], [piece("联系人", 0.08, 0.25)]]
        XCTAssertFalse(AgentLoop.clearsTopField(tap: CGPoint(x: 0.3, y: 0.14), typedSinceTap: false, sends: false, rows: mail),
                       "Mail composer is excluded")
    }

    // 234 (R11 Task #4: status-bar battery 100 sits above readRows top 0.055)
    func testAsksBatteryRecognisesBatteryPrompts() {
        XCTAssertTrue(AgentLoop.asksBattery("查这台iPhone当前精确电量百分比"))
        XCTAssertTrue(AgentLoop.asksBattery("看看手機電量還剩多少"))
        XCTAssertTrue(AgentLoop.asksBattery("check current battery level"))
        XCTAssertFalse(AgentLoop.asksBattery("在京东搜戴森吹风机价格"))
    }

    // 234 (audit of e388ee4: Cmd+A + Delete while going home must only fire on true Spotlight, not a chat/note with 显示更多 + keyboard)
    func testInSpotlightExcludesChatWithShowMoreAndKeyboard() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double = 0.2) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02))
        }
        let chatWithKeyboard = [[piece("测试群", 0.4, 0.075)],
                                [piece("显示更多", 0.2, 0.42)],
                                [piece("空格", 0.4, 0.92), piece("換行", 0.85, 0.92)]]
        XCTAssertTrue(AppPlaces.inSearch(chatWithKeyboard), "inSearch still recognises it for Esc")
        XCTAssertFalse(AppPlaces.inSpotlight(chatWithKeyboard), "never destructive Cmd+A + Delete inside a chat")
        let spotlight = [[piece("最佳搜尋結果", 0.05, 0.14)],
                         [piece("WeChat", 0.2, 0.22)],
                         [piece("空格", 0.4, 0.92), piece("搜尋", 0.85, 0.92)]]
        XCTAssertTrue(AppPlaces.inSpotlight(spotlight), "true Spotlight header")
        let spotlightField = [[piece("QWeChat", 0.16, 0.58)],
                              [piece("下一個", 0.85, 0.92), piece("空格", 0.4, 0.92)]]
        XCTAssertTrue(AppPlaces.inSpotlight(spotlightField), "true Spotlight bottom search field above keyboard")
    }

    // 234 (R11 20:12Z & R12 21:43Z: single Codex timeout rested account 1 for 2 min, killing 13 tasks on overdue Doubao)
    @MainActor
    func testPlusWakesTransientTimeoutAccountWhenFallbackIsOverdue() async throws {
        @MainActor final class DeadFallback: ChatModel {
            let model = "doubao-test"
            func chat(system: String, text: String, image: Data?, maxTokens: Int, temperature: Double) async throws -> ChatResult {
                throw LLMError(message: #"LLM HTTP 403: {"error":{"code":"AccountOverdueError","message":"overdue"}}"#)
            }
        }
        let rest = PlusRest()
        let tokens = ChatGPTPlus.Tokens(idToken: "i", accessToken: "a", refreshToken: "r", accountID: "x")
        var calls = 0
        let plus = PlusChat(model: "m", fallback: DeadFallback(), tokens: { tokens }, save: { _ in },
                            ask: { _, _, _, _, _ in
                                calls += 1
                                if calls == 1 { throw URLError(.timedOut) }
                                return (ChatGPTPlus.Answer(text: "ok", model: "m", firstTokenMs: 1, totalMs: 2, quota: [:]), tokens)
                            }, rest: rest)
        let reply = try await plus.chat(system: "s", text: "t", image: nil, maxTokens: 1, temperature: 0)
        XCTAssertEqual(reply.text, "ok")
        XCTAssertEqual(calls, 2)
        XCTAssertFalse(rest.resting)

        let hard = PlusRest()
        hard.failed("換取登入憑證失敗 HTTP 401")
        XCTAssertTrue(hard.hardLocked)
        hard.wakeForDeadFallback()
        XCTAssertTrue(hard.resting, "401 auth failure stays locked")

        let rate = PlusRest()
        rate.failed("HTTP 429：usage limit")
        XCTAssertTrue(rate.hardLocked)
        rate.wakeForDeadFallback()
        XCTAssertTrue(rate.resting, "429 quota lock stays locked")
    }

    // 234 (R12 21:46Z: per-prompt policy refusal poisoned Codex account 1 for 2 min)
    @MainActor
    func testPlusPromptRefusalDoesNotRestAccount() async throws {
        let rest = PlusRest()
        let tokens = ChatGPTPlus.Tokens(idToken: "i", accessToken: "a", refreshToken: "r", accountID: "x")
        let plus = PlusChat(model: "m", fallback: FakeModel { _ in "fallback" }, tokens: { tokens }, save: { _ in },
                            ask: { _, _, _, _, _ in
                                throw ChatGPTPlus.Failure(message: "模型回報錯誤：Invalid prompt: your prompt was flagged as potentially violating our usage policy.")
                            }, rest: rest)
        do {
            _ = try await plus.chat(system: "s", text: "t", image: nil, maxTokens: 1, temperature: 0)
            XCTFail("expected prompt refusal to throw")
        } catch {
            XCTAssertTrue(PlusChat.isPromptRefusal(error.localizedDescription))
        }
        XCTAssertFalse(rest.resting, "per-prompt policy refusal must never put the account to rest")
        XCTAssertEqual(rest.failures, 0)
    }

    // 234 (R12 #07 ef736fd5: model failed asking the user to move the gray cursor disk off Xiaohongshu's card)
    func testBlamesCursorDetectsCursorFailReasons() {
        XCTAssertTrue(AgentLoop.blamesCursor("目前无法可靠记录前两篇笔记的完整标题及点赞数；请先移开遮挡屏幕的灰色光标后继续。"))
        XCTAssertTrue(AgentLoop.blamesCursor("the cursor disk covers the price"))
        XCTAssertFalse(AgentLoop.blamesCursor("没有找到对应商品"))
        XCTAssertTrue(AgentLoop.cursorNote(CGPoint(x: 0.276, y: 0.907)).contains("swipe slightly"))
    }

    // 234 (R12 #06 e4008e13: 2.32 GB OCR dropped dot; R12 #09: ¥309 * 0.9 = ¥278.1)
    func testUngroundedNumbersAllowsDiscountAndDroppedDecimalPoint() {
        XCTAssertEqual(AgentLoop.ungroundedNumbers("¥278.1（京东最低价¥309打9折）", seen: ["309"], goal: "算一下打9折后是多少钱"), [])
        XCTAssertEqual(AgentLoop.ungroundedNumbers("小红书：2.32 GB", seen: ["232"], goal: "小红书占多少储存空间"), [])
        XCTAssertEqual(AgentLoop.ungroundedNumbers("小红书：2.32 GB", seen: ["2.321"], goal: "小红书占多少储存空间"), [])
        XCTAssertEqual(AgentLoop.ungroundedNumbers("京东最低价¥888", seen: ["309"], goal: "查价格"), ["888"], "still catches fabricated numbers")
    }

    // 235 (user 12-06: 「大藍遇到這種選擇的時候都要允許，使用app期間允許」)
    func testAllowWhileUsingMatchesLocationDialogAndIgnoresSettingsList() {
        func piece(_ t: String, _ x: Double, _ y: Double, _ w: Double = 0.5) -> CandidatePicker.Piece {
            CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.015, width: w, height: 0.03))
        }
        let zhHant = [[piece("允許「地圖」使用你的位置？", 0.2, 0.35)],
                      [piece("允許一次", 0.35, 0.58, 0.3)],
                      [piece("使用 App 期間允許", 0.25, 0.64, 0.5)],
                      [piece("不允許", 0.38, 0.70, 0.24)]]
        XCTAssertEqual(CandidatePicker.allowWhileUsing(rows: zhHant)?.y ?? 0, 0.64, accuracy: 0.001)
        let zhHans = [[piece("使用App期间允许", 0.25, 0.62, 0.5)], [piece("允许一次", 0.35, 0.56, 0.3)]]
        XCTAssertEqual(CandidatePicker.allowWhileUsing(rows: zhHans)?.y ?? 0, 0.62, accuracy: 0.001)
        let english = [[piece("Allow While Using App", 0.25, 0.63, 0.5)], [piece("Don’t Allow", 0.35, 0.69, 0.3)]]
        XCTAssertEqual(CandidatePicker.allowWhileUsing(rows: english)?.y ?? 0, 0.63, accuracy: 0.001)
        let settings = [[piece("允許取用位置", 0.1, 0.22)],
                        [piece("永不", 0.1, 0.30)],
                        [piece("下次或在我分享時詢問", 0.1, 0.36)],
                        [piece("使用 App 期間", 0.1, 0.42)]]
        XCTAssertNil(CandidatePicker.allowWhileUsing(rows: settings), "Settings list has no 允許 button or alert sibling")
    }

    // 235 (R234 13:20 reply-86087da0: tapped Dock iMessage (617,905), answered 找不到「测试群」, poisoned fixed route)
    func testFixedRouteRejectsNotFoundAnswerAndUnlabelledDockTap() {
        let s = RouteBook.shape(replyGoal("测试群", "【大蓝】好的"))
        let shot = solid(0.9)
        var notFoundRun = replyRun("【大蓝】好的")
        notFoundRun[notFoundRun.count - 1] = ["action": .str("done"), "answer": .str("找不到「测试群」")]
        XCTAssertNil(RouteBook.fixedRoute(steps: notFoundRun, shots: [2: shot, 4: shot], shape: s.shape, slots: s.slots,
                                          words: s.words) { _, _ in nil },
                     "a run answering 找不到 must never be learned as a fixed route")

        let dockRun: [JObject] = [
            ["action": .str("tap"), "x": .num(617), "y": .num(905), "changed": .bool(true)],
            ["action": .str("tap"), "x": .num(235), "y": .num(937), "changed": .bool(true)],
            ["action": .str("type"), "text": .str("测试群")],
            ["action": .str("key"), "combo": .str("enter")],
            ["action": .str("done"), "answer": .str("已发")],
        ]
        XCTAssertNil(RouteBook.fixedRoute(steps: dockRun, shots: [0: shot, 1: shot], shape: s.shape, slots: s.slots,
                                          words: s.words) { _, _ in nil },
                     "an unlabelled Dock tap (y >= 850) must never be learned as step 1 of a WeChat fixed route")
    }

    // 235 (user 12-06: iOS 27 redacts SpringBoard location alert from ReplayKit, dimming status bar RGB 255 -> ~188)
    func testHasHiddenSystemAlertDetectsDimmedStatusBarOnly() {
        func frame(bodyWhite: CGFloat, pillRed: CGFloat) -> Data {
            let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
            let size = CGSize(width: 240, height: 520)
            return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                UIColor(white: bodyWhite, alpha: 1).setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                UIColor(red: pillRed, green: 0.15, blue: 0.15, alpha: 1).setFill()
                ctx.fill(CGRect(x: 16, y: 10, width: 44, height: 14))
            }.jpegData(compressionQuality: 0.9)!
        }
        // Normal dark-mode app: dark body, bright red ReplayKit pill (255) -> NOT a hidden alert
        XCTAssertFalse(Vision.hasHiddenSystemAlert(frame(bodyWhite: 0.08, pillRed: 1.0)))
        // Hidden SpringBoard alert over app: dimmed body + dimmed red pill (~188/255 = 0.74) -> TRUE
        XCTAssertTrue(Vision.hasHiddenSystemAlert(frame(bodyWhite: 0.50, pillRed: 0.74)))
        // Pitch-black screen (no visible status bar): NOT a hidden alert
        XCTAssertFalse(Vision.hasHiddenSystemAlert(solid(0.0)))
        // Bright white screen: NOT a hidden alert
        XCTAssertFalse(Vision.hasHiddenSystemAlert(solid(1.0)))
    }

    // 235 (R234 13:21 1796531129604.jpg: WeChat label at y=0.763, icon center at y=0.703)
    func testIconAboveWeChatLabelHitsCenterOfIcon() {
        let icon = AppPlaces.icon(above: CGPoint(x: 0.617, y: 0.763))
        XCTAssertEqual(icon.x, 0.617, accuracy: 0.001)
        XCTAssertEqual(icon.y, 0.707, accuracy: 0.002, "centered inside WeChat icon (0.668..0.738), not bottom rim")
    }
}
