import XCTest
import UIKit
@testable import IPhoneAgent

/// 213: what 212 on the iPad showed with the owner away (11-30): a picture that is no copy of an older one was never
/// found in the album — its last row, where the newest photos are, was not looked at.
@MainActor final class Build213Tests: XCTestCase {
    private func fixture(_ name: String) throws -> URL {
        try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
    }

    /// The two albums as they were on the iPad (each app's window, 14:59 and 15:08), the striped jpg just saved: in
    /// WeChat's its last photo — row 8, the third cell; in WeCom's twice — row 7's third and, the newest, row 8's second.
    func testTheAlbumsLastRowIsLookedAt() async throws {
        let photo = try fixture("echo212-photo")
        let saved = await XiaoLanMedia.photoLook(photo, video: false)
        let want = try XCTUnwrap(saved)
        let header = 0.0626
        func like(_ name: String) throws -> (rows: [Double], near: [Int], old: [Int], gaps: [Int]) {
            let px = try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: fixture(name))))
            let rows = try XCTUnwrap(XiaoLanMediaFind.albumRows(px, header: header), "no grid told on \(name)")
            let cells = XiaoLanMediaFind.albumCells(px, header: header)
            let looks = cells.map { XiaoLanMediaFind.squareLook(px, in: $0) }
            let gaps = looks.map { XiaoLanMediaFind.lookGap($0, want) }
            let near = cells.indices.filter { gaps[$0] <= XiaoLanMediaFind.lookSame && !XiaoLanMediaFind.emptyCell(looks[$0]) }
            // 212's cells: rows a quarter of the width tall from the title down, those ending by 0.9
            let before = XiaoLanMediaFind.albumCells(header: header, aspect: Double(px.w) / Double(px.h))
            let old = before.indices.filter { XiaoLanMediaFind.lookGap(XiaoLanMediaFind.squareLook(px, in: before[$0]), want) <= XiaoLanMediaFind.lookSame }
            return (rows.tops, near, old, gaps.map { Int($0) })
        }
        let wechat = try like("echo212-album-wechat")
        XCTAssertEqual(wechat.rows.count, 8, "\(wechat.rows)")
        XCTAssertEqual(wechat.rows.last ?? 0, 0.850, accuracy: 0.008, "the last row, the newest photos")
        XCTAssertEqual(wechat.near, [30], "row 8, the third cell: gaps \(wechat.gaps)")
        XCTAssertTrue(wechat.old.isEmpty, "212 found none like it: 「相册里没找到刚存的那张」")
        let wecom = try like("echo212-album-wecom")
        XCTAssertEqual(wecom.rows.count, 8, "\(wecom.rows)")
        XCTAssertEqual(wecom.rows.last ?? 0, 0.838, accuracy: 0.008)
        XCTAssertEqual(wecom.near, [26, 29], "its two copies: gaps \(wecom.gaps)")
        XCTAssertEqual(wecom.near.last, 29, "the newest: row 8, the second cell")
        // 212's cells there: the older copy's read 33–39 from it (its rows 2 px too tall), the newest never looked at
        XCTAssertFalse(wecom.old.contains { $0 > 26 }, "212's 28 cells end with the seventh row")
    }

    /// An empty cell — the album's black or white after its last photo — is no photo; a dark photo is.
    func testAnEmptyCellIsNoPhoto() {
        XCTAssertTrue(XiaoLanMediaFind.emptyCell(Array(repeating: (12, 12, 14), count: 9)))
        XCTAssertTrue(XiaoLanMediaFind.emptyCell(Array(repeating: (250, 250, 250), count: 9)))
        var dark = Array(repeating: (20, 20, 22), count: 9)
        dark[4] = (90, 60, 40)
        XCTAssertFalse(XiaoLanMediaFind.emptyCell(dark), "a dark photo with something in it")
        XCTAssertFalse(XiaoLanMediaFind.emptyCell([]))
    }
}
