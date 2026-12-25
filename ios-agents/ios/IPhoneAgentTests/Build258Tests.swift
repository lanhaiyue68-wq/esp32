import XCTest
@testable import IPhoneAgent

@MainActor final class Build258Tests: XCTestCase {
    private let row = "阿青、阿白、阿紅…"
    private let source = WatchReport.Line(sender: "阿白", text: "請幫我核對這趟行程", mine: false)

    func testUnnamedGroupsRequireOriginalMessageAndCount() throws {
        let route = try XCTUnwrap(GroupRoute.make(title: "群聊（5）", list: row, lines: [source], previous: []))
        XCTAssertTrue(route.matches(title: "群聊(5)", lines: [source]))
        XCTAssertFalse(route.matches(title: "群聊(6)", lines: [source]))
        XCTAssertFalse(route.matches(title: "另一個群(5)", lines: [source]))
        XCTAssertFalse(route.matches(title: "群聊(5)", lines: [.init(sender: "不同的人", text: source.text, mine: false)]))
        XCTAssertFalse(route.matches(title: "群聊(5)", lines: [.init(sender: source.sender, text: source.text, mine: true)]))
        XCTAssertEqual(GroupRoute.decode(route.encoded), route)
        XCTAssertFalse(route.encoded.contains(source.text))
    }

    func testAmbiguousOrWeakEvidenceCannotSelectAChat() throws {
        let a = try XCTUnwrap(GroupRoute.make(title: "群聊(5)", list: row, lines: [source], previous: []))
        XCTAssertNil(GroupRoute.make(title: "群聊(5)", list: "群聊", lines: [source], previous: []))
        XCTAssertNil(GroupRoute.make(title: "群聊(5)", list: row, lines: [.init(sender: "甲", text: "好", mine: false)], previous: []))
        XCTAssertNil(GroupRoute.make(title: "群聊(5)", list: nil, lines: [source], previous: []))
        let b = try XCTUnwrap(GroupRoute.make(title: "群聊(5)", list: row, lines: [source], previous: []))
        XCTAssertNotEqual(a.conversationKey, b.conversationKey)
        XCTAssertNil(GroupRoute.make(title: "群聊(5)", list: row, lines: [source], previous: [a,b]))
        let c = try XCTUnwrap(GroupRoute.make(title: "群聊(5)", list: nil, lines: [source], previous: [a]))
        XCTAssertEqual(a.conversationKey, c.conversationKey)
        XCTAssertFalse(a.unique(in: [row, row]))
        XCTAssertTrue(a.unique(in: ["其他群", row]))
    }

    func testRouteRoundTripAndHeartbeatIdentity() throws {
        let a = try XCTUnwrap(GroupRoute.make(title: "群聊（5）", list: row, lines: [source], previous: []))
        var m = ReadMessage(chat: "群聊", group: true, sender: source.sender, text: source.text)
        m.groupRoute = a
        let q = ChatToolLink.qaBody(m)
        XCTAssertEqual(q["groupName"] as? String, "群聊")
        XCTAssertEqual(GroupRoute.decode(q["groupRoute"] as? String ?? ""), a)
        let item: [String: Any] = ["type": 203, "titleList": ["群聊"], "receivedContent": "收到", "groupRoute": a.encoded, "deliveryId": "part-1"]
        let data = try JSONSerialization.data(withJSONObject: ["messageId":"ws", "list":[item]] as [String:Any])
        let packet = ChatToolLink.incoming(String(decoding: data, as: UTF8.self))
        guard case .send(let command)? = packet.orders.first else { return XCTFail("missing command") }
        XCTAssertEqual(command.groupRoute, a)
        XCTAssertEqual(command.deliveryId, "part-1")
    }

    func testNoReplayAfterAmbiguousOrCompletedSend() {
        let key = UUID().uuidString
        let defaults = UserDefaults(suiteName: key)!
        defer { defaults.removePersistentDomain(forName: key) }
        let ledger = RelayLedger(store: defaults)
        XCTAssertEqual(ledger.begin("part"), .send)
        XCTAssertEqual(RelayLedger(store: defaults).begin("part"), .unknown)
        ledger.finish("part", sent: false, typed: false)
        XCTAssertEqual(ledger.begin("part"), .send)
        ledger.finish("part", sent: true, typed: true)
        XCTAssertEqual(RelayLedger(store: defaults).begin("part"), .confirmed)
        XCTAssertEqual(ledger.begin("other"), .send)
        ledger.finish("other", sent: false, typed: true)
        XCTAssertEqual(ledger.begin("other"), .unknown)
    }
}
