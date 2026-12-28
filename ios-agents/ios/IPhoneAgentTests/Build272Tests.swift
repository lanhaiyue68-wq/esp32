import XCTest
@testable import IPhoneAgent

/// 272 (大藍 271 on the iPhone, 12-28 16:14–16:20 in Seoul). The pictures are that phone's, 首爾 in iOS Weather.
@MainActor final class Build272Tests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Seoul")!; return c }
    private var monday: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 16))! }
    private func page(_ name: String) throws -> [[CandidatePicker.Piece]] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return CandidatePicker.rows(in: try Data(contentsOf: url), top: 0.08, bottom: 0.95)
    }
    private func said(_ pair: String, on date: String) -> [[CandidatePicker.Piece]] {
        [[.init(text: date, box: CGRect(x: 0.25, y: 0.235, width: 0.5, height: 0.02))], [.init(text: pair, box: CGRect(x: 0.05, y: 0.29, width: 0.25, height: 0.034))]]
    }

    func testADaysOwnPageIsReadWithItsMinusSigns() throws {
        let pages = try ["dalan272-weather-day-1230", "dalan272-weather-day-0101", "dalan272-weather-day-1228"].map { try page($0) }
        let wednesday = try XCTUnwrap(ForecastDays.dayPage(pages[0], today: monday, calendar: cal))
        XCTAssertEqual([wednesday.offset, wednesday.high, wednesday.low], [2, 3, -6])
        let friday = try XCTUnwrap(ForecastDays.dayPage(pages[1], today: monday, calendar: cal), "over the year's end")
        XCTAssertEqual([friday.offset, friday.high, friday.low], [4, -5, -12])
        let today = try XCTUnwrap(ForecastDays.dayPage(pages[2], today: monday, calendar: cal))
        XCTAssertEqual([today.offset, today.high, today.low], [0, 2, -3])
        let note = try XCTUnwrap(ForecastDays.note(pages[0], today: monday, calendar: cal))
        XCTAssertTrue(note.contains("high 3°, low -6°"), note)
    }

    func testWhatItNotedThatAfternoonIsSentBack() throws {
        let wednesday = try page("dalan272-weather-day-1230"), friday = try page("dalan272-weather-day-0101"), today = try page("dalan272-weather-day-1228")
        let m = { (t: String, r: [[CandidatePicker.Piece]]) in ForecastDays.mismatch(t, rows: r, today: self.monday, calendar: self.cal) }
        for t in ["后天12/30：最高6°最低3°，降水概率0%，多云", "首爾 2026-12-30（週三）：最低 3°，最高 6°，降水機率 0%", "12月30日 3°~6°", "12/30 3°/6°"] {
            XCTAssertTrue(ForecastDays.speaks(t), t)
            XCTAssertTrue(m(t, wednesday)?.contains("high 3°, low -6°") == true, t)
        }
        XCTAssertNotNil(m("首爾 2027-01-01（週五）：最低 -5°，最高 -12°，降水機率 0%", friday), "the wrong way round")
        for t in ["后天12/30：最高3°最低-6°，多云", "首爾 2026-12-30（週三）：最低 -6°，最高 3°", "12月30日 -6°~3°", "后天最低气温零下6度，最高气温3度", "后天降水概率0%",
                  "后天最高/最低：3°/-6°", "12/30 3°/-6°", "后天最高温度3°，最低温度-6°"] {
            XCTAssertNil(m(t, wednesday), t)
        }
        XCTAssertNil(m("今天12/28：最高2°最低-3°，降水概率0%，晴", today))
        XCTAssertNil(m("今天12/28：最高2°最低-3°，降水概率0%，晴", wednesday), "another day's note, made as this page came up")
        XCTAssertNil(m("今天最高2°最低-3°；后天最高3°最低-6°", wednesday), "two days: not told apart here")
    }

    func testWhatIsNoDaysPage() {
        XCTAssertNil(ForecastDays.dayPage(said("3°6°", on: "2026年12月30日星期三"), today: monday, calendar: cal), "the higher never stands second")
        XCTAssertNil(ForecastDays.dayPage(said("3°-6°", on: "2025年12月30日星期二"), today: monday, calendar: cal), "a date gone by")
        XCTAssertNil(ForecastDays.dayPage(said("3人-6人", on: "2026年12月30日星期三"), today: monday, calendar: cal))
        XCTAssertEqual(ForecastDays.dayPage(said("20°11°", on: "2026年12月30日星期三"), today: monday, calendar: cal)?.low, 11)
        XCTAssertFalse(ForecastDays.speaks("明天见") || ForecastDays.speaks("完成 55%") || ForecastDays.speaks("3-6°"))
    }

    func testAScreenshotAskedForWithTheResultIsNoStep() {
        let asked = "用天气App查韩国首尔今天和后天的天气，重点看会不会下雨、降雨概率和气温，截图回报结果"
        XCTAssertTrue(AgentLoop.goalLine(asked).contains("goes with your answer by itself"))
        XCTAssertTrue(AgentLoop.checkPrompt(goal: asked, today: "", answer: "", did: "", notes: [], sent: [], parts: 1).contains("goes with your answer by itself"))
        for t in ["用天气App查首尔明天的天气，告诉我最高温", "截图发给张三，然后回报", "打开相册看最新的截图"] { XCTAssertEqual(AgentLoop.screenshotNote(t), "", t) }
    }
}
