import XCTest
import UIKit
@testable import IPhoneAgent

/// 241, 大藍: a chat floated as a sheet over the page that was open (PhoneSheet).
/// Frames of 大藍 238 on the phone, 12-10 Korea, the senders' names painted over:
/// - sheet-dark, 10:02 — 测试群 was open, a banner of 企微测试群 was clicked: its chat as a sheet over 测试群, dimmed;
/// - sheet-dark-keyboard, 10:04 — the same with the sheet's input bar clicked: the keyboard up, the sheet higher;
/// - chat-dark, 09:57 — 企微测试群 open as a page of its own: no sheet;
/// - sheet-light-keyboard — the 12-09 22:55 picture (light, a third of the size): 企微测试群's sheet over a file's page,
///   the report typed in it, which went for approval with no place and was refused.
/// The pieces in the tests of rows are those frames as the phone itself read them (the test channel's /ocr).
@MainActor final class Build241SheetTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    private func piece(_ text: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CandidatePicker.Piece {
        .init(text: text, box: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
    }

    /// A reply's goal as the server words it.
    private func goal(_ chat: String) -> String {
        "在微信「\(chat)」里发这句话，原文照发：【大蓝】好的　没有这个聊天就回答“找不到「\(chat)」”，不要发给别人。"
    }

    /// The 10:02 frame as read: 测试群's own title above, dimmed; the sheet's header at 0.290.
    private var sheetRows: [[CandidatePicker.Piece]] {
        [[piece("10:02", 0.152, 0.031, 0.115, 0.019), piece("100", 0.912, 0.038, 0.081, 0.014)],
         [piece("1684", 0.144, 0.090, 0.091, 0.016), piece("•测试群（5人）", 0.458, 0.093, 0.335, 0.035)],
         [piece("【235验证-1】干扰消息 15:17:34", 0.527, 0.164, 0.642, 0.023)],
         [piece("企微测试群（6人）Q", 0.524, 0.290, 0.405, 0.022)],
         [piece("06:00", 0.500, 0.345, 0.108, 0.017)]]
    }

    func testTheSheetsEdgeIsFoundOnTheDarkPage() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("pilot238-sheet-dark")))
        XCTAssertEqual(try XCTUnwrap(PhoneSheet.top(px)), 0.250, accuracy: 0.012)
        let up = try XCTUnwrap(WatchOCR.Pixels(try fixture("pilot238-sheet-dark-keyboard")))
        XCTAssertEqual(try XCTUnwrap(PhoneSheet.top(up)), 0.131, accuracy: 0.012, "higher with the keyboard up")
    }

    func testTheSheetsEdgeIsFoundOnTheLightPage() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("pilot238-sheet-light-keyboard")))
        XCTAssertEqual(try XCTUnwrap(PhoneSheet.top(px)), 0.136, accuracy: 0.012)
    }

    func testAChatOpenAsItsOwnPageHasNoSheet() throws {
        let frame = try fixture("pilot238-chat-dark")
        XCTAssertNil(PhoneSheet.top(try XCTUnwrap(WatchOCR.Pixels(frame))))
        XCTAssertNil(AgentLoop.sheetEdge(frame))
        let title = try XCTUnwrap(WatchReport.navigationTitle(in: frame), "its title is read from the bar as before")
        XCTAssertTrue(title.hasPrefix("企微测试群"), title)
    }

    func testTheIPadsWindowsAreNotLookedAt() throws {
        let px = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo240-shadow-a")))
        XCTAssertNil(PhoneSheet.top(px), "wider than a phone held upright")
    }

    /// The place a message typed here goes to is the sheet's chat, never the chat under it.
    func testThePlaceIsTheSheetsChatNotThePageUnderIt() throws {
        for name in ["pilot238-sheet-dark", "pilot238-sheet-dark-keyboard"] {
            let title = try XCTUnwrap(WatchReport.navigationTitle(in: try fixture(name)), name)
            XCTAssertTrue(title.hasPrefix("企微测试群"), "\(name): \(title)")
            XCTAssertFalse(title.hasPrefix("测试群") || title.hasPrefix("•"), "\(name): 测试群 is the page under it")
        }
        // the 22:55 picture is a third of the size: its name may not be read, and then there is no place at all
        let small = WatchReport.navigationTitle(in: try fixture("pilot238-sheet-light-keyboard"))
        XCTAssertTrue(small == nil || small?.hasPrefix("企微测试群") == true, small ?? "-")
    }

    func testTheNameIsReadOffTheSheetsHeader() throws {
        let frame = try fixture("pilot238-sheet-dark")
        // the bar's own read of these rows is the chat under the sheet: what 238 took for the place
        XCTAssertEqual(WatchReport.navigationTitle(rows: sheetRows), "•测试群")
        let place = AgentLoop.chatTitle(rows: sheetRows, frame: frame)
        XCTAssertEqual(place.title, "企微测试群")
        XCTAssertEqual(try XCTUnwrap(place.sheet), 0.250, accuracy: 0.012)
        XCTAssertEqual(AgentLoop.chatCheck(seen: try XCTUnwrap(place.title), task: goal("企微测试群"), steps: []), .right)
        XCTAssertNotEqual(AgentLoop.chatCheck(seen: try XCTUnwrap(place.title), task: goal("测试群"), steps: []), .right,
                          "a reply for 测试群 is not sent into this sheet")
        // WeCom's mark read as a bracket (12-10 05:59), or not read
        for read in ["企微测试群（6人）（", "企微测试群（6人）", "企微测试群(6人) Q"] {
            let rows = [[piece("•测试群（5人）", 0.458, 0.093, 0.335, 0.035)], [piece(read, 0.524, 0.290, 0.405, 0.022)]]
            XCTAssertEqual(PhoneSheet.title(rows: rows, line: 0.285), "企微测试群", read)
        }
    }

    func testTheNameWithTheKeyboardUp() {
        let rows = [[piece("1684", 0.142, 0.090, 0.095, 0.016), piece("测试群（5人）", 0.497, 0.089, 0.258, 0.026)],
                    [piece("X", 0.074, 0.171, 0.047, 0.022), piece("企微测试群（6人）Q", 0.525, 0.171, 0.409, 0.023)],
                    [piece("100%（右上角绿色电池图标显", 0.475, 0.221, 0.598, 0.020)]]
        XCTAssertEqual(PhoneSheet.title(rows: rows, line: 0.128 + PhoneSheet.headerDrop), "企微测试群", "the ✕ is no part of it")
    }

    func testASheetWhoseNameIsNotReadGivesNoPlace() throws {
        let frame = try fixture("pilot238-sheet-dark")
        let rows = sheetRows.filter { row in !row.contains { $0.text.hasPrefix("企微") } }
        let place = AgentLoop.chatTitle(rows: rows, frame: frame)
        XCTAssertNil(place.title, "never the title of the page under it")
        XCTAssertNotNil(place.sheet)
        // a line of the sheet's messages is not its name: off the header's line, or off the middle
        XCTAssertNil(PhoneSheet.title(rows: [[piece("06:00", 0.500, 0.345, 0.108, 0.017)]], line: 0.285))
        XCTAssertNil(PhoneSheet.title(rows: [[piece("某人", 0.200, 0.285, 0.100, 0.020)]], line: 0.285))
    }

    func testWithoutASheetTheBarsTitleIsThePlaceAsBefore() throws {
        let rows = [[piece("1686", 0.144, 0.090, 0.091, 0.016), piece("企微测试群（6人）Q", 0.524, 0.090, 0.405, 0.022)]]
        let place = AgentLoop.chatTitle(rows: rows, frame: try fixture("pilot238-chat-dark"))
        XCTAssertEqual(place.title, "企微测试群（6人）Q", "as the bar's read gives it (chatCheck takes the mark off)")
        XCTAssertNil(place.sheet)
        XCTAssertEqual(AgentLoop.chatTitle(rows: rows, frame: nil).title, "企微测试群（6人）Q", "no frame: the rows alone")
    }

    func testThePlannerIsToldWhichChatAndHowToCloseIt() {
        let note = PhoneSheet.note("企微测试群", edge: 0.248)
        XCTAssertTrue(note.contains("“企微测试群”"), note)
        XCTAssertTrue(note.contains("(74, 285)"), note)
        XCTAssertTrue(PhoneSheet.note(nil, edge: 0.128).contains("could not be read"))
        XCTAssertTrue(PhoneSheet.note(nil, edge: 0.128).contains("(74, 165)"))
    }

    func testWeComsMarkReadAsASign() {
        XCTAssertEqual(AgentLoop.withoutBadge("企微测试群（6人）（"), "企微测试群（6人）")
        XCTAssertEqual(AgentLoop.withoutBadge("企微测试群（6人）Q"), "企微测试群（6人）")
        XCTAssertEqual(AgentLoop.withoutBadge("企微测试群（6人）"), "企微测试群（6人）")
        XCTAssertEqual(AgentLoop.withoutBadge("名字（备注）（6人）"), "名字（备注）（6人）", "a count after a bracket is no mark")
        XCTAssertEqual(AgentLoop.withoutBadge("Team Q"), "Team Q")
    }
}
