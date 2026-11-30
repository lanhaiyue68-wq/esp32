import XCTest
import UIKit
@testable import IPhoneAgent

/// 212: the screens Echo 211 kept or was recorded on when it misjudged (11-30, the iPad): a file's ＋ clicked on a file
/// card, a recall told 「结果不明」 with its line under the pointer, WeCom's chat backed out of after a PDF's 关闭.
@MainActor final class Build212Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// The screen kept with 「输入栏的＋没点开」 (07:39): WeChat's window measured only down to 0.824 (小藍's keyboard on its
    /// way up) leaves the input bar, at 0.826–0.862, out of its picture — whatever 「field」 is found there is a white
    /// file card up in the chat, never taken (0.6 of the window or lower is the bar's part); the window whole, its bar.
    func testAFileCardIsNoFieldWhenTheWindowIsMeasuredShort() throws {
        let frame = try fixture("echo211-plus-cut")
        let short = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0.002, y: 0, width: 0.485, height: 0.824)))
        let found = XiaoLanPanes.inputField(try XCTUnwrap(WatchOCR.Pixels(short)))
        XCTAssertTrue(found.map { Double($0.y) < 0.6 } ?? true, "no input bar in this picture: \(String(describing: found))")
        let whole = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0.002, y: 0, width: 0.485, height: 0.863)))
        let bar = try XCTUnwrap(XiaoLanPanes.inputField(try XCTUnwrap(WatchOCR.Pixels(whole))))
        XCTAssertGreaterThan(Double(bar.y), 0.9, "the bar at the window's foot")
    }

    /// What this reader makes of the other two screens, printed for the build's log (ECHO212 …); nothing is asserted of
    /// the reader itself — the iPad's and the simulator's may differ.
    func testPrintsWhatTheKeptScreensReadAs() throws {
        // WeCom's chat 1.5 s after a PDF's 关闭 (08:15:26), not taken for 蓝海乐's chat by the look before the back
        let after = try fixture("echo211-wecom-after-close")
        let wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(after)))
        print("ECHO212 wecom-after-close windows \(wins.map { String(format: "%.3f-%.3f h %.3f", Double($0.minX), Double($0.maxX), Double($0.height)) })")
        if wins.count == 2, let crop = XiaoLanPanes.crop(after, wins[1]) {
            let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
            let top = rows.joined().filter { $0.box.midY < 0.14 }
                .map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
            print("ECHO212 wecom-after-close view \(XiaoLanPanes.view(rows)) title 「\(XiaoLanPanes.titleLine(rows))」 top \(top)")
            let band = CandidatePicker.rows(in: crop, top: 0, bottom: 0.22)
            print("ECHO212 wecom-after-close top band title 「\(XiaoLanPanes.titleLine(band))」")
        }
        // WeChat's chat, the recall done and the pointer on its line's middle (07:29:44)
        let recall = try fixture("echo211-recall-pointer")
        if let crop = XiaoLanPanes.crop(recall, CGRect(x: 0.002, y: 0, width: 0.485, height: 0.863)) {
            let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
            let low = rows.joined().filter { (0.80...0.92).contains(Double($0.box.midY)) }.map { "「\($0.text)」" }
            print("ECHO212 recall-pointer counted \(XiaoLanGroups.recalledCount(rows)) of \(low)")
        }
    }
}
