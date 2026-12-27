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

    /// Two chats kept from the iPad on 12-02 whose pictures stand under one another: their left side was taken for the
    /// window's too (0.084), unseen till 268's edges were run over every kept frame.
    func testPicturesUnderOneAnotherAreNoWindowsSide() throws {
        for name in ["echo218-wechat-transfer-and-red-packet", "echo218-wechat-viewer-closed"] {
            XiaoLanPanes.forgetGap()
            let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
            let wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(try Data(contentsOf: url))))
            XCTAssertEqual(wins.count, 2, name)
            XCTAssertEqual(Double(wins.first?.minX ?? -1), 0, accuracy: 0.003, name)
        }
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

    // MARK: 大藍: the same weekday twice in ten days

    /// Monday 2026-12-28, noon, where the phone was.
    var monday: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 12))! }
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!; return c }
    func forecast(_ rows: [(String, Int, Int, Int?)], from y: Double) -> [[P]] {
        rows.enumerated().flatMap { i, r -> [[P]] in
            let at = y + 0.065 * Double(i)
            return [[self.at(r.0, 0.10, at, 0.08), self.at("\(r.1)°", 0.43, at, 0.06), self.at("\(r.2)°", 0.83, at, 0.07)]] + (r.3.map { [[self.at("\($0)%", 0.27, at + 0.012, 0.07)]] } ?? [])
        }
    }
    /// 台北 as it stood on the phone at 06:40.
    var taipei: [[P]] {
        [[at("台北市", 0.4, 0.1)], [at("11° | 多雲時陰", 0.35, 0.14, 0.3)]]
            + forecast([("今天", 11, 20, nil), ("週二", 16, 21, 90), ("週三", 18, 25, 75), ("週四", 17, 25, 40), ("週五", 13, 19, 75),
                        ("週六", 12, 15, 60), ("週日", 11, 16, 60), ("週一", 12, 22, 55), ("週二", 10, 16, 85), ("週三", 9, 12, 50)], from: 0.295)
    }
    /// 深圳 at 05:14, scrolled: tomorrow's row cut off above.
    var shenzhen: [[P]] {
        forecast([("週三", 17, 22, 35), ("週四", 16, 25, 35), ("週五", 14, 18, nil), ("週六", 11, 17, nil), ("週日", 10, 13, nil),
                  ("週一", 11, 16, nil), ("週二", 11, 13, 60), ("週三", 10, 17, nil)], from: 0.33)
    }

    func testWhichDateEachRowIs() {
        XCTAssertEqual(ForecastDays.rows(taipei, today: monday, calendar: cal).map(\.offset), Array(0...9))
        XCTAssertEqual(ForecastDays.rows(shenzhen, today: monday, calendar: cal).map(\.offset), Array(2...9), "「今天」 is above the page")
        let first = ForecastDays.rows(taipei, today: monday, calendar: cal)[0]
        XCTAssertEqual([first.low, first.high, first.rain], [11, 20, nil])
        let said = ForecastDays.note(taipei, today: monday, calendar: cal) ?? ""
        XCTAssertTrue(said.contains("= 12月28日 周一, today") && said.contains("= 1月4日 周一, NEXT week"), said)
        XCTAssertTrue((ForecastDays.note(shenzhen, today: monday, calendar: cal) ?? "").contains("today's row is above"))
        XCTAssertNil(ForecastDays.note([[at("今天", 0.1, 0.2)], [at("群里的人：明天见", 0.2, 0.3)]], today: monday, calendar: cal), "a chat is no forecast")
        XCTAssertEqual(ForecastDays.rows(forecast([("週一", 1, 2, nil), ("週三", 1, 2, nil), ("週五", 1, 2, nil), ("週日", 1, 2, nil)], from: 0.3), today: monday, calendar: cal), [], "days that do not follow")
    }

    func testAnotherRowsFiguresAreSentBack() {
        let m = { (t: String, r: [[P]]) in ForecastDays.mismatch(t, rows: r, today: self.monday, calendar: self.cal) }
        let today = m("台北市今天12月28日（周一）：当前气温11°，最高20°最低11°，降雨概率55%", taipei)
        XCTAssertTrue(today?.contains("1月4日") == true && today?.contains("11° to 20°, no chance of rain shown") == true, today ?? "let through")
        let tomorrow = m("明天（12月29日 周二）深圳：低温11°，高温13°，降雨概率60%，会下雨。", shenzhen)
        XCTAssertTrue(tomorrow?.contains("1月5日") == true && tomorrow?.contains("not on this page") == true, tomorrow ?? "let through")
        XCTAssertNil(m("台北今天：最低11°，最高20°，今天这行没有降雨概率", taipei), "right")
        XCTAssertNil(m("明天12月29日：16°到21°，降雨概率90%", taipei), "right")
        XCTAssertNotNil(m("明天12月29日：10°到16°", taipei), "the second 週二's degrees")
        XCTAssertNil(m("今天11°到20°，明天16°到21°，降雨90%", taipei), "two days: not told apart here")
        XCTAssertNil(m("今天的会议改到3点，进度55%", [[at("今天", 0.1, 0.2)]]), "no forecast on the page")
        XCTAssertTrue(ForecastDays.speaks("明天最高20°") && !ForecastDays.speaks("明天见") && !ForecastDays.speaks("完成 55%"))
    }
}
