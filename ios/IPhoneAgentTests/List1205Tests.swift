import XCTest
import UIKit
@testable import IPhoneAgent

/// 12-05: the list from the Duet rounds over the server (12-04) and the night run (12-04 23:17 – 12-05 07:39).
@MainActor final class List1205Tests: XCTestCase {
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

    // #2
    func testStatusPillIsNeverTappedOnThePhone() {
        XCTAssertTrue(AgentLoop.refusesStatusPill, "Pilot (this target) refuses it")
        XCTAssertTrue(AgentLoop.onStatusPill(["action": .str("tap"), "x": .num(90), "y": .num(30)]))
        XCTAssertTrue(AgentLoop.onStatusPill(["action": .str("hold"), "x": .num(200), "y": .num(55)]))
        XCTAssertFalse(AgentLoop.onStatusPill(["action": .str("tap"), "x": .num(40), "y": .num(85)]), "a back arrow below the bar")
        XCTAssertFalse(AgentLoop.onStatusPill(["action": .str("tap"), "x": .num(600), "y": .num(30)]))
        XCTAssertFalse(AgentLoop.onStatusPill(["action": .str("swipe"), "x1": .num(5), "y1": .num(30)]))
    }

    // #1
    func testAnAppsNameOnTheHomeScreenOpensByItsIcon() {
        let columns: [CGFloat] = [0.15, 0.38, 0.62, 0.85]
        let names = [["微信", "抖音", "淘宝", "京东"], ["天气", "地图", "相机", "设置"], ["时钟", "日历", "备忘录", "照片"]]
        let rows = names.enumerated().map { r, row in
            row.enumerated().map { c, name in
                CandidatePicker.Piece(text: name, box: CGRect(x: columns[c] - 0.05, y: 0.170 + CGFloat(r) * 0.12, width: 0.1, height: 0.016))
            }
        }
        let icon = AgentLoop.iconOverLabel(at: CGPoint(x: 0.38, y: 0.178), rows: rows)
        XCTAssertEqual(Double(icon?.x ?? 0), 0.38, accuracy: 0.01)
        XCTAssertEqual(Double(icon?.y ?? 0), 0.138, accuracy: 0.01, "0.04 above the name: the icon (measured 0.125, 12-04)")
        XCTAssertNil(AgentLoop.iconOverLabel(at: CGPoint(x: 0.38, y: 0.125), rows: rows), "on the icon already")
        let chat = [[CandidatePicker.Piece(text: "抖音", box: CGRect(x: 0.33, y: 0.17, width: 0.1, height: 0.016))]]
        XCTAssertNil(AgentLoop.iconOverLabel(at: CGPoint(x: 0.38, y: 0.178), rows: chat), "not the Home Screen")
    }

    // #3
    func testAPastePromptThisRunDidNotAskForIsRefused() {
        let rows = [[CandidatePicker.Piece(text: "“京东”想要粘贴来自“微信”的内容", box: CGRect(x: 0.2, y: 0.4, width: 0.6, height: 0.03))],
                    [CandidatePicker.Piece(text: "不允许粘贴", box: CGRect(x: 0.25, y: 0.5, width: 0.2, height: 0.03)),
                     CandidatePicker.Piece(text: "允许粘贴", box: CGRect(x: 0.6, y: 0.5, width: 0.2, height: 0.03))]]
        let deny = CandidatePicker.denyPaste(rows: rows)
        XCTAssertEqual(Double(deny?.x ?? 0), 0.35, accuracy: 0.001)
        XCTAssertNotNil(CandidatePicker.allowPaste(rows: rows))
        XCTAssertNil(CandidatePicker.denyPaste(rows: [[CandidatePicker.Piece(text: "允许粘贴", box: .zero)]]))
        XCTAssertTrue(AgentLoop.touchesPasteboard(["action": .str("tap"), "thought": .str("长按后点复制")]))
        XCTAssertFalse(AgentLoop.touchesPasteboard(["action": .str("tap"), "thought": .str("打开抖音")]))
    }

