import XCTest
@testable import IPhoneAgent

@MainActor private final class KindCloud {
    var requests: [(path: String, body: [String: Any]?)] = []
    var nextTask: [String: Any]?
    func send(_ method: String, _ path: String, _ body: [String: Any]?) async throws -> (Int, Data) {
        requests.append((path, body))
        var reply: [String: Any] = [:]
        if path.hasSuffix("/heartbeat"), let nextTask { reply["task"] = nextTask }
        return (200, try JSONSerialization.data(withJSONObject: reply))
    }
    var events: [[String: Any]] { requests.filter { $0.path.hasSuffix("/events") }.compactMap(\.body) }
    var beats: [[String: Any]] { requests.filter { $0.path.hasSuffix("/heartbeat") }.compactMap(\.body) }
}

/// 229 (user 12-04: 大藍＋小藍 together through a gateway): a task's kind and plain input; a device says the kinds it
/// takes and gives back one it does not; 小藍's status and settings need no screen.
@MainActor final class Build229Tests: XCTestCase {
    private func bridge(_ cloud: KindCloud, kinds: [String]) -> CloudBridge {
        let b = CloudBridge(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        b.send = { try await cloud.send($0, $1, $2) }
        (b.server, b.device, b.token, b.enabled, b.startGrace) = ("http://192.168.3.79:8787", "ipad_xiaolan_01", "t", true, 0)
        b.kinds = { kinds }
        return b
    }

    func testAKindAndItsInputAreRead() throws {
        let send = try XCTUnwrap(CloudBridge.task(from: ["task_id": "a", "type": "wechat_send",
                                                         "input": ["app": "wework", "chat": "企微测试群", "text": "你好"]]))
        XCTAssertEqual(send.kind, "wechat_send")
        XCTAssertEqual(send.params, ["app": "wework", "chat": "企微测试群", "text": "你好"])
        XCTAssertEqual(send.instruction, "wechat_send", "no instruction: the kind stands for it")
        let status = try XCTUnwrap(CloudBridge.task(from: ["task_id": "b", "type": "device_status"]))
        XCTAssertEqual(status.kind, "device_status")
        let phone = try XCTUnwrap(CloudBridge.task(from: ["task_id": "c", "input": ["instruction": "打开天气"]]))
        XCTAssertEqual(phone.kind, CloudBridge.phoneTask, "大藍's tasks as before")
        XCTAssertNil(CloudBridge.task(from: ["task_id": "d", "input": [:]]), "an agent's task needs its instruction")
    }

    func testAKindNotTakenGoesBack() async {
        let cloud = KindCloud()
        cloud.nextTask = ["task_id": "t1", "input": ["instruction": "打开天气"]]
        let b = bridge(cloud, kinds: ["device_status", "watch_settings", "wechat_send"])
        b.capabilities = { ["screen_capture": "available", "hid_board": "available", "pointer": "available"] }
        var started = false
        b.start = { _, _ in started = true }
        await b.tick()
        XCTAssertFalse(started)
        XCTAssertEqual(cloud.events.first?["status"] as? String, "retry_pending")
        XCTAssertEqual(cloud.events.first?["error_code"] as? String, "kind_unsupported")
        XCTAssertEqual(cloud.beats.first?["kinds"] as? [String], ["device_status", "watch_settings", "wechat_send"])
    }

    func testStatusNeedsNoScreen() async {
        let cloud = KindCloud()
        cloud.nextTask = ["task_id": "s1", "type": "device_status"]
        let b = bridge(cloud, kinds: ["device_status"])
        b.capabilities = { ["screen_capture": "unavailable", "hid_board": "unavailable", "pointer": "unavailable"] }
        var started: [String] = []
        b.start = { t, _ in started.append(t.kind) }
        await b.tick()
        XCTAssertEqual(started, ["device_status"], "小藍's status goes out with the sharing down too")
        XCTAssertEqual(cloud.events.first?["status"] as? String, "accepted")
    }
}
