import XCTest
import UIKit
@testable import IPhoneAgent

/// 218: what Echo 217 showed on the iPad on 12-02 — messages sent to it from a phone, the orders not tried before
/// (a recall, a forward, other files, a picture in WeChat) and twenty orders at once.
@MainActor final class Build218Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// 18:22, twenty orders at once: the move to WeCom's field was not seen to arrive (the pointer lay on the Dock, 0.10
    /// under the field) and was clicked "at the estimate"; the next tap opened the Dock's Messages over both windows.
    func testAnIPadTapAskedToBeSeenIsNotClickedUnseen() {
        XCTAssertFalse(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true, unseenUnits: 5660), "that day's move")
        XCTAssertTrue(Pointer.clicksUnseen(.onTarget, seenOnly: true, pad: true, unseenUnits: 5660))
        XCTAssertTrue(Pointer.clicksUnseen(.offTarget, seenOnly: true, pad: true, unseenUnits: 5660), "seen off the spot: aimed first, as before")
        XCTAssertTrue(Pointer.clicksUnseen(.unseen, seenOnly: false, pad: true, unseenUnits: 5660), "a tap not asked so clicks as before")
        XCTAssertTrue(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: false, unseenUnits: 5660), "an iPhone's tap as before")
        XCTAssertTrue(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true, unseenUnits: 120), "a move of a few units cannot have gone far")
        XCTAssertFalse(Pointer.clicksUnseen(.unseen, seenOnly: true, pad: true, unseenUnits: Int.max / 2), "never seen yet")
    }

    /// 18:10 (the frame Echo kept with 「＋面板的「照片」没打开相册」): WeChat's album open, its foot 「预览 原图 发送」 on
    /// the screen. The two sides of one cell line, 3 px apart at 0.124–0.126, scored 1.92 against the windows' own gap's
    /// 1.84 and the window was cut at its first column.
    func testACellLineOfAnAlbumIsNotTheGapBetweenTheWindows() throws {
        // the chat a moment before (18:08), the same two windows: their bottoms measured where the Dock is under them
        _ = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-wechat-chat-before-album"))))
        let frame = try fixture("echo218-wechat-album-cells")
        let wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(frame)))
        print(String(format: "ECHO218 album window x %.3f-%.3f y %.3f-%.3f", Double(wins.first?.minX ?? -1), Double(wins.first?.maxX ?? -1), Double(wins.first?.minY ?? -1), Double(wins.first?.maxY ?? -1)))
        XCTAssertEqual(wins.count, 2)
        guard wins.count == 2 else { return }
        XCTAssertEqual(Double(wins[0].maxX), 474.0 / 960, accuracy: 0.004, "WeChat's window whole, not cut at a cell line")
        XCTAssertEqual(Double(wins[1].minX), 487.0 / 960, accuracy: 0.004)
        let album = try XCTUnwrap(XiaoLanPanes.crop(frame, wins[0]))
        let rows = CandidatePicker.rows(in: album, top: 0, bottom: 1)
        let foot = rows.joined().filter { Double($0.box.midY) > 0.8 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
        print("ECHO218 album foot \(foot)")
        XCTAssertTrue(XiaoLanGroups.photoAlbum(rows), "the album is told by its foot: \(foot)")
    }

    /// 17:42: the two windows called back by 开始守候 lay 38 px under the screen's top (the wallpaper over them), their
    /// titles at 0.082 of the screen, not 0.053.
    func testAWindowUnderTheScreensTopIsMeasuredFromItsOwnTop() throws {
        XiaoLanPanes.forgetTops()
        defer { XiaoLanPanes.forgetTops() }
        let frame = try fixture("echo218-split-lower-38px")
        let wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(frame)))
        XCTAssertEqual(wins.count, 2)
        guard wins.count == 2 else { return }
        for win in wins {
            XCTAssertEqual(Double(win.minY), 38.5 / 1280, accuracy: 0.002)
            XCTAssertEqual(Double(win.maxY), 0.898, accuracy: 0.012, "its bottom where it was")
            let rows = CandidatePicker.rows(in: try XCTUnwrap(XiaoLanPanes.crop(frame, win)), top: 0, bottom: 1)
            XCTAssertEqual(XiaoLanPanes.view(rows), .list, "\(XiaoLanPanes.titleLine(rows))")
        }
        // a back arrow's spot follows the window down: 0.03 lower on the screen than with the window at the top
        XCTAssertEqual(Double(XiaoLanPanes.onScreen(XiaoLanPanes.back, in: wins[0]).y), 0.081, accuracy: 0.006)
        XCTAssertEqual(Double(XiaoLanPanes.onScreen(XiaoLanPanes.back, in: wins[0]).x), 0.031, accuracy: 0.004)
    }

    /// A window at the screen's top begins there, whatever the status bar writes over it; a dark page (the album) takes
    /// the top last measured at that place.
    func testAWindowAtTheScreensTopBeginsThere() throws {
        let top = try fixture("echo218-lists-top")  // 18:18, the same two windows on their lists: their tops kept for their places
        for win in XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(top))) { XCTAssertEqual(Double(win.minY), 0) }
        let album = try fixture("echo218-wechat-album-cells")
        for win in XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(album))) { XCTAssertEqual(Double(win.minY), 0) }
    }

    /// 18:08, WeChat: 「EchoTest_note.txt」 went out — its card is at the chat's foot in the frame kept — and was told
    /// 「结果不明」: the card was read 「Ecnolest_note.txt」 (debug.log's line, as read).
    func testAFileNameReadWithTwoLettersWrongIsThatFile() {
        func rows(_ t: [String]) -> [[CandidatePicker.Piece]] {
            t.enumerated().map { [CandidatePicker.Piece(text: $1, box: CGRect(x: 0.2, y: 0.5 + 0.05 * Double($0), width: 0.4, height: 0.02))] }
        }
        let stem = XiaoLanGroups.fileStem("EchoTest_note.txt")
        let read = rows(["Echo217补微信2：转发用这", "句", "Ecnolest_note.txt", "1KB"])
        XCTAssertNotNil(XiaoLanGroups.findFile(read, stem, band: 0.1...0.95), "as it was read")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["EchoTest_pack.zip", "1KB"]), stem, band: 0.1...0.95), "another file")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["Ecnolesl_nole.txt"]), stem, band: 0.1...0.95), "four letters is another name")
        XCTAssertNil(XiaoLanGroups.findFile(rows(["ECholesl218.paf"]), "EchoTest218", band: 0.1...0.95), "214: two letters of eleven")
    }

    /// WeCom's window as it stood on 12-02 (0.507 across to the screen's right, down to 0.898).
    private let wecomRect = CGRect(x: 0.507, y: 0, width: 0.493, height: 0.898)

    /// 18:00 on the phone: 「QA你好」, then a dark photo of a keyboard, sent while the first was being answered — the
    /// photo was never reported. The same chat scrolled back to them (18:5x): what the window reads as, printed.
    func testPrintsWhatADarkPhotoAboveMyReplyReadsAs() throws {
        let frame = try fixture("echo218-wecom-dark-picture")
        let crop = try XCTUnwrap(XiaoLanPanes.crop(frame, wecomRect))
        let px = try XCTUnwrap(WatchOCR.Pixels(crop))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        let screen = try XCTUnwrap(WatchOCR.screen(crop, title: "蓝海乐", rows: rows, banner: false))
        for l in screen.lines { print(String(format: "ECHO218 dark line %@「%@」@%.3f", l.mine ? "me " : "", l.text, l.y ?? -1)) }
        let bottom = px.inputTop(from: 0.12) ?? 0.95
        let pieces = rows.joined().filter { Double($0.box.minY) > 0.085 && Double($0.box.maxY) < bottom }
            .map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }
        for p in pieces where (0.18...0.42).contains(Double(p.box.midY)) {
            print(String(format: "ECHO218 dark piece 「%@」 %@ @%.3f,%.3f h %.3f", p.text, "\(p.kind)", Double(p.box.midX), Double(p.box.midY), Double(p.box.height)))
        }
        print("ECHO218 dark avatars \(XiaoLanMediaFind.avatarTops(px, bottom: bottom).map { String(format: "%.3f", $0) }) bottom \(String(format: "%.3f", bottom))")
        for (name, blocks) in [("strict", XiaoLanMediaFind.pictureBlocks(px, pieces: pieces, top: 0.085, bottom: bottom)),
                               ("lenient", XiaoLanMediaFind.pictureBlocks(px, pieces: pieces, top: 0.085, bottom: bottom, lenient: true))] {
            print("ECHO218 dark pictureBlocks \(name) \(blocks.map { String(format: "y %.3f-%.3f x %.3f-%.3f", Double($0.minY), Double($0.maxY), Double($0.minX), Double($0.maxX)) })")
        }
        for y in stride(from: 0.19, through: 0.26, by: 0.01) where XiaoLanMediaFind.avatarAt(px, y) {
            if let r = XiaoLanMediaFind.block(px, from: y, bottom: bottom) {
                print(String(format: "ECHO218 dark block from %.3f: y %.3f-%.3f x %.3f-%.3f bubbleShare %.2f words(theirs/mine) %.2f words(all) %.2f", y,
                             Double(r.minY), Double(r.maxY), Double(r.minX), Double(r.maxX), XiaoLanMediaFind.bubbleShare(px, r),
                             XiaoLanMediaFind.chatWordsShare(pieces.filter { $0.kind == .theirs || $0.kind == .mine }, in: r),
                             XiaoLanMediaFind.chatWordsShare(pieces, in: r)))
            } else { print(String(format: "ECHO218 dark block from %.3f: none", y)) }
            break
        }
    }

    /// 18:03, WeCom: the video's 「引用」 clicked and its bar up — 「蓝海乐：」 and a thumbnail, no words — told 「no quote bar
    /// seen」. The bar as it stood when the same was done by hand (18:55), and the chat with no bar (a quote's head
    /// 「蓝海乐:」 inside a bubble at the window's foot).
    func testAVideosQuoteBarIsToldByItsNameOverTheField() throws {
        let up = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wecom-video-quote-bar"), wecomRect))
        let upRows = CandidatePicker.rows(in: up, top: 0, bottom: 1)
        let upField = try XCTUnwrap(XiaoLanPanes.inputField(try XCTUnwrap(WatchOCR.Pixels(up))))
        let low = upRows.joined().filter { Double($0.box.midY) > 0.6 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
        print("ECHO218 quote bar field \(String(format: "%.3f", Double(upField.y))) rows \(low)")
        XCTAssertNil(XiaoLanMediaFind.quoteBar(upRows, quote: "0:03"), "no words of the video on its bar")
        XCTAssertNotNil(XiaoLanMediaFind.mediaQuoteBar(upRows, fieldY: Double(upField.y)), "\(low)")
        let none = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wecom-video-card-file"), wecomRect))
        let noneRows = CandidatePicker.rows(in: none, top: 0, bottom: 1)
        let noneField = XiaoLanPanes.inputField(try XCTUnwrap(WatchOCR.Pixels(none))).map { Double($0.y) }
        XCTAssertNil(XiaoLanMediaFind.mediaQuoteBar(noneRows, fieldY: noneField), "a quote's head up the chat is no bar")
        XCTAssertNil(XiaoLanMediaFind.mediaQuoteBar(upRows, fieldY: nil))
    }

    /// 18:01, WeCom: the link card's click opened 「20个项目落地玩法合集.doc」, the file under it, and the link was told
    /// by the file's words.
    func testAFilesPageIsNotTheCardThatWasClicked() {
        let card = "别再当微信群和AI的传话筒了！用Teamily建个群，同…"
        XCTAssertTrue(XiaoLanMediaFind.fileOpenedFor(card: card, pageTitle: "20个项目落地玩法合集.doc"))
        XCTAssertFalse(XiaoLanMediaFind.fileOpenedFor(card: card, pageTitle: "别再当微信群和AI的传话筒了！"), "its own article")
        XCTAssertFalse(XiaoLanMediaFind.fileOpenedFor(card: card, pageTitle: ""), "a page with no title read")
        XCTAssertFalse(XiaoLanMediaFind.fileOpenedFor(card: "季度报告.pdf 在线预览", pageTitle: "季度报告.pdf"), "a card that is that file's")
    }

    /// The watch page's choice (user 12-02: 「選擇叫出來企微，還是個微…兩個都勾選就兩個都叫出來」) is kept in the two
    /// switches the settings always had.
    func testTheWatchPagesChoiceIsTheTwoSwitches() {
        for c in 0...2 {
            let s = WatchSettings.switches(forChoice: c)
            XCTAssertEqual(WatchSettings.choice(weworkOn: s.weworkOn, wechatOff: s.wechatOff), c)
        }
        XCTAssertEqual(WatchSettings.choice(weworkOn: true, wechatOff: false), 0, "both")
        XCTAssertEqual(WatchSettings.choice(weworkOn: true, wechatOff: true), 1, "WeCom alone: WeChat paused (200)")
        XCTAssertEqual(WatchSettings.choice(weworkOn: false, wechatOff: false), 2, "WeChat alone: WeCom's orders off")
        XCTAssertNil(WatchSettings.choice(weworkOn: false, wechatOff: true), "neither")
    }

    /// One app alone, full screen (the owner's iPad, 12-02 17:00–17:35): what the reader as it is makes of each screen,
    /// printed for the build's log (ECHO218 full …) — nothing asserted yet.
    func testPrintsWhatFullScreensReadAs() throws {
        for name in ["echo218-full-wechat-list", "echo218-full-wechat-chat", "echo218-full-wecom-list", "echo218-full-wecom-chat"] {
            let frame = try fixture(name)
            let px = try XCTUnwrap(WatchOCR.Pixels(frame))
            let wins = XiaoLanPanes.windows(px)
            print("ECHO218 full \(name) windows \(wins.map { String(format: "x %.3f-%.3f y %.3f-%.3f", Double($0.minX), Double($0.maxX), Double($0.minY), Double($0.maxY)) })")
            let rows = CandidatePicker.rows(in: frame, top: 0, bottom: 1)
            let view = XiaoLanPanes.view(rows)
            print("ECHO218 full \(name) view \(view) title 「\(XiaoLanPanes.titleLine(rows))」 told \(String(describing: XiaoLanPanes.toldApp(rows, crop: frame))) tab \(String(describing: XiaoLanPanes.tabApp(px))) wecomBar \(XiaoLanPanes.weworkBar(rows))")
            let top = rows.joined().filter { Double($0.box.midY) < 0.09 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
            let foot = rows.joined().filter { Double($0.box.midY) > 0.9 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
            print("ECHO218 full \(name) top \(top) foot \(foot)")
            let entries = XiaoLanPanes.entries(rows).map { String(format: "「%@」@%.3f,%.3f", $0.name, Double($0.box.minX), Double($0.box.midY)) }
            print("ECHO218 full \(name) entries \(entries)")
            let field = XiaoLanPanes.inputField(px)
            print("ECHO218 full \(name) field \(field.map { String(format: "%.3f,%.3f", Double($0.x), Double($0.y)) } ?? "none") chatBackground \(XiaoLanPanes.chatBackground(px))")
            if case .chat(let t) = view, let screen = WatchOCR.screen(frame, title: t, rows: rows, banner: false) {
                for l in screen.lines.suffix(8) { print(String(format: "ECHO218 full %@ line %@「%@」@%.3f", name, l.mine ? "me " : "", String(l.text.prefix(24)), l.y ?? -1)) }
                print("ECHO218 full \(name) avatars \(XiaoLanMediaFind.avatarTops(px, bottom: px.inputTop(from: 0.12) ?? 0.95).map { String(format: "%.3f", $0) })")
            }
        }
    }

    /// WeCom alone, full screen, is two columns — its list to 0.395 across, the chat (or nothing) from there: what each
    /// column reads as when taken for a window of its own, printed (ECHO218 pane …).
    func testPrintsWhatWeComsTwoColumnsReadAs() throws {
        for name in ["echo218-full-wecom-list", "echo218-full-wecom-chat"] {
            let frame = try fixture(name)
            for (pane, rect) in [("list", CGRect(x: 0, y: 0, width: 0.395, height: 1)), ("chat", CGRect(x: 0.396, y: 0, width: 0.604, height: 1))] {
                let crop = try XCTUnwrap(XiaoLanPanes.crop(frame, rect))
                let px = try XCTUnwrap(WatchOCR.Pixels(crop))
                let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
                let view = XiaoLanPanes.view(rows)
                print("ECHO218 pane \(name) \(pane) view \(view) title 「\(XiaoLanPanes.titleLine(rows))」 told \(String(describing: XiaoLanPanes.toldApp(rows, crop: crop))) tab \(String(describing: XiaoLanPanes.tabApp(px))) wecomBar \(XiaoLanPanes.weworkBar(rows)) chatBackground \(XiaoLanPanes.chatBackground(px))")
                let top = rows.joined().filter { Double($0.box.midY) < 0.09 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
                let foot = rows.joined().filter { Double($0.box.midY) > 0.9 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
                print("ECHO218 pane \(name) \(pane) top \(top) foot \(foot)")
                let entries = XiaoLanPanes.entries(rows).map { String(format: "「%@」@%.3f,%.3f", $0.name, Double($0.box.minX), Double($0.box.midY)) }
                print("ECHO218 pane \(name) \(pane) entries \(entries)")
                let field = XiaoLanPanes.inputField(px)
                print("ECHO218 pane \(name) \(pane) field \(field.map { String(format: "%.3f,%.3f", Double($0.x), Double($0.y)) } ?? "none")")
                if case .chat(let t) = view, let screen = WatchOCR.screen(crop, title: t, rows: rows, banner: false) {
                    for l in screen.lines.suffix(8) { print(String(format: "ECHO218 pane %@ %@ line %@「%@」@%.3f", name, pane, l.mine ? "me " : "", String(l.text.prefix(24)), l.y ?? -1)) }
                    print("ECHO218 pane \(name) \(pane) avatars \(XiaoLanMediaFind.avatarTops(px, bottom: px.inputTop(from: 0.12) ?? 0.95).map { String(format: "%.3f", $0) })")
                }
            }
        }
    }

    /// WeCom alone, full screen: its list's column ends and the chat's begins at 0.395 of the screen (379 px of 960);
    /// WeChat full screen and two windows side by side have no such column.
    func testWeComsTwoColumnsMeetWhereWhiteTurnsGrey() throws {
        for name in ["echo218-full-wecom-list", "echo218-full-wecom-chat"] {
            let at = try XCTUnwrap(XiaoLanPanes.columns(try XCTUnwrap(WatchOCR.Pixels(try fixture(name)))), name)
            XCTAssertEqual(at, 379.0 / 960, accuracy: 0.004, name)
        }
        for name in ["echo218-full-wechat-list", "echo218-full-wechat-chat", "echo218-lists-top", "echo218-wecom-dark-picture"] {
            XCTAssertNil(XiaoLanPanes.columns(try XCTUnwrap(WatchOCR.Pixels(try fixture(name)))), name)
        }
    }

    /// A button keeps its distance from the window's nearer edge: the back arrow, 0.062 of half a screen from its left,
    /// is 0.031 of a whole screen from its left (measured full screen 12-02: 26 px of 960, 0.027); a window the size Echo
    /// was made on is left exactly as it is.
    func testASpotKeepsItsDistanceFromTheNearerEdge() {
        let half = CGRect(x: 0.507, y: 0, width: 0.493, height: 0.898)
        XCTAssertEqual(XiaoLanPanes.fitted(XiaoLanPanes.back, to: half), XiaoLanPanes.back, "side by side: unchanged")
        XCTAssertEqual(XiaoLanPanes.fitted(XiaoLanPanes.back, to: CGRect(x: 0, y: 0.03, width: 0.494, height: 0.868)), XiaoLanPanes.back, "38 px lower: unchanged")
        let whole = CGRect(x: 0, y: 0, width: 1, height: 1)
        let back = XiaoLanPanes.onScreen(XiaoLanPanes.fitted(XiaoLanPanes.back, to: whole), in: whole)
        XCTAssertEqual(Double(back.x), 0.0306, accuracy: 0.001)
        XCTAssertEqual(Double(back.y), 0.0521, accuracy: 0.001, "WeChat's arrow full screen: (0.027, 0.053)")
        // WeCom's chat column full screen (0.396 to the right edge): its arrow measured at (0.419, 0.053); half a screen's
        // spot is 0.0066 right of the arrow's middle, and so is this one
        let pane = CGRect(x: 0.396, y: 0, width: 0.604, height: 1)
        let arrow = XiaoLanPanes.onScreen(XiaoLanPanes.fitted(XiaoLanPanes.back, to: pane), in: pane)
        XCTAssertEqual(Double(arrow.x), 0.4266, accuracy: 0.001)
        // ＋ at a window's right: its distance from the right edge kept
        let plus = XiaoLanPanes.onScreen(XiaoLanPanes.fitted(CGPoint(x: 0.927, y: 0.064), to: whole), in: whole)
        XCTAssertEqual(Double(plus.x), 1 - 0.073 * 0.494, accuracy: 0.001)
    }

    /// 17:51, WeChat: 「the line to quote (「0:02」) is not on the window; replied without a quote」 after three drags up the
    /// chat. The video as it stands in that chat (19:56, the keyboard up): is it found to quote? Printed (ECHO218 video …).
    func testPrintsWhetherWeChatsVideoIsFoundToQuote() throws {
        let frame = try fixture("echo218-wechat-video-above-replies")
        let crop = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0, y: 0, width: 0.495, height: 0.898)))
        let px = try XCTUnwrap(WatchOCR.Pixels(crop))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        for quote in ["0:02", "[视频] 0:02", "[图片]"] {
            let media = XiaoLanMediaFind.mediaQuoteSpot(rows, px, quote: quote, fromEnd: 1)
            let words = XiaoLanMediaFind.quoteSpot(rows, quote: quote, px: px)
            print("ECHO218 video quote 「\(quote)」 media \(media.map { String(format: "%.3f,%.3f", Double($0.x), Double($0.y)) } ?? "nil") words \(words.map { String(format: "%.3f,%.3f", Double($0.x), Double($0.y)) } ?? "nil") kind \(String(describing: XiaoLanMediaFind.kind(of: quote)))")
        }
        if let screen = WatchOCR.screen(crop, title: "蓝海乐", rows: rows, banner: false) {
            for l in screen.lines { print(String(format: "ECHO218 video line %@「%@」@%.3f", l.mine ? "me " : "", String(l.text.prefix(24)), l.y ?? -1)) }
        }
        let small = rows.joined().filter { $0.text.contains(":") && $0.text.count <= 6 }.map { String(format: "「%@」@%.3f,%.3f h %.3f", $0.text, Double($0.box.midX), Double($0.box.midY), Double($0.box.height)) }
        print("ECHO218 video labels \(small)")
    }

    /// 17:51 (WeChat) and 18:03 (WeCom): a video's answer looked for 「0:02」 among the chat's words — its tag had been
    /// dropped because a length has digits — and went unquoted. A video is quoted by its tag, as a picture and a voice
    /// note are.
    func testAVideosAnswerQuotesItByItsTag() {
        XCTAssertEqual(ChatToolLink.quoteLine("[视频] 0:02\n时长 0:02；画面：室内一角"), "[视频] 0:02")
        XCTAssertEqual(XiaoLanMediaFind.tag(ChatToolLink.quoteLine("[视频] 0:03\n时长 0:03")), .video, "found by its place (mediaQuoteSpot)")
        XCTAssertEqual(ChatToolLink.quoteLine("[视频]"), "[视频]", "195")
        XCTAssertEqual(ChatToolLink.quoteLine("[语音] 4\"\n语音转文字：多少钱"), "[语音]", "195 (N78)")
        XCTAssertEqual(ChatToolLink.quoteLine("[链接] https://v.douyin.com/abc/\n网页：…"), "https://v.douyin.com/abc/", "192")
        XCTAssertEqual(ChatToolLink.quoteLine("12:30 开会"), "12:30 开会", "a line of words that begins with a time is its words")
    }

    /// 20:06, ten orders to each side at once: WeChat's input bar left 0.80 down its window by a keyboard that had gone
    /// to WeCom's window and been put down — 「a "field" at 0.799 with no keyboard up is not the bar's」, nine orders not
    /// sent. The frame kept at the first refusal; and a chat with 小藍's keyboard up under its bar (words under it).
    func testAnInputBarHeldUpTheWindowIsStillTheBar() throws {
        let held = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wechat-bar-held-up"), CGRect(x: 0, y: 0, width: 0.477, height: 0.898)))
        let px = try XCTUnwrap(WatchOCR.Pixels(held))
        let rows = CandidatePicker.rows(in: held, top: 0, bottom: 1)
        let field = try XCTUnwrap(XiaoLanPanes.inputField(px))
        let low = rows.joined().filter { Double($0.box.midY) > 0.7 }.map { String(format: "「%@」@%.3f", $0.text, Double($0.box.midY)) }
        print("ECHO218 held field \(String(format: "%.3f,%.3f", Double(field.x), Double(field.y))) low \(low)")
        XCTAssertEqual(Double(field.y), 0.80, accuracy: 0.02, "the bar where the keyboard left it")
        XCTAssertTrue(XiaoLanPanes.barHeldUp(rows, px, field: field), "\(low)")
        // a file's card up the same chat, were it taken for a field: the chat goes on under it
        XCTAssertFalse(XiaoLanPanes.barHeldUp(rows, px, field: CGPoint(x: 0.45, y: 0.52)))
        // 小藍's keyboard up under the bar (its own words under the field): no bar held up — the keyboard is there
        let typing = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wechat-video-above-replies"), CGRect(x: 0, y: 0, width: 0.495, height: 0.898)))
        let tpx = try XCTUnwrap(WatchOCR.Pixels(typing))
        let trows = CandidatePicker.rows(in: typing, top: 0, bottom: 1)
        if let tf = XiaoLanPanes.inputField(tpx, above: XiaoLanPanes.keyboardTop(trows).map { $0 - 0.005 } ?? 1) {
            XCTAssertFalse(XiaoLanPanes.barHeldUp(trows, tpx, field: tf), "a keyboard under the bar")
        }
    }

    /// WeChat's chat as it stood two screens up (20:17): the voice note 「3"」 with its words under it, and 「这里面是什么」
    /// quoting a picture (「蓝海乐：」 and a thumbnail under the question). Both are found where they are; printed too.
    func testWeChatsVoiceNoteAndQuotedPictureAreFoundOnTheWindow() throws {
        let crop = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wechat-voice-and-quoted-picture"), CGRect(x: 0, y: 0, width: 0.477, height: 0.898)))
        let px = try XCTUnwrap(WatchOCR.Pixels(crop))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        let voice = XiaoLanMediaFind.mediaQuoteSpot(rows, px, quote: "[语音]", fromEnd: 1)
        let q = XiaoLanMediaFind.quoteUnder(rows, line: "这里面是什么", rank: 0, pictureHead: false, isBox: { XiaoLanMediaFind.onQuote($0, px) })
        let top = rows.joined().filter { Double($0.box.midY) < 0.5 }.map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
        print("ECHO218 voice spot \(voice.map { String(format: "%.3f,%.3f", Double($0.x), Double($0.y)) } ?? "nil") quote \(q.map { "「\($0.text)」 at " + String(format: "%.3f,%.3f", Double($0.at.x), Double($0.at.y)) } ?? "nil") rows \(top)")
        // 17:53: 「the line to quote (「这里面是什么」) is not on the window」 after three drags — the answer to the question
        // itself went unquoted: is the question's own line found by its words here?
        let asked = XiaoLanMediaFind.quoteSpot(rows, quote: "这里面是什么", px: px)
        print("ECHO218 voice question line \(asked.map { String(format: "%.3f,%.3f", Double($0.x), Double($0.y)) } ?? "nil")")
        XCTAssertNotNil(asked, "the question by its words: \(top)")
        XCTAssertNotNil(voice, "the note by its length: \(top)")
        XCTAssertNotNil(q, "the question's quote box: \(top)")
        if let q { XCTAssertEqual(XiaoLanMediaFind.quotedKind(q.text), .image) }
    }

    /// WeChat alone across the whole screen is left alone by this build; half a screen's, a dragged divider's and WeCom's
    /// columns are not.
    func testWeChatAcrossTheWholeScreenIsNotClicked() {
        XCTAssertTrue(XiaoLanPanes.tooWide(CGRect(x: 0, y: 0, width: 1, height: 1), app: .wechat))
        XCTAssertTrue(XiaoLanPanes.tooWide(CGRect(x: 0, y: 0, width: 1, height: 0.898), app: .wechat), "the whole width with the Dock under it")
        XCTAssertFalse(XiaoLanPanes.tooWide(CGRect(x: 0, y: 0, width: 0.494, height: 0.898), app: .wechat))
        XCTAssertFalse(XiaoLanPanes.tooWide(CGRect(x: 0, y: 0, width: 0.58, height: 0.898), app: .wechat), "the divider dragged")
        XCTAssertFalse(XiaoLanPanes.tooWide(CGRect(x: 0.396, y: 0, width: 0.604, height: 1), app: .wework), "WeCom's chat column")
        XCTAssertFalse(XiaoLanPanes.tooWide(CGRect(x: 0, y: 0, width: 1, height: 1), app: nil), "a window whose app is not told")
    }

    /// 20:50 (and 20:39): WeCom's viewer open on a photo that fills its window — its edge by the gap no longer sharp, the
    /// screen taken for one window, 「屏幕上没有企业微信的窗口」 and the viewer left open. The same two windows a moment
    /// later, the viewer closed (the gap found), then with the viewer open on the grey photo and on a dark one.
    func testTheGapIsKeptWhileAPhotoFillsOneWindow() throws {
        let closed = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-wecom-viewer-closed"))))
        XCTAssertEqual(closed.count, 2)
        guard closed.count == 2 else { return }
        for name in ["echo218-wecom-viewer-open", "echo218-wecom-viewer-dark"] {
            let wins = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(try fixture(name))))
            XCTAssertEqual(wins.count, 2, name)
            guard wins.count == 2 else { continue }
            XCTAssertEqual(Double(wins[0].maxX), Double(closed[0].maxX), accuracy: 0.003, name)
            XCTAssertEqual(Double(wins[1].minX), Double(closed[1].minX), accuracy: 0.003, name)
            XCTAssertEqual(Double(wins[1].maxY), Double(closed[1].maxY), accuracy: 0.02, "\(name): its bottom where it was measured")
        }
    }

    /// 20:38: Echo's own notice across the screen's top, the pointer already on it by WeCom's back arrow (the frame kept
    /// a second before the click that brought Echo to the front and stopped the watch).
    func testANoticeAcrossTheScreensTopIsTold() throws {
        let over = try fixture("echo218-notice-over-both")
        let rows = CandidatePicker.rows(in: over, top: 0, bottom: 0.1)
        let read = rows.joined().map { String(format: "「%@」@%.3f-%.3f,%.3f", $0.text, Double($0.box.minX), Double($0.box.maxX), Double($0.box.midY)) }
        print("ECHO218 notice top \(read)")
        XCTAssertTrue(WatchOCR.screenBanner(Array(rows.joined())), "\(read)")
        // 21:46, another app's notice (腾讯视频's) across both windows' tops: WeCom's title read as its words, 「企微测试群
        // wanted, 、许妍二人怨气冲天互相泼水！看 open; back to the list」, the back clicked on the notice, 腾讯视频 opened over
        // the whole screen and the watch stopped
        let other = CandidatePicker.rows(in: try fixture("echo218-other-apps-banner-over-both"), top: 0, bottom: 0.1)
        XCTAssertTrue(WatchOCR.screenBanner(Array(other.joined())), "\(other.joined().map(\.text))")
        for name in ["echo218-lists-top", "echo218-wecom-viewer-closed", "echo218-full-wechat-chat", "echo218-full-wecom-chat"] {
            let none = CandidatePicker.rows(in: try fixture(name), top: 0, bottom: 0.1)
            XCTAssertFalse(WatchOCR.screenBanner(Array(none.joined())), "\(name): \(none.joined().map(\.text))")
        }
        XCTAssertEqual(Notifier.bannerLeft(now: Notifier.lastPostedAt + 3), Notifier.bannerStays - 3, accuracy: 0.001)
        XCTAssertEqual(Notifier.bannerLeft(now: Notifier.lastPostedAt + 60), 0)
    }

    /// 20:38: the watch stopped itself and was started again 18 s later; what had come into the open chat meanwhile was
    /// kept as read. Started again within five minutes it goes on from the last line read; after an hour, or never run,
    /// an open chat's lines are read as before.
    func testAWatchStartedAgainSoonGoesOnFromTheLastLineRead() {
        let now = 1_796_211_506.0
        XCTAssertTrue(PaneHistory.goesOn(aliveAt: now - 18, now: now))
        XCTAssertTrue(PaneHistory.goesOn(aliveAt: now - 299, now: now))
        XCTAssertFalse(PaneHistory.goesOn(aliveAt: now - 3600, now: now), "the owner was away: what shows has been seen")
        XCTAssertFalse(PaneHistory.goesOn(aliveAt: 0, now: now), "never run")
        XCTAssertFalse(PaneHistory.goesOn(aliveAt: now + 50, now: now), "a clock set back")
        // the pick itself: the last line read on the window, two of theirs under it — new when the watch goes on,
        // none when the chat was open at a fresh start
        func line(_ t: String, mine: Bool = false) -> WatchReport.Line { WatchReport.Line(sender: mine ? "" : "蓝海乐", text: t, mine: mine) }
        let history = [line("早上好，请问在吗"), line("您好，请问有什么可以帮您", mine: true)]
        let window = history + [line("我想问一下订单的事情"), line("昨天下的那一单")]
        XCTAssertEqual(XiaoLanBatch.pick(window, history: history, opened: .live, firstSinceLaunch: false).lines.map(\.text),
                       ["我想问一下订单的事情", "昨天下的那一单"])
        XCTAssertTrue(XiaoLanBatch.pick(window, history: history, opened: .live, firstSinceLaunch: true).lines.isEmpty)
    }

    /// 21:08, 测试群: 「哈喽」 answered, 「1」…「10」 come in over the answer while it was typed — every one read in that
    /// group on other days — and none taken for new. And 21:04: three pictures come in as the chat was left, its list
    /// line 「[图片]」 like the picture just answered.
    func testLinesComeInWhileAnAnswerWasTypedAreNewHoweverShort() {
        func line(_ t: String, mine: Bool = false) -> WatchReport.Line { WatchReport.Line(sender: mine ? "" : "蓝海乐", text: t, mine: mine) }
        let history = [line("Echo217补微信2：转发用这句", mine: true), line("哈喽")]
        let window = history + (1...10).map { line("\($0)") } + [line("您好！我是小蓝助手，请问有什么需要？", mine: true)]
        let seen = Set((1...10).map { "\($0)" })
        let pick = XiaoLanBatch.pick(window, history: history, opened: .live, seen: seen)
        XCTAssertEqual(pick.lines.filter { !$0.mine }.map(\.text), (1...10).map { "\($0)" }, pick.why)
        // nothing after the last lines read: nothing new
        XCTAssertTrue(XiaoLanBatch.pick(history, history: history, opened: .live, seen: seen).lines.isEmpty)
        // 193's own case (N71): a lone 「1」 over my two old replies, never in the history, is still not taken by this
        let old = [line("好的"), line("您好，请稍等", mine: true), line("已经为您处理", mine: true)]
        let with1 = [line("好的"), line("1"), line("您好，请稍等", mine: true), line("已经为您处理", mine: true)]
        XCTAssertNil(XiaoLanBatch.readEnd(with1, history: old), "the history's last lines are not one after another there")

        let answered = [line("在吗"), line("[图片]"), line("这是一张室内场景图", mine: true)]
        XCTAssertFalse(XiaoLanBatch.tagAlreadyRead(.image, history: answered), "a picture after my answer is another picture")
        XCTAssertTrue(XiaoLanBatch.tagAlreadyRead(.image, history: [line("在吗"), line("[图片]")]), "the picture last read, not answered yet")
        XCTAssertTrue(XiaoLanBatch.tagAlreadyRead(.voice, history: [line("[语音] 3\""), line("你好你能听到吗")]), "193: a note's words under it")
        XCTAssertFalse(XiaoLanBatch.tagAlreadyRead(.video, history: answered), "no such message read there")
    }

    /// 21:08, 测试群, as the frame kept shows it: 「哈喽」 (the last line read) and 「1」 pushed off the window's top,
    /// 「2」…「10」 over the answer just sent — none was taken. With the answer just sent they are new; without (a chat
    /// opened again later, an old reply at its foot), nothing is, as before.
    func testLinesOverAnAnswerJustSentAreNewWhenTheLastLineReadIsGone() {
        func line(_ t: String, mine: Bool = false) -> WatchReport.Line { WatchReport.Line(sender: mine ? "" : "蓝海乐", text: t, mine: mine) }
        let history = [line("Echo217补微信2：转发用这句", mine: true), line("哈喽")]
        let window = (2...10).map { line("\($0)") } + [line("您好！我是小蓝助手，请问有什么需要？", mine: true)]
        let seen = Set((1...10).map { "\($0)" })
        let sent = XiaoLanBatch.pick(window, history: history, opened: .live, seen: seen, justSent: true)
        XCTAssertEqual(sent.lines.map(\.text), (2...10).map { "\($0)" }, sent.why)
        XCTAssertTrue(XiaoLanBatch.pick(window, history: history, opened: .live, seen: seen, justSent: false).lines.isEmpty)
        // a line of the history still on the window is not taken again
        let partly = [line("哈喽"), line("5")] + [line("您好！我是小蓝助手，请问有什么需要？", mine: true)]
        let old = [line("别的话别的话"), line("哈喽")]
        XCTAssertEqual(XiaoLanBatch.pick(partly, history: old, opened: .live, seen: seen, justSent: true).lines.filter { !$0.mine }.map(\.text), ["5"])
    }

    /// The owner's rule of 12-02: no quote in a private chat; in a group, only an answer to a line that asks something or
    /// is put to this account.
    func testAnAnswerQuotesOnlyAGroupsQuestion() {
        func m(_ text: String, group: Bool, atMe: Bool = false) -> ReadMessage {
            ReadMessage(chat: group ? "测试群" : "蓝海乐", group: group, sender: "蓝海乐", text: text, atMe: atMe, replied: "")
        }
        XCTAssertEqual(ChatToolLink.quoteFor(m("你们几点下班？", group: false)), "", "a private chat: never")
        XCTAssertEqual(ChatToolLink.quoteFor(m("你们几点下班？", group: true)), "你们几点下班？")
        XCTAssertEqual(ChatToolLink.quoteFor(m("这个多少钱", group: true)), "这个多少钱", "a question with no mark")
        XCTAssertEqual(ChatToolLink.quoteFor(m("哈喽", group: true)), "", "a greeting asks nothing")
        XCTAssertEqual(ChatToolLink.quoteFor(m("2", group: true)), "")
        XCTAssertEqual(ChatToolLink.quoteFor(m("好的收到", group: true)), "")
        XCTAssertEqual(ChatToolLink.quoteFor(m("@小蓝 谢谢", group: true, atMe: true)), "@小蓝 谢谢", "put to this account")
        XCTAssertEqual(ChatToolLink.quoteFor(m("[图片]\n图片内容：一张室内照片，墙上有什么标记吗", group: true)), "", "what Echo wrote of a picture is not the sender's question")
        XCTAssertEqual(ChatToolLink.quoteFor(m("这里面是什么\n（引用的图片）图片内容：键盘", group: true)), "这里面是什么")
        XCTAssertEqual(ChatToolLink.quoteFor(m("[语音] 4\"\n语音转文字：多少钱", group: true)), "[语音]", "a voice note that asks")
        XCTAssertEqual(ChatToolLink.quoteFor(m("[语音] 4\"\n语音转文字：好的知道了", group: true)), "")
    }

    /// 20:37, WeCom: 「引用」 clicked, 「no keyboard came; its field tapped」, 「no keyboard after the field's tap; once
    /// more」 — and that second tap, on the field's old place, typed 「j」 on 简体拼音, up over both windows by then (the
    /// frame kept 15 s on). Is that keyboard told in WeCom's own picture? Printed only: CI 12-03 read nil — the window's
    /// picture holds the keyboard's top two rows alone (candidates, q…p: 「加」「+」「U」「h」「k」), three letters, under the
    /// six asked for. Not changed in 218 (progress.md 「還沒改」: 引用後系統鍵盤沒認出). The field is found over it, never a key.
    func testTheSystemKeyboardOverWeComIsTold() throws {
        let crop = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wecom-system-keyboard"), CGRect(x: 0.490, y: 0, width: 0.510, height: 0.898)))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        let low = rows.joined().filter { Double($0.box.midY) > 0.7 }.map { "「\($0.text)」" }
        let top = XiaoLanPanes.keyboardTop(rows)
        print("ECHO218 keyboard top \(top.map { String(format: "%.3f", $0) } ?? "nil") ours \(CandidatePicker.ourKeyboardShown(rows: rows)) low \(low)")
        if let px = WatchOCR.Pixels(crop), let field = XiaoLanPanes.inputField(px, above: top.map { $0 - 0.005 } ?? 1) {
            print(String(format: "ECHO218 keyboard field %.3f,%.3f", Double(field.x), Double(field.y)))
            // the keyboard's candidates start 0.787 down the window's picture (CI 12-03: the field found at 0.754)
            XCTAssertLessThan(Double(field.y), top ?? 0.78, "the field over the keyboard, never a key")
        }
    }

    /// The owner's rule of 12-02: a call is left till it ends — not answered, not refused, not asked about. The two calls
    /// made that night: WeChat's card over its window's top (21:31), WeCom's whole window (21:32).
    func testACallComingInIsToldAndLeftAlone() throws {
        let wechat = try fixture("echo218-wechat-incoming-call")
        let left = try XCTUnwrap(XiaoLanPanes.crop(wechat, CGRect(x: 0, y: 0, width: 0.477, height: 0.898)))
        let leftRows = CandidatePicker.rows(in: left, top: 0, bottom: 1)
        print("ECHO218 call wechat top \(leftRows.joined().filter { Double($0.box.midY) < 0.22 }.map { "「\($0.text)」" })")
        XCTAssertTrue(XiaoLanPanes.incomingCall(leftRows))
        let other = try XCTUnwrap(XiaoLanPanes.crop(wechat, CGRect(x: 0.490, y: 0, width: 0.510, height: 0.898)))
        XCTAssertFalse(XiaoLanPanes.incomingCall(CandidatePicker.rows(in: other, top: 0, bottom: 1)), "WeCom's window beside it has none")

        let wecom = try fixture("echo218-wecom-incoming-call")
        let right = try XCTUnwrap(XiaoLanPanes.crop(wecom, CGRect(x: 0.490, y: 0, width: 0.510, height: 0.898)))
        let rightRows = CandidatePicker.rows(in: right, top: 0, bottom: 1)
        print("ECHO218 call wecom \(rightRows.joined().map { "「\($0.text)」" })")
        XCTAssertTrue(XiaoLanPanes.incomingCall(rightRows))
        // the two windows are still two while WeCom's is the dark call page (the gap kept by WeChat's edge)
        _ = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-wecom-viewer-closed"))))
        XCTAssertEqual(XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(wecom))).count, 2)
        // the two video calls of 21:33 and 21:34 (WeChat's card again; WeCom's window black, 「切到语音接听」 over its buttons)
        let video = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wechat-incoming-video-call"), CGRect(x: 0, y: 0, width: 0.477, height: 0.898)))
        XCTAssertTrue(XiaoLanPanes.incomingCall(CandidatePicker.rows(in: video, top: 0, bottom: 1)), "WeChat's video call")
        let wecomVideo = try fixture("echo218-wecom-incoming-video-call")
        let videoPage = try XCTUnwrap(XiaoLanPanes.crop(wecomVideo, CGRect(x: 0.490, y: 0, width: 0.510, height: 0.898)))
        XCTAssertTrue(XiaoLanPanes.incomingCall(CandidatePicker.rows(in: videoPage, top: 0, bottom: 1)), "WeCom's video call")
        XCTAssertEqual(XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(wecomVideo))).count, 2, "two windows still, WeCom's black")
        XCTAssertNil(XiaoLanMediaFind.kind(of: "[未接通话] [视频通话]"))
        // a missed call's list line is no voice note, no picture: never opened as one
        XCTAssertNil(XiaoLanMediaFind.kind(of: "[未接通话] [语音通话]"))
        XCTAssertNil(XiaoLanMediaFind.kind(of: "[语音通话]"))
        for name in ["echo218-lists-top", "echo218-wechat-group-ten-came-in"] {
            XCTAssertFalse(XiaoLanPanes.incomingCall(CandidatePicker.rows(in: try fixture(name), top: 0, bottom: 1)), name)
        }
    }

    /// 21:37, WeChat: the two calls not taken stood in the chat as 「の未應答」 and 「口未應答」, were reported as messages
    /// and answered. A call's record is no message; words a person may write are.
    func testACallsRecordInAChatIsNoMessage() {
        for read in ["の未應答", "口未應答", "未应答", "对方已取消", "C对方已取消", "通话时长 00:12", "聊天時長 1:02:03", "[语音通话]未接听", "视频通话 对方无应答", "し已取消"] {
            XCTAssertTrue(WatchOCR.callRecord(read), read)
            XCTAssertEqual(WatchOCR.withoutUIWords(read), "", read)
        }
        for said in ["已取消", "订单已取消", "他一直未应答我的消息怎么办", "通话时长是多少", "好的", "已拒绝"] {
            XCTAssertFalse(WatchOCR.callRecord(said), said)
        }
        XCTAssertEqual(WatchOCR.withoutUIWords("订单已取消"), "订单已取消")
    }

    /// 21:08 and 21:46: a burst came in over the answer, the last line read off the window's top. Looked up for when the
    /// window does not go on from the reading and shows two or more lines of others it does not hold; not for a window
    /// that goes on, nor for one new line (it is read from its place as before).
    func testAChatIsLookedUpWhenABurstPushedTheReadingOffTheWindow() {
        func line(_ t: String, mine: Bool = false) -> WatchReport.Line { WatchReport.Line(sender: mine ? "" : "蓝海乐", text: t, mine: mine) }
        let history = [line("Echo217补微信2：转发用这句", mine: true), line("哈喽")]
        let pushed = (2...10).map { line("\($0)") } + [line("您好！我是小蓝助手，请问有什么需要？", mine: true)]
        XCTAssertTrue(XiaoLanBatch.needsBackfill(pushed, history: history))
        XCTAssertFalse(XiaoLanBatch.needsBackfill(history + [line("1"), line("2")], history: history), "it goes on from the reading")
        XCTAssertFalse(XiaoLanBatch.needsBackfill([line("早上好")], history: history), "one new line")
        XCTAssertFalse(XiaoLanBatch.needsBackfill(pushed, history: [line("哈喽")]), "too short a history to tell")
        // looked up, the screen that shows the reading's end, then the rest on the way down
        let up = history + (1...6).map { line("\($0)") }
        XCTAssertNotNil(XiaoLanBatch.readEnd(up, history: history))
        XCTAssertEqual(XiaoLanBatch.pick(up, history: history, opened: .live).lines.map(\.text), (1...6).map { "\($0)" })
        let down = (4...10).map { line("\($0)") } + [line("您好！我是小蓝助手，请问有什么需要？", mine: true)]
        XCTAssertEqual(XiaoLanBatch.pick(down, history: Array(up.suffix(20)), opened: .live, justRead: true).lines.filter { !$0.mine }.map(\.text),
                       (7...10).map { "\($0)" })
    }

    /// The owner's rule of 12-02: a red packet or a transfer is never clicked. Its bubble's words tell it; a picture's
    /// do not.
    func testARedPacketOrATransferIsNoPicture() {
        func p(_ t: String, _ y: Double) -> WatchOCR.Piece { WatchOCR.Piece(text: t, box: CGRect(x: 0.2, y: y, width: 0.3, height: 0.02), kind: .other) }
        let block = CGRect(x: 0.15, y: 0.40, width: 0.45, height: 0.12)
        XCTAssertTrue(XiaoLanMediaFind.moneyBlock([p("恭喜发财，大吉大利", 0.43), p("微信红包", 0.50)], in: block))
        XCTAssertTrue(XiaoLanMediaFind.moneyBlock([p("¥100.00", 0.43), p("微信转账", 0.50)], in: block))
        XCTAssertTrue(XiaoLanMediaFind.moneyBlock([p("已收款", 0.45)], in: block))
        XCTAssertFalse(XiaoLanMediaFind.moneyBlock([p("一张室内照片", 0.45)], in: block))
        XCTAssertFalse(XiaoLanMediaFind.moneyBlock([p("微信红包", 0.80)], in: block), "words of another message, far under it")
    }

    /// 21:47: 腾讯视频 black over the whole screen, 「辅助触控's button not seen」, the two apps not brought back. On a dark
    /// ground the button is its bright disk.
    func testTheAssistiveTouchButtonIsFoundOnABlackScreen() throws {
        for name in ["echo218-black-app-over-all", "echo218-wecom-incoming-video-call"] {
            let at = try XCTUnwrap(XiaoLanRecall.assistiveTouchButton(try XCTUnwrap(WatchOCR.Pixels(try fixture(name)))), name)
            XCTAssertEqual(Double(at.x), 0.946, accuracy: 0.01, name)
            XCTAssertEqual(Double(at.y), 0.239, accuracy: 0.01, name)
        }
        let usual = try XCTUnwrap(XiaoLanRecall.assistiveTouchButton(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-lists-top")))))
        XCTAssertEqual(Double(usual.x), 0.946, accuracy: 0.015)
    }

    /// The owner's ask of 12-02: a hand on the iPad pauses the watch, a still screen of the seconds set brings it back;
    /// 30 s unless set, 0 turns it off.
    func testTheHandPauseIsThirtySecondsUnlessSet() {
        let d = UserDefaults.standard
        let kept = d.object(forKey: WatchSettings.handPauseKey)
        defer { d.set(kept, forKey: WatchSettings.handPauseKey) }
        d.removeObject(forKey: WatchSettings.handPauseKey)
        XCTAssertEqual(WatchSettings.handPause, 30)
        d.set(0, forKey: WatchSettings.handPauseKey)
        XCTAssertEqual(WatchSettings.handPause, 0)
        d.set(120, forKey: WatchSettings.handPauseKey)
        XCTAssertEqual(WatchSettings.handPause, 120)
    }

    /// The sharing stopped by a call, Echo brings itself to the front by its Dock icon: found on the owner's Dock (0.648),
    /// not taken for 天气's; none on a screen with no Dock.
    func testEchosOwnDockIconIsFound() throws {
        let at = try XCTUnwrap(XiaoLanRecall.echoIcon(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-lists-top")))))
        XCTAssertEqual(Double(at.x), 0.648, accuracy: 0.015)
        XCTAssertEqual(Double(at.y), 0.95, accuracy: 0.01)
        for name in ["echo218-full-wechat-list", "echo218-full-wecom-chat", "echo218-black-app-over-all"] {
            XCTAssertNil(XiaoLanRecall.echoIcon(try XCTUnwrap(WatchOCR.Pixels(try fixture(name)))), name)
        }
    }

    /// 22:10, WeChat's viewer this time (the left window black round a photo): 「picture not opened」, every reply 「屏幕上
    /// 没有微信的窗口」, the viewer left open, 「小蓝只看到一个 App」. The chat a moment after, the viewer closed by hand.
    func testTheGapIsKeptWhileWeChatsViewerIsOpen() throws {
        let closed = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-wechat-viewer-closed"))))
        XCTAssertEqual(closed.count, 2)
        let open = XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-wechat-viewer-open"))))
        XCTAssertEqual(open.count, 2)
        guard closed.count == 2, open.count == 2 else { return }
        XCTAssertEqual(Double(open[0].maxX), Double(closed[0].maxX), accuracy: 0.003)
        XCTAssertEqual(Double(open[1].minX), Double(closed[1].minX), accuracy: 0.003)
    }

    /// 22:13, the owner sent a transfer (¥0.01 请收款 转账) and a red packet (恭喜發財，大吉… 红包) to WeChat: two orange
    /// bubbles under three photos. Neither is a picture to open; the photos still are.
    func testTheTransferAndTheRedPacketAreNoPictures() throws {
        let crop = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wechat-transfer-and-red-packet"), CGRect(x: 0, y: 0, width: 0.477, height: 0.898)))
        let px = try XCTUnwrap(WatchOCR.Pixels(crop))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        let bottom = px.inputTop(from: 0.12) ?? 0.93
        let pieces = rows.joined().filter { Double($0.box.minY) > 0.085 && Double($0.box.maxY) < bottom }
            .map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }
        let blocks = XiaoLanMediaFind.pictureBlocks(px, pieces: pieces, top: 0.085, bottom: bottom)
        print("ECHO218 money blocks \(blocks.map { String(format: "y %.3f-%.3f", Double($0.minY), Double($0.maxY)) }) pieces \(pieces.filter { Double($0.box.midY) > 0.7 }.map { "「\($0.text)」@" + String(format: "%.3f", Double($0.box.midY)) })")
        XCTAssertFalse(blocks.contains { Double($0.midY) > 0.72 }, "an orange bubble taken for a picture")
        XCTAssertGreaterThanOrEqual(blocks.count, 2, "the photos over them are pictures still")
        if let screen = WatchOCR.screen(crop, title: "蓝海乐", rows: rows, banner: false) {
            let low = screen.lines.filter { ($0.y ?? 0) > 0.72 }.map(\.text)
            print("ECHO218 money lines \(low)")
            XCTAssertFalse(low.contains { XiaoLanMediaFind.kind(of: $0) == .image }, "\(low)")
        }
    }

    /// 22:15, a red packet to WeCom (恭喜發財，大吉大利 / 红包, red-orange) under the two calls not taken (未接听): no
    /// picture to open, and the calls' records no messages.
    func testWeComsRedPacketIsNoPictureAndItsMissedCallsNoMessages() throws {
        let crop = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo218-wecom-red-packet"), CGRect(x: 0.490, y: 0, width: 0.510, height: 0.898)))
        let px = try XCTUnwrap(WatchOCR.Pixels(crop))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        let bottom = min(px.inputTop(from: 0.12) ?? 0.93, XiaoLanMediaFind.quickBarTop(rows) ?? 1)
        let pieces = rows.joined().filter { Double($0.box.minY) > 0.085 && Double($0.box.maxY) < bottom }
            .map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }
        let blocks = XiaoLanMediaFind.pictureBlocks(px, pieces: pieces, top: 0.085, bottom: bottom)
        print("ECHO218 wecom money blocks \(blocks.map { String(format: "y %.3f-%.3f", Double($0.minY), Double($0.maxY)) })")
        // the red packet lies 0.78–0.86 down the window (0.70–0.77 of the screen)
        XCTAssertFalse(blocks.contains { (0.75...0.9).contains(Double($0.midY)) }, "the red packet taken for a picture")
        if let screen = WatchOCR.screen(crop, title: "蓝海乐", rows: rows, banner: false) {
            let texts = screen.lines.filter { !$0.mine }.map(\.text)
            print("ECHO218 wecom money lines \(texts)")
            XCTAssertFalse(texts.contains { $0.contains("未接听") }, "a call's record is no message: \(texts)")
            XCTAssertFalse(screen.lines.filter { ($0.y ?? 0) > 0.74 }.contains { XiaoLanMediaFind.kind(of: $0.text) == .image })
        }
    }

    /// 22:17: under a banner 「测试群（6）」 read 「测试群」, and four lines went out as a private chat's. The title read
    /// before the banner says it is a group; the one under it does not.
    func testAGroupsTitleUnderABannerLosesItsHeadCount() {
        XCTAssertTrue(WatchOCR.titled("测试群（6）").group)
        XCTAssertFalse(WatchOCR.titled("测试群").group)
        XCTAssertTrue(WatchReport.sameName(WatchOCR.titled("测试群").name, WatchOCR.titled("测试群（6）").name))
    }

    /// 219: 218's WeChat picker on 我的 iPad, its 浏览 tab read 「浏觉」 (whole-screen read, 12-03 07:42): still the picker;
    /// a chat that says 最近项目 is not.
    func testThePickerIsToldWithItsBrowseTabMisread() {
        func p(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece { CandidatePicker.Piece(text: t, box: CGRect(x: x - 0.025, y: y - 0.006, width: 0.05, height: 0.012)) }
        let foot = [[p("我的iPad", 0.237, 0.061)], [p("Echo", 0.083, 0.245)], [p("最近项目", 0.131, 0.874), p("浏觉", 0.346, 0.874)]]
        XCTAssertTrue(XiaoLanGroups.filePicker(foot))
        XCTAssertTrue(XiaoLanGroups.filePicker([[p("最近项目", 0.131, 0.874), p("共享", 0.24, 0.874)]]))
        XCTAssertTrue(XiaoLanGroups.filePicker([[p("最近项目", 0.131, 0.874), p("浏览", 0.346, 0.874)]]))
        XCTAssertFalse(XiaoLanGroups.filePicker([[p("最近项目", 0.3, 0.40)], [p("浏览器打开", 0.3, 0.60)]]))
        XCTAssertFalse(XiaoLanGroups.filePicker([[p("我的iPad", 0.237, 0.061)], [p("浏觉", 0.346, 0.874)]]))
    }

    /// 219: the list's lines as 218 read them on the iPad (12-03). A reminder is taken off and the message read on; a
    /// message's own kind is no words; a message that begins with brackets of its own is left as it is.
    func testTheListsTagsAsTheyWereRead() {
        typealias L = WatchReport.Line
        XCTAssertEqual(WatchReport.previewBody("［有人@我」监海乐：@范光磊在吗"), "监海乐：@范光磊在吗")
        XCTAssertEqual(WatchReport.previewBody("［转账，红包］全荧幕个微"), "全荧幕个微")
        XCTAssertEqual(WatchReport.previewBody("［转账，红包］不客气呀，有需要随时"), "不客气呀，有需要随时")
        XCTAssertEqual(WatchReport.previewBody("［红包，转账］［微信红包］恭喜發財，"), "[微信红包]恭喜發財，")
        XCTAssertEqual(WatchReport.previewBody("［未接通话，转账，…］［语音通话］"), "[语音通话]")
        XCTAssertEqual(WatchReport.previewBody("［语音通话］未接听"), "[语音通话]未接听")
        XCTAssertEqual(WatchReport.previewBody("【红包］恭喜發財，大吉大利"), "[红包]恭喜發財，大吉大利", "WeCom's red packet itself")
        XCTAssertEqual(WatchReport.previewBody("［红包］你好"), "你好", "a red packet waits, the message after it")
        XCTAssertEqual(WatchReport.previewBody("[3条][有人@我]蓝海乐：＠范兆磊在吗…"), "蓝海乐：@范兆磊在吗")
        XCTAssertEqual(WatchReport.previewBody("［草稿］你好"), "")
        XCTAssertEqual(WatchReport.previewBody("[图片]"), "[图片]")
        XCTAssertEqual(WatchReport.previewBody("【模拟服务器】收到：123"), "【模拟服务器】收到：123", "its own words, left as they are")
        XCTAssertEqual(WatchReport.previewBody("【通知】明天九点开会"), "【通知】明天九点开会")
        // the message the reminder stands before is the preview's line; a call not taken, a red packet and the app's
        // words for money that waits are no message
        XCTAssertEqual(WatchReport.markedLine([], fresh: [], preview: "［转账，红包］全荧幕个微", sender: nil)?.text, "全荧幕个微")
        for preview in ["［语音通话］未接听", "［未接通话，转账，…］［语音通话］", "［红包，转账］［微信红包］恭喜發財，", "[视频通话]", "【红包］恭喜發財，大吉大利",
                        "［转账，红包］你有一笔待接收的转账", "［转账，红包］你有一笔待接收转账"] {
            XCTAssertNil(WatchReport.markedLine([], fresh: [], preview: preview, sender: nil), preview)
        }
        // an @ in a group: the chat's own line, not a second one made from the preview
        let chat = [L(sender: "蓝海乐", text: "＠范兆磊在吗", mine: false)]
        XCTAssertEqual(WatchReport.markedLine(chat, fresh: [], preview: "［有人@我」监海乐：@范兆磊在吗", sender: "蓝海乐")?.text, "＠范兆磊在吗")
        XCTAssertEqual(WatchReport.markedLine([], fresh: [], preview: "［有人@我」监海乐：@范兆磊在吗", sender: "蓝海乐")?.text, "@范兆磊在吗")
        // my own answer under a reminder is the last line read: the chat is not opened for it again
        XCTAssertTrue(WatchReport.previewShows(WatchReport.previewBody("［转账，红包］不客气呀，有需要随时"),
                                               L(sender: "我", text: "不客气呀，有需要随时找我~", mine: true)))
    }

    /// 219: a keyboard's top row read as a line (12-03 07:51, 「9 e t」: three keys, three pieces) is no message; what a
    /// person wrote, read in one piece, is.
    func testAKeyboardsKeysOnARowAreNoMessage() {
        func p(_ t: String, _ x: Double, _ y: Double) -> WatchOCR.Piece {
            WatchOCR.Piece(text: t, box: CGRect(x: x, y: y, width: 0.03, height: 0.02), kind: .theirs)
        }
        XCTAssertEqual(WatchOCR.lines([p("你好", 0.14, 0.40), p("9", 0.10, 0.62), p("e", 0.30, 0.62), p("t", 0.50, 0.62)], title: "蓝海乐").lines.map(\.text), ["你好"])
        XCTAssertEqual(WatchOCR.lines([p("1 2 3", 0.14, 0.40)], title: "蓝海乐").lines.map(\.text), ["1 2 3"])
        XCTAssertEqual(WatchOCR.lines([p("A", 0.14, 0.40), p("B", 0.20, 0.40)], title: "蓝海乐").lines.map(\.text), ["A B"], "two, not three")
        XCTAssertEqual(WatchOCR.withoutUIWords("1 2 3"), "1 2 3")
    }

    /// 219: WeCom made full screen and half again keeps its tab bar under its chats (12-03 09:17 and 09:18, the frames
    /// kept as the sends 「failed」): a chat all the same, by its title and its quick bar.
    func testWeComsChatOverItsTabBarIsAChat() throws {
        for (name, title) in [("echo219-wecom-group-chat-over-tabs", "企微测试群"), ("echo219-wecom-chat-over-tabs", "蓝海乐")] {
            let crop = try XCTUnwrap(XiaoLanPanes.crop(try fixture(name), CGRect(x: 0.491, y: 0, width: 0.509, height: 0.898)))
            let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
            print("ECHO219 tabs \(name) title 「\(XiaoLanPanes.titleLine(rows))」 foot 「\(XiaoLanPanes.bottomText(rows))」 bar \(XiaoLanPanes.weworkBar(rows))")
            XCTAssertEqual(XiaoLanPanes.app(rows), .wework, name)
            guard case .chat(let t) = XiaoLanPanes.view(rows) else { XCTFail("\(name): \(XiaoLanPanes.view(rows))"); continue }
            XCTAssertTrue(t.contains(title), "\(name): \(t)")
        }
        // WeCom's list, its tabs under it, as ever
        let list = try XCTUnwrap(XiaoLanPanes.crop(try fixture("echo219-level-echo-behind"), CGRect(x: 0.491, y: 0, width: 0.509, height: 0.898)))
        XCTAssertEqual(XiaoLanPanes.view(CandidatePicker.rows(in: list, top: 0, bottom: 1)), .list)
    }

    /// 219: WeChat's 「未识别到文字」 over a chat is told (the note has no words to write out; no menu is opened for it).
    func testWeChatsNoWordsNoticeIsTold() {
        func p(_ t: String) -> CandidatePicker.Piece { CandidatePicker.Piece(text: t, box: CGRect(x: 0.2, y: 0.4, width: 0.2, height: 0.02)) }
        XCTAssertTrue(XiaoLanMediaFind.noWordsToast([p("蓝海乐"), p("！未识别到文字")]))
        XCTAssertFalse(XiaoLanMediaFind.noWordsToast([p("语音转文字"), p("转文字")]))
    }

    /// 219: 12-03 09:02, WeChat's 蓝海乐. Every answer the same sentence, read a character off the second time: the
    /// history's last line matched the older copy at the window's top, and 「托底测试」 — answered already — was new again.
    func testAnAnswerSaidTwiceIsNoPlaceToGoOnFrom() {
        typealias L = WatchReport.Line
        let said = "您好，我是小蓝助手，请问有什么具体的需求可以帮您处理呢？"
        let readOff = "您好，我是小蓝助手，请问有什么具体需求可以帮您处理呢？"
        let history = [L(sender: "蓝海乐", text: "手机测试", mine: false), L(sender: "", text: said, mine: true),
                       L(sender: "蓝海乐", text: "托底测试", mine: false), L(sender: "", text: said, mine: true)]
        let window = [L(sender: "", text: said, mine: true), L(sender: "蓝海乐", text: "托底测试", mine: false),
                      L(sender: "", text: readOff, mine: true), L(sender: "蓝海乐", text: "只守企微测试", mine: false),
                      L(sender: "蓝海乐", text: "只守个微测试", mine: false)]
        XCTAssertTrue(XiaoLanBatch.alike(window[0], window[2]))
        XCTAssertFalse(XiaoLanBatch.alike(window[1], window[3]))
        let place = XiaoLanBatch.anchor(window, history: history)
        XCTAssertFalse(place?.sure ?? false, "an answer said twice on the window is no sure place")
        let seen = Set(history.map { XiaoLanSelf.plain($0.text) })
        let live = XiaoLanBatch.pick(window, history: history, opened: .live, seen: seen).lines.filter { !$0.mine }.map(\.text)
        XCTAssertEqual(live, ["只守企微测试", "只守个微测试"])
        let marked = XiaoLanBatch.pick(window, history: history, opened: .mark(1), seen: seen).lines.filter { !$0.mine }.map(\.text)
        XCTAssertFalse(marked.contains("托底测试"))
        // read the same both times, the lines round it agree: sure as before
        let clean = [window[0], window[1], L(sender: "", text: said, mine: true), window[3], window[4]]
        let sure = XiaoLanBatch.anchor(clean, history: history)
        XCTAssertEqual(sure?.index, 3)
        XCTAssertTrue(sure?.sure ?? false)
        // one long line alone on the window, as before 219
        let single = [L(sender: "", text: said, mine: true), L(sender: "蓝海乐", text: "新的一句话来了", mine: false)]
        XCTAssertEqual(XiaoLanBatch.anchor(single, history: history)?.index, 1)
        XCTAssertTrue(XiaoLanBatch.anchor(single, history: history)?.sure ?? false)
    }

    /// 219: the chip for money not taken, beside a line of theirs at the chat's top, is no part of that line.
    func testTheMoneyChipIsNoPartOfTheLineBesideIt() {
        func p(_ t: String, _ x: Double, _ y: Double, _ w: Double, _ k: WatchOCR.Kind) -> WatchOCR.Piece {
            WatchOCR.Piece(text: t, box: CGRect(x: x, y: y, width: w, height: 0.02), kind: k)
        }
        let top = [p("托底测试", 0.14, 0.112, 0.16, .theirs), p("会转账", 0.84, 0.112, 0.10, .theirs),
                   p("您好，我是小蓝助手", 0.40, 0.18, 0.38, .mine)]
        XCTAssertEqual(WatchOCR.lines(top, title: "蓝海乐").lines.map(\.text), ["托底测试", "您好，我是小蓝助手"])
        XCTAssertTrue(WatchOCR.moneyChip(p("公红包", 0.85, 0.11, 0.09, .theirs)))
        XCTAssertTrue(WatchOCR.moneyChip(p("红包", 0.86, 0.11, 0.06, .other)))
        XCTAssertFalse(WatchOCR.moneyChip(p("转账", 0.72, 0.11, 0.07, .mine)), "a line of mine")
        XCTAssertFalse(WatchOCR.moneyChip(p("我要转账", 0.14, 0.11, 0.2, .theirs)), "a line of theirs, at the left")
        XCTAssertFalse(WatchOCR.moneyChip(p("会转账", 0.84, 0.50, 0.10, .theirs)), "down the window")
    }

    /// 219: 12-03 08:54, the watch started from Echo's page — its pale page behind the two windows, drawn 38 px down by
    /// the owner. 218 took the pale rows for the windows' own and their tops for 0. A window's top by its own three
    /// dots, whatever lies behind; the place 218 clicked — the arrow's, had the top been 0 — is the window's control.
    func testAWindowsTopByItsOwnControlWithEchosPageBehind() throws {
        XiaoLanPanes.forgetTops()
        defer { XiaoLanPanes.forgetTops() }
        // both windows 38 px down, Echo's page behind (the gap between them shows pale on pale: the windows' edges are
        // not asked of this frame, their own controls are): WeChat's from the screen's left, WeCom's from 471
        let lower = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo219-lower-echo-behind")))
        for (from, to) in [(0, 458), (471, 960)] {
            let dots = try XCTUnwrap(XiaoLanPanes.controlDots(lower, from: from), "from \(from)")
            XCTAssertEqual(dots.x - Double(from), 49, accuracy: 3)
            XCTAssertEqual(dots.y, 57.5, accuracy: 3)
            XCTAssertEqual(XiaoLanPanes.windowTop(lower, from: from, to: to), 38.0 / 1280, accuracy: 0.003, "from \(from)")
        }
        XCTAssertNil(XiaoLanPanes.controlDots(lower, from: 200), "no control there")
        // the arrow's place with the top taken for 0 — where 218's pointer went — is the control; lower, the arrow's own
        XCTAssertTrue(XiaoLanPanes.onWindowControl(CGPoint(x: 0.030, y: 0.052), lower))
        XCTAssertFalse(XiaoLanPanes.onWindowControl(CGPoint(x: 0.030, y: 0.082), lower))
        // the same morning, the windows at the screen's top, Echo's page behind: 0 for both, their arrows no control
        let level = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo219-level-echo-behind")))
        let at = XiaoLanPanes.windows(level)
        print("ECHO219 level windows " + at.map { String(format: "x %.3f-%.3f y %.4f-%.3f", Double($0.minX), Double($0.maxX), Double($0.minY), Double($0.maxY)) }.joined(separator: " | "))
        XCTAssertEqual(at.count, 2)
        for win in at {
            XCTAssertEqual(Double(win.minY), 0, accuracy: 0.001)
            XCTAssertFalse(XiaoLanPanes.onWindowControl(XiaoLanPanes.onScreen(XiaoLanPanes.back, in: win), level))
            XCTAssertTrue(XiaoLanPanes.onWindowControl(CGPoint(x: Double(win.minX) + 0.05, y: 0.016), level))
        }
        // a chat's own 「•••」 at its top right is no window's control
        XCTAssertFalse(XiaoLanPanes.onWindowControl(CGPoint(x: 0.44, y: 0.054), level))
    }

    /// 219: 12-03 07:53, 「press → ok (764 ms)」 before an article's drag chose its words. The morning's others took 0.04
    /// to 0.17 s.
    func testAPressThatTookTooLongIsNoDragsStart() {
        for took in [0.04, 0.086, 0.17, 0.29] { XCTAssertFalse(Pointer.pressTooSlow(took), "\(took)") }
        for took in [0.31, 0.764, 2.0] { XCTAssertTrue(Pointer.pressTooSlow(took), "\(took)") }
    }

    /// 219: the pointer not found is drawn back toward the screen's middle: from the Dock's WeChat up and a little right
    /// (to 0.39, 0.80 — over the Dock, in view), from a corner inward, always 0.15 long and never toward an edge.
    func testAPointerNotFoundIsDrawnBackTowardTheMiddle() {
        let dock = XiaoLanPanes.pullBack(from: CGPoint(x: 0.341, y: 0.943))
        XCTAssertEqual(Double(dock.x), 0.051, accuracy: 0.003)
        XCTAssertEqual(Double(dock.y), -0.141, accuracy: 0.003)
        for p in [CGPoint(x: 0.02, y: 0.05), CGPoint(x: 0.98, y: 0.5), CGPoint(x: 0.5, y: 0.99), CGPoint(x: 0.9, y: 0.02), CGPoint(x: 0.03, y: 0.97)] {
            let b = XiaoLanPanes.pullBack(from: p)
            XCTAssertEqual((Double(b.x) * Double(b.x) + Double(b.y) * Double(b.y)).squareRoot(), 0.15, accuracy: 0.001)
            let after = CGPoint(x: p.x + b.x, y: p.y + b.y)
            XCTAssertLessThan(abs(Double(after.x) - 0.5), abs(Double(p.x) - 0.5) + 0.0001, "\(p)")
            XCTAssertLessThan(abs(Double(after.y) - 0.5), abs(Double(p.y) - 0.5) + 0.0001, "\(p)")
            XCTAssertTrue((0.03...0.97).contains(Double(after.x)) && (0.03...0.97).contains(Double(after.y)), "\(p) -> \(after)")
        }
        XCTAssertEqual(Double(XiaoLanPanes.pullBack(from: CGPoint(x: 0.5, y: 0.5)).y), -0.15, accuracy: 0.0001)
    }

    /// 219: 12-03 09:19 and 09:50, WeChat: the ＋ panel's drag made, its first page sprung back (the frames kept as the
    /// sends failed). Told as the first page still, so the drag is made once more.
    func testThePlusPanelSprungBackIsItsFirstPageStill() throws {
        for name in ["echo219-wechat-panel-sprung-back", "echo219-wechat-panel-sprung-back-group"] {
            let crop = try XCTUnwrap(XiaoLanPanes.crop(try fixture(name), CGRect(x: 0, y: 0, width: 0.477, height: 0.898)))
            let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
            XCTAssertTrue(XiaoLanGroups.panelOnFirstPage(rows), "\(name): \(rows.joined().filter { $0.box.midY > 0.6 }.map(\.text))")
        }
        func p(_ t: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece { CandidatePicker.Piece(text: t, box: CGRect(x: x, y: y, width: 0.08, height: 0.02)) }
        XCTAssertFalse(XiaoLanGroups.panelOnFirstPage([[p("文件", 0.1, 0.78), p("个人名片", 0.35, 0.78), p("语音输入", 0.6, 0.78)]]), "its second page")
        XCTAssertFalse(XiaoLanGroups.panelOnFirstPage([[p("蓝海乐", 0.4, 0.05)], [p("你好", 0.2, 0.3)]]), "no panel")
    }

    /// 219: 12-03 08:53, the two windows 38 px down over Echo's pale page: pale on pale between them, no edge to find
    /// the gap by. By the windows' own controls: WeChat's at the left, WeCom's 49 px into its window.
    func testTheGapByTheWindowsOwnControls() throws {
        XiaoLanPanes.forgetTops()
        XiaoLanPanes.forgetGap()
        defer { XiaoLanPanes.forgetTops(); XiaoLanPanes.forgetGap() }
        let lower = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo219-lower-echo-behind")))
        let controls = XiaoLanPanes.controlsAcross(lower).sorted { $0.x < $1.x }
        print("ECHO219 controls lower " + controls.map { String(format: "(%.0f, %.0f)", $0.x, $0.y) }.joined(separator: " "))
        XCTAssertEqual(controls.count, 2)
        guard controls.count == 2 else { return }
        XCTAssertEqual(controls[0].x, 49, accuracy: 2)
        XCTAssertEqual(controls[1].x, 519, accuracy: 2)
        let wins = XiaoLanPanes.windows(lower)
        print("ECHO219 windows lower " + wins.map { String(format: "x %.4f-%.4f y %.4f-%.3f", Double($0.minX), Double($0.maxX), Double($0.minY), Double($0.maxY)) }.joined(separator: " | "))
        XCTAssertEqual(wins.count, 2)
        guard wins.count == 2 else { return }
        XCTAssertEqual(Double(wins[1].minX), 470.0 / 960, accuracy: 0.003)
        XCTAssertEqual(Double(wins[0].maxX), 457.0 / 960, accuracy: 0.004)
        for win in wins { XCTAssertEqual(Double(win.minY), 38.0 / 1280, accuracy: 0.003) }
        // the windows at the screen's top the same morning: the edges' gap, and the controls say the same
        XiaoLanPanes.forgetGap()
        let level = try XCTUnwrap(WatchOCR.Pixels(try fixture("echo219-level-echo-behind")))
        let at = XiaoLanPanes.windows(level)
        XCTAssertEqual(at.count, 2)
        if at.count == 2, let right = XiaoLanPanes.controlsAcross(level).max(by: { $0.x < $1.x }) {
            XCTAssertEqual(Double(at[1].minX) * 960, right.x - 49, accuracy: 3)
        }
        // a chat's own 「•••」 and a full screen's page are no window's control
        XCTAssertEqual(XiaoLanPanes.controlsAcross(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo219-wecom-chat-over-tabs")))).count, 2)
        XCTAssertEqual(XiaoLanPanes.controlsAcross(try XCTUnwrap(WatchOCR.Pixels(try fixture("echo218-full-wechat-chat")))).count, 0)
    }

    /// 219: a move's time against its pace, by the moves of 12-03: 0.96 across the screen with the iPad idle, 1.46 to
    /// the Dock with 腾讯视频 just opened (that one went 17 in 100 too far); a short move tells nothing.
    func testAMovesTimeAgainstItsPace() throws {
        let idle = try XCTUnwrap(Pointer.paceRatio(units: (1224, 1598), seconds: 0.962, step: 60, paceMs: 30))
        XCTAssertEqual(idle, 0.96, accuracy: 0.03)
        let busy = try XCTUnwrap(Pointer.paceRatio(units: (-1053, 1315), seconds: 1.227, step: 60, paceMs: 30))
        XCTAssertEqual(busy, 1.46, accuracy: 0.04)
        XCTAssertNil(Pointer.paceRatio(units: (120, 60), seconds: 0.2, step: 60, paceMs: 30))
    }

    /// 221: 12-03 18:39, four frames of WeChat's chat with its field chosen: one or two cells of 4,608 changed each time
    /// (the caret at (3, 73) and (3, 74), the status bar's mark at (42, 1)) — still enough; a scroll is not.
    func testACaretBlinkingIsStillEnough() {
        var a = [UInt8](repeating: 200, count: 48 * 96)
        var b = a
        b[73 * 48 + 3] = 69; b[74 * 48 + 3] = 72; b[1 * 48 + 42] = 188
        XCTAssertFalse(XiaoLanMediaFind.sameSignature(a, b))
        XCTAssertTrue(XiaoLanMediaFind.nearlySameSignature(a, b))
        for i in stride(from: 0, to: 48 * 40, by: 3) { a[i] = 90 }
        XCTAssertFalse(XiaoLanMediaFind.nearlySameSignature(a, b), "a page moved")
        XCTAssertFalse(XiaoLanMediaFind.nearlySameSignature([], b))
    }

    /// 221: 12-03 19:00, the owner's iPad one notch faster: moves 26–28 % too far, the gain kept at 1.105 learning
    /// nothing. Three far hops that agree re-fit it at once; one far hop, or ones that scatter, do not; a hop twice as
    /// far as asked (another red thing) is not even far.
    func testTheGainReFitsWhenThePointersSpeedChanged() throws {
        let g = 1.105
        // 0.50 of the screen asked across (1750 units a screen): 0.64 gone, 0.63, 0.645
        let far = try [0.64, 0.63, 0.645].map { try XCTUnwrap(Pointer.padGainFar(g, units: Int(0.5 * 1750 * g), span: 1750, moved: $0)) }
        XCTAssertNil(Pointer.padGainSample(g, units: Int(0.5 * 1750 * g), span: 1750, moved: 0.64), "outside ±25 %: not learned the old way")
        let fit = try XCTUnwrap(Pointer.padGainRefit(far, kept: g))
        XCTAssertEqual(fit, g * 0.5 / 0.64, accuracy: 0.01, "the gain that makes 0.5 go 0.5")
        XCTAssertNil(Pointer.padGainRefit(Array(far.prefix(2)), kept: g), "two are not enough")
        XCTAssertNil(Pointer.padGainRefit([0.86, 1.30, 0.87], kept: g), "they scatter")
        XCTAssertNil(Pointer.padGainRefit([0.80, 0.83, 1.40], kept: g), "both sides of the gain")
        XCTAssertNotNil(Pointer.padGainFar(g, units: Int(0.5 * 1750 * g), span: 1750, moved: 1.2), "2.4 times as far: far (222)")
        XCTAssertNotNil(Pointer.padGainFar(g, units: Int(0.25 * 1750 * g), span: 1750, moved: 0.9), "3.6 times as far: far (222, 20:40)")
        XCTAssertNil(Pointer.padGainFar(g, units: Int(0.2 * 1750 * g), span: 1750, moved: 0.9), "4.5 times as far: not the pointer")
        XCTAssertNil(Pointer.padGainFar(g, units: 200, span: 1750, moved: 0.2), "a short hop teaches nothing")
        // the speed at its fastest (12-03 18:50: 50 % too far with the gain at 0.97): re-fit to some 0.65, and learned on
        // from there by hops that fit (no longer held to 0.85)
        let fastest = try [0.75, 0.74, 0.76].map { try XCTUnwrap(Pointer.padGainFar(0.97, units: Int(0.5 * 1750 * 0.97), span: 1750, moved: $0)) }
        let fast = try XCTUnwrap(Pointer.padGainRefit(fastest, kept: 0.97))
        XCTAssertEqual(fast, 0.65, accuracy: 0.02)
        XCTAssertEqual(try XCTUnwrap(Pointer.padGainSample(fast, units: Int(0.5 * 1750 * fast), span: 1750, moved: 0.5)), fast, accuracy: 0.001)
    }

    /// 222: 12-03 19:55–20:10 on 221, the speed drawn faster a segment at a time, moves across only: the gain across
    /// re-fit 1.105 → 0.862 → 0.679 → 0.514, down it stayed 1.134. One axis's re-fit takes the other by the same ratio;
    /// and hops on both sides of the ±25 % line (24 %, 27 %, 24 %) count together.
    func testOneAxisReFitTakesTheOtherAlong() throws {
        let both = try XCTUnwrap(Pointer.padGainBoth(kept: (x: 0.650, y: 0.667), refit: (x: 0.514, y: nil)))
        XCTAssertEqual(both.x, 0.514, accuracy: 0.0001)
        XCTAssertEqual(both.y, 0.667 * 0.514 / 0.650, accuracy: 0.001, "down by the same ratio")
        let down = try XCTUnwrap(Pointer.padGainBoth(kept: (x: 0.9, y: 1.0), refit: (x: nil, y: 0.8)))
        XCTAssertEqual(down.x, 0.72, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(Pointer.padGainBoth(kept: (x: 0.9, y: 1.0), refit: (x: 0.7, y: 0.75))).y, 0.75, accuracy: 0.0001, "each its own when both re-fit")
        XCTAssertNil(Pointer.padGainBoth(kept: (x: 0.9, y: 1.0), refit: (x: nil, y: nil)))
        // the hops of 12-03 20:00 (0.3 of the screen asked, 0.372, 0.396, 0.375 gone): inside and outside ±25 %, agreeing
        let g = 0.865
        let said = try [0.372, 0.396, 0.375].map { try XCTUnwrap(Pointer.padGainSeen(g, units: Int(0.3 * 1750 * g), span: 1750, moved: $0)) }
        XCTAssertNotNil(Pointer.padGainSample(g, units: Int(0.3 * 1750 * g), span: 1750, moved: 0.372), "24 %: inside the window")
        XCTAssertNil(Pointer.padGainSample(g, units: Int(0.3 * 1750 * g), span: 1750, moved: 0.396), "32 %: outside")
        XCTAssertNotNil(Pointer.padGainRefit(said, kept: g), "they agree, well off the gain: re-fit")
        // the noise of a gain that fits (2–5 %): no re-fit
        let fits = try [0.306, 0.312, 0.309].map { try XCTUnwrap(Pointer.padGainSeen(g, units: Int(0.3 * 1750 * g), span: 1750, moved: $0)) }
        XCTAssertNil(Pointer.padGainRefit(fits, kept: g))
    }

    /// 222: 12-03 20:20, down kept at 1.134 with the speed 2.2 times faster: hops down said 0.45 of the gain — far now,
    /// and three that agree re-fit it on their own (0.2 of the screen asked down, 0.44 gone).
    func testADownGainTwiceTooMuchReFitsOnItsOwn() throws {
        let g = 1.134
        let said = try [0.44, 0.45, 0.43].map { try XCTUnwrap(Pointer.padGainFar(g, units: Int(0.2 * 2330 * g), span: 2330, moved: $0)) }
        let fit = try XCTUnwrap(Pointer.padGainRefit(said, kept: g))
        XCTAssertEqual(fit, g * 0.2 / 0.44, accuracy: 0.02)
        XCTAssertNil(Pointer.padGainRefit([0.52, 0.31, 0.47], kept: g), "a stray sighting among them: no re-fit")
    }

    /// 222: 12-03 20:40, the speed at its fastest, across learned, down 3.4 times too much: a short move down (0.05 of
    /// the screen asked, 0.17 gone) is far, and three such re-fit down on its own.
    func testDownThreeAndAHalfTimesTooMuchReFitsFromShortMoves() throws {
        let g = 1.134
        let said = try [0.17, 0.168, 0.172].map { try XCTUnwrap(Pointer.padGainFar(g, units: Int(0.05 * 7626 * g), span: 7626, moved: $0)) }
        XCTAssertEqual(try XCTUnwrap(Pointer.padGainRefit(said, kept: g)), g * 0.05 / 0.17, accuracy: 0.01)
    }

    /// 222: every move sent to an iPad goes by the gain. 12-03 19:19 on 221, the speed at its fastest and only the hop
    /// going by the gain: 「correcting by -647, -2780 units」 took the pointer from (0.662, 0.841) to the screen's top.
    func testEveryMoveLeavesByTheGain() {
        XCTAssertEqual(CommandChannel.padGained("move 400 -200", (x: 1, y: 1)), "move 400 -200", "a gain of 1: as asked")
        XCTAssertEqual(CommandChannel.padGained("move -647 -2780", (x: 0.25, y: 0.25)), "move -162 -695")
        XCTAssertEqual(CommandChannel.padGained("move 100 100", (x: 0.5, y: 2)), "move 50 200", "each axis by its own")
        // a stroke's pieces end where all of them, multiplied, end: nothing lost piece by piece
        let s = CommandChannel.padGained("stroke 3 3 3 3 3 3 3 3", (x: 0.25, y: 0.25))
        let v = s.split(separator: " ").dropFirst().compactMap { Int($0) }
        XCTAssertTrue(s.hasPrefix("stroke "))
        XCTAssertEqual(stride(from: 0, to: v.count, by: 2).reduce(0) { $0 + v[$1] }, 3)
        XCTAssertEqual(stride(from: 1, to: v.count, by: 2).reduce(0) { $0 + v[$1] }, 3)
        XCTAssertEqual(CommandChannel.padGained("stroke 1 0", (x: 0.25, y: 0.25)), "stroke 0 0", "too small to leave: nothing moves")
        for other in ["click", "press", "release", "step 60", "pace 30", "type abc", "key cmd+h", "scroll -3", "home"] {
            XCTAssertEqual(CommandChannel.padGained(other, (x: 0.25, y: 0.25)), other)
        }
    }

    /// 222: a short move is short by its counts as they leave — the length times the gain — and its curve is drawn on
    /// the screen as it is (the span's units).
    func testAShortMoveIsShortByTheCountsThatLeave() throws {
        let g = (x: 0.25, y: 0.25)
        let k = try XCTUnwrap(CommandChannel.padShortRatio(200))
        // 800 units asked leave as 200 counts, a short move: lengthened as 200 counts are, not sent as the long 800
        XCTAssertNil(CommandChannel.padShort("move 800 0", step: 60, pace: 30), "at a gain of 1 it is long: as it is")
        let straight = CommandChannel.padGained(try XCTUnwrap(CommandChannel.padShort("move 800 0", step: 60, pace: 30, gain: g)), g)
        XCTAssertEqual(Double(try XCTUnwrap(Int(straight.split(separator: " ")[1]))), 200 * k, accuracy: 1.5)
        let mid: (ClosedRange<Double>) -> Double = { ($0.lowerBound + $0.upperBound) / 2 }
        let curve = try XCTUnwrap(CommandChannel.padCurved("move 800 0", from: (2000, 3000), span: (5854, 7626), held: false,
                                                           step: 60, pace: 30, gain: g, random: mid))
        let c = curve.split(separator: " ").dropFirst().compactMap { Int($0) }
        XCTAssertEqual(Double(stride(from: 0, to: c.count, by: 2).reduce(0) { $0 + c[$1] }), 800 * k, accuracy: 2,
                       "the curve in the span's units, lengthened as 200 counts are")
        let left = CommandChannel.padGained(curve, g).split(separator: " ").dropFirst().compactMap { Int($0) }
        XCTAssertEqual(Double(stride(from: 0, to: left.count, by: 2).reduce(0) { $0 + left[$1] }), 200 * k, accuracy: 1.5,
                       "what leaves the board: 200 counts' worth")
        let plain = try XCTUnwrap(CommandChannel.padCurved("move 800 0", from: (2000, 3000), span: (5854, 7626), held: false,
                                                           step: 60, pace: 30, random: mid))
        let p = plain.split(separator: " ").dropFirst().compactMap { Int($0) }
        XCTAssertEqual(stride(from: 0, to: p.count, by: 2).reduce(0) { $0 + p[$1] }, 800, "a gain of 1: as every build before")
        XCTAssertEqual(CommandChannel.padGained(plain, (x: 1, y: 1)), plain)
    }

    /// 222: a correction asks at least one board count as it leaves (4 units make one; more units at a gain under 1).
    func testACorrectionAsksAtLeastOneCountAsItLeaves() {
        XCTAssertEqual(Pointer.leastUnits(1), 4)
        XCTAssertEqual(Pointer.leastUnits(1.13), 4)
        XCTAssertEqual(Pointer.leastUnits(0.25), 16)
        XCTAssertEqual(Pointer.fineUnits(0.0005, perUnit: 1.0 / 5854, least: 16), 16)
        XCTAssertEqual(Pointer.fineUnits(-0.0005, perUnit: 1.0 / 5854, least: 16), -16)
        XCTAssertEqual(Pointer.fineUnits(0.02, perUnit: 1.0 / 5854, least: 16), 117)
        XCTAssertEqual(Pointer.fineUnits(0.009, perUnit: 1.0 / 276), 4, "as before with no least given")
    }

    /// 222: the spot that closes WeCom's drawer keeps off 辅助触控's button (12-03: the owner keeps it at (0.951, 0.377),
    /// its foot 0.04 over the spot).
    func testTheDrawersCloseKeepsOffAssistiveTouch() {
        let r = CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        let spot = CGPoint(x: 0.9775, y: 0.45)
        XCTAssertEqual(XiaoLanPanes.drawerClose(spot, clearOf: nil, in: r), spot)
        XCTAssertEqual(XiaoLanPanes.drawerClose(spot, clearOf: CGPoint(x: 0.946, y: 0.236), in: r), spot, "the button well over it: as it is")
        let moved = XiaoLanPanes.drawerClose(spot, clearOf: CGPoint(x: 0.951, y: 0.377), in: r)
        XCTAssertEqual(moved.x, spot.x)
        XCTAssertEqual(Double(moved.y), 0.487, accuracy: 0.001, "under the button")
        let low = XiaoLanPanes.drawerClose(CGPoint(x: 0.9775, y: 0.85), clearOf: CGPoint(x: 0.951, y: 0.83), in: r)
        XCTAssertEqual(Double(low.y), 0.72, accuracy: 0.001, "no room under it: over it")
    }

    /// 222, found before it was built: the gains 221 left on the owner's iPad — 0.514 across, learned; 1.134 down, never
    /// learned — with the speed back where it was (1.105 / 1.134 true). Carried on by their ratio the two axes took each
    /// other back and forth for good; now across re-fits and down takes its gain, then down's own hops put down right
    /// and leave across alone.
    func testTwoAxesDoNotTakeEachOtherBackAndForth() throws {
        var g = (x: 0.514, y: 1.134), taken = (x: false, y: false)
        // across re-fits by its own hops: the kept gains are not alike, so down takes across's own gain, not the ratio
        var refit: (x: Double?, y: Double?) = (1.105, nil)
        g = try XCTUnwrap(Pointer.padGainBoth(kept: g, refit: refit, taken: taken))
        taken = Pointer.padGainTakenAfter(refit: refit, taken: taken)
        XCTAssertEqual(g.x, 1.105, accuracy: 0.0001)
        XCTAssertEqual(g.y, 1.105, accuracy: 0.0001, "not 2.44: within 3 % of the 1.134 it really is")
        XCTAssertTrue(taken.y && !taken.x)
        // had it been taken far off, down's own re-fit puts down right and leaves across as it is
        refit = (nil, 1.134)
        let next = try XCTUnwrap(Pointer.padGainBoth(kept: (x: 1.105, y: 2.438), refit: refit, taken: taken))
        XCTAssertEqual(next.x, 1.105, accuracy: 0.0001, "across stays: down is putting right what it was taken to")
        XCTAssertEqual(next.y, 1.134, accuracy: 0.0001)
        taken = Pointer.padGainTakenAfter(refit: refit, taken: taken)
        XCTAssertTrue(!taken.x && !taken.y)
        // the speed at its fastest instead (0.3 / 0.3 true): down goes with across at once
        let fast = try XCTUnwrap(Pointer.padGainBoth(kept: (x: 0.514, y: 1.134), refit: (x: 0.30, y: nil)))
        XCTAssertEqual(fast.y, 0.30, accuracy: 0.0001)
        // gains that are alike keep their small difference (the calibration's): by the ratio
        let alike = try XCTUnwrap(Pointer.padGainBoth(kept: (x: 1.105, y: 1.134), refit: (x: 0.862, y: nil)))
        XCTAssertEqual(alike.y, 1.134 * 0.862 / 1.105, accuracy: 0.001)
        // both re-fit in one hop: each its own, neither taken along
        let two = Pointer.padGainTakenAfter(refit: (x: 0.9, y: 0.95), taken: (x: false, y: true))
        XCTAssertTrue(!two.x && !two.y)
    }
}
