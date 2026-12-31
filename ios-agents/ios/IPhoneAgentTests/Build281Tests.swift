import XCTest
@testable import IPhoneAgent

/// 281 (Echo 280, 12-30 17:48Z, 测试群: a member searched for on 「选择提醒的人」, his one row there, and nobody mentioned; the
/// sheet was not told as itself any more, nor closed, and an 「@」 stayed in the field). The four pages as the iPad read them on
/// 12-31, places and all, the members' names made up.
@MainActor
final class Build281Tests: XCTestCase {
    private typealias Piece = CandidatePicker.Piece
    private func at(_ t: String, _ x: Double, _ y: Double, _ w: Double) -> [Piece] {
        [Piece(text: t, box: CGRect(x: x, y: y - 0.009, width: w, height: 0.018))]
    }
    /// the chat dimmed over the sheet, and the heading as it is read there
    private var top: [[Piece]] {
        [at("测试群（5）", 0.396, 0.060, 0.206), at("＠阿明 1823让大蓝去查", 0.213, 0.116, 0.588), at("选择提醒人", 0.380, 0.219, 0.234)]
    }
    private func results(_ typed: String, _ rows: [[Piece]]) -> [[Piece]] {
        top + [at(typed, 0.063, 0.279, 0.25), at("搜索结果", 0.039, 0.328, 0.172), at("多选", 0.871, 0.327, 0.089)] + rows
    }
    private func y(_ name: String, _ rows: [[Piece]]) -> Double? {
        guard let sheet = XiaoLanPanes.mentionSheet(rows, typed: name) else { return nil }
        return XiaoLanPanes.mentionRow(name, rows, under: sheet.title).map { Double($0.y) }
    }

    func testTheOneRowOfASearchIsHim() throws {
        let page = results("老板阿明", [at("老板阿明", 0.199, 0.375, 0.253), at("昵称：阿明", 0.199, 0.406, 0.257)])
        XCTAssertEqual(try XCTUnwrap(XiaoLanPanes.mentionSheet(page, typed: "老板阿明")).title, 0.219, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(y("老板阿明", page)), 0.375, accuracy: 0.001)
        XCTAssertNil(XiaoLanPanes.mentionSheet(page), "280: with nothing said to be typed, the page is not told")
    }

    func testANamesakeIsNotGuessed() {
        let page = results("阿明", [at("老板阿明", 0.199, 0.375, 0.253), at("昵称：阿明", 0.199, 0.406, 0.257), at("阿明", 0.199, 0.467, 0.151)])
        XCTAssertNotNil(XiaoLanPanes.mentionSheet(page, typed: "阿明"))
        XCTAssertNil(y("阿明", page), "one shows that name, the other is called so")
    }

    func testNobodyFoundIsStillTheSheetAndCanBeClosed() throws {
        let page = top + [at("没有这个人", 0.062, 0.278, 0.310)]
        XCTAssertEqual(try XCTUnwrap(XiaoLanPanes.mentionSheet(page, typed: "没有这个人")).title, 0.219, accuracy: 0.001)
        XCTAssertNil(y("没有这个人", page))
    }

    /// As it opens: the heading short of its 「的」 is the sheet all the same.
    func testTheHeadingReadWithoutItsMiddleWord() throws {
        let page = top + [at("多选", 0.867, 0.217, 0.093), at("搜索", 0.45, 0.279, 0.10), at("老板阿明", 0.199, 0.465, 0.253)]
        let sheet = try XCTUnwrap(XiaoLanPanes.mentionSheet(page))
        XCTAssertEqual(sheet.title, 0.219, accuracy: 0.001)
        XCTAssertEqual(Double(sheet.search.y), 0.279, accuracy: 0.001)
    }

    /// The words of a chat are no sheet, whatever was typed.
    func testAChatIsNoSheet() {
        XCTAssertNil(XiaoLanPanes.mentionSheet([at("测试群（5）", 0.396, 0.060, 0.206), at("老板阿明", 0.199, 0.375, 0.253)], typed: "老板阿明"))
        XCTAssertNil(XiaoLanPanes.mentionSheet([at("选择提醒的人", 0.380, 0.219, 0.234), at("老板阿明", 0.199, 0.375, 0.253)], typed: "老板阿明"),
                     "the heading's words alone, nothing in a box under them")
    }
}
