import XCTest
@testable import IPhoneAgent

@MainActor final class Build280Tests: XCTestCase {
    func testStopKeepsOtherMessagesAndReportsOnce() throws {
        let link = ChatToolLink()
        let id = UUID().uuidString, other = UUID().uuidString
        var replies: [String] = []
        link.localFinished = { _, ok, why in
            XCTAssertFalse(ok)
            replies.append(why)
        }
        for key in [id, other] {
            let msg: [String: Any] = ["type": 203, "titleList": ["Test"], "receivedContent": "Hello", "deliveryId": key]
            XCTAssertNil(link.enqueueLocal(msg))
        }
        let control = try JSONSerialization.data(withJSONObject: ["stopDelivery": id])
        link.accept(String(decoding: control, as: UTF8.self))
        link.stopDelivery(id)
        XCTAssertEqual(replies, ["已按原单停止，未发送"])
        XCTAssertEqual(link.pending.map { $0.deliveryId }, [other])
        XCTAssertTrue(link.isStopped(id))
        XCTAssertFalse(link.isStopped(other))
        XCTAssertFalse(link.isStopped(""))
    }

    func testNoFalseAckWhenAlreadyTakenAndNoRetry() throws {
        let link = ChatToolLink()
        let id = UUID().uuidString
        var replies: [String] = []
        link.localFinished = { _, _, why in replies.append(why) }
        let msg: [String: Any] = ["type": 203, "titleList": ["Test"], "receivedContent": "Hello", "deliveryId": id]
        XCTAssertNil(link.enqueueLocal(msg))
        let command = try XCTUnwrap(link.nextCommand())
        link.stopDelivery(id)
        XCTAssertTrue(replies.isEmpty)
        XCTAssertTrue(link.isStopped(id))
        link.retry(command)
        XCTAssertTrue(link.pending.isEmpty)
        XCTAssertEqual(replies, ["已按原单停止，未发送"])
    }

    func testLateStopCannotChangeAReceipt() {
        let id = UUID().uuidString
        let ledger = RelayLedger.shared
        let link = ChatToolLink()
        XCTAssertEqual(ledger.begin(id), .send)
        ledger.finish(id, sent: true, typed: true)
        link.stopDelivery(id)
        XCTAssertEqual(ledger.begin(id), .confirmed)
    }
}
