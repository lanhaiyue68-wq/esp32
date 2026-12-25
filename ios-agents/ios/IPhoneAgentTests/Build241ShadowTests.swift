import XCTest
import UIKit
@testable import IPhoneAgent

/// 241: the other window's shadow (小藍 2) and the pointer looked for anywhere on the screen (小藍 3).
/// Three frames of Echo 240 on the iPad, 12-09 23:13 首爾, WeChat on 文件传输助手 and WeCom on 企微测试群 (the group
/// owner's name in WeCom's subtitle painted over):
/// - a, 23:13:27 — WeChat in front, WeCom under its shadow, the pointer in WeChat's window: the read that took the
///   five-line message for a picture;
/// - c, 23:13:29 — the same, the pointer gone over to that message, 0.58 of the screen away;
/// - b, 23:13:34 — WeCom in front, WeChat under its shadow: the message read as the words it is.
/// The frames of the order not sent (22:49) show WeChat's own list, other people's chats on it, and are not kept
/// here; a and c stand for them: the pointer moved far from where it was looked for.
@MainActor final class Build241ShadowTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// The frame's pixels and its two windows.
    private func windows(_ name: String) throws -> (frame: Data, px: WatchOCR.Pixels, rects: [CGRect]) {
        let frame = try fixture(name)
        let px = try XCTUnwrap(WatchOCR.Pixels(frame), name)
        let rects = XiaoLanPanes.windows(px)
        XCTAssertEqual(rects.count, 2, "\(name): two windows")
        return (frame, px, rects)
    }

    /// What a spot of the screen (its fractions) is in a window's picture.
    private func kind(_ crop: Data, _ r: CGRect, x: Double, y: Double) throws -> WatchOCR.Kind {
        let px = try XCTUnwrap(WatchOCR.Pixels(crop))
        return WatchOCR.kind(of: px.rgb((x - Double(r.minX)) / Double(r.width), (y - Double(r.minY)) / Double(r.height)))
    }

    /// The window's lines as paneRead takes them.
    private func lines(_ crop: Data, _ what: String) -> [WatchReport.Line] {
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        guard let read = WatchOCR.screen(crop, title: XiaoLanPanes.titleLine(rows), rows: rows, banner: false) else {
            print("DIAG241 shadow \(what): not read as a chat")
            return []
        }
        for x in read.lines.suffix(5) {
            print("DIAG241 shadow \(what): \(x.mine ? "me" : "them") y \(String(format: "%.3f", x.y ?? -1)) 「\(x.text)」")
        }
        return read.lines
    }

    // MARK: 小藍 2

    func testTheLightLeftUnderTheShadow() {
        XCTAssertEqual(XiaoLanPanes.shadowLight(at: 0), 0.848, accuracy: 0.0001)
        XCTAssertEqual(XiaoLanPanes.shadowLight(at: 5), 0.856, accuracy: 0.0001)
        XCTAssertEqual(XiaoLanPanes.shadowLight(at: 30), 0.895, accuracy: 0.0001)
        XCTAssertEqual(XiaoLanPanes.shadowLight(at: 189.9), 1, accuracy: 0.001)
        XCTAssertEqual(XiaoLanPanes.shadowLight(at: 190), 1)
        XCTAssertEqual(XiaoLanPanes.shadowLight(at: 400), 1)
        XCTAssertEqual(XiaoLanPanes.shadowLight(at: -1), 1)
    }

    func testTheWindowUnderTheShadowIsTold() throws {
        for (name, dark) in [("echo240-shadow-a", 1), ("echo240-shadow-b", 0), ("echo240-shadow-c", 1)] {
            let (_, px, rects) = try windows(name)
            guard rects.count == 2 else { continue }
            XCTAssertEqual(XiaoLanPanes.shadowedWindow(px, rects), dark, name)
            // one window alone has no other's shadow on it
            XCTAssertNil(XiaoLanPanes.shadowedWindow(px, [rects[0]]), name)
            XCTAssertNil(XiaoLanPanes.shadowedWindow(px, [CGRect(x: 0, y: 0, width: 1, height: 1)]), name)
        }
    }

    /// The colours 240's rules go by, at the same spots of the screen: under the shadow, with the shadow taken off, and
    /// six seconds later with WeCom in front.
    func testTheShadowTakenOffShowsTheWindowAsItIsInFront() throws {
        let a = try windows("echo240-shadow-a"), b = try windows("echo240-shadow-b")
        guard a.rects.count == 2, b.rects.count == 2 else { return }
        let r = a.rects[1]
        let asItIs = try XCTUnwrap(XiaoLanPanes.crop(a.frame, r))
        let clear = try XCTUnwrap(XiaoLanPanes.cropUnshadowed(a.px, r, innerLeft: true))
        let inFront = try XCTUnwrap(XiaoLanPanes.crop(b.frame, b.rects[1]))
        // the same pixels cut either way
        let sizes = [asItIs, clear].compactMap { UIImage(data: $0)?.cgImage }.map { [$0.width, $0.height] }
        XCTAssertEqual(sizes.count, 2)
        XCTAssertEqual(sizes.first, sizes.last)
        // the message's white bubble, left of its words, down its five lines
        for y in [0.685, 0.705, 0.745, 0.770] {
            XCTAssertEqual(try kind(asItIs, r, x: 0.5652, y: y), .grey, "under the shadow its white is a note's grey (the fault), y \(y)")
            XCTAssertEqual(try kind(clear, r, x: 0.5652, y: y), .theirs, "the shadow off: a bubble of theirs, y \(y)")
            XCTAssertEqual(try kind(inFront, b.rects[1], x: 0.5652, y: y), .theirs, "in front, y \(y)")
        }
        // the chat's own grey down the window's left margin
        for y in [0.30, 0.50] {
            XCTAssertEqual(try kind(asItIs, r, x: 0.4916, y: y), .other, "under the shadow, y \(y)")
            XCTAssertEqual(try kind(clear, r, x: 0.4916, y: y), .grey, "the shadow off, y \(y)")
            XCTAssertEqual(try kind(inFront, b.rects[1], x: 0.4916, y: y), .grey, "in front, y \(y)")
        }
        // out of the shadow's reach nothing is touched: a bubble of 小藍's own in the window's middle
        XCTAssertEqual(try kind(asItIs, r, x: 0.7427, y: 0.60), try kind(clear, r, x: 0.7427, y: 0.60))
        // the window in front is cut as before
        XCTAssertNotEqual(XiaoLanPanes.shadowedWindow(b.px, b.rects), 1)
    }

    /// The read itself: under the shadow the message is 「[图片]」 (240's fault); the shadow off, its words, from them.
    func testAMessageUnderTheShadowIsReadAsItsWords() throws {
        let a = try windows("echo240-shadow-a")
        guard a.rects.count == 2 else { return }
        let r = a.rects[1]
        let before = lines(try XCTUnwrap(XiaoLanPanes.crop(a.frame, r)), "as 240 read it")
        let after = lines(try XCTUnwrap(XiaoLanPanes.cropUnshadowed(a.px, r, innerLeft: true)), "241")
        XCTAssertTrue(before.contains { XiaoLanMediaFind.kind(of: $0.text) == .image }, "240: the message taken for a picture")
        XCTAssertFalse(after.contains { XiaoLanMediaFind.kind(of: $0.text) == .image }, "241: no picture in this window")
        XCTAssertTrue(after.contains { !$0.mine && $0.text.contains("气温") }, "241: the message's words, from them")
        print("DIAG241 shadow: \(before.count) line(s) as 240 read it (\(before.filter(\.mine).count) of 小藍's own), \(after.count) with the shadow off (\(after.filter(\.mine).count))")
    }

    // MARK: 小藍 3

    func testThePointerMovedFarFromWhereItWasReckonedIsFoundAnywhere() throws {
        let a = try fixture("echo240-shadow-a"), c = try fixture("echo240-shadow-c")
        let was = try XCTUnwrap(Vision.seenPointer(a), "the pointer in a")
        XCTAssertEqual(Double(was.x), 0.132, accuracy: 0.01)
        XCTAssertEqual(Double(was.y), 0.710, accuracy: 0.01)
        // as 240 looked for it: around where it was reckoned (0.5 after a move, 0.35 after the draw back)
        XCTAssertNil(Vision.movedPointer(a, c, near: was, window: 0.5))
        XCTAssertNil(Vision.movedPointer(a, c, near: was, window: 0.35))
        // 241: the one that moved, wherever it is
        let far = try XCTUnwrap(Vision.movedPointerAnywhere(a, c))
        XCTAssertEqual(Double(far.x), 0.715, accuracy: 0.01)
        XCTAssertEqual(Double(far.y), 0.723, accuracy: 0.01)
        // nothing moved: nothing told
        XCTAssertNil(Vision.movedPointerAnywhere(a, a))
        XCTAssertNil(Vision.movedPointerAnywhere(c, c))
        // the pointer told in one frame is the same one as before 241
        XCTAssertEqual(Vision.redPointer(c), Vision.seenPointer(c, near: far, window: 0.05))
    }
}
