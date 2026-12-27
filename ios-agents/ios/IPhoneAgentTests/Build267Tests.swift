import XCTest
import UIKit
@testable import IPhoneAgent

/// 267 (owner 12-27: 「不能光小蘭加呀」): Pilot started anew by iOS comes to the front and shares the screen again by
/// itself; a board that is away stays asked for; and Search's app opened by a second Return.
@MainActor final class Build267Tests: XCTestCase {
    private func step(_ elapsed: Double = 60, board: Bool = true, calibrated: Bool = true, state: UIApplication.State = .active, sheet: Bool = false,
                      fronts: Int = 0, sinceFront: Double = 1e9, shares: Int = 0, sinceShare: Double = 1e9) -> ShareAgain.Step {
        ShareAgain.step(elapsed: elapsed, board: board, calibrated: calibrated, state: state, sheet: sheet,
                        fronts: fronts, sinceFront: sinceFront, shares: shares, sinceShare: sinceShare)
    }

    func testBehindAnotherAppTheBoardIsAsked() {
        XCTAssertEqual(step(state: .background), .front)
        XCTAssertEqual(step(5, state: .background), .wait, "iOS has just started it: the phone is slow then")
        XCTAssertEqual(step(board: false, state: .background), .wait)
        XCTAssertEqual(step(state: .background, fronts: 1, sinceFront: 44), .wait); XCTAssertEqual(step(state: .background, fronts: 2, sinceFront: 45), .front)
        XCTAssertEqual(step(state: .background, fronts: 3), .wait, "three times at the most")
    }

    func testInFrontTheScreenIsSharedOnceASheet() {
        XCTAssertEqual(step(), .share); XCTAssertEqual(step(3), .wait)
        XCTAssertEqual(step(calibrated: false), .wait); XCTAssertEqual(step(board: false), .wait)
        XCTAssertEqual(step(sheet: true), .wait, "a sheet that is up is never clicked again")
        XCTAssertEqual(step(state: .inactive), .wait); XCTAssertEqual(step(state: .inactive, sheet: true), .wait)
        XCTAssertEqual(step(shares: 1, sinceShare: 19), .wait); XCTAssertEqual(step(shares: 2, sinceShare: 20), .share); XCTAssertEqual(step(shares: 3), .wait)
    }

    func testOnlyASharingThatWasOnWhenTheAppWentAway() {
        let keep = UserDefaults.standard.object(forKey: ShareAgain.wantedKey)
        defer { UserDefaults.standard.set(keep, forKey: ShareAgain.wantedKey) }
        UserDefaults.standard.set(false, forKey: ShareAgain.wantedKey)
        let feed = VideoFeed(source: .direct), id = UUID()
        XCTAssertTrue(feed.isNative)
        feed.receiveDirect(.began(id)); XCTAssertTrue(UserDefaults.standard.bool(forKey: ShareAgain.wantedKey))
        feed.receiveDirect(.stopped(id, "x")); XCTAssertFalse(UserDefaults.standard.bool(forKey: ShareAgain.wantedKey), "it ended while the app ran")
        UserDefaults.standard.set(true, forKey: ShareAgain.wantedKey)
        feed.receiveDirect(.stopped(nil, "a sheet put away")); XCTAssertTrue(UserDefaults.standard.bool(forKey: ShareAgain.wantedKey), "nothing was shared: still wanted")
    }

    func testWhereTheClickGoes() {
        UserDefaults.standard.removeObject(forKey: ShareAgain.spotKey)
        XCTAssertEqual(ShareAgain.spot.x, 144); XCTAssertEqual(ShareAgain.spot.y, 351)
    }