    // #4
    func testAppsNamedInTheWordsToSendAreNoAppsToGoInto() {
        let goal = replyGoal("测试群", "【大蓝】打开天气查首尔明天的气温，再去抖音看看 → 首尔明天最高3°C")
        let steps: [JObject] = [["action": .str("open"), "app": .str("微信")],
                                ["action": .str("type"), "text": .str("【大蓝】…"), "thought": .str("在测试群里发")]]
        XCTAssertEqual(AgentLoop.unvisitedApps(task: goal, steps: steps), [])
        XCTAssertEqual(AgentLoop.unvisitedApps(task: "打开天气查首尔明天的气温", steps: steps), ["天气"], "the goal's own apps still count")
    }

    // #5
    func testTheServersVerbatimWordsAreTypedAsGiven() {
        let words = "【大蓝】查首尔明天的天气 → 首尔明天的最高气温为10°C"
        XCTAssertEqual(AgentLoop.verbatimText(replyGoal("测试群", words)), words)
        XCTAssertNil(AgentLoop.verbatimText("在测试群发：你好"))
        XCTAssertTrue(AgentLoop.nearlyVerbatim("【大蓝】查首尔明天天气→首尔明天最高气温为10°C", words), "两个「的」 and the spaces dropped (12-04 10:27Z)")
        XCTAssertTrue(AgentLoop.nearlyVerbatim("【大蓝】查首尔明天的天气 → 首尔明天的最高", words), "the tail cut")
        XCTAssertFalse(AgentLoop.nearlyVerbatim("你好", words))
        XCTAssertFalse(AgentLoop.nearlyVerbatim("测试群", words), "the chat's name searched for is not the message")
        XCTAssertEqual(AgentLoop.messageParts(replyGoal("测试群", words)).first, words)
    }

    // #11 (and #6: the search went out for approval with no chat open)
    func testTheChatsNameTypedAloneIsASearch() {
        let goal = replyGoal("蓝海乐", "【大蓝】首尔明天最高3°C")
        XCTAssertEqual(AgentLoop.goalChatNames(goal), ["蓝海乐"])
        XCTAssertFalse(AgentLoop.needsApproval("蓝海乐", task: goal, chatApp: true))
        XCTAssertTrue(AgentLoop.needsApproval("【大蓝】首尔明天最高3°C", task: goal, chatApp: true))
        XCTAssertFalse(AgentLoop.needsApproval("测试群", task: replyGoal("测试群", "【大蓝】打开测试群看了 → 3条"), chatApp: true))
    }

    // #12
    func testOwnersWordsForXiaolanGoToTheServerWithoutThePasscode() {
        XCTAssertEqual(WatchSettings.handOffToXiaolan("让小蓝在测试群发：你好 8642", pin: "8642"), "让小蓝在测试群发：你好")
        XCTAssertEqual(WatchSettings.handOffToXiaolan("大蓝，叫小蓝报告一下电量", pin: ""), "大蓝，叫小蓝报告一下电量")
        XCTAssertNil(WatchSettings.handOffToXiaolan("查一下首尔明天的天气 8642", pin: "8642"))
        XCTAssertNil(WatchSettings.handOffToXiaolan("在测试群告诉小蓝你好", pin: ""), "小藍 named, but not asked to do it")
    }

    // #9
    func testAWrongTurnStraightBackIsNoPartOfTheWay() {
        let list = solid(1), other = solid(0)
        let tap: JObject = ["action": .str("tap"), "x": .num(500), "y": .num(300), "changed": .bool(true)]
        let back: JObject = ["action": .str("back"), "changed": .bool(true)]
        let done: JObject = ["action": .str("done")]
        XCTAssertEqual(RouteBook.detourSteps([tap, back, done], shots: [0: list, 1: other, 2: list]), [0, 1])
        let note: JObject = ["action": .str("note"), "text": .str("第一篇：3 家店")]
        XCTAssertEqual(RouteBook.detourSteps([tap, note, back, done], shots: [0: list, 1: other, 2: other, 3: list]), [],
                       "read there: the way")
        XCTAssertEqual(RouteBook.detourSteps([tap, back, done], shots: [0: list, 1: other, 2: other]), [], "back went elsewhere")
    }

