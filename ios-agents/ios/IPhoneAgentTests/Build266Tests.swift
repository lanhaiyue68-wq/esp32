import XCTest
@testable import IPhoneAgent

/// 266 (owner 12-27): the board told the way to its one unseen click while nothing moves, a relaunched Echo that is not
/// in front asking for it; and WeChat left to the desktop while it reads, 小藍 going on from where it had read.
@MainActor final class Build266Tests: XCTestCase {
    private let span = (w: 5850, h: 7259)
    private func plan(_ asked: @escaping (String, (x: Int, y: Int)) -> Void = { _, _ in }) -> (String, (x: Int, y: Int)) -> PadPlan.Plan? {
        { command, from in
            asked(command, from)
            return PadPlan.Plan(step: 57, pieces: [.init(x: 10, y: 20), .init(x: -3, y: 40)], reports: 2, predicted: (0, 0), bow: 0)
        }
    }

    func testTheWayGoesFromWhereThePointerRestsToTheAim() {
        var said = ("", (x: 0, y: 0))
        let line = CommandChannel.rescueWay(from: (585, 726), unseen: 0, aim: (0.5, 0.9), span: span, plan: plan { said = ($0, $1) })
        XCTAssertEqual(line, "rescue way 57 10 20 -3 40")
        XCTAssertEqual(said.0, "move 2340 5807")
        XCTAssertEqual(said.1.x, 585); XCTAssertEqual(said.1.y, 726)
    }

    func testNothingIsSaidOfAPlaceNotKnown() {
        XCTAssertNil(CommandChannel.rescueWay(from: nil, unseen: 0, aim: (0.5, 0.9), span: span, plan: plan()))
        XCTAssertNil(CommandChannel.rescueWay(from: (585, 726), unseen: Int.max / 2, aim: (0.5, 0.9), span: span, plan: plan()), "not seen since a new link")
        XCTAssertNil(CommandChannel.rescueWay(from: (585, 726), unseen: 0, aim: (0.5, 0.9), span: span, plan: { _, _ in nil }), "no curve goes there")
    }

    func testOnTheSpotAlready() {
        XCTAssertEqual(CommandChannel.rescueWay(from: (2930, 6535), unseen: 0, aim: (0.5, 0.9), span: span, plan: { _, _ in nil }), "rescue way here")
    }

    func testARealPlanIsOneTheBoardTakes() throws {
        let keep = (CommandChannel.padSpan, CommandChannel.padAspect)
        defer { CommandChannel.padSpan = keep.0; CommandChannel.padAspect = keep.1 }
        CommandChannel.padSpan = span; CommandChannel.padAspect = 0.75
        for from in [(170, 380), (1200, 2850), (5200, 2700), (3000, 5200), (5500, 700)] {
            let line = try XCTUnwrap(CommandChannel.rescueWay(from: (from.0, from.1), unseen: 0, aim: (0.5515, 0.9465), span: span,
                                                              plan: { CommandChannel.padPlan($0, from: $1) }), "\(from)")
            let legs = line.dropFirst("rescue way ".count).split(separator: "|")
            XCTAssertLessThanOrEqual(legs.count, 3); XCTAssertLessThan(line.utf8.count, 480, "one line of the board's")
            for leg in legs {
                let n = leg.split(separator: " ").compactMap { Int($0) }
                XCTAssertEqual(n.count, leg.split(separator: " ").count)
                XCTAssertTrue((2...127).contains(n[0])); XCTAssertEqual(n.count % 2, 1); XCTAssertTrue((3...33).contains(n.count))
                XCTAssertTrue(n.dropFirst().allSatisfy { abs($0) <= 4000 })
            }
        }
    }

    func testALongWayIsToldInLegsOnTheSameLine() {
        var asked: [(String, Int, Int)] = []
        let line = CommandChannel.rescueWay(from: (0, 0), unseen: 0, aim: (0.5, 0.9), span: (4000, 6000)) { command, from in
            asked.append((command, from.x, from.y))
            let d = command.split(separator: " ").compactMap { Int($0) }
            return d[1] > 2000 ? nil : PadPlan.Plan(step: 60, pieces: [.init(x: d[0], y: d[1])], reports: 1, predicted: (0, 0), bow: 0)
        }
        XCTAssertEqual(line, "rescue way 60 666 1800|60 667 1800|60 667 1800")
        XCTAssertEqual(asked.map { $0.0 }, ["move 2000 5400", "move 1000 2700", "move 666 1800", "move 667 1800", "move 667 1800"])
        XCTAssertEqual(asked.last.map { [$0.1, $0.2] }, [1333, 3600])
    }

