import XCTest
@testable import IPhoneAgent

/// 263: the kernel's reply lane (ReplyLane) — what the kernel answers to 小藍's long poll, as server.py's
/// handle_reply_next writes it (12-18).
final class Build263Tests: XCTestCase {
    func testAJobIsReadFromTheKernelsAnswer() throws {
        let data = Data(#"{"job": {"id": "9f1c", "system": "你在替蓝海乐回微信。", "user": "【最新这句】老甲：在吗"}}"#.utf8)
        let job = try XCTUnwrap(ReplyLane.job(from: data))
        XCTAssertEqual(job, ReplyLane.Job(id: "9f1c", system: "你在替蓝海乐回微信。", user: "【最新这句】老甲：在吗"))
    }

    func testNoJobThisTime() {
        XCTAssertNil(ReplyLane.job(from: Data(#"{"job": null}"#.utf8)), "the poll ended with nothing to write")
        XCTAssertNil(ReplyLane.job(from: Data(#"{"error": "unauthorized"}"#.utf8)))
        XCTAssertNil(ReplyLane.job(from: Data("not json".utf8)))
    }

    func testAJobWithNoPageOrNoIdIsNoJob() {
        XCTAssertNil(ReplyLane.job(from: Data(#"{"job": {"id": "9f1c", "system": "s", "user": ""}}"#.utf8)))
        XCTAssertNil(ReplyLane.job(from: Data(#"{"job": {"id": "", "system": "s", "user": "u"}}"#.utf8)))
        XCTAssertNil(ReplyLane.job(from: Data(#"{"job": {"system": "s", "user": "u"}}"#.utf8)))
    }
}