    // #7, #18 (night run 12-04 15:43Z: Taipei's 29°C told for Seoul, in December)
    func testANumberToldIsOneAScreenShowed() {
        XCTAssertEqual(AgentLoop.numberKeys(in: "首尔 13° 京东 ¥1,486 淘宝 ¥34.10 ３２"), ["13", "1486", "34.1", "32"])
        let goal = "查首尔、东京、台北明天的最高气温，按从高到低排好"
        XCTAssertEqual(AgentLoop.ungroundedNumbers("（未经核实）首尔、台北并列第一（明天最高气温均为29°C）；东京第三（16°C）",
                                                   seen: ["13", "16"], goal: goal), ["29"])
        XCTAssertEqual(AgentLoop.ungroundedNumbers("台北29°C ＞ 东京16°C ＞ 首尔13°C", seen: ["29", "16", "13"], goal: goal), [])
        XCTAssertEqual(AgentLoop.ungroundedNumbers("京东¥1486，淘宝¥1264，淘宝便宜¥222", seen: ["1486", "1264"], goal: ""), [],
                       "worked out from two read")
        XCTAssertEqual(AgentLoop.ungroundedNumbers("2026年12月6日（周日）首尔最高13°C，前3条", seen: ["13"], goal: ""), [],
                       "a date, a year, an ordinal, a count")
        XCTAssertEqual(AgentLoop.ungroundedNumbers("电量98%", seen: [], goal: "这台iPhone现在电量多少"), ["98"],
                       "the status bar is not read: Settings › 电池 shows it")
        let told = CloudBridge.said(true, AgentLoop.ungroundedAnswer("首尔29°C", ["29"]))
        XCTAssertTrue(told.hasPrefix("部分失败：（未能核实：29"), told)
        XCTAssertTrue(AgentLoop.systemNotes(["听到和字幕（30 秒）：明天 29 度", "首尔 13"]).contains("29"))
        XCTAssertFalse(AgentLoop.systemNotes(["首尔 13"]).contains("13"), "the model's own note is no reading")
    }

    // #15
    func testARelaunchWaitsLongForTheSharing() {
        XCTAssertEqual(AppModel.resumeWatchTries * 10, 12 * 3600)
    }

    // #23 (round 5, 06:03 Taipei: the run began in 测试群 where the last left the phone, read it, and was refused three times)
    func testTheAppTheLastRunEndedInIsWhereThisOneBegan() {
        let goal = "看微信「测试群」最近5条消息，各是谁发的、几点发的"
        let steps: [JObject] = [["action": .str("swipe"), "thought": .str("向上翻看更早的消息")],
                                ["action": .str("note"), "text": .str("最新5条：…")]]
        XCTAssertNotNil(AgentLoop.unvisitedReason(task: goal, steps: steps), "nothing says where it was")
        XCTAssertNil(AgentLoop.unvisitedReason(task: goal, steps: steps, startedIn: "微信"))
        XCTAssertEqual(AgentLoop.appInFront([["action": .str("open"), "app": .str("微信")], ["action": .str("swipe")]], startedIn: nil), "微信")
        XCTAssertNil(AgentLoop.appInFront([["action": .str("open"), "app": .str("微信")], ["action": .str("home")]], startedIn: nil))
    }

    // #22 (round 5: a message of 12-04 saying 首尔明天 (2026年12月5日) was "corrected" to 12月6日 in the answer)
    func testAQuotedMessageIsNotCorrected() {
        XCTAssertTrue(AgentLoop.doneCheck.contains("Messages, posts or comments the answer quotes are reported as they were written"))
    }

    // #27 (round 5, 06:01 Taipei: sent, read back with X as ✕, I as l and the last 的 missing, reported not sent)
    func testASentLineReadWithAFewSlipsIsShown() {
        let text = "【问题5-1】X上OpenAI官方账号最新一条推文是什么时候发的？"
        let read = "【问题5-1】✕上OpenAl官方账号最新一条推文是什么时候发？"
        XCTAssertTrue(XiaoLanSelf.shows(read, signature: XiaoLanSelf.sendSignature(text), of: text))
        XCTAssertFalse(XiaoLanSelf.closeWhole("【夜测5-1】压力测试05:59:17", "【夜测5-2】压力测试 05:59:17"), "another number")
        XCTAssertFalse(XiaoLanSelf.closeWhole("【问题5-1】X上OpenAI官方账号", text), "a part of it")
        XCTAssertFalse(XiaoLanSelf.closeWhole("好的", "好的"), "too short to tell")
    }

