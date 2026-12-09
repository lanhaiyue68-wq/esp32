import XCTest
import UIKit
@testable import IPhoneAgent

/// 241, 大藍: a page with Lan Agent's keyboard up is not a Home Screen page.
/// 大藍 238 over the cloud, 12-10 05:45 Korea (and 12-09 23:16, the same): 「open 微信」 was asked while WeChat's search
/// page was in front, its keyboard up. Going home found itself home at the first look; the page was paged 32 times as
/// the Home Screen ("12 Home Screen page(s) read, 283 names known, 88.0 s"; the phone has two), WeChat was typed into
/// WeChat's own search field as if it were Search, and the spot above it tapped as its icon: 163 s (165 s the night
/// before), the screen the same all the while. The pieces below are that page as the phone itself read it at 05:57
/// (the test channel's /ocr, which said "home: true"): the places and sizes as read, the recent searches' own words
/// changed for others of the same length (they are the user's).
@MainActor final class Build241HomeTests: XCTestCase {
    private func piece(_ text: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CandidatePicker.Piece {
        .init(text: text, box: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
    }

    /// WeChat's search page, nothing typed, Lan Agent's keyboard up. `keys`: with the keyboard's three keys read.
    private func searchPage(keys: Bool = true) -> [[CandidatePicker.Piece]] {
        var rows = [
            [piece("05:57", 0.150, 0.031, 0.118, 0.019), piece("100", 0.912, 0.038, 0.081, 0.014)],
            [piece("搜尋本機或網路結果", 0.400, 0.104, 0.422, 0.022)],
            [piece("最近在搜尋", 0.144, 0.186, 0.199, 0.020), piece("展開v|回", 0.836, 0.185, 0.240, 0.022)],
            // each recent search with its clock read as a letter in front
            [piece("O查无此群甲乙", 0.187, 0.224, 0.294, 0.027), piece("O丙丁戊", 0.601, 0.223, 0.176, 0.022)],
            [piece("O甲乙丙丁戊己庚辛壬", 0.247, 0.263, 0.412, 0.025), piece("OSample12", 0.623, 0.263, 0.220, 0.020)],
            [piece("O甲乙", 0.110, 0.302, 0.132, 0.020), piece("O己庚辛", 0.603, 0.302, 0.173, 0.021)],
            [piece("••按住說話 問AI", 0.495, 0.583, 0.361, 0.022)],
            [piece("可提問 找人或發消息", 0.500, 0.607, 0.297, 0.019)],
            [piece("Pilot 輸入法：等待要打的字….", 0.502, 0.740, 0.538, 0.028)],
        ]
        if keys {
            rows.append([piece("下一個", 0.174, 0.793, 0.132, 0.020), piece("空格", 0.380, 0.793, 0.084, 0.020),
                         piece("搜尋", 0.860, 0.794, 0.084, 0.022)])
        }
        return rows
    }

    /// The names a Home Screen page is known by where its Search pill is not read, as looksLikeHome counts them:
    /// how many there are, how many of them stand in the four icon columns, in how many of the columns.
    private func inColumns(_ rows: [[CandidatePicker.Piece]]) -> (names: Int, placed: Int, columns: Int) {
        let columns = [0.15, 0.38, 0.62, 0.85]
        let names = rows.flatMap { $0 }.filter { piece in
            let text = piece.text.filter { !$0.isWhitespace }
            return (1...8).contains(text.count) && (0.1...0.9).contains(piece.box.midY) && !text.allSatisfy(\.isNumber)
        }
        let placed = names.compactMap { name in columns.firstIndex { abs($0 - Double(name.box.midX)) < 0.05 } }
        return (names.count, placed.count, Set(placed).count)
    }

    func testWeChatsSearchPageWithTheKeyboardUpIsNotAHomeScreen() {
        let rows = searchPage()
        // why 238 said home: nine short pieces, every one in an icon column, all four columns
        let counted = inColumns(rows)
        XCTAssertEqual(counted.names, 9)
        XCTAssertEqual(counted.placed, 9)
        XCTAssertEqual(counted.columns, 4)
        XCTAssertNil(AppPlaces.searchPill(in: rows), "the key 搜尋 is at the right, not the pill")
        XCTAssertFalse(AppPlaces.inSearch(rows), "not the phone's own Search either")
        XCTAssertTrue(AppPlaces.keyboardShown(rows))
        XCTAssertFalse(AppPlaces.looksLikeHome(rows), "Lan Agent's keyboard is up: no Home Screen page")
    }

    func testATapOnARecentSearchThereIsNotLiftedToAnIcon() {
        // on the Home Screen a tap on an app's name goes to the icon over it, 0.056 higher: here that was the row above
        XCTAssertNil(AgentLoop.iconOverLabel(at: CGPoint(x: 0.601, y: 0.223), rows: searchPage()))
        XCTAssertNil(AgentLoop.iconOverLabel(at: CGPoint(x: 0.110, y: 0.302), rows: searchPage()))
    }

    func testTheSamePageWithoutTheKeysWasNeverOne() {
        // the keyboard closed: six names, fewer than the eight a page of icons has at the least, as before
        XCTAssertFalse(AppPlaces.looksLikeHome(searchPage(keys: false)))
    }

    func testAHomeScreenPageIsStillOne() {
        // a page of icons and its Search pill, no keyboard: as before
        let names = ["时钟", "相机", "照片", "设置", "备忘录", "日历", "天气", "地图", "微信", "淘宝", "美团", "小红书"]
        var rows = names.enumerated().map { i, name in
            [piece(name, 0.15 + Double(i % 4) * 0.23, 0.15 + Double(i / 4) * 0.12, 0.1, 0.02)]
        }
        XCTAssertTrue(AppPlaces.looksLikeHome(rows), "by its names in the four columns")
        rows.append([piece("Q 搜尋", 0.5, 0.839, 0.101, 0.02)])
        XCTAssertTrue(AppPlaces.looksLikeHome(rows), "by its pill")
        XCTAssertFalse(AppPlaces.keyboardShown(rows))
    }
}
