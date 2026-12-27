import XCTest
import UIKit
@testable import IPhoneAgent

/// 265: what Echo 264 showed on the iPad on 12-18 and 12-19 — iPadOS, out of memory, stopped Echo itself (its
/// JetsamEvent report); relaunched, it waited nineteen hours for a hand to share the screen; in front again, its window
/// told nothing of a pointer left along the screen's top; and a friend named 「3.」 whose chat's title was not read.
@MainActor final class Build265Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    // MARK: the board's stop left set (12-25 08:46Z–10:02Z)

    /// A board as its firmware is (ble_link.cpp, onWrite): while its stop is set, everything but an abort is refused.
    private final class LatchedBoard: BoardTransport {
        var isConnected = true
        var latched = true
        var clears = true
        var names: [String] = []
        weak var channel: CommandChannel?

        func write(_ line: String) throws {
            let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
            names.append(String(parts[1].split(separator: " ")[0]))
            var reply = parts[0] + " ok"
            if parts[1] == "abort" {
                if clears { latched = false }
                reply = parts[0] + " ok stopped"
            } else if latched {
                reply = parts[0] + " err aborted; send abort to clear pending work"
            }
            let said = reply
            Task { @MainActor in self.channel?.handleReply(said) }
        }

        func dropLink() {}
    }

    private func latched(clears: Bool = true) -> (LatchedBoard, CommandChannel) {
        let board = LatchedBoard()
        board.clears = clears
        let channel = CommandChannel(transport: board)
        board.channel = channel
        return (board, channel)
    }

    func testATapsReleaseClearsAStopLeftSetAndGoesOn() async throws {
        let (board, channel) = latched()
        try await channel.send("release", timeout: nil)
        try await channel.send("click", timeout: nil)
        XCTAssertEqual(board.names, ["release", "abort", "release", "click"])
    }

    func testAnythingElseRefusedFailsOnceAndTheNextGoesThrough() async throws {
        let (board, channel) = latched()
        do {
            try await channel.send("click", timeout: nil)
            XCTFail("a click refused is not sent again by itself")
        } catch { XCTAssertTrue(error.localizedDescription.contains("aborted"), error.localizedDescription) }
        try await channel.send("click", timeout: nil)
        XCTAssertEqual(board.names, ["click", "abort", "click"])
    }

    func testAPingClearsNothing() async {
        let (board, channel) = latched()
        do { try await channel.send("ping", timeout: nil); XCTFail("refused") } catch {}
        XCTAssertEqual(board.names, ["ping"])
        XCTAssertTrue(board.latched)
    }

    func testABoardThatStaysStoppedIsAskedOnceACommand() async {
        let (board, channel) = latched(clears: false)
        do { try await channel.send("release", timeout: nil); XCTFail("still refused") } catch {}
        XCTAssertEqual(board.names, ["release", "abort", "release"])
    }

    func testOnlyTheBoardsOwnWordsAreAStopLeftSet() {
        XCTAssertTrue(CommandChannel.latched("err aborted; send abort to clear pending work"))
        XCTAssertFalse(CommandChannel.latched("err aborted; execution may be partial"), "cut while it ran: not to be run again")
        XCTAssertFalse(CommandChannel.latched("err unknown command"))
        XCTAssertFalse(CommandChannel.latched("board disconnected"))
    }

    // MARK: the pointer along the screen's top (12-19 04:37Z–04:41Z)

    /// That day's screen: ~5850 x 7259 units (「ipad home: … a screen ~5850 x 7259 units」).
    private let span = (w: 5850, h: 7259)

    func testAPointerWhosePlaceIsNotKnownIsDrawnDownOnce() {
        XCTAssertEqual(Pointer.hoverDrawDown(place: nil, span: span), 7259 * 22 / 100, "after a relaunch: as the home draws its unseen arrow down (251)")
    }

    func testAPointerReckonedInTheTopsBandIsDrawnDown() {
        // 12-18 09:44:07Z, the last place before Echo was stopped: on WeChat's back arrow, (0.025, 0.048)
        let arrow = (x: Int(0.025 * 5850), y: Int(0.048 * 7259))
        XCTAssertEqual(Pointer.hoverDrawDown(place: arrow, span: span), 7259 * 22 / 100)
        // 12-19 04:37Z, where it was seen: 0.006 down
        XCTAssertNotNil(Pointer.hoverDrawDown(place: (x: 1544, y: 43), span: span))
    }

    func testAPointerReckonedElsewhereStaysPut() {
        // the sharing's own re-start (paneReshare): the pointer reckoned in a window, the click by reckoning goes from there
        XCTAssertNil(Pointer.hoverDrawDown(place: (x: 2047, y: 290 + 600), span: span), "0.12 down")
        XCTAssertNil(Pointer.hoverDrawDown(place: (x: 2925, y: 4130), span: span), "on 「共享整个屏幕」's place already")
        XCTAssertNil(Pointer.hoverDrawDown(place: nil, span: (w: 5850, h: 0)), "no screen measured")
    }

    // MARK: a relaunched 小藍 shares the screen itself, in front only

    func testARelaunchedXiaoLanInFrontTriesToShareAMinuteApart() {
        func due(_ k: Int, watchable: Bool = false, board: Bool = true, front: Bool = true, since: Double = 1e9) -> Bool {
            AppModel.relaunchShareDue(tick: k, watchable: watchable, board: board, front: front, sinceLast: since)
        }
        XCTAssertFalse(due(0), "10 s after the launch: the board and a stream of its own first")
        XCTAssertFalse(due(1))
        XCTAssertTrue(due(2), "30 s on, in front, never tried")
        XCTAssertFalse(due(40, front: false), "12-18 09:46Z to 18:31Z: in the background — no sheet, no click")
        XCTAssertTrue(due(3156), "18:31Z, the owner opened Echo: the next look tries")
        XCTAssertFalse(due(3157, since: 10), "the try before was 10 s ago")
        XCTAssertTrue(due(3162, since: 60))
        XCTAssertFalse(due(9, watchable: true), "shared: the watch starts by itself")
        XCTAssertFalse(due(9, board: false), "no board, no pointer")
    }

    func testTheTriesNotInFrontSayItOnceInTen() {
        XCTAssertTrue(XiaoLanPanes.shareSeenSays(1))
        XCTAssertFalse(XiaoLanPanes.shareSeenSays(2))
        XCTAssertFalse(XiaoLanPanes.shareSeenSays(9))
        XCTAssertTrue(XiaoLanPanes.shareSeenSays(10))
        XCTAssertTrue(XiaoLanPanes.shareSeenSays(120))
    }

    // MARK: a chat named 「3.」 (12-19 04:48Z)

    func testADotOrADashAloneIsNoTitle() {
        XCTAssertTrue(CandidatePicker.titleWorthy("3."))
        XCTAssertTrue(CandidatePicker.titleWorthy("7"))
        XCTAssertTrue(CandidatePicker.titleWorthy("主人"))
        XCTAssertTrue(CandidatePicker.titleWorthy("A~"))
        XCTAssertFalse(CandidatePicker.titleWorthy("."))
        XCTAssertFalse(CandidatePicker.titleWorthy("…"))
        XCTAssertFalse(CandidatePicker.titleWorthy("—"))
        XCTAssertFalse(CandidatePicker.titleWorthy(""))
    }

    /// The title's band lies where XiaoLanPanes.titleLine looks, clear of the back arrow and of the 「…」.
    func testTheTitlesBandIsWhereATitleIsLookedFor() {
        let box = CandidatePicker.titleBandBox
        XCTAssertGreaterThanOrEqual(Double(box.minX), 0.18)
        XCTAssertLessThanOrEqual(Double(box.maxX), 0.82)
        XCTAssertLessThanOrEqual(Double(box.minY), 0.035)
        XCTAssertGreaterThanOrEqual(Double(box.maxY), 0.09)
        XCTAssertGreaterThan(Double(box.minX), 0.10, "the back arrow, 0.055 across")
        XCTAssertLessThan(Double(box.maxX), 0.88, "the 「…」, 0.925 across")
    }

    /// What is read there is the chat's title to the watch, and the chat clicked on the list.
    func testATitleReadByItsBandAloneIsTheChats() {
        let piece = CandidatePicker.Piece(text: "3.", box: CGRect(x: 0.48, y: 0.052, width: 0.04, height: 0.015))
        XCTAssertEqual(XiaoLanPanes.view([[piece]]), .chat("3."))
        XCTAssertTrue(WatchChatOpen.sameChat(WatchOCR.titled("3.").name, listName: "3."))
        XCTAssertEqual(XiaoLanPanes.view([]), .unknown, "nothing read, as that day: no title")
    }

    /// That day's bar itself (WeChat's window, 454 x 1150 of the frame; under it only the chat's grey — the friend's
    /// line and face are not kept): the band alone, enlarged, reads the name.
    func testTheBarOfAChatNamedThreeDotIsReadByItsBandAlone() throws {
        let pane = try fixture("echo264-wechat-title-3dot")
        let piece = try XCTUnwrap(CandidatePicker.titleBand(in: pane), "nothing read in the title's band")
        XCTAssertTrue(WatchChatOpen.sameChat(WatchOCR.titled(piece.text).name, listName: "3."), "read 「\(piece.text)」")
        XCTAssertTrue((0.035...0.09).contains(Double(piece.box.midY)), "\(piece.box)")
        XCTAssertTrue((0.18...0.82).contains(Double(piece.box.midX)), "\(piece.box)")
        guard case .chat(let title) = XiaoLanPanes.view([[piece]]) else { return XCTFail("no chat's title") }
        XCTAssertTrue(WatchChatOpen.sameChat(WatchOCR.titled(title).name, listName: "3."))
        XCTAssertTrue(XiaoLanPanes.chatBackground(try XCTUnwrap(WatchOCR.Pixels(pane))), "the band is read only on a chat's grey")
    }

    /// An empty bar reads nothing: no title is made up.
    func testAnEmptyBarReadsNoTitle() throws {
        let size = CGSize(width: 454, height: 1150)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let grey = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(red: 237 / 255, green: 237 / 255, blue: 237 / 255, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        XCTAssertNil(CandidatePicker.titleBand(in: try XCTUnwrap(grey.jpegData(compressionQuality: 0.9))))
    }
}