    private final class Commands: HIDDevice {
        var links = 1, connected = true, sent: [String] = []
        func send(_ command: String) async throws -> String { sent.append(command); return "" }
        func waitConnected(_ timeout: TimeInterval) async -> Bool { true }
    }
    func testTheUnseenClickIsFourCommands() async throws {
        try XCTSkipIf(CommandChannel.onPad())
        let device = Commands()
        let pointer = Pointer(device: device, calibrationFile: FileManager.default.temporaryDirectory.appendingPathComponent("build267-none.json"))
        try await pointer.clickUnseen(144, 351)
        XCTAssertEqual(device.sent, ["home", "move 144 0", "move 0 351", "click"])
    }

    func testABoardThatIsAwayStaysAskedFor() {
        XCTAssertEqual(BoardLink.late(reached: false), .wait)
        XCTAssertEqual(BoardLink.late(reached: true), .fail, "reached and not up in time: tried anew")
    }

    func testAnIPadKeepsThePointersPlaceAfterAnAim() {
        XCTAssertFalse(Pointer.forgetsAfterAim(stale: true, pad: true), "seen on its target: known, whatever the calibration says")
        XCTAssertFalse(Pointer.forgetsAfterAim(stale: false, pad: true))
        XCTAssertTrue(Pointer.forgetsAfterAim(stale: true, pad: false), "an iPhone's place is reckoned by the span")
        XCTAssertFalse(Pointer.forgetsAfterAim(stale: false, pad: false))
    }

    func testNoPictureForFourSecondsIsBlind() {
        XCTAssertFalse(VideoFeed.blind(native: true, proofAt: 100, now: 103.9)); XCTAssertTrue(VideoFeed.blind(native: true, proofAt: 100, now: 104.1))
        XCTAssertTrue(VideoFeed.blind(native: true, proofAt: 0, now: 5000), "never a picture")
        XCTAssertFalse(VideoFeed.blind(native: false, proofAt: 0, now: 5000), "the old way by the board has its own check")
    }

    private func row(_ text: String, _ x: Double, _ y: Double) -> [CandidatePicker.Piece] {
        [CandidatePicker.Piece(text: text, box: CGRect(x: x, y: y, width: 0.2, height: 0.02))]
    }
    /// The owner's iPhone, 12-27 23:46: Pilot's icon at 0.165 down, its name at 0.219; the web's 「pilot」 below.
    func testTheIconInSearchsFirstRowNotTheNameUnderIt() throws {
        let rows = [row("最佳搜尋結果", 0.04, 0.077), row("Pilot", 0.067, 0.209) + row("Run a Task", 0.31, 0.209) + row("Stop", 0.5, 0.209),
                    row("建議", 0.04, 0.275), row("pilot", 0.15, 0.331), row("pilot — 打開", 0.13, 0.571)]
        let spot = try XCTUnwrap(AppPlaces.topRowIcon("Pilot", in: rows))
        XCTAssertEqual(spot.x, 0.167, accuracy: 0.01); XCTAssertEqual(spot.y, 0.163, accuracy: 0.01)
        XCTAssertNil(AppPlaces.topRowIcon("微信", in: rows), "another app's row")
        XCTAssertNil(AppPlaces.topRowIcon("Pilot", in: Array(rows.dropFirst())), "no first row: the web's line is not it")
        XCTAssertNil(AppPlaces.topRowIcon("Pilot", in: [row("最佳搜尋結果", 0.04, 0.077), row("Pilot", 0.25, 0.13)]), "a card, its name beside the icon")
    }

    func testReturnAgainOnlyWhileSearchSaysItOpens() {
        let open = [row("最佳搜尋結果", 0.05, 0.08), row("WeChat", 0.1, 0.2), row("建議", 0.05, 0.28), row("wechat — 打開", 0.15, 0.57), row("搜尋", 0.8, 0.79)]
        XCTAssertEqual(AppModel.returnAgain(open), AppPlaces.inSearch(open)); XCTAssertTrue(AppPlaces.returnOpens(open))
        XCTAssertFalse(AppModel.returnAgain([row("微信(12)", 0.4, 0.06), row("打開", 0.4, 0.6)]), "another page")
    }
}
