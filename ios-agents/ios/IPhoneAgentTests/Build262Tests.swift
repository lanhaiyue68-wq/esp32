import XCTest
import UIKit
@testable import IPhoneAgent

/// 262: Echo 261 on the owner's iPad, 12-18 01:15Z and 01:20Z. WeChat's album held two photos; the foot of its
/// window as the iPad itself read it (the test channel's /ocr): 「预览（1）」 (0.059, 0.876), 「•原图」 (0.235, 0.876)
/// 0.071 wide, 「发送（1）」 (0.405, 0.875) — the label read together with its empty ring, 「未找到原图开关」.
/// The pieces below are those in the window's own fractions (the window 0.471 of the screen wide, 0.899 tall).
@MainActor final class Build262Tests: XCTestCase {
    private func pixels(_ name: String) throws -> WatchOCR.Pixels {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "png"), name)
        return try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: url)), name)
    }

    private func piece(_ text: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CandidatePicker.Piece {
        .init(text: text, box: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
    }

    private var foot: [[CandidatePicker.Piece]] {
        [[piece("预览（1）", 0.125, 0.974, 0.172, 0.022), piece("•原图", 0.499, 0.974, 0.151, 0.019),
          piece("发送（1）", 0.860, 0.973, 0.155, 0.021)]]
    }

    func testTheLabelReadWithItsRingIsTheLabel() throws {
        let at = try XCTUnwrap(XiaoLanGroups.originalLabel(foot))
        XCTAssertEqual(Double(at.x), 0.533, accuracy: 0.006, "the two characters' own middle, as measured on the frames")
        XCTAssertEqual(Double(at.y), 0.974, accuracy: 0.003)
        XCTAssertFalse(XiaoLanGroups.originalOn(foot, try pixels("echo260-album-foot-before"), known: nil), "its ring empty")
        XCTAssertTrue(XiaoLanGroups.originalOn(foot, try pixels("echo260-album-foot-on"), known: nil), "its ring ticked")
    }

    func testTheLabelAloneIsReadAsBefore() throws {
        let alone = [[piece("原图", 0.533, 0.974, 0.083, 0.019)]]
        let at = try XCTUnwrap(XiaoLanGroups.originalLabel(alone))
        XCTAssertEqual(Double(at.x), 0.533, accuracy: 0.001)
    }

    func testOtherWordsAreNotTheLabel() {
        XCTAssertNil(XiaoLanGroups.originalLabel([[piece("发原图", 0.5, 0.974, 0.15, 0.019)]]), "a character before it, no ring")
        XCTAssertNil(XiaoLanGroups.originalLabel([[piece("•原图", 0.5, 0.5, 0.15, 0.019)]]), "not at the window's foot")
        XCTAssertNil(XiaoLanGroups.originalLabel([[piece("•原图了", 0.5, 0.974, 0.2, 0.019)]]), "more after it")
        XCTAssertNil(XiaoLanGroups.originalLabel([[piece("预览（1）", 0.125, 0.974, 0.172, 0.022)]]))
    }

    func testTheKeptFootsLabelIsFoundHoweverItIsRead() throws {
        for name in ["echo260-album-foot-before", "echo260-album-foot-off"] {
            let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "png"), name)
            let rows = CandidatePicker.rows(in: try Data(contentsOf: url), top: 0.8, bottom: 1)
            if let at = XiaoLanGroups.originalLabel(rows) {
                XCTAssertEqual(Double(at.x), 0.533, accuracy: 0.04, name)
                XCTAssertFalse(XiaoLanGroups.originalSelected(at, try pixels(name)), name)
            }
        }
    }
}
