import UIKit

/// 241, 大藍: a chat floated as a sheet over the page that was open, on the phone.
///
/// A WeChat banner tapped opens its chat as a sheet from a quarter of the screen down (higher with a keyboard up); the
/// page that was open stays above it, dimmed, its own title still in the navigation bar. 大藍 238 over the cloud, 12-09
/// 22:52, 22:55 and 12-10 02:45 Korea: a report typed into such a sheet (企微测试群, the right chat) went for approval
/// with no place at all — the page under it was a file's, its title too wide to be one — was refused three times and
/// 小藍 sent it instead. Made again on the phone 12-10 10:01 (小藍 said a line in 企微测试群, 大藍 in 测试群 clicked the
/// banner): the title read was 「测试群（5人）」, the chat UNDER the sheet. A message typed there goes to the sheet's
/// chat: told as 测试群 it would have been approved for 测试群 and sent into 企微测试群. (小藍 on the iPad had the same
/// on 11-27, XiaoLanPanes.sheetClose; this is the phone's, in screen fractions and for both the light and the dark page.)
///
/// Measured on the phone (592 x 1280, dark, 12-10) and on the 22:55 picture (light): the page above the sheet is dimmed
/// from edge to edge and all the way up (3 against the sheet's 17 dark; about 140 against 237 light); the sheet's top
/// edge is at 0.253 of the screen, 0.134 with a keyboard up; its header's line — the ✕ at 0.074 across, the chat's
/// name in the middle, two marks at 0.82 and 0.925 — is 0.037 under the edge. The ✕ closes it (clicked 10:05), and so
/// does a click on the dimmed page above it (10:15): the page under is as it was. 848 frames of that morning's runs
/// (WeChat's pages and search, App Store, Settings, the Home Screen) have none; the five with a sheet are all told.
enum PhoneSheet {
    /// The screen's two margins, where a chat's page shows nothing but its ground.
    static let margins: [Double] = [0.008, 0.992]
    /// From the sheet's top edge to its header's line.
    static let headerDrop = 0.037
    /// The ✕ on that line, across.
    static let closeX = 0.074

    /// Where a chat's sheet begins, as a fraction of the screen's height (within 0.012 over its edge); nil with none.
    /// A phone held upright only: the iPad's windows are XiaoLanPanes'.
    static func top(_ px: WatchOCR.Pixels) -> Double? {
        guard px.h * 10 >= px.w * 18 else { return nil }
        func lum(_ x: Double, _ y: Double) -> Double { let c = px.rgb(x, y); return Double(c.0 + c.1 + c.2) / 3 }
        func both(_ y: Double) -> [Double] { margins.map { lum($0, y) } }
        var y = 0.11
        while y <= 0.50 {
            let below = both(y + 0.012) + both(y + 0.03)
            let above = both(y - 0.012) + both(y - 0.05) + both(0.06)
            let ground = below.reduce(0, +) / Double(below.count)
            if (below.max() ?? 0) - (below.min() ?? 0) <= 12, above.allSatisfy({ $0 <= 0.75 * ground && ground - $0 >= 10 }) {
                // An edge with a dimmed page over it. A chat's sheet has its header under it: plain between the ✕ and
                // the name, a stroke where the ✕ is and one where the mark at its right end is. Any other edge (a dark
                // picture over a light page) is looked at once and left.
                let line = y + headerDrop
                func stroke(_ x: Double) -> Bool {
                    var dy = -0.012
                    while dy <= 0.0121 {
                        var dx = -0.022
                        while dx <= 0.0221 {
                            if abs(lum(x + dx, line + dy) - ground) >= 60 { return true }
                            dx += 0.004
                        }
                        dy += 0.003
                    }
                    return false
                }
                let plain = [0.13, 0.15, 0.17].allSatisfy { abs(lum($0, line) - ground) <= 10 }
                return plain && stroke(closeX) && stroke(0.925) ? y : nil
            }
            y += 0.0025
        }
        return nil
    }

    /// The chat a sheet on this screen shows, as its header names it (its member count and WeCom's mark taken off).
    /// nil: no sheet here. A sheet whose name is not read gives an inner nil: the page under it is never the place.
    static func title(in frame: Data) -> String?? {
        guard let px = WatchOCR.Pixels(frame), let edge = top(px) else { return nil }
        // a band as tall as the navigation bar's read (WatchReport.navigationTitle(in:))
        let rows = CandidatePicker.rows(in: frame, top: max(0, edge - 0.02), bottom: min(1, edge + 0.2))
        return .some(title(rows: rows, line: edge + headerDrop))
    }

    /// The name on the header's line: what is read between the ✕ and the marks at the right, across the middle.
    static func title(rows: [[CandidatePicker.Piece]], line: Double) -> String? {
        let name = rows.joined()
            .filter { abs(Double($0.box.midY) - line) <= 0.018 && Double($0.box.minX) >= 0.12 && Double($0.box.maxX) <= 0.80 }
            .sorted { $0.box.minX < $1.box.minX }
        guard let left = name.map(\.box.minX).min(), let right = name.map(\.box.maxX).max(),
              abs(Double(left + right) / 2 - 0.5) <= 0.12 else { return nil }
        let text = WatchReport.fullTitle(AgentLoop.withoutBadge(name.map(\.text).joined()))
        return text.isEmpty ? nil : text
    }

    /// For the planner, with a sheet on the screen it is given: which chat it is, and how it is closed.
    static func note(_ title: String?, edge: Double) -> String {
        let x = Int((closeX * 1000).rounded()), y = Int(((edge + headerDrop) * 1000).rounded())
        let name: String = title.map { " “\($0)”" } ?? ""
        let unread: String = title == nil ? ", whose name could not be read" : ""
        var text = "Sheet: a chat\(name) is open as a sheet over the page that was open (WeChat opens a banner's chat so "
        text += "when the banner is tapped). The dimmed title at the very top is the page under it, not this chat. What is "
        text += "typed and sent now goes to the sheet's chat\(unread). If that is the chat the goal names, work in it here. "
        text += "If it is not, or to read back through a chat's messages, close the sheet first with the ✕ at its top left "
        text += "(\(x), \(y)); the page under it is then as it was."
        return text
    }
}
