import XCTest
import UIKit
@testable import IPhoneAgent

/// 261: Echo 260 on the owner's iPad, 12-17 13:15–13:21Z and 12-18 00:14–00:34Z (北京 +8). A picture sent as 原图 was
/// never sent, and the album copy's removal stopped the watch on iOS's own sheet till a hand clicked.
/// - echo260-delete-sheet (.jpg): the frame of 00:22:45Z, everything but the sheet painted grey, the names showing
///   through its glass painted over; the pointer away from its buttons.
/// - echo260-delete-sheet-pointer: 00:21:30Z, the pointer resting on 删除 (the button paler, its word hidden).
/// - echo260-album-foot-before / -on / -off (.png, 452 x 1151): WeChat's window as cut from the frames of 00:14:26,
///   :28 and :36Z, the photos above its foot painted out — 预览 (1) ○ 原图 发送 (1); after 原图's click the ring green
///   and 「共 35KB」 under the label, the pointer over 「原」; after the second click the ring empty again.
/// The pieces in `sheet` are those frames as the iPad itself read them (the test channel's /ocr).
@MainActor final class Build261Tests: XCTestCase {
    private func data(_ name: String, _ ext: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: ext), name)
        return try Data(contentsOf: url)
    }

    private func pixels(_ name: String, _ ext: String) throws -> WatchOCR.Pixels {
        try XCTUnwrap(WatchOCR.Pixels(try data(name, ext)), name)
    }

    private func piece(_ text: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CandidatePicker.Piece {
        .init(text: text, box: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
    }

    private var sheet: [[CandidatePicker.Piece]] {
        [[piece("允许“Echo”删除这张照片？", 0.468, 0.334, 0.256, 0.017)],
         [piece("此照片将从iCloud以及你的所有设备中", 0.496, 0.360, 0.317, 0.016)],
         [piece("删除。", 0.362, 0.380, 0.050, 0.017)],
         [piece("你可以在“最近删除”中恢复，最多保留", 0.498, 0.415, 0.321, 0.024)],
         [piece("30大。", 0.366, 0.435, 0.056, 0.016)],
         [piece("小藍260附件測試：原圖", 0.468, 0.499, 0.256, 0.019)],
         [piece("不允许", 0.409, 0.689, 0.065, 0.019), piece("删除", 0.592, 0.689, 0.046, 0.019)]]
    }

    // MARK: the album copy's delete sheet

    func testTheSheetsDeleteIsFoundWhereTheIPadReadIt() throws {
        let at = try XCTUnwrap(PhotoDeleteSheet.deleteButton(sheet, try pixels("echo260-delete-sheet", "jpg")))
        XCTAssertEqual(Double(at.x), 0.592, accuracy: 0.005)
        XCTAssertEqual(Double(at.y), 0.689, accuracy: 0.005)
    }

    func testTheButtonUnderThePointerIsTheOtherOnesMirror() throws {
        let rows = sheet.map { $0.filter { $0.text != "删除" } }
        let px = try pixels("echo260-delete-sheet-pointer", "jpg")
        let at = try XCTUnwrap(PhotoDeleteSheet.deleteButton(rows, px), "删除 not read under the pointer, its button paler")
        XCTAssertEqual(Double(at.x), 0.591, accuracy: 0.005)
        XCTAssertEqual(Double(at.y), 0.689, accuracy: 0.005)
    }

    func testTheKeptFramesAreReadAsTheSheet() throws {
        for name in ["echo260-delete-sheet", "echo260-delete-sheet-pointer"] {
            let frame = try data(name, "jpg")
            let rows = CandidatePicker.rows(in: frame, top: 0.15, bottom: 0.9)
            let at = try XCTUnwrap(PhotoDeleteSheet.deleteButton(rows, try XCTUnwrap(WatchOCR.Pixels(frame))), name)
            XCTAssertEqual(Double(at.x), 0.592, accuracy: 0.012, name)
            XCTAssertEqual(Double(at.y), 0.689, accuracy: 0.012, name)
        }
    }

    func testTheSheetsWordsElsewhereAreNoSheet() throws {
        let px = try pixels("echo260-delete-sheet", "jpg")
        let buttons = [piece("不允许", 0.409, 0.689, 0.065, 0.019), piece("删除", 0.592, 0.689, 0.046, 0.019)]
        XCTAssertNil(PhotoDeleteSheet.deleteButton([buttons], px), "no question over them")
        XCTAssertNil(PhotoDeleteSheet.deleteButton([sheet[0], [buttons[1]]], px), "no 不允许 beside it")
        let over = [piece("不允许", 0.409, 0.200, 0.065, 0.019), piece("删除", 0.592, 0.200, 0.046, 0.019)]
        XCTAssertNil(PhotoDeleteSheet.deleteButton([over, sheet[0]], px), "the two words over the question, not under it")
        XCTAssertNil(PhotoDeleteSheet.deleteButton(sheet, try pixels("echo260-album-foot-on", "png")),
                     "the words read and no blue button behind them")
        XCTAssertFalse(PhotoDeleteSheet.blue(px, 0.409 - 0.045, 0.689), "不允许 is grey")
    }

    // MARK: 原图's ring

    /// 原图's middle in the window as cut (measured on the frames).
    private let label = CGPoint(x: 0.533, y: 0.973)

    func testTheRingIsReadAtTheLabelsPlaceFromBeforeTheClick() throws {
        let before = try pixels("echo260-album-foot-before", "png")
        let on = try pixels("echo260-album-foot-on", "png")
        let off = try pixels("echo260-album-foot-off", "png")
        XCTAssertFalse(XiaoLanGroups.originalSelected(label, before))
        XCTAssertTrue(XiaoLanGroups.originalSelected(label, on))
        XCTAssertFalse(XiaoLanGroups.originalSelected(label, off), "clicked a second time: the tick is off again")
        XCTAssertTrue(XiaoLanGroups.originalOn([], on, known: label), "the label not read again under the pointer")
        XCTAssertFalse(XiaoLanGroups.originalOn([], on, known: nil), "no place known: nothing claimed")
        XCTAssertFalse(XiaoLanGroups.originalOn([], before, known: label))
        let read = [[piece("原图", 0.533, 0.973, 0.166, 0.020)]]
        XCTAssertTrue(XiaoLanGroups.originalOn(read, on, known: nil), "read again: that reading is used")
        XCTAssertFalse(XiaoLanGroups.originalOn(read, off, known: label))
    }

    func testTheKeptFootsAreToldWhateverIsReadOfTheLabel() throws {
        for (name, ticked) in [("echo260-album-foot-before", false), ("echo260-album-foot-on", true), ("echo260-album-foot-off", false)] {
            let frame = try data(name, "png")
            let rows = CandidatePicker.rows(in: frame, top: 0.8, bottom: 1)
            XCTAssertEqual(XiaoLanGroups.originalOn(rows, try XCTUnwrap(WatchOCR.Pixels(frame)), known: label), ticked, name)
            if let at = XiaoLanGroups.originalLabel(rows) {
                XCTAssertEqual(Double(at.x), 0.533, accuracy: 0.04, name)
                XCTAssertEqual(Double(at.y), 0.973, accuracy: 0.012, name)
            }
        }
    }
}
