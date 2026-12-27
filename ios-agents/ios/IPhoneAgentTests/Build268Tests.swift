import XCTest
import UIKit
@testable import IPhoneAgent

/// 268 (小藍 267 on the iPad, 12-28 05:28–05:36 Taipei): a long bubble's side is no window's side; a row whose last line
/// is one thin digit is still a row when its mark is plain; a back click that did not go back is done over elsewhere.
@MainActor final class Build268Tests: XCTestCase {
    typealias P = CandidatePicker.Piece
    func at(_ t: String, _ x: Double, _ y: Double, _ w: Double = 0.1) -> P { P(text: t, box: CGRect(x: x, y: y - 0.01, width: w, height: 0.02)) }
    func pixels(_ draw: (CGContext) -> Void) throws -> WatchOCR.Pixels {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return try XCTUnwrap(WatchOCR.Pixels(UIGraphicsImageRenderer(size: CGSize(width: 960, height: 1280), format: format).jpegData(withCompressionQuality: 0.95) { draw($0.cgContext) }))
    }
    func fill(_ c: CGContext, _ r: CGRect, _ v: (CGFloat, CGFloat, CGFloat)) {
        c.setFillColor(red: v.0 / 255, green: v.1 / 255, blue: v.2 / 255, alpha: 1)
        c.fill(r)
    }
    override func setUp() async throws { XiaoLanPanes.forgetGap(); XiaoLanPanes.forgetTops() }

    /// The answer Muse wrote, 518 characters, one green bubble from under the title bar to the field.
    func testALongBubbleIsNoWindowsSide() throws {
        let wins = XiaoLanPanes.windows(try pixels { c in
            fill(c, CGRect(x: 0, y: 0, width: 960, height: 1280), (60, 60, 70))
            fill(c, CGRect(x: 0, y: 0, width: 452, height: 1152), (237, 237, 237))
            fill(c, CGRect(x: 58, y: 118, width: 330, height: 960), (149, 236, 105))
            fill(c, CGRect(x: 464, y: 0, width: 496, height: 1152), (236, 237, 241))
            fill(c, CGRect(x: 560, y: 118, width: 340, height: 960), (201, 231, 255))
        })
        XCTAssertEqual(wins.count, 2)
        XCTAssertEqual(Double(wins[0].minX), 0, accuracy: 0.002)
        XCTAssertEqual(Double(wins[1].maxX), 1, accuracy: 0.002)
        XCTAssertEqual(Double(XiaoLanPanes.onScreen(XiaoLanPanes.fitted(XiaoLanPanes.back, to: wins[0]), in: wins[0]).x), 0.029, accuracy: 0.006)
    }

    /// The rows as read on the iPad: the owner's title at 0.161, his last line 「1」 not read.
    func testARowWithItsLineNotReadIsARowWhenItsMarkIsPlain() {
        let rows = [[at("微信（1）", 0.42, 0.054)], [at("主人", 0.22, 0.17, 0.25)], [at("甲群", 0.22, 0.26, 0.3)], [at("乙：我也在做", 0.22, 0.29, 0.4)],
                    [at("丙群", 0.22, 0.35, 0.3)], [at("丁：好的", 0.22, 0.378, 0.2)], [at("戊群", 0.22, 0.44, 0.3)], [at("己：[图片]", 0.22, 0.468, 0.3)]]
        XCTAssertEqual(XiaoLanPanes.entries(rows).map(\.name), ["甲群", "丙群", "戊群"])
        XCTAssertEqual(XiaoLanPanes.loneTitles(rows).map(\.name), ["主人"])
        let on: (CGRect) -> Double = { abs($0.midY - 0.17) < 0.03 ? 0.2 : 0 }
        XCTAssertEqual(XiaoLanPanes.marked(rows, red: on, shape: on).map(\.name), ["主人"])
        XCTAssertEqual(XiaoLanPanes.marked(rows, red: { _ in 0 }, shape: { _ in 0 }).map(\.name), [], "no mark: not taken")
        XCTAssertEqual(XiaoLanPanes.marked(rows, red: on, shape: { _ in 0 }).map(\.name), [], "red, but not a mark's: its picture's own")
        XCTAssertEqual(XiaoLanPanes.marked(rows, red: on).map(\.name), [], "without the shape as before")
    }

    func testWhereBackLastWorkedIsKept() throws {
        let d = try XCTUnwrap(UserDefaults(suiteName: "b268-\(UUID().uuidString)"))
        let good = CGRect(x: 0, y: 0, width: 0.471, height: 0.9), wrong = CGRect(x: 0.061, y: 0, width: 0.41, height: 0.9)
        XCTAssertNil(XiaoLanPanes.BackSpot.instead(of: wrong, side: 0, in: d), "nothing learnt yet")
        XiaoLanPanes.BackSpot.worked(good, side: 0, in: d)
        XCTAssertEqual(XiaoLanPanes.BackSpot.instead(of: wrong, side: 0, in: d), good)
        XCTAssertNil(XiaoLanPanes.BackSpot.instead(of: good, side: 0, in: d), "not a second time on the same spot")
        XCTAssertNil(XiaoLanPanes.BackSpot.instead(of: wrong, side: 1, in: d))
        XCTAssertNil(XiaoLanPanes.BackSpot.instead(of: CGRect(x: 0.061, y: 0, width: 0.5, height: 0.9), side: 0, in: d), "the windows were moved")
    }
}
