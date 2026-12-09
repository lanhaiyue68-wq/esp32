import XCTest
import UIKit
@testable import IPhoneAgent

/// 240 on the iPad, 12-09 23:05 首爾 (the night's wave): in WeCom's 企微测试群 a line of 大藍's came in right after 小藍
/// had opened the chat for an order — between 【协二7】 (read) and 【协二8】 (sent a moment later) — and was never
/// reported. The four screens of that half minute (WeCom's window; the other window blacked out), read here as
/// paneRead reads a window, and what XiaoLanBatch makes of each read after the one before: printed for the build's
/// log (DIAG240 …). Nothing is asserted of the reader — the iPad's and the simulator's may differ.
@MainActor final class Diag240Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// The window's lines as paneRead hands them to XiaoLanBatch.pick (its digits and its group names left out).
    private func lines(_ name: String) throws -> [WatchReport.Line] {
        let frame = try fixture(name)
        let crop = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0.4745, y: 0, width: 0.5255, height: 1)))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        let title = XiaoLanPanes.titleLine(rows)
        guard let read = WatchOCR.screen(crop, title: title, rows: rows, banner: false) else {
            print("DIAG240 \(name): not read as a chat (title 「\(title)」, view \(XiaoLanPanes.view(rows)))")
            return []
        }
        var lines = read.lines.map { WatchReport.Line(sender: XiaoLanPanes.listName($0.sender), text: $0.text, mine: $0.mine, y: $0.y) }
        if let px = WatchOCR.Pixels(crop) {
            let bottom = min(px.inputTop(from: 0.3) ?? 0.93, XiaoLanMediaFind.quickBarTop(rows) ?? 1) - 0.005
            let tops = XiaoLanMediaFind.avatarTops(px, bottom: bottom)
            let merged = XiaoLanMediaFind.oneLinePerAvatar(lines, tops: tops)
            print("DIAG240 \(name): title 「\(read.title)」 \(lines.count) line(s), \(merged.count) after one-per-avatar; avatars \(tops.map { String(format: "%.3f", $0) })")
            lines = merged
        }
        return lines
    }

    func testPrintsTheLineThatCameInBetween() throws {
        let names = ["echo240-between-a", "echo240-between-b", "echo240-between-c", "echo240-between-d"]
        var reads: [[WatchReport.Line]] = []
        for n in names {
            let l = try lines(n)
            reads.append(l)
            for x in l.suffix(7) {
                print("DIAG240 \(n) line: \(x.mine ? "me" : "them(\(x.sender))") y \(String(format: "%.3f", x.y ?? -1)) 「\(x.text)」")
            }
        }
        // a: after 【协二7】 was sent and read; b: the chat opened again for the order; c: 【协二8】 sent, 大藍's line
        // over it; d: 【协二9】 sent too
        for (h, w) in [(0, 2), (1, 2), (0, 1), (2, 3), (0, 3)] where !reads[h].isEmpty && !reads[w].isEmpty {
            let history = Array(reads[h].suffix(20))
            let at = XiaoLanBatch.anchor(reads[w], history: history)
            let pick = XiaoLanBatch.pick(reads[w], history: history, opened: .live, justSent: true)
            let new = pick.lines.map { "\($0.mine ? "me" : "them")「\($0.text.prefix(16))」" }
            print("DIAG240 pick \(names[h]) -> \(names[w]): anchor \(at.map { "\($0.index) \($0.sure ? "sure" : "not sure")" } ?? "none") of \(reads[w].count); new \(new) (\(pick.why))")
        }
    }
}
