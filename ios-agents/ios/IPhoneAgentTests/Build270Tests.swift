import XCTest
@testable import IPhoneAgent

@MainActor private final class WayCloud {
    var events: [[String: Any]] = []
    func send(_ method: String, _ path: String, _ body: [String: Any]?) async throws -> (Int, Data) {
        if path.hasSuffix("/events"), let body { events.append(body) }
        let reply: [String: Any] = path.hasSuffix("/heartbeat") ? ["task": ["task_id": "w1", "input": ["instruction": "用天气App查首尔后天的天气"]]] : [:]
        return (200, try JSONSerialization.data(withJSONObject: reply))
    }
}

@MainActor private final class BannerScreen: ScreenSource {
    var frame: Data? = Data([0])
    var live = true, updated = 0.0, capturedAt = 0.0, aspect = 0.46
    var looks = 0
    func afterAction(since: Double) async { looks += 1; frame = Data([UInt8(looks)]) }
    func requireFrame(after: Double?) async throws {}
}

/// 270 (大藍 269 on the iPhone, 12-28 11:51–11:58 Taipei): a banner over the owner's chat's title sent the model through
/// other chats for three minutes while Muse's task waited, and 「截图回报结果」 was typed into WeChat.
@MainActor final class Build270Tests: XCTestCase {
    private let rules = WatchSettings.Rules(targets: ["主人"])
    override func setUp() async throws { WatchChatOpen.unknownPause = 1_000 }
    override func tearDown() async throws { WatchChatOpen.unknownPause = 2_000_000_000 }

    func testABannerOverTheTitleIsWaitedOut() async {
        let phone = FakeGestures(), screen = BannerScreen()
        let got = await WatchChatOpen.open(phone: phone, screen: screen, rules: rules, canAct: { true },
                                           inspectList: { _ in .unknown }, title: { $0 == Data([2]) ? "主人" : nil })
        XCTAssertEqual(got, .inChat("主人"))
        XCTAssertEqual(screen.looks, 2)
        XCTAssertEqual(phone.calls, [], "nothing clicked meanwhile")
    }

    func testAScreenThatStaysUnknownIsStillHandedOver() async {
        let phone = FakeGestures(), screen = BannerScreen()
        let got = await WatchChatOpen.open(phone: phone, screen: screen, rules: rules, canAct: { true },
                                           inspectList: { _ in .unknown }, title: { _ in nil })
        XCTAssertEqual(got, .fallback)
        XCTAssertEqual(screen.looks, WatchChatOpen.unknownLooks)
        XCTAssertEqual(phone.calls, [])
    }

    private func bridge(_ cloud: WayCloud) -> CloudBridge {
        let b = CloudBridge(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        b.send = { try await cloud.send($0, $1, $2) }
        (b.server, b.device, b.token, b.enabled, b.startGrace) = ("http://192.168.3.79:8787", "home_iphone_01", "t", true, 0)
        b.capabilities = { ["screen_capture": "available", "hid_board": "available", "pointer": "available"] }
        return b
    }

    func testTheServersTaskIsTakenWhenWhatRunsGivesWay() async {
        let cloud = WayCloud(), b = bridge(cloud)
        var busy = true, started = false
        b.running = { busy }
        b.giveWay = { busy = false; return true }
        b.start = { _, _ in started = true }
        await b.tick()
        XCTAssertTrue(started)
        XCTAssertEqual(cloud.events.first?["status"] as? String, "accepted")
    }

    func testATaskThatDoesNotGiveWayKeepsThePhone() async {
        let cloud = WayCloud(), b = bridge(cloud)
        var started = false
        b.running = { true }
        b.start = { _, _ in started = true }
        await b.tick()
        XCTAssertFalse(started)
        XCTAssertEqual(cloud.events.first?["error_code"] as? String, "device_busy")
    }

    func testAGoalThatOnlyAsksToBeToldSendsNothing() {
        for t in ["用天气App查韩国首尔今天和后天的天气，重点看会不会下雨、降雨概率和气温，截图回报结果", "查一下明天深圳的天气，告诉我温度和会不会下雨",
                  "打開設定看儲存空間還剩多少，回報結果"] { XCTAssertTrue(AgentLoop.onlyReports(t), t) }
        for t in ["把结果发到微信测试群，然后回报", "告诉张三我晚点到", "在微信跟老王说晚安，完成后回报结果", "问一下客服几点关门，告诉我", "给妈妈发短信说到家了，告诉我",
                  "打开设置查看储存空间", "在抖音这条视频下评论：好看，完成后汇报"] { XCTAssertFalse(AgentLoop.onlyReports(t), t) }
    }

    func testTheWatchsLookKeepsItsStepLimit() {
        let plan = WatchSettings.openPlan(rules)
        XCTAssertGreaterThan(AgentLoop.stepBudget(plan: plan, base: 15), 15, "why the look had 80 steps")
        XCTAssertFalse(AgentLoop(phone: nil, screen: nil, actor: nil, planner: nil, trace: nil).keepsLimit)
    }
}
