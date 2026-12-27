import XCTest
import UIKit
@testable import IPhoneAgent

@MainActor final class Build257Tests: XCTestCase {
    private typealias P = CandidatePicker.Piece
    private func piece(_ name: String, _ y: Double, _ x: Double = 0.25) -> P {
        P(text: name, box: CGRect(x: x, y: y, width: 0.13, height: 0.02))
    }

    func testRecipientUsesWholeRowEvenWhenOCRDividesAGroup() {
        let split = [[piece("主人", 0.34)], [piece("交流群", 0.346, 0.47)]]
        XCTAssertNil(XiaoLanMediaFind.pickExactForwardTarget(in: split, ownerChat: "主人"))
        let exact = [piece("主", 0.50), piece("人", 0.50, 0.42)]
        XCTAssertEqual(XiaoLanMediaFind.pickExactForwardTarget(in: split + [exact], ownerChat: "主人")?.box.minY, 0.50)
        XCTAssertNil(XiaoLanMediaFind.pickExactForwardTarget(in: [exact, [piece("主人", 0.60)]], ownerChat: "主人"))
    }

    func testOnlyTheLabelledRecipientCanAuthorizeTheSendButton() {
        let send = [piece("发送", 0.65, 0.59)]
        let label = [piece("发送给：", 0.30)]
        func matches(_ rows: [[P]]) -> Bool {
            XiaoLanMediaFind.confirmSheetMatchesOwner(rows: rows, ownerChat: "主人")
        }
        XCTAssertFalse(matches([label, [piece("主人", 0.39), piece("交流群", 0.39, 0.45)], send]))
        XCTAssertFalse(matches([[piece("发送给：其他人", 0.34)], [piece("主人", 0.46)], send]))
        XCTAssertFalse(matches([[piece("主人", 0.40)], send]))
        XCTAssertFalse(matches([label, [piece("主人", 0.40)]]))
        XCTAssertFalse(matches([label, [piece("主人", 0.40)], send, [piece("发送", 0.72)]]))
        XCTAssertTrue(matches([label, [piece("主人", 0.39)], send]))
        XCTAssertTrue(matches([[piece("發送給：主人", 0.35)], [piece("發送", 0.65)]]))
    }

    func testProgressUsesTotalEvenWhenTheOCRClockIsSplit() {
        let p = [[piece("00:15", 0.60), piece("／", 0.60, 0.46), piece("1：05：00", 0.60, 0.58)]]
        XCTAssertEqual(XiaoLanMediaFind.channelsDuration(p), 3900)
        XCTAssertEqual(XiaoLanMediaFind.channelsDuration([[piece("00:15 / 1:05:00", 0.60)]]), 3900)
        XCTAssertEqual(XiaoLanMediaFind.channelsDuration([[piece("120:00", 0.60)]]), 7200)
    }

    func testRestoringTheActualPadAspectKeepsAValidCalibration() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let original = Pointer(device: FakeDevice(), calibrationFile: file)
        original.screenAspect = { 0.75 }
        original.finishCalibration(x: 0.4, y: 0.3)
        let restored = Pointer(device: FakeDevice(), calibrationFile: file)
        restored.screenAspect = { 0.75 }
        XCTAssertTrue(restored.calibrated)
        XCTAssertFalse(restored.stale)
        restored.screenAspect = { 0.46 }
        XCTAssertTrue(restored.stale)
    }

    func testRetryAfterRelaunchIncludesMaskedImageAndStopsAfterAcknowledgement() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let id = UUID().uuidString
        let job: [String: Any] = ["task_id": id, "input": ["instruction": "test", "want_screenshot": true]]
        var beats = 0
        var delivered: [String] = []
        @MainActor func client() -> CloudBridge {
            let b = CloudBridge(defaults: defaults)
            b.server = "https://example.invalid"
            b.device = "test"
            b.token = "test-token"
            b.enabled = true
            b.hot = { false }
            b.startGrace = 0
            b.capabilities = { ["screen_capture": "available", "hid_board": "available", "pointer": "available", "agent": "idle"] }
            b.lastScreen = { Data([1, 2, 3]) }
            b.mask = { _ in Data([4, 5, 6]) }
            b.outcome = { _ in CloudBridge.Outcome(status: "succeeded", answer: "ok", error: nil, steps: 1) }
            b.send = { _, path, body in
                if path.hasSuffix("/heartbeat") {
                    beats += 1
                    // The cloud may offer the same ID before receiving the queued terminal report.
                    if beats == 1 || beats == 3 {
                        return (200, try JSONSerialization.data(withJSONObject: ["task": job]))
                    }
                }
                if body?["status"] as? String == "succeeded" {
                    delivered.append(body?["screenshot_jpeg_base64"] as? String ?? "missing")
                    if delivered.count == 1 { throw URLError(.networkConnectionLost) }
                }
                return (200, Data("{}".utf8))
            }
            return b
        }
        let first = client()
        await first.tick()
        await first.tick()
        let next = client()
        await next.tick()
        await next.tick()
        XCTAssertEqual(delivered, ["BAUG", "BAUG"])
    }
}