    func testWhenARelaunchedEchoAsks() {
        func due(_ k: Int, share: Bool = false, board: Bool = true, front: Bool = false, tries: Int = 0, since: Double = 1e9) -> Bool {
            AppModel.relaunchFrontDue(tick: k, watchable: share, board: board, front: front, tries: tries, sinceLast: since)
        }
        XCTAssertFalse(due(0)); XCTAssertTrue(due(1)); XCTAssertTrue(due(500))
        XCTAssertFalse(due(5, share: true)); XCTAssertFalse(due(5, board: false)); XCTAssertFalse(due(5, front: true))
        XCTAssertFalse(due(5, tries: 3)); XCTAssertFalse(due(5, tries: 1, since: 30)); XCTAssertTrue(due(5, tries: 1, since: 40))
    }

    private func store(_ name: String) throws -> UserDefaults {
        let d = try XCTUnwrap(UserDefaults(suiteName: name)); d.removePersistentDomain(forName: name); return d
    }

    func testWeChatIsTheDesktopsAMinuteAtATime() throws {
        let d = try store("build266-lease")
        XCTAssertFalse(WatchSettings.readElsewhere(at: 1000, in: d))
        XCTAssertFalse(WatchSettings.takeReadElsewhere(60, at: 1000, in: d))
        XCTAssertTrue(WatchSettings.readElsewhere(at: 1059, in: d))
        XCTAssertFalse(WatchSettings.readElsewhere(at: 1061, in: d), "the server silent: 小藍 reads")
        XCTAssertFalse(WatchSettings.readElsewhere(at: 100, in: d), "a clock set back")
        XCTAssertFalse(WatchSettings.takeReadElsewhere(99_999, at: 1000, in: d))
        XCTAssertFalse(WatchSettings.readElsewhere(at: 1301, in: d), "five minutes at the most")
        XCTAssertTrue(WatchSettings.takeReadElsewhere(nil, at: 1010, in: d), "taking over, once")
        XCTAssertFalse(WatchSettings.takeReadElsewhere(nil, at: 1015, in: d))
        XCTAssertFalse(WatchSettings.readElsewhere(at: 1016, in: d))
    }

    private func desk(_ d: UserDefaults, at: Double = 0) {
        WatchSettings.keepCovered([
            ["chat_name": "甲群", "lines": ["今天先这样", "样品大概要 36000，你先算一下"], "at": at],
            ["chat_name": "甲群", "lines": ["不该被用到的一行"], "at": 1], ["chat_name": "", "lines": ["x"]],
            ["chat_name": "乙", "lines": ["明天下午三点见"], "at": at], ["chat_name": "丙", "lines": ["好的"], "at": at],
            ["chat_name": "丁", "lines": ["a: b 这样写就可以了"], "at": at]], in: d)
    }

    func testALineTheDesktopHasRead() throws {
        let d = try store("build266-covered"); desk(d)
        func covered(_ n: String, _ p: String?) -> Bool { WatchSettings.covered(n, preview: p, in: d) }
        XCTAssertTrue(covered("甲群", "阿丁: 样品大概要36000，你先算一下"))
        XCTAssertTrue(covered("甲群", "阿丁：样品大概要36000…"))
        XCTAssertTrue(covered("甲群", "[2条] 阿丁: 今天先这样"), "one before the last: the list was a moment behind")
        XCTAssertTrue(covered("乙", "明天下午三点见")); XCTAssertTrue(covered("丁", "a: b 这样写就可以了"))
        XCTAssertFalse(covered("甲群", "阿丁: 样品大概要37000"), "a later line")
        XCTAssertFalse(covered("甲群", "阿丁: 样品大概要"), "cut by nothing: not that line")
        XCTAssertFalse(covered("甲群", "阿丁: 不该被用到的一行"))
        XCTAssertFalse(covered("丙", "好的"), "too short to tell")
        XCTAssertFalse(covered("乙", nil)); XCTAssertFalse(covered("戊", "明天下午三点见"))
    }

