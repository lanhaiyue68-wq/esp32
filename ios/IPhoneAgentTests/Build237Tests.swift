import XCTest
@testable import IPhoneAgent

/// A kernel that answers the daily round like lan-kernel's intake.py does.
@MainActor private final class FakeKernel {
    var requests: [(method: String, path: String, body: [String: Any]?)] = []
    var offer = 0
    var pack: [String: String] = [:]
    var down: Set<String> = []   // path endings that fail
    func send(_ method: String, _ path: String, _ body: [String: Any]?) async throws -> (Int, Data) {
        requests.append((method, path, body))
        if down.contains(where: { path.hasSuffix($0) }) { return (500, Data()) }
        var reply: [String: Any] = ["ok": true]
        if path.hasSuffix("/learning") {
            reply["kept"] = (body?["stores_raw"] as? [String: String] ?? [:]).mapValues { _ in 1 }
            reply["offer"] = offer
        } else if path.contains("/learning/pack") {
            reply = ["ok": true, "revision": "rev1", "count": offer, "stores_raw": pack]
        } else if path.hasSuffix("/kernel/registry") {
            reply = ["version": "2026.12.08.1+abcd1234", "commands": [["id": "registry.show"]]]
        }
        return (200, try JSONSerialization.data(withJSONObject: reply))
    }
    func paths(_ method: String) -> [String] { requests.filter { $0.method == method }.map(\.path) }
}

