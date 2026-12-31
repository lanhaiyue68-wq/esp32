import XCTest
@testable import IPhoneAgent

/// 287: something covers the two windows with nobody by: looked for again and again, and the server told the truth of it.
@MainActor final class Build287Tests: XCTestCase {
    func testTheWindowsAreLookedForAsLongAsItTakes() {
        XCTAssertFalse(XiaoLanPanes.recallDue(tries: 0, sinceLast: 10))
        XCTAssertTrue(XiaoLanPanes.recallDue(tries: 0, sinceLast: .infinity), "the first try")
        XCTAssertTrue(XiaoLanPanes.recallDue(tries: 2, sinceLast: 20))
        XCTAssertFalse(XiaoLanPanes.recallDue(tries: 3, sinceLast: 60))
        XCTAssertTrue(XiaoLanPanes.recallDue(tries: 3, sinceLast: 120), "it was three and no more")
        XCTAssertTrue(XiaoLanPanes.recallDue(tries: 400, sinceLast: 120), "a whole night on")
    }

    /// The Home Screen of 12-31 (its picture kept): eleven icons in the Dock, each smaller than before.
    func testBothAppsAreToldInAGrownDock() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "echo287-dock-eleven-icons", withExtension: "jpg"))
        let px = try XCTUnwrap(WatchOCR.Pixels(Data(contentsOf: url)))
        XCTAssertNil(XiaoLanRecall.dockIconsLarge(px).wework, "as 285 looked: WeCom's not told")
        let found = XiaoLanRecall.dockIcons(px)
        let wechat = try XCTUnwrap(found.wechat), wework = try XCTUnwrap(found.wework)
        XCTAssertEqual(Double(wechat.x), 0.314, accuracy: 0.012)
        XCTAssertEqual(Double(wework.x), 0.397, accuracy: 0.012)
        XCTAssertEqual(Double(wework.y), 0.95, accuracy: 0.021)
    }

    func testLostByItsOwnBackArrowTheyAreLookedForAtOnce() {
        XCTAssertEqual(XiaoLanPanes.goneWait(30, since: 5), 3)
        XCTAssertEqual(XiaoLanPanes.goneWait(30, since: 600), 30)
        XCTAssertEqual(XiaoLanPanes.goneWait(10, since: .infinity), 10, "never lost that way")
        XCTAssertLessThan(XiaoLanPanes.noticeOpensWithin, XiaoLanPanes.noticeAgain)
    }

    func testTheServerIsToldWhoPutTheWatchOff() {
        XCTAssertEqual(XiaoLanCloudState.watchSaid(on: false, itself: true, covered: false), ["watching": "off", "watch_off": "itself"])
        XCTAssertEqual(XiaoLanCloudState.watchSaid(on: false, itself: false, covered: false), ["watching": "off", "watch_off": "hand"])
        XCTAssertEqual(XiaoLanCloudState.watchSaid(on: true, itself: false, covered: true), ["watching": "on", "windows": "covered"])
        XCTAssertEqual(XiaoLanCloudState.watchSaid(on: true, itself: false, covered: false), ["watching": "on", "windows": "seen"])
    }

    func testTheServerCanStartTheWatchWithNoScreen() {
        XCTAssertTrue(XiaoLanCloudState.kinds.contains("watch_start"))
        XCTAssertTrue(CloudBridge.screenless.contains("watch_start"), "the screen's sharing is what is missing then")
    }
}