    func testWhatIsDoneWithAMark() throws {
        let d = try store("build266-mark"); desk(d, at: 4000)
        func mark(_ n: String, _ p: String, for s: Double, at t: Double) -> WatchSettings.DeskMark {
            WatchSettings.deskMark(n, preview: p, markedFor: s, at: t, in: d)
        }
        XCTAssertEqual(mark("乙", "明天下午三点见", for: 5, at: 4100), .read, "小藍 has always read WeChat: nothing changes")
        WatchSettings.takeReadElsewhere(60, at: 4100, in: d)
        XCTAssertEqual(mark("乙", "明天下午三点见", for: 5, at: 4110), .clear)
        XCTAssertEqual(mark("乙", "还有一件事要说", for: 5, at: 4110), .wait)
        XCTAssertEqual(mark("新朋友", "你好我是小王", for: 179, at: 4110), .wait)
        XCTAssertEqual(mark("新朋友", "你好我是小王", for: 181, at: 4110), .read, "the desktop never got it")
        XCTAssertEqual(mark("甲群", "阿丁: 又一句新的来了", for: 181, at: 4110), .clear, "a busy group: the desktop has had some of it since")
        XCTAssertEqual(mark("甲群", "阿丁: 又一句新的来了", for: 60, at: 4110), .wait)
        XCTAssertEqual(mark("乙", "还有一件事要说", for: 5, at: 4170), .read, "the server silent for a minute")
        XCTAssertTrue(WatchSettings.takeReadElsewhere(0, at: 4200, in: d))
        XCTAssertEqual(mark("乙", "明天下午三点见", for: 30, at: 4210), .clear, "marked before 小藍 took over")
        XCTAssertEqual(mark("乙", "明天下午三点见", for: 5, at: 4210), .read, "said again after it")
        XCTAssertEqual(mark("乙", "还有一件事要说", for: 30, at: 4210), .read)
    }

    func testHowFarTheDesktopHasReadIsAskedOnlyWhenNeeded() async throws {
        let d = try store("build266-sync"), tmp = FileManager.default.temporaryDirectory
        let sync = CloudSyncRunner(support: tmp, documents: tmp, frames: tmp, logFile: tmp.appendingPathComponent("t.log"), build: "266", defaults: d)
        var asked: [String] = [], code = 200, clock = 5000.0
        sync.log = { _ in }; sync.now = { clock }; sync.device = { "" }
        sync.send = { method, path, _ in
            asked.append("\(method) \(path)")
            return (code, Data(#"{"items":[{"chat_name":"甲群","lines":["新的一句话"],"at":4990}]}"#.utf8))
        }
        func hear(_ reply: [String: Any]) async { sync.heard(reply); try? await Task.sleep(nanoseconds: 50_000_000) }
        await hear([:]); await hear(["wechat_read_elsewhere_s": 60])
        XCTAssertTrue(WatchSettings.readElsewhere(at: 5030, in: d)); XCTAssertEqual(asked, [])
        sync.coveredWanted = true; await hear(["wechat_read_elsewhere_s": 60])
        XCTAssertEqual(asked, ["GET /api/v1/chats/covered"]); XCTAssertTrue(WatchSettings.covered("甲群", preview: "阿丁: 新的一句话", in: d))
        sync.coveredWanted = true; clock = 5010; await hear(["wechat_read_elsewhere_s": 60]); XCTAssertEqual(asked.count, 1, "15 s apart")
        clock = 5016; await hear(["wechat_read_elsewhere_s": 60]); XCTAssertEqual(asked.count, 2)
        code = 503; sync.coveredWanted = true; clock = 5040; await hear(["wechat_read_elsewhere_s": 60])
        XCTAssertTrue(WatchSettings.covered("甲群", preview: "阿丁: 新的一句话", in: d), "one answer missed: what is known is kept")
        clock = 5050; await hear([:]); XCTAssertEqual(asked.count, 4, "taking over")
        XCTAssertFalse(WatchSettings.covered("甲群", preview: "阿丁: 新的一句话", in: d), "not known at the take-over: every marked chat is read")
        clock = 5055; await hear([:]); XCTAssertEqual(asked.count, 4)
    }
}
