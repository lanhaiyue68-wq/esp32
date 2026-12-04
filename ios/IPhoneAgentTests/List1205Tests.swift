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

    // #15
    func testARelaunchWaitsLongForTheSharing() {
        XCTAssertEqual(AppModel.resumeWatchTries * 10, 12 * 3600)
    }
}
