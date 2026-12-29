import XCTest
@testable import IPhoneAgent

/// 276 (小藍 274 on the iPad, 12-29): a card's title read a letter off the second time.
@MainActor final class Build276Tests: XCTestCase {
    private func p(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
        CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y - 0.01, width: 0.2, height: 0.02))
    }
    private let title = "群聊的聊天记录"

    func testACardReadALetterOffIsStillFound() {
        let y = { (rows: [[CandidatePicker.Piece]]) in XiaoLanMediaFind.cardSpot(rows, title: self.title, rank: 0).map { Double($0.y) } }
        XCTAssertEqual(y([[p("群聊的聊天记录", 0.25, 0.6)]]) ?? 0, 0.6, accuracy: 0.001)
        XCTAssertEqual(y([[p("群聊的聊天记泉", 0.25, 0.6)]]) ?? 0, 0.6, accuracy: 0.001, "one letter off")
        XCTAssertNil(y([[p("群柳的聊天记泉", 0.25, 0.6)]]), "two off in seven: another line")
    }

    func testTheOneReadAlikeGoesFirst() {
        let rows = [[p("群聊的聊天记录", 0.25, 0.4)], [p("群聊的聊天记泉", 0.25, 0.7)]]
        XCTAssertEqual(XiaoLanMediaFind.cardSpot(rows, title: title, rank: 0).map { Double($0.y) } ?? 0, 0.4, accuracy: 0.001)
    }

    func testOtherWordsAreNotTheCard() {
        for t in ["群聊", "群聊的", "群聊的聊天记录我看了", "你把聊天记录发我", "聊天记录"] {
            XCTAssertFalse(XiaoLanMediaFind.cardTitleAlike(t, title), t)
        }
        XCTAssertTrue(XiaoLanMediaFind.cardTitleAlike("Gemini4的GoogleSE0水平", "Gemini4的GoogleSEO水平已经无人能敌"))
        XCTAssertNil(XiaoLanMediaFind.cardSpot([[p("群聊的聊天记泉", 0.7, 0.6)]], title: title, rank: 0), "on my side of the chat")
    }
}