/// 237: what the devices learned goes back to the kernel every day and comes back to a device that lacks it; 小藍's
/// message bridge carries the device's key (owner 12-08: 「就沒有往服務器里面回傳的嗎？比如說我們每天學習的資料」).
@MainActor final class Build237Tests: XCTestCase {
    private func folder() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sync-" + UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    private func lesson(_ id: String, _ updated: Int, _ text: String = "x") -> String {
        #"{"id":"\#(id)","task":"t","text":"\#(text)","general":false,"updated":\#(updated)}"#
    }
    private func list(_ items: String...) -> Data { Data(("[" + items.joined(separator: ",") + "]").utf8) }
    private func lessons(_ data: Data) -> [LessonBook.Lesson] { (try? JSONDecoder().decode([LessonBook.Lesson].self, from: data)) ?? [] }

    // MARK: the merge

    func testAMergeAddsWhatIsMissingAndTakesWhatIsNewer() throws {
        let mine = list(lesson("L1", 100, "old"), lesson("L2", 300))
        let theirs = list(lesson("L1", 200, "new"), lesson("L3", 50), lesson("L2", 250, "older than mine"))
        let m = try XCTUnwrap(CloudSync.merge(file: "lessons-v1.json", mine: mine, theirs: theirs))
        XCTAssertEqual(m.added, 1)
        XCTAssertEqual(m.replaced, 1)
        let out = lessons(m.data)
        XCTAssertEqual(out.map(\.id), ["L2", "L1", "L3"])  // newest first
        XCTAssertEqual(out.first { $0.id == "L1" }?.text, "new")
        XCTAssertEqual(out.first { $0.id == "L2" }?.text, "x")  // mine was newer: kept
    }

    func testNothingNewIsNoMerge() {
        let mine = list(lesson("L1", 100), lesson("L2", 300))
        XCTAssertNil(CloudSync.merge(file: "lessons-v1.json", mine: mine, theirs: list(lesson("L1", 100), lesson("L2", 10))))
    }

    func testWhatCannotBeReadIsNeverReplaced() {
        let theirs = list(lesson("L1", 100))
        XCTAssertNil(CloudSync.merge(file: "lessons-v1.json", mine: Data("not json".utf8), theirs: theirs))
        XCTAssertNil(CloudSync.merge(file: "lessons-v1.json", mine: nil, theirs: Data(#"[{"id":"L1"}]"#.utf8)))  // not a lesson
        XCTAssertNil(CloudSync.merge(file: "something-else.json", mine: nil, theirs: theirs))
        XCTAssertEqual(CloudSync.merge(file: "lessons-v1.json", mine: nil, theirs: theirs)?.added, 1)  // a store not there yet
    }

    func testARecipeIsKnownByItsTask() throws {
        let mine = Data(#"[{"task":"发朋友圈","lines":["a"],"updated":10}]"#.utf8)
        let theirs = Data(#"[{"task":"发朋友圈","lines":["a","b"],"updated":20},{"task":"订闹钟","lines":["c"],"updated":5}]"#.utf8)
        let m = try XCTUnwrap(CloudSync.merge(file: "recipes-v2.json", mine: mine, theirs: theirs))
        let out = try JSONDecoder().decode([RouteBook.Recipe].self, from: m.data)
        XCTAssertEqual(out.map(\.task), ["发朋友圈", "订闹钟"])
        XCTAssertEqual(out[0].lines, ["a", "b"])
    }

    /// The experience store's 64-bit hashes come through a merge digit for digit (a general JSON reader would not
    /// keep them; the stores travel as text and are merged as their own types).
    func testBigNumbersSurviveAMerge() throws {
        func entry(_ id: String, _ goal: String, _ updated: Int) -> String {
            #"{"id":"\#(id)","goal":\#(goal),"tokens":[18446744073709551615,9223372036854775809],"scene":[1,2],"aspect":0.75,"#
                + #""action":{"kind":"tap","values":[10,20]},"verdict":"unconfirmed","observations":1,"updated":\#(updated)}"#
        }
        let mine = list(entry("E1", "18446744073709551615", 100))
        let theirs = list(entry("E2", "9223372036854775809", 200))
        let m = try XCTUnwrap(CloudSync.merge(file: "experience-v1.json", mine: mine, theirs: theirs))
        let out = try JSONDecoder().decode([ExperienceStore.Entry].self, from: m.data)
        XCTAssertEqual(out.map(\.id), ["E2", "E1"])
        XCTAssertEqual(out[1].goal, UInt64.max)
        XCTAssertEqual(out[0].goal, 9_223_372_036_854_775_809)
        XCTAssertEqual(out[0].tokens, [UInt64.max, 9_223_372_036_854_775_809])
    }

    // MARK: the inbox at launch

    func testTheInboxGoesIntoTheStoresAtLaunch() throws {
        let support = folder()
        let store = support.appendingPathComponent("lessons-v1.json")
        try list(lesson("L1", 100, "old"), lesson("L2", 300)).write(to: store)
        XCTAssertTrue(CloudSync.stage(["lessons-v1.json": String(decoding: list(lesson("L1", 200, "new"), lesson("L9", 50)), as: UTF8.self),
                                       "recipes-v2.json": #"[{"task":"订闹钟","lines":["c"],"updated":5}]"#,
                                       "not-a-store.json": "[]"], support: support))
        var said: [String] = []
        let done = CloudSync.applyInbox(support: support, log: { said.append($0) })
        XCTAssertEqual(done["lessons-v1.json"]?.added, 1)
        XCTAssertEqual(done["lessons-v1.json"]?.replaced, 1)
        XCTAssertEqual(done["recipes-v2.json"]?.added, 1)
        XCTAssertEqual(lessons(try Data(contentsOf: store)).map(\.id), ["L2", "L1", "L9"])
        // the file the merge replaced is kept; the inbox is emptied; a store that was not there is made
        let box = support.appendingPathComponent(CloudSync.inbox)
        XCTAssertEqual(lessons(try Data(contentsOf: box.appendingPathComponent("before-merge/lessons-v1.json"))).count, 2)
        XCTAssertFalse(FileManager.default.fileExists(atPath: box.appendingPathComponent("lessons-v1.json").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: box.appendingPathComponent("not-a-store.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent("recipes-v2.json").path))
        XCTAssertEqual(said.count, 2)
        XCTAssertEqual(lessons(try Data(contentsOf: store)).first { $0.id == "L1" }?.text, "new")
        XCTAssertTrue(CloudSync.applyInbox(support: support, log: { _ in }).isEmpty)  // nothing waits: nothing done
    }

    func testAPackOfAnotherKindIsSetAsideAndTheStoreIsUntouched() throws {
        let support = folder()
        let store = support.appendingPathComponent("lessons-v1.json")
        let before = list(lesson("L1", 100))
        try before.write(to: store)
        XCTAssertTrue(CloudSync.stage(["lessons-v1.json": #"[{"id":"L5","shape":"from a build whose lessons differ"}]"#], support: support))
        XCTAssertTrue(CloudSync.applyInbox(support: support, log: { _ in }).isEmpty)
        XCTAssertEqual(try Data(contentsOf: store), before)
        let box = support.appendingPathComponent(CloudSync.inbox)
        XCTAssertTrue(FileManager.default.fileExists(atPath: box.appendingPathComponent("lessons-v1.json.rejected").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: box.appendingPathComponent("lessons-v1.json").path))
    }

    func testAStoreThatCannotBeReadKeepsThePackWaiting() throws {
        let support = folder()
        let store = support.appendingPathComponent("lessons-v1.json")
        try Data("half a file".utf8).write(to: store)
        XCTAssertTrue(CloudSync.stage(["lessons-v1.json": String(decoding: list(lesson("L1", 100)), as: UTF8.self)], support: support))
        XCTAssertTrue(CloudSync.applyInbox(support: support, log: { _ in }).isEmpty)
        XCTAssertEqual(try Data(contentsOf: store), Data("half a file".utf8))
        XCTAssertTrue(FileManager.default.fileExists(atPath: support.appendingPathComponent(CloudSync.inbox).appendingPathComponent("lessons-v1.json").path))
    }

    func testNothingNewerInThePackJustEmptiesTheInbox() throws {
        let support = folder()
        let store = support.appendingPathComponent("lessons-v1.json")
        let before = list(lesson("L1", 100))
        try before.write(to: store)
        XCTAssertTrue(CloudSync.stage(["lessons-v1.json": String(decoding: list(lesson("L1", 50)), as: UTF8.self)], support: support))
        XCTAssertTrue(CloudSync.applyInbox(support: support, log: { _ in }).isEmpty)
        XCTAssertEqual(try Data(contentsOf: store), before)
        XCTAssertFalse(FileManager.default.fileExists(atPath: support.appendingPathComponent(CloudSync.inbox).appendingPathComponent("lessons-v1.json").path))
    }

    // MARK: what goes up

    func testTheStoresGoUpAsTheTextOnDisk() throws {
        let support = folder()
        let text = String(decoding: list(lesson("L1", 100)), as: UTF8.self)
        try Data(text.utf8).write(to: support.appendingPathComponent("lessons-v1.json"))
        let body = CloudSync.learningBody(support: support, build: "237")
        let raw = try XCTUnwrap(body["stores_raw"] as? [String: String])
        XCTAssertEqual(raw["lessons-v1.json"], text)
        XCTAssertEqual(raw["routes-v1.json"], "[]")  // not there yet
        XCTAssertEqual(raw.count, 6)
        XCTAssertEqual(body["app_build"] as? String, "237")
        XCTAssertEqual(body["family"] as? String, CloudSync.family)
        // the install's name is made once and kept beside the stores
        let install = try XCTUnwrap(body["install"] as? String)
        XCTAssertFalse(install.isEmpty)
        XCTAssertEqual(CloudSync.installID(support: support), install)
        XCTAssertNotEqual(CloudSync.installID(support: folder()), install)
    }

    func testThePicturesNotSentYetNewestFirst() throws {
        let frames = folder()
        for name in ["100-a.jpg", "300-c.jpg", "200-b.jpg", "notes.txt"] { try Data([0xFF, 0xD8]).write(to: frames.appendingPathComponent(name)) }
        XCTAssertEqual(CloudSync.framesToSend(folder: frames, sent: ["300-c.jpg"], limit: 5).map(\.lastPathComponent), ["200-b.jpg", "100-a.jpg"])
        XCTAssertEqual(CloudSync.framesToSend(folder: frames, sent: [], limit: 1).map(\.lastPathComponent), ["300-c.jpg"])
        XCTAssertTrue(CloudSync.framesToSend(folder: folder().appendingPathComponent("none"), sent: [], limit: 5).isEmpty)
    }

    func testTheEndOfTheLog() throws {
        let file = folder().appendingPathComponent("debug.log")
        try Data("0123456789".utf8).write(to: file)
        XCTAssertEqual(CloudSync.logTail(file, limit: 4), "6789")
        XCTAssertEqual(CloudSync.logTail(file), "0123456789")
        XCTAssertNil(CloudSync.logTail(file.appendingPathExtension("none")))
    }

    // MARK: the daily round

    private func runner(_ kernel: FakeKernel, support: URL, clock: @escaping () -> Double) -> (CloudSyncRunner, UserDefaults) {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let docs = folder()
        let frames = folder()
        let log = docs.appendingPathComponent("debug.log")
        try? Data("a line\n".utf8).write(to: log)
        try? Data([0xFF, 0xD8, 0x01]).write(to: frames.appendingPathComponent("100-fail.jpg"))
        let r = CloudSyncRunner(support: support, documents: docs, frames: frames, logFile: log, build: "237", defaults: defaults)
        r.send = { try await kernel.send($0, $1, $2) }
        r.device = { "ipad_xiaolan_01" }
        r.now = clock
        r.log = { _ in }
        return (r, defaults)
    }
    private let collect: [String: Any] = ["learning": true, "logs": true, "frames": true, "every_h": 24, "frames_per_day": 10]
    private var ask: [String: Any] { ["collect": collect] }

    func testARoundSendsWhatTheKernelAsksForOnceADay() async throws {
        let kernel = FakeKernel()
        let support = folder()
        try list(lesson("L1", 100)).write(to: support.appendingPathComponent("lessons-v1.json"))
        var t = 1_000_000.0
        let (r, defaults) = runner(kernel, support: support, clock: { t })
        await r.round(collect)
        XCTAssertEqual(kernel.paths("POST"), ["/api/v1/devices/ipad_xiaolan_01/learning", "/api/v1/devices/ipad_xiaolan_01/logs",
                                              "/api/v1/devices/ipad_xiaolan_01/frames"])
        XCTAssertTrue(kernel.paths("GET").isEmpty)  // nothing offered: no pack asked for
        XCTAssertEqual(kernel.requests[1].body?["log"] as? String, "a line\n")
        XCTAssertEqual(kernel.requests[2].body?["name"] as? String, "100-fail.jpg")
        XCTAssertEqual(defaults.double(forKey: CloudSync.atKey), 1_000_000)
        XCTAssertTrue(defaults.string(forKey: CloudSync.noteKey)?.contains("失败画面 1 张") == true)
        // the same day: not due; a day later: due, and the picture that went is not sent twice
        kernel.requests = []
        t += 3600 * 5
        r.heard(ask)
        await Task.yield()
        XCTAssertTrue(kernel.requests.isEmpty)
        t += 3600 * 20
        await r.round(collect)
        XCTAssertEqual(kernel.paths("POST"), ["/api/v1/devices/ipad_xiaolan_01/learning", "/api/v1/devices/ipad_xiaolan_01/logs"])
    }

    func testAServerThatDoesNotAskGetsNothing() async {
        let kernel = FakeKernel()
        let (r, _) = runner(kernel, support: folder(), clock: { 1_000_000 })
        r.heard([:])
        let no: [String: Any] = ["learning": false, "logs": false, "frames": false]
        r.heard(["collect": no])
        let idle: [String: Any] = ["task": NSNull(), "cancel": [String]()]
        r.heard(idle)
        for _ in 0..<5 { await Task.yield() }
        XCTAssertTrue(kernel.requests.isEmpty)
        await r.round(["learning": false])
        XCTAssertTrue(kernel.requests.isEmpty)
    }

    func testAnOfferedPackWaitsInTheInboxAndIsAcknowledged() async throws {
        let kernel = FakeKernel()
        kernel.offer = 2
        kernel.pack = ["lessons-v1.json": String(decoding: list(lesson("L7", 100), lesson("L8", 90)), as: UTF8.self)]
        let support = folder()
        let (r, _) = runner(kernel, support: support, clock: { 1_000_000 })
        await r.round(["learning": true])
        let install = CloudSync.installID(support: support)
        XCTAssertEqual(kernel.paths("GET"), ["/api/v1/devices/ipad_xiaolan_01/learning/pack?install=\(install)"])
        let ack = try XCTUnwrap(kernel.requests.last)
        XCTAssertTrue(ack.path.hasSuffix("/learning/ack"))
        XCTAssertEqual(ack.body?["revision"] as? String, "rev1")
        XCTAssertEqual(ack.body?["install"] as? String, install)
        // at the next launch it is in the store
        XCTAssertEqual(CloudSync.applyInbox(support: support, log: { _ in })["lessons-v1.json"]?.added, 2)
        XCTAssertEqual(lessons(try Data(contentsOf: support.appendingPathComponent("lessons-v1.json"))).map(\.id), ["L7", "L8"])
    }

    func testARoundThatFailsIsTriedAgainAfterAnHourNotBefore() async {
        let kernel = FakeKernel()
        kernel.down = ["/learning"]
        var t = 1_000_000.0
        let (r, defaults) = runner(kernel, support: folder(), clock: { t })
        await r.round(collect)
        XCTAssertEqual(kernel.requests.count, 1)             // the stores did not go: the rest waits too
        XCTAssertEqual(defaults.double(forKey: CloudSync.atKey), 0)
        kernel.requests = []
        t += 600
        r.heard(ask)
        for _ in 0..<5 { await Task.yield() }
        XCTAssertTrue(kernel.requests.isEmpty)               // within the hour
    }

    func testTheCommandListIsFetchedWhenItsVersionChangesAndReportedInTheHeartbeat() async throws {
        let kernel = FakeKernel()
        let support = folder()
        let (r, defaults) = runner(kernel, support: support, clock: { 1_000_000 })
        await r.takeList("2026.12.08.1+abcd1234")
        XCTAssertEqual(kernel.paths("GET"), ["/api/v1/kernel/registry"])
        XCTAssertEqual(defaults.string(forKey: CloudSync.registryKey), "2026.12.08.1+abcd1234")
        XCTAssertTrue(FileManager.default.fileExists(atPath: r.documents.appendingPathComponent("command-registry.json").path))
        // the same version again: nothing to fetch
        kernel.requests = []
        r.heard(["registry_version": "2026.12.08.1+abcd1234"])
        for _ in 0..<5 { await Task.yield() }
        XCTAssertTrue(kernel.requests.isEmpty)
        // the bridge says which version it has, and hands an idle heartbeat's answer on
        var beats: [[String: Any]] = []
        var handed: [[String: Any]] = []
        let b = CloudBridge(defaults: defaults)
        let answer: [String: Any] = ["task": NSNull(), "cancel": [String](), "registry_version": "v2"]
        b.send = { _, _, body in
            beats.append(body ?? [:])
            return (200, try JSONSerialization.data(withJSONObject: answer))
        }
        b.server = "https://example.test/duet"
        b.device = "ipad_xiaolan_01"
        b.token = "test-token"
        b.enabled = true
        b.afterBeat = { handed.append($0) }
        await b.tick()
        XCTAssertEqual(beats.first?["registry_version"] as? String, "2026.12.08.1+abcd1234")
        XCTAssertEqual(handed.first?["registry_version"] as? String, "v2")
    }

    // MARK: 小藍's message bridge says who it is

    func testTheKeyGoesOnlyToThePairedServersHost() throws {
        func value(_ url: String, key: String = "k1", server: String = "https://aipiaoke.example/duet") -> String? {
            ChatToolLink.bearer(for: URL(string: url)!, key: key, pairedServer: server)
        }
        XCTAssertEqual(value("wss://aipiaoke.example/duet/zwt/webserver/wechat/abc"), "Bearer k1")
        XCTAssertEqual(value("https://aipiaoke.example/duet/zwt/qa?robotId=abc"), "Bearer k1")
        XCTAssertEqual(value("https://AIPIAOKE.example/duet/qiwei/robot/robotInfo/get?robotId=abc"), "Bearer k1")
        XCTAssertNil(value("https://chattool.elsewhere.example/zwt/qa"))          // another host never sees the key
        XCTAssertNil(value("ws://192.168.31.85:8881/webserver/wechat/abc"))       // ChatTool on a computer
        XCTAssertNil(value("https://aipiaoke.example.evil.test/zwt/qa"))
        XCTAssertNil(value("https://aipiaoke.example/duet/zwt/qa", key: ""))      // not paired yet
        XCTAssertNil(value("https://aipiaoke.example/duet/zwt/qa", server: ""))
        XCTAssertEqual(value("https://aipiaoke.example/duet/zwt/qa", server: "aipiaoke.example/duet"), "Bearer k1")
    }
}
