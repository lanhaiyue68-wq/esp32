import XCTest
import UIKit
@testable import IPhoneAgent

/// 238: what Echo 237 showed on the iPad on 12-09, the user watching (「小蘭進了直播間了，直播間，他是在右上角點叉」):
/// a 视频号 card marked 「直播中」 clicked for a picture, a live room over WeChat's window, and backs clicked on the host's
/// avatar at its top left — the host's page, the live room, the host's page — while every order failed.
/// The fixtures are WeChat's window of that day's frames (the window only; the host's face blacked out, the chat's and
/// the sender's names painted over).
@MainActor final class Build238Tests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    private func said(_ rows: [[CandidatePicker.Piece]]) -> [String] {
        rows.joined().map { String(format: "「%@」@%.3f,%.3f", $0.text, Double($0.box.midX), Double($0.box.midY)) }
    }

    private func piece(_ text: String, _ x: Double, _ y: Double) -> CandidatePicker.Piece {
        CandidatePicker.Piece(text: text, box: CGRect(x: x - 0.04, y: y - 0.008, width: 0.08, height: 0.016))
    }

    /// 12:10 and 12:12, the live room over the window (25 and 37 watching): told for one by what it shows, on a window
    /// with no chat's grey.
    func testALiveRoomIsToldByItsOwnLines() throws {
        for name in ["echo237-live-room", "echo237-live-room-2"] {
            let crop = try fixture(name)
            let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
            print("ECHO238 \(name) \(said(rows))")
            let grey = XiaoLanPanes.chatBackground(try XCTUnwrap(WatchOCR.Pixels(crop)))
            let signs = XiaoLanMediaFind.liveRoomSigns(rows)
            print("ECHO238 \(name) watched \(signs.watched) talk \(signs.talk) grey \(grey) view \(XiaoLanPanes.view(rows))")
            XCTAssertFalse(grey, "\(name): a live room has no chat's grey down its sides")
            XCTAssertTrue(signs.watched || signs.talk, "\(name): one of its two lines read: \(said(rows))")
            XCTAssertTrue(XiaoLanMediaFind.liveRoom(rows, chatGrey: grey), name)
            XCTAssertNotEqual(XiaoLanPanes.view(rows), .list, "\(name): never read as a list (a list's back is not clicked)")
        }
    }

    /// 12:13, the chat the live room was opened from: its card — a picture beside the sender's avatar, 「直播中」 on its
    /// upper left, the host's name at its bottom — is found as the picture it was clicked for, and told for a live
    /// room's card.
    func testALiveRoomsCardIsNoPictureToClick() throws {
        let crop = try fixture("echo237-live-card-chat")
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        print("ECHO238 card chat \(said(rows))")
        let px = try XCTUnwrap(WatchOCR.Pixels(crop))
        let words = rows.joined().map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }
        let strict = XiaoLanMediaFind.photoBlocks(px, pieces: words, top: 0.09, bottom: 0.93)
        let blocks = strict.isEmpty ? XiaoLanMediaFind.photoBlocks(px, pieces: words, top: 0.09, bottom: 0.93, lenient: true) : strict
        print("ECHO238 card blocks " + blocks.map { String(format: "x %.3f-%.3f y %.3f-%.3f", Double($0.minX), Double($0.maxX), Double($0.minY), Double($0.maxY)) }.joined(separator: "; "))
        // The card on this window: x 80–280, y 180–445 of its 453 x 1150. 小藍 clicked (0.178, 0.236) of the screen at
        // 03:10:06Z — (0.377, 0.263) of the window, inside it: the block it had found there, as that click's middle has it.
        let card = CGRect(x: 80.0 / 453, y: 180.0 / 1150, width: 200.0 / 453, height: 265.0 / 1150)
        let clicked = CGRect(x: 0.177, y: 0.157, width: 0.40, height: 0.212)
        XCTAssertTrue(card.contains(CGPoint(x: 0.178 * 960 / 453, y: 0.236 * 1280 / 1150)), "where 小藍 clicked is on the card")
        XCTAssertEqual(Double(clicked.midX), 0.178 * 960 / 453, accuracy: 0.002)
        XCTAssertEqual(Double(clicked.midY), 0.236 * 1280 / 1150, accuracy: 0.002)
        // what the finder makes of this still (the runner's reading of it may differ from the iPad's that day)
        let from = XiaoLanMediaFind.block(px, from: 0.14, bottom: 0.93)
        print("ECHO238 card avatar rows " + stride(from: 0.10, through: 0.24, by: 0.02).map { String(format: "%.2f:%@", $0, XiaoLanMediaFind.avatarAt(px, $0) ? "y" : "n") }.joined(separator: " ")
              + " | block from 0.14 " + (from.map { String(format: "x %.3f-%.3f y %.3f-%.3f", Double($0.minX), Double($0.maxX), Double($0.minY), Double($0.maxY)) } ?? "none")
              + " | the card a picture: strict \(XiaoLanMediaFind.isPicture(px, card, pieces: words)) lenient \(XiaoLanMediaFind.isPicture(px, card, pieces: words, lenient: true))"
              + " | kinds " + words.map { "\($0.text):\($0.kind)" }.joined(separator: ", "))
        if let found = XiaoLanMediaFind.pick(blocks, rank: 0) {
            XCTAssertTrue(found.intersects(card), "the block found is the card")
            XCTAssertTrue(XiaoLanMediaFind.liveCard(rows, in: found), "its 直播中 mark read on its upper part: \(said(rows))")
        }
        for block in [card, clicked] {
            XCTAssertTrue(XiaoLanMediaFind.liveCard(rows, in: block), "its 直播中 mark read on its upper part: \(said(rows))")
        }
        // the host's name at the card's bottom is no mark, and a block lower down has none
        XCTAssertFalse(XiaoLanMediaFind.liveCard(rows, in: CGRect(x: 0.177, y: 0.45, width: 0.40, height: 0.2)))
        // the chat itself is no live room (its grey, and neither line)
        let signs = XiaoLanMediaFind.liveRoomSigns(rows)
        XCTAssertFalse(signs.watched || signs.talk)
        XCTAssertTrue(XiaoLanPanes.chatBackground(px))
        XCTAssertFalse(XiaoLanMediaFind.liveRoom(rows, chatGrey: true))
    }

    /// The mark as it reads, its dot a sign or a letter before it; a line that only has the words in it is none.
    func testALiveMarkIsTheMarkAlone() {
        for t in ["直播中", "◎直播中", "• 直播中", "o直播中", "直播中 ＞"] { XCTAssertTrue(XiaoLanMediaFind.liveMark(t), t) }
        for t in ["直播", "今晚八点直播中奖名单", "他还在直播中吗？", "直播已结束", ""] { XCTAssertFalse(XiaoLanMediaFind.liveMark(t), t) }
        // a picture with the words lower on it (a poster's foot) is no card
        let block = CGRect(x: 0.18, y: 0.2, width: 0.44, height: 0.3)
        XCTAssertTrue(XiaoLanMediaFind.liveCard([[piece("直播中", 0.26, 0.22)]], in: block))
        XCTAssertFalse(XiaoLanMediaFind.liveCard([[piece("直播中", 0.26, 0.46)]], in: block), "at its foot")
        XCTAssertFalse(XiaoLanMediaFind.liveCard([[piece("直播中", 0.26, 0.6)]], in: block), "under it, another message")
    }

    /// A chat's words are no page's (213): either line of a live room, said in a chat, is one message there — the chat
    /// has its grey — and both lines where a live room has them are a live room whatever is behind them.
    func testWordsOfAChatAreNoLiveRoom() {
        let watched = [[piece("25人看过", 0.13, 0.113)]], talk = [[piece("聊一聊", 0.15, 0.956)]]
        XCTAssertFalse(XiaoLanMediaFind.liveRoom(watched, chatGrey: true))
        XCTAssertFalse(XiaoLanMediaFind.liveRoom(talk, chatGrey: true))
        XCTAssertTrue(XiaoLanMediaFind.liveRoom(watched, chatGrey: false))
        XCTAssertTrue(XiaoLanMediaFind.liveRoom(talk, chatGrey: false))
        XCTAssertTrue(XiaoLanMediaFind.liveRoom(watched + talk, chatGrey: true), "a live with a light wall behind it")
        // the same words elsewhere on a window, or with more on the line, are neither line
        for rows in [[[piece("25人看过", 0.13, 0.4)]], [[piece("25人看过", 0.8, 0.113)]], [[piece("聊一聊", 0.15, 0.5)]],
                     [[piece("聊一聊", 0.7, 0.956)]], [[piece("有空聊一聊吧", 0.15, 0.956)]], [[piece("这个视频25人看过了", 0.13, 0.113)]]] {
            let s = XiaoLanMediaFind.liveRoomSigns(rows)
            XCTAssertFalse(s.watched || s.talk, "\(said(rows))")
        }
        let many = XiaoLanMediaFind.liveRoomSigns([[piece("1.2万人看过", 0.13, 0.113)]])
        XCTAssertTrue(many.watched)
    }

    /// No chat, list, viewer or page of the frames kept before reads as a live room, and no picture on them as its card.
    func testOtherWindowsAreNoLiveRoom() throws {
        for name in ["echo218-wechat-viewer-open", "echo218-wechat-viewer-closed", "echo218-wechat-voice-and-quoted-picture",
                     "echo218-wechat-video-above-replies", "echo218-lists-top", "echo218-wechat-group-ten-came-in",
                     "echo218-wechat-location-card", "echo216-sheet-wechat-1"] {
            let frame = try fixture(name)
            for win in XiaoLanPanes.windows(try XCTUnwrap(WatchOCR.Pixels(frame))) {
                let crop = try XCTUnwrap(XiaoLanPanes.crop(frame, win))
                let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
                let s = XiaoLanMediaFind.liveRoomSigns(rows)
                XCTAssertFalse(s.watched || s.talk, "\(name) at x \(win.minX): \(said(rows))")
                guard let px = WatchOCR.Pixels(crop) else { continue }
                let words = rows.joined().map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }
                for b in XiaoLanMediaFind.photoBlocks(px, pieces: words, top: 0.09, bottom: 0.93, lenient: true) {
                    XCTAssertFalse(XiaoLanMediaFind.liveCard(rows, in: b), "\(name): a picture at y \(b.midY) is no live card")
                }
            }
        }
    }

    /// The ✕ is where it was clicked by hand that day — (0.435, 0.059) of the screen, the chat came back — on a window
    /// like that day's, and keeps its distance from the window's right edge on a wider one.
    func testTheLiveRoomsCloseIsAtItsTopRight() {
        let win = CGRect(x: 0, y: 0, width: 453.0 / 960, height: 1150.0 / 1280)
        let at = XiaoLanPanes.onScreen(XiaoLanPanes.fitted(XiaoLanMediaFind.liveRoomClose, to: win), in: win)
        XCTAssertEqual(Double(at.x), 418.0 / 960, accuracy: 0.006)
        XCTAssertEqual(Double(at.y), 75.0 / 1280, accuracy: 0.004)
        XCTAssertLessThan(Double(XiaoLanMediaFind.liveRoomClose.y), XiaoLanPanes.topBand, "by the window's top: clicked only with the pointer seen on it")
        let whole = CGRect(x: 0, y: 0, width: 1, height: 1150.0 / 1280)
        let wide = XiaoLanPanes.onScreen(XiaoLanPanes.fitted(XiaoLanMediaFind.liveRoomClose, to: whole), in: whole)
        XCTAssertEqual(Double(wide.x), 1 - 35.0 / 960, accuracy: 0.006, "35 px from the right edge of a whole screen's window too")
    }
    /// 12-09 03:54–03:55Z, three sends of six (WeChat's 文件传输助手 twice, WeCom's 企微测试群 once): each went out, was
    /// read without its last 的 in the chat and on the list, and was reported 「没有发出去」. The readings as logged.
    func testASentLineReadWithoutItsLastLetterIsSent() {
        for (read, text) in [("【同时1甲】各回各", "【同时1甲】各回各的"), ("【同时2甲】各回各", "【同时2甲】各回各的"),
                             ("【同时2乙】各回各", "【同时2乙】各回各的")] {
            XCTAssertTrue(XiaoLanSelf.shows(read, signature: XiaoLanSelf.sendSignature(text), of: text), read)
            XCTAssertTrue(XiaoLanSelf.previewShowsSent(read, text), read)
        }
        XCTAssertTrue(XiaoLanSelf.previewShowsSent("范兆磊: 【同时2乙】各回各", "【同时2乙】各回各的"), "a group's preview, its sender before it")
        // the send before it, read the same way, is not this one
        let second = "【同时2甲】各回各的"
        XCTAssertFalse(XiaoLanSelf.shows("【同时1甲】各回各", signature: XiaoLanSelf.sendSignature(second), of: second))
        XCTAssertFalse(XiaoLanSelf.previewShowsSent("【同时1甲】各回各", second))
        // a digit is never the letter left out, a short text is not judged this way, and more than one letter short is not it
        XCTAssertFalse(XiaoLanSelf.lastDropped("【小蓝测试】连发1", "【小蓝测试】连发12"))
        XCTAssertFalse(XiaoLanSelf.lastDropped("好的收", "好的收到"))
        XCTAssertFalse(XiaoLanSelf.lastDropped("【同时1甲】各回", "【同时1甲】各回各的"))
        XCTAssertFalse(XiaoLanSelf.lastDropped("别的话【同时1甲】各回各", "【同时1甲】各回各的"), "the whole line, not a line's end")
        XCTAssertFalse(XiaoLanSelf.previewShowsSent("【小蓝测试】186个微0018", "【小蓝测试】186个微0018 连发2"), "187's, as before")
        // 12-09 04:16Z, WeCom: 「…第二句紧跟着发」 went out and its line was read without its last 发
        let third = "【二波40】第二句紧跟着发"
        XCTAssertTrue(XiaoLanSelf.shows("【二波40】第二句紧跟着", signature: XiaoLanSelf.sendSignature(third), of: third))
    }

    /// 12-09 03:41Z and 04:14Z, WeChat's 文件传输助手 with WeCom's 企微测试群 in turn: 「typed … sent (the field emptied
    /// after the return)」 for 「【237测55】…」 and 「【二波37】…收到请忽略」, which showed nowhere after. A keyboard whose
    /// field gives no words around its caret took the text for held, pressed return and saw nothing left: sent.
    func testAKeyboardWhoseFieldShowsNothingSaysSo() {
        XCTAssertTrue(KeyboardLink.fieldBlank(before: nil, after: nil))
        XCTAssertTrue(KeyboardLink.fieldBlank(before: "", after: ""))
        XCTAssertFalse(KeyboardLink.fieldBlank(before: "【二波37】收到请忽略", after: nil))
        XCTAssertFalse(KeyboardLink.fieldBlank(before: nil, after: "别的字"))
        // what 237 did with such a field, and still does for a job that is not strict
        XCTAssertTrue(KeyboardLink.fieldMatches("【二波37】收到请忽略", before: nil, after: nil))
        XCTAssertFalse(KeyboardLink.stillHolds("【二波37】收到请忽略", before: nil))

        // the keyboard's answer: not done, and marked
        let line = KeyboardLink.doneBlank("ab12")
        XCTAssertEqual(line, "DONE ab12 0 blank\n")
        XCTAssertEqual(KeyboardLink.request(line), .done(id: "ab12", ok: false))
        XCTAssertTrue(KeyboardLink.blank(line))
        XCTAssertFalse(KeyboardLink.blank(KeyboardLink.line(.done(id: "ab12", ok: false))))
        XCTAssertFalse(KeyboardLink.blank(KeyboardLink.line(.done(id: "ab12", ok: true))))
        XCTAssertEqual(KeyboardLink.request("DONE ab12 1 blank"), .done(id: "ab12", ok: false), "blank is never done")
        XCTAssertNil(KeyboardLink.request("DONE ab12 0 other"))

        // the job says it is strict; an older app's job says nothing and is read as before
        let strict = KeyboardLink.Job(id: "a1", text: "你好", enter: true, dismiss: true, strict: true)
        XCTAssertEqual(KeyboardLink.job(KeyboardLink.line(strict)), strict)
        XCTAssertNil(KeyboardLink.job(#"{"id":"a1","text":"你好","enter":true}"#)?.strict)
        XCTAssertFalse(KeyboardLink.line(KeyboardLink.Job(id: "a1", text: "你好", enter: true)).contains("strict"))

        // the turns: that keyboard is no longer the one shown, and waits longer than any other for a job
        var turns = KeyboardLink.Turns()
        turns.hello("behind")
        turns.done(by: "behind", sent: true)
        XCTAssertEqual(turns.shown, "behind")
        turns.wentNowhere("behind")
        XCTAssertNil(turns.shown)
        XCTAssertFalse(turns.mayTake("behind", waited: 0))
        XCTAssertFalse(turns.mayTake("behind", waited: 0.8), "not after 213's 0.7 s either")
        XCTAssertTrue(turns.mayTake("behind", waited: 1.5), "no other keyboard asked: as before, rather than never")
        XCTAssertTrue(turns.mayTake("front", waited: 0), "another keyboard takes it at once")
        XCTAssertTrue(turns.mayTake(nil, waited: 0))
        turns.hello("behind")
        XCTAssertTrue(turns.mayTake("behind", waited: 0), "its view came, or its field was clicked: it is the one shown")
        XCTAssertTrue(turns.blank.isEmpty)
        turns.wentNowhere(nil)
        XCTAssertEqual(turns.shown, "behind")
    }

    /// The bridge over a real loopback connection: a strict job that went nowhere is not typed, says so, and the same
    /// text typed again goes to the keyboard that says HELLO, not to the one that typed into nothing.
    func testTextThatWentNowhereIsTypedAgainByAnotherKeyboard() async throws {
        let port: UInt16 = 47_838
        let bridge = KeyboardBridge(port: port)
        bridge.start()
        try await Task.sleep(nanoseconds: 300_000_000)
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.hello(fullAccess: true), who: "behind00"), port: port)
        async let first = bridge.type("【二波37】收到请忽略", enter: true, within: 5, dismiss: true, strict: true)
        try await Task.sleep(nanoseconds: 200_000_000)
        let taken = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "behind00"), port: port)
        let job = try XCTUnwrap(taken.flatMap(KeyboardLink.job))
        XCTAssertEqual(job.strict, true)
        _ = await KeyboardLinkTests.exchange(KeyboardLink.doneBlank(job.id), port: port)
        let ok = await first
        XCTAssertFalse(ok)
        XCTAssertTrue(bridge.lastBlank)

        async let second = bridge.type("【二波37】收到请忽略", enter: true, within: 5, dismiss: true, strict: true)
        try await Task.sleep(nanoseconds: 200_000_000)
        let again = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "behind00"), port: port)
        XCTAssertNil(again.flatMap(KeyboardLink.job), "the keyboard that typed into nothing is not given it again at once")
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.hello(fullAccess: true), who: "front000"), port: port)
        let front = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "front000"), port: port)
        let job2 = try XCTUnwrap(front.flatMap(KeyboardLink.job))
        XCTAssertEqual(job2.text, "【二波37】收到请忽略")
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.done(id: job2.id, ok: true)), port: port)
        let ok2 = await second
        XCTAssertTrue(ok2)
        XCTAssertFalse(bridge.lastBlank)

        // a job that is not strict is as before: nothing says blank
        async let plain = bridge.type("搜索的名字", enter: false, within: 5)
        try await Task.sleep(nanoseconds: 200_000_000)
        let third = await KeyboardLinkTests.exchange(KeyboardLink.line(.next, who: "front000"), port: port)
        let job3 = try XCTUnwrap(third.flatMap(KeyboardLink.job))
        XCTAssertNil(job3.strict)
        _ = await KeyboardLinkTests.exchange(KeyboardLink.line(.done(id: job3.id, ok: true)), port: port)
        let ok3 = await plain
        XCTAssertTrue(ok3)
    }

    /// 12-09: K米, a service account, opened as a friend's chat by its red mark nine times in two hours (a new line
    /// from it at every visit), its picture card clicked, the vision model asked, its lines reported. WeChat draws a
    /// service account's name in a dull blue; a chat's is black. The fixtures are WeChat's list of 04:14Z and 05:44Z,
    /// other people's rows painted white. The names' boxes are their letters' as measured on the pictures (453 × 1150).
    func testAServiceAccountsNameIsToldByItsBlue() throws {
        func box(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> CGRect {
            CGRect(x: x0 / 453, y: y0 / 1150, width: (x1 - x0) / 453, height: (y1 - y0) / 1150)
        }
        let first = try fixture("echo237-wechat-list-service-1")
        let px = try XCTUnwrap(WatchOCR.Pixels(first))
        XCTAssertTrue(XiaoLanPanes.serviceName(px, box(100, 596, 140, 620)), "K米")
        XCTAssertFalse(XiaoLanPanes.serviceName(px, box(99, 294, 242, 318)), "企微测试群, the mark after its name in the box")
        XCTAssertFalse(XiaoLanPanes.serviceName(px, box(99, 495, 236, 519)), "文件传输助手")
        XCTAssertFalse(XiaoLanPanes.serviceName(px, box(99, 327, 420, 349)), "a preview's grey is no name's blue")
        XCTAssertFalse(XiaoLanPanes.serviceName(px, box(99, 180, 300, 204)), "a bare white row")
        XCTAssertFalse(XiaoLanPanes.serviceName(px, box(20, 588, 86, 656)), "K米's own orange picture")
        let second = try fixture("echo237-wechat-list-service-2")
        let px2 = try XCTUnwrap(WatchOCR.Pixels(second))
        XCTAssertTrue(XiaoLanPanes.serviceName(px2, box(100, 295, 234, 319)), "RunningHUB")

        // as the watch does it: the rows read off the picture, the red marks all "there"
        let rows = CandidatePicker.rows(in: first, top: 0, bottom: 1)
        let names = XiaoLanPanes.entries(rows)
        print("ECHO238 service rows:", names.map { "\($0.name) \(XiaoLanPanes.serviceName(px, $0.box))" })
        // K米's row by where its name is (0.53 of the window's height), however its name was read
        func isKMi(_ y: CGFloat) -> Bool { (0.50...0.56).contains(Double(y)) }
        for entry in names {
            XCTAssertEqual(XiaoLanPanes.serviceName(px, entry.box), isKMi(entry.box.midY), entry.name)
        }
        let service: (CGRect) -> Bool = { XiaoLanPanes.serviceName(px, $0) }
        let chats = XiaoLanPanes.marked(rows, red: { _ in 1 }, service: service)
        let accounts = XiaoLanPanes.systemMarked(rows, red: { _ in 1 }, service: service)
        XCTAssertFalse(chats.contains { isKMi($0.at.y) }, "\(chats)")
        let read = names.contains { isKMi($0.box.midY) }
        if read { XCTAssertTrue(accounts.contains { isKMi($0.at.y) }, "\(accounts)") }
        // without the blue told, as 237: K米 is a chat like any other
        XCTAssertEqual(XiaoLanPanes.marked(rows, red: { _ in 1 }).count, chats.count + (read ? 1 : 0))
    }

    /// 240 (Echo 239 on the iPad, 12-09 20:41 首爾: a group's row opened by a bare red mark 14 times in three and a
    /// half minutes — the mark was the group's own picture, an orange face at its top-right corner). The fixture is
    /// that row's badge area off the list's frame of 20:45 (no mark on it, the chat just opened and left), as
    /// XiaoLanPanes.badgeArea cuts it; on the device its red share read 0.021, a mark's is 0.02 or more.
    func testAPicturesOwnRedPassesForAMark() throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "echo239-badge-area-orange-avatar", withExtension: "png"))
        let image = try XCTUnwrap(UIImage(data: try Data(contentsOf: url))?.cgImage)
        let share = Vision.redShare(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        XCTAssertGreaterThan(share, 0.015, "the orange of the picture counts as the mark's red")
        XCTAssertLessThan(share, 0.04, "and it is no badge: a numbered mark is 0.15 or more")
    }

    /// 240: the bare mark that stays after its chat was opened is left; the unread chat's is not.
    func testABareMarkThatStaysIsLeft() {
        let line = "某某：［图片］今天下午三点开会"
        // an unread, muted chat: opened by its dot, the dot gone at the next look
        var real = XiaoLanPanes.bareMarkOpened(nil, preview: line, now: 100)
        XCTAssertFalse(XiaoLanPanes.bareMarkLeft(real, preview: line, now: 101), "not before the list was looked at")
        real = XiaoLanPanes.bareMarkLooked(real, marked: false, now: 104)
        XCTAssertFalse(XiaoLanPanes.bareMarkLeft(real, preview: line, now: 130), "its dot back later, the same words: a new message")
        // the picture's own red: still there at the first look, the line the same
        var fake = XiaoLanPanes.bareMarkOpened(nil, preview: line, now: 100)
        fake = XiaoLanPanes.bareMarkLooked(fake, marked: true, now: 104)
        XCTAssertTrue(XiaoLanPanes.bareMarkLeft(fake, preview: line, now: 105))
        XCTAssertTrue(XiaoLanPanes.bareMarkLeft(fake, preview: "某某：［图片］今天下午三点开会。", now: 300), "read a sign otherwise")
        XCTAssertTrue(XiaoLanPanes.bareMarkLeft(fake, preview: "某某：［图片］今天下午三点开合", now: 300), "read a letter otherwise")
        XCTAssertTrue(XiaoLanPanes.bareMarkLeft(fake, preview: nil, now: 300), "its line not read this time")
        XCTAssertFalse(XiaoLanPanes.bareMarkLeft(fake, preview: "某某：好的，收到", now: 300), "a new line: opened")
        XCTAssertFalse(XiaoLanPanes.bareMarkLeft(fake, preview: line, now: 100 + XiaoLanPanes.bareMarkAgain), "once more after ten minutes")
        // a later look changes nothing: only the first one after the open tells
        XCTAssertEqual(XiaoLanPanes.bareMarkLooked(fake, marked: false, now: 200), fake)
        // no row kept: never left
        XCTAssertFalse(XiaoLanPanes.bareMarkLeft(nil, preview: line, now: 0))
    }

    /// 240: a line read otherwise at every look frees the row each time; three stays in ten minutes and it is left
    /// whatever its line reads, then opened once more when the ten minutes of its last opening are over.
    func testABareMarkThatKeepsStayingIsLeftWhateverItsLineReads() {
        var m: XiaoLanPanes.BareMark?
        var opened = 0
        var t = 0.0
        let readings = ["好的", "好旳", "奵的", "好的", "好白", "好的", "女子的", "好的"]
        for reading in readings {
            t += 15
            if XiaoLanPanes.bareMarkLeft(m, preview: reading, now: t) { continue }
            opened += 1
            m = XiaoLanPanes.bareMarkOpened(m, preview: reading, now: t)
            t += 10
            m = XiaoLanPanes.bareMarkLooked(m!, marked: true, now: t)
        }
        XCTAssertEqual(opened, XiaoLanPanes.bareMarkTries, "three openings, then left")
        XCTAssertTrue(XiaoLanPanes.bareMarkLeft(m, preview: "一行新的字", now: t + 60), "even for other words, for now")
        XCTAssertFalse(XiaoLanPanes.bareMarkLeft(m, preview: "好的", now: (m?.at ?? 0) + XiaoLanPanes.bareMarkAgain))
    }

    /// 240: the list line's sameness: its signs and spaces do not count, a letter or two read otherwise in a line
    /// of four or more does not either; other words do.
    func testTheSameListLine() {
        XCTAssertTrue(XiaoLanPanes.bareMarkSameLine("张三：[图片]", "张三: ［图片］"))
        XCTAssertTrue(XiaoLanPanes.bareMarkSameLine("今天下午三点在二楼开会", "今天下午三点在二搂开会"))
        XCTAssertFalse(XiaoLanPanes.bareMarkSameLine("今天下午三点在二楼开会", "明天上午九点去机场接人"))
        XCTAssertFalse(XiaoLanPanes.bareMarkSameLine("好的", "不行"))
        XCTAssertTrue(XiaoLanPanes.bareMarkSameLine("", ""))
    }

    /// 239 (Echo 238 on the iPad, 12-09: two messages went out without their last letter): the board's cmd+a and
    /// backspace are given time to land before 小藍's keyboard types. Measured that day with a draft in WeChat's field
    /// (tools/ipad/measure/key_race.py --draft): typed as the backspace was answered, 18 of 30 lost their last
    /// letter; ~0.25 s after, 1 of 16; ~0.45 s, 0 of 16; ~0.6 s, 0 of 36. No shorter than what was measured clean.
    func testTheClearingKeysLandBeforeTheText() {
        XCTAssertGreaterThanOrEqual(XiaoLanPanes.keysLand, 600_000_000)
        XCTAssertLessThanOrEqual(XiaoLanPanes.keysLand, 1_000_000_000)  // a send is not held a second for it
    }
}