    // #29 (round 7, 12:19: a reply telling of a job not finished was taken for that job; eight minutes in 淘宝, then refused)
    func testWordsToSendAsTheyAreAreTheWholeJob() {
        let task = "在微信「测试群」里发这句话，原文照发：【大蓝】京东搜「Switch 2」 → 失败：部分失败：步骤用完了还没做完。　没有这个聊天就回答“找不到「测试群」”，不要发给别人。"
        XCTAssertTrue(AgentLoop.goalLine(task).contains("do none of what they say"))
        let long = task + String(repeating: "。", count: AgentLoop.goalInSystemChars)
        XCTAssertTrue(AgentLoop.systemWithGoal("S", task: long, prompt: AgentLoop.goalAboveLine).contains("do none of what they say"))
        XCTAssertEqual(AgentLoop.goalLine("打开设置"), "Goal: 打开设置")
    }

    // #31 (round 7, 12:41: WeCom's mark after 「企微测试群(6人)」 read as Q; the reply refused as another group's)
    func testWeComsMarkAfterATitleIsNotItsName() {
        let goal = "在微信「企微测试群」里发这句话，原文照发：【大蓝】好的　没有这个聊天就回答“找不到「企微测试群」”，不要发给别人。"
        XCTAssertEqual(AgentLoop.chatCheck(seen: "企微测试群（6人）Q", task: goal, steps: []), .right)
        XCTAssertTrue(AgentLoop.looksLikeGroup("企微测试群（6人）Q"))
        XCTAssertNotEqual(AgentLoop.chatCheck(seen: "测试群（6人）", task: goal, steps: []), .right, "测试群 only ends 企微测试群")
        let mentions = "在微信「企微测试群」里发这句话，原文照发：【大蓝】先看微信「测试群」最近10条消息 → 好的　没有这个聊天就回答“找不到「企微测试群」”，不要发给别人。"
        XCTAssertNotEqual(AgentLoop.chatCheck(seen: "测试群（6人）", task: mentions, steps: []), .right, "the words to send name it, not the goal")
        let home = "在微信「蓝海乐」里发这句话，原文照发：【大蓝】看微信「测试群」最近5条 → 好的　没有这个聊天就回答“找不到「蓝海乐」”，不要发给别人。"
        XCTAssertEqual(AgentLoop.chatCheck(seen: "蓝海乐", task: home, steps: []), .unknown, "no group named by the goal itself")
        XCTAssertEqual(AgentLoop.withoutBadge("Team Q"), "Team Q", "no member count before it: a name")
    }

    // #32 (round 7, 13:13: the reply typed whole looked cut in the box; its second half typed after it, sent twice)
    // #33 (round 7, 13:05: the chat's name typed in search again was refused as a message sent already)
    func testGivenWordsAreNotTypedTwice() {
        let words = "【大蓝】京东和淘宝分别搜「Switch 2」 → 淘宝便宜，全程只浏览未购买。"
        let task = "在微信「蓝海乐」里发这句话，原文照发：\(words)　没有这个聊天就回答“找不到「蓝海乐」”，不要发给别人。"
        XCTAssertTrue(AgentLoop.retypesGivenWords(AgentLoop.typedKey("淘宝便宜，全程只浏览未购买。"), held: words, task: task))
        XCTAssertTrue(AgentLoop.retypesGivenWords(AgentLoop.typedKey(words), held: words, task: task))
        XCTAssertFalse(AgentLoop.retypesGivenWords(AgentLoop.typedKey(words), held: nil, task: task), "nothing in the box yet")
        XCTAssertFalse(AgentLoop.retypesGivenWords(AgentLoop.typedKey("蓝海乐"), held: "蓝海乐", task: task), "a search")
        XCTAssertFalse(AgentLoop.retypesGivenWords(AgentLoop.typedKey("好的好的"), held: "好的好的", task: "在微信「测试群」里发：好的好的"),
                       "no words given as they are")
        XCTAssertEqual(AgentLoop.goalChatNames(task), ["蓝海乐"], "the chat looked for by its name")
    }

