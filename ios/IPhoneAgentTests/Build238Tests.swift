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
    }
}
