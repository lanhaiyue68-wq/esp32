import XCTest
import UIKit
@testable import IPhoneAgent

/// 218: what Echo 217 showed on the iPad on 12-02 — messages sent to it from a phone, the orders not tried before
/// (a recall, a forward, other files, a picture in WeChat) and twenty orders at once.
@MainActor final class Build218Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// 18:22, twenty orders at once: the move to WeCom's field was not seen to arrive (the pointer lay on the Dock, 0.10
    /// under the field) and was clicked "at the estimate"; the next tap opened the Dock's Messages over both windows.
    func testAnIPadTapAskedToBeSeenIsNotClickedUnseen() {
        XCTAssertFalse(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true))
        XCTAssertTrue(Pointer.clicksUnseen(.onTarget, seenOnly: true, pad: true))
        XCTAssertTrue(Pointer.clicksUnseen(.offTarget, seenOnly: true, pad: true), "seen off the spot: aimed first, as before")
        XCTAssertTrue(Pointer.clicksUnseen(.unseen, seenOnly: false, pad: true), "a tap not asked so clicks as before")
        XCTAssertTrue(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: false), "an iPhone's tap as before")
    }

    /// 18:10 (the frame Echo kept with 「＋面板的「照片」没打开相册」): WeChat's album open, its foot 「预览 原图 发送」 on
    /// the screen. The two sides of one cell line, 3 px apart at 0.124–0.126, scored 1.92 against the windows' own gap's
    /// 1.84 and the window was cut at its first column.
    func testACellLineOfAnAlbumIsNotTheGapBetweenTheWindows() throws {
        let frame = try fixture("echo218-wechat-album-cells")
        let wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(frame)))
        XCTAssertEqual(wins.count, 2)
        guard wins.count == 2 else { return }
        XCTAssertEqual(Double(wins[0].maxX), 474.0 / 960, accuracy: 0.004, "WeChat's window whole, not cut at a cell line")
        XCTAssertEqual(Double(wins[1].minX), 487.0 / 960, accuracy: 0.004)
        let album = try XCTUnwrap(XiaoLanPanes.crop(frame, wins[0]))
        let rows = CandidatePicker.rows(in: album, top: 0, bottom: 1)
        let foot = rows.joined().filter { Double($0.box.midY) > 0.8 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
        print("ECHO218 album foot \(foot)")
        XCTAssertTrue(XiaoLanGroups.photoAlbum(rows), "the album is told by its foot: \(foot)")
    }

    /// 17:42: the two windows called back by 开始守候 lay 38 px under the screen's top (the wallpaper over them), their
    /// titles at 0.082 of the screen, not 0.053.
    func testAWindowUnderTheScreensTopIsMeasuredFromItsOwnTop() throws {
        let frame = try fixture("echo218-split-lower-38px")
        let wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(frame)))
        XCTAssertEqual(wins.count, 2)
        guard wins.count == 2 else { return }
        for win in wins {
            XCTAssertEqual(Double(win.minY), 38.5 / 1280, accuracy: 0.002)
            XCTAssertEqual(Double(win.maxY), 0.898, accuracy: 0.012, "its bottom where it was")
            let rows = CandidatePicker.rows(in: try XCTUnwrap(XiaoLanPanes.crop(frame, win)), top: 0, bottom: 1)
            XCTAssertEqual(XiaoLanPanes.view(rows), .list, "\(XiaoLanPanes.titleLine(rows))")
        }
        // a back arrow's spot follows the window down: 0.03 lower on the screen than with the window at the top
        XCTAssertEqual(Double(XiaoLanPanes.onScreen(XiaoLanPanes.back, in: wins[0]).y), 0.081, accuracy: 0.006)
        XCTAssertEqual(Double(XiaoLanPanes.onScreen(XiaoLanPanes.back, in: wins[0]).x), 0.031, accuracy: 0.004)
    }

    /// A window at the screen's top begins there, whatever the status bar writes over it; a dark page (the album) takes
    /// the top last measured at that place.
    func testAWindowAtTheScreensTopBeginsThere() throws {
        let top = try fixture("echo218-lists-top")  // 18:18, the same two windows on their lists: their tops kept for their places
        for win in XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(top))) { XCTAssertEqual(Double(win.minY), 0) }
        let album = try fixture("echo218-wechat-album-cells")
        for win in XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(album))) { XCTAssertEqual(Double(win.minY), 0) }
    }

    /// 18:08, WeChat: 「EchoTest_note.txt」 went out — its card is at the chat's foot in the frame kept — and was told
    /// 「结果不明」: the card was read 「Ecnolest_note.txt」 (debug.log's line, as read).
    func testAFileNameReadWithTwoLettersWrongIsThatFile() {
        func rows(_ t: [String]) -> [[CandidatePicker.Piece]] {
            t.enumerated().map { [CandidatePicker.Piece(text: $1, box: CGRect(x: 0.2, y: 0.5 + 0.05 * Double($0), width: 0.4, height: 0.02))] }
        }
        let stem = XiaoLanGroups.fileStem("EchoTest_note.txt")
        let read = rows(["Echo217补微信2：转发用这", "句", "Ecnolest_note.txt", "1KB"])
        XCTAssertNotNil(XiaoLanGroups.findFile(read, stem, band: 0.1...0.95), "as it was read")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["EchoTest_pack.zip", "1KB"]), stem, band: 0.1...0.95), "another file")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["Ecnolesl_nole.txt"]), stem, band: 0.1...0.95), "four letters is another name")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["ECholesl218.paf"]), "EchoTest218", band: 0.1...0.95), "214: two letters of eleven")
    }
}