    // #30 (round 7, 12:13: sent, the list's preview read with its … as one dot, reported not sent)
    func testAPreviewCutWithADotIsTheSentText() {
        XCTAssertTrue(XiaoLanSelf.previewShowsSent("【夜测7-私信代发1】12:12:57小蓝.", "【夜测7-私信代发1】12:12:57 小蓝代主人发的"))
        XCTAssertFalse(XiaoLanSelf.previewShowsSent("【夜测7-私信代发1】12:12:57小蓝.", "【夜测7-私信代发2】12:12:57 小蓝代主人发的"), "another number")
        XCTAssertFalse(XiaoLanSelf.previewShowsSent("【夜测7-1】压力测试.", "【夜测7-1】压力测试 12:13:01."), "ends with that dot itself: not cut")
    }

    // 230 (hell round, 17:52 / 18:15: WeChat's banner over the chat's title taken for it; both replies left the right chat)
    private func frame(_ name: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name))
    }

    func testABannerOverTheTitleIsSaidToBeOne() throws {
        let over = CandidatePicker.rows(in: try frame("dalan229-banner-over-ceshiqun"), top: 0.055, bottom: 1)
        let note = try XCTUnwrap(AgentLoop.bannerOverTitleNote(over), "「虾笔刀陪跑学员元群」 over 测试群")
        XCTAssertTrue(note.contains("虾笔刀"), note)
        let wecom = CandidatePicker.rows(in: try frame("dalan229-banner-wecomgroup"), top: 0.055, bottom: 1)
        XCTAssertNotNil(AgentLoop.bannerOverTitleNote(wecom), "「企微测试群」 over another chat")
        let plain = CandidatePicker.rows(in: try frame("dalan229-ceshiqun-title"), top: 0.055, bottom: 1)
        XCTAssertNil(AgentLoop.bannerOverTitleNote(plain), "测试群's own title, no banner")
        XCTAssertNotNil(WatchReport.navigationTitle(rows: plain))
    }

    // 230 (hell round, 18:57: 「tap 搜索; note …¥3688」 in one answer, the results not shown yet)
    func testANoteWaitsForALookAtWhatTheMoveBrought() {
        XCTAssertTrue(AgentLoop.noteBeforeItsLook("note", after: ["tap"]))
        XCTAssertTrue(AgentLoop.noteBeforeItsLook("note", after: ["note", "open"]))
        XCTAssertFalse(AgentLoop.noteBeforeItsLook("note", after: ["note"]), "two notes off one screen")
        XCTAssertFalse(AgentLoop.noteBeforeItsLook("note", after: []), "the answer's first")
        XCTAssertFalse(AgentLoop.noteBeforeItsLook("tap", after: ["note"]))
    }

    // 230 (hell round, 18:53: WeChat's empty text field 「可按住 轉成文字」 taken for voice mode, its voice icon tapped on)
    func testTheInputBarIsSaidAsItIs() throws {
        let text = CandidatePicker.rows(in: try frame("dalan229-bar-text-mode"), top: 0.055, bottom: 1)
        XCTAssertTrue(try XCTUnwrap(AgentLoop.inputBarNote(text)).contains("text mode already"))
        let voice = CandidatePicker.rows(in: try frame("dalan229-bar-voice-mode"), top: 0.055, bottom: 1)
        XCTAssertTrue(try XCTUnwrap(AgentLoop.inputBarNote(voice)).contains("voice mode"))
        let chat = CandidatePicker.rows(in: try frame("dalan229-ceshiqun-title"), top: 0.055, bottom: 1)
        XCTAssertTrue(AgentLoop.inputBarNote(chat)?.contains("voice mode") ?? false, "18:15, after the voice key was hit")
    }

    // 230 (hell round, 18:50: the given words typed into the middle of a draft left in 测试群's box; both went out)
    func testTheGivenWordsReplaceWhatTheBoxHolds() {
        let task = "在微信「测试群」里发这句话，原文照发：【大蓝】App Store：微信 3.8 分　只发这一句。"
        XCTAssertTrue(AgentLoop.replacesBox("【大蓝】App Store：微信 3.8 分", task: task))
        XCTAssertFalse(AgentLoop.replacesBox("测试群", task: task), "a search typed")
        XCTAssertFalse(AgentLoop.replacesBox("好的", task: "在微信「测试群」里发：好的"), "no words given as they are")
    }

    // 230 (hell round, 18:46: the given words whole in the box, the run failed as unable to check them)
    func testGivenWordsInTheBoxAreSentNotGivenUp() {
        let words = "【大蓝】在X上搜「Anthropic」看最新一条推文讲了什么 → 推文讲的是新模型"
        let task = "在微信「测试群」里发这句话，原文照发：\(words)　只发这一句。"
        XCTAssertTrue(AgentLoop.givenWordsHeld(words, task: task))
        XCTAssertFalse(AgentLoop.givenWordsHeld(nil, task: task), "nothing typed")
        XCTAssertFalse(AgentLoop.givenWordsHeld("蓝海乐", task: task), "a search typed")
        XCTAssertFalse(AgentLoop.givenWordsHeld("好的", task: "在微信「测试群」里发：好的"), "no words given as they are")
    }

    // 230 (hell round, 18:39: a reply sent as given reported 「部分失败」, the words it quoted holding 「未能核实」)
    func testWordsSentAsGivenAreNotTheRunsDoubt() {
        let task = "在微信「测试群」里发这句话，原文照发：【大蓝】京东¥3199 → 部分失败：（未能核实：2969 没在屏幕上读到）　只发这一句。"
        let answer = AgentLoop.sentAsGivenAnswer(task)
        XCTAssertEqual(answer, "已按原文发到「测试群」")
        XCTAssertFalse(CloudBridge.said(true, answer).hasPrefix("部分失败"))
    }

    // 230 (hell round, 17:53: 「open WeChat」 after the run's own 「home」 refused as going round)
    func testAnAppOpenedAfterTheRunsOwnHomeIsNoCircle() {
        let open: JObject = ["action": .str("open"), "app": .str("WeChat")]
        let home: JObject = ["action": .str("home"), "act_s": .num(7.6)]
        let loop: JObject = ["action": .str("loop"), "reason": .str("Refused")]
        let tap: JObject = ["action": .str("tap"), "x": .num(449), "y": .num(924), "act_s": .num(3.1)]
        XCTAssertTrue(AgentLoop.openAfterOwnHome(open, steps: [tap, home]))
        XCTAssertTrue(AgentLoop.openAfterOwnHome(open, steps: [tap, home, loop]), "a refusal between does not count")
        XCTAssertFalse(AgentLoop.openAfterOwnHome(open, steps: [home, tap]))
        XCTAssertFalse(AgentLoop.openAfterOwnHome(home, steps: [tap, home]), "a home itself is still counted")
    }

    // 230 (Echo 228, 08:01Z: Echo's own page in front, its order lines' state redrawn every few seconds, kept the hand's
    // pause 11 minutes)
    func testEchosOwnPageRedrawnIsNoHand() {
        let t = 1_000.0
        XCTAssertTrue(XiaoLanPanes.ownChange(now: t, actedAt: t - 1, pageChangedAt: 0, pageShown: false), "Echo's own click")
        XCTAssertTrue(XiaoLanPanes.ownChange(now: t, actedAt: 0, pageChangedAt: t - 0.8, pageShown: true), "its page redrawn")
        XCTAssertFalse(XiaoLanPanes.ownChange(now: t, actedAt: 0, pageChangedAt: t - 0.8, pageShown: false), "its page not on screen")
        XCTAssertFalse(XiaoLanPanes.ownChange(now: t, actedAt: 0, pageChangedAt: t - 3, pageShown: true), "long after: a hand's")
        let before = EchoPage.changedAt
        EchoPage.changed()
        XCTAssertGreaterThan(EchoPage.changedAt, before)
    }
}
