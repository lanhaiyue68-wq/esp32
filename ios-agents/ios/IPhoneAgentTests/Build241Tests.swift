import XCTest
import UIKit
@testable import IPhoneAgent

/// 241: a line that came in while 小藍 typed, lost when the place its last read ended was 「not sure」.
/// Echo 240 on the iPad: 12-09 23:05 首爾 (the night's wave, 企微测试群: 大藍's answer came in a second after the chat
/// was opened for an order, 【协二8】 went out under it, never reported), and 12-10 02:42 / 02:53 again, twice of two,
/// with a four-row line among the last two lines read; 02:49, every line a short one, it was reported.
@MainActor final class Build241Tests: XCTestCase {
    typealias Line = WatchReport.Line
    func theirs(_ t: String) -> Line { Line(sender: "测试员", text: t, mine: false) }
    func mine(_ t: String) -> Line { Line(sender: "", text: t, mine: true) }
    /// The read right after a send, as XiaoLanPaneWatch makes it.
    func afterSend(_ window: [Line], _ history: [Line]) -> XiaoLanBatch.Pick {
        XiaoLanBatch.pick(window, history: history, opened: .live, justSent: true, afterSend: true)
    }

    let long = "这是一条比较长的测试消息，用来看夹在中间的消息会不会被读到：一二三四五六七八九十，甲乙丙丁戊己庚辛壬癸，子丑寅卯辰巳午未申酉戌亥，收到不用回。"
    /// The same line as it is read another time: one character off.
    var longOff: String { long.replacingOccurrences(of: "戊己庚辛", with: "戌己庚辛") }
    let came = "【大蓝】这台iPhone的系统版本是多少 → 这台 iPhone 的系统版本是 iOS 27.0.1。"
    /// Older lines higher up on the window, in the history too (a window shows eight lines or so).
    var above: [Line] {
        [theirs("早上好，今天测一下"), mine("【代发验证1701】垫1，收到不用回"), mine("【代发验证1701】垫2，收到不用回"), mine("【代发验证1701】垫3，收到不用回")]
    }

    /// 02:42: the line before the last one read is the long one (12-09 23:05 the same: 【协二4】 before 【协二7】).
    func testALineComeInWhileTypingIsNewThoughTheLongLineBeforeTheLastReadsAnotherWay() {
        let history = above + [mine("【代发验证1701】垫4，收到不用回"), mine("【夹1740长1】" + long), mine("【夹1740长2】收到请忽略")]
        let window = above + [mine("【代发验证1701】垫4，收到不用回"), mine("【夹1740长1】" + longOff), mine("【夹1740长2】收到请忽略"),
                              theirs(came), mine("【夹1740长3】" + long)]
        XCTAssertEqual(XiaoLanBatch.anchor(window, history: history)?.sure, false, "the fault's shape: the place is found, not surely")
        let sent = afterSend(window, history)
        XCTAssertEqual(sent.lines.map(\.text), [came], sent.why)
        XCTAssertFalse(sent.anchored, "so the log says which rule took it")
        // 240's reading of the same screen: none (the fault)
        XCTAssertTrue(XiaoLanBatch.pick(window, history: history, opened: .live, justSent: true).lines.isEmpty)
        // any other read — a pass within 20 s of the send, the chat opened again later — as before, none
        XCTAssertTrue(XiaoLanBatch.pick(window, history: history, opened: .live, justSent: false).lines.isEmpty)
    }

    /// 02:53: the last line read is the long one itself.
    func testALineComeInWhileTypingIsNewThoughTheLastLineReadReadsAnotherWay() {
        let history = above + [mine("【夹1752长4】收到请忽略"), mine("【夹1752长5】" + long)]
        let window = above + [mine("【夹1752长4】收到请忽略"), mine("【夹1752长5】" + longOff), theirs(came), mine("【夹1752长6】收到请忽略")]
        XCTAssertEqual(XiaoLanBatch.anchor(window, history: history)?.sure, false)
        let sent = afterSend(window, history)
        XCTAssertEqual(sent.lines.map(\.text), [came], sent.why)
        // two came in: both, in their order
        let two = Array(window.dropLast()) + [theirs("还有，电池健康度是多少"), mine("【夹1752长6】收到请忽略")]
        XCTAssertEqual(afterSend(two, history).lines.map(\.text), [came, "还有，电池健康度是多少"])
        // the same sentence said before, higher up in the chat (02:53 itself: 大藍's answer of 02:49 twelve lines up,
        // in the history): the place tells it is new, not its words
        let before = [theirs(came), mine("【夹1748短12】收到请忽略")]
        let again = afterSend(before + window, before + history)
        XCTAssertEqual(again.lines.map(\.text), [came], again.why)
    }

    /// A video come in over the line just sent, a video of the same length among the last lines read: told by its
    /// place (its words are no place to go on from, and its 「0:03」 is no quote's head).
    func testAVideoComeInWhileTypingIsToldByItsPlace() {
        let history = above + [mine("【夹1752长4】收到请忽略"), theirs("[视频] 0:03"), mine("【夹1752长5】" + long)]
        let window = above + [mine("【夹1752长4】收到请忽略"), theirs("[视频] 0:03"), mine("【夹1752长5】" + longOff), theirs("[视频] 0:03"), mine("好的收到")]
        XCTAssertEqual(XiaoLanBatch.anchor(window, history: history)?.sure, false)
        let sent = afterSend(window, history)
        XCTAssertEqual(sent.lines.map(\.text), ["[视频] 0:03"], sent.why)
        // none came in: the old one is not taken
        XCTAssertTrue(afterSend(Array(window.dropLast(2)) + [mine("好的收到")], history).lines.isEmpty)
    }

    /// What was read before is no news, however it reads now.
    func testAnOldLineReadAnotherWayIsNotNews() {
        let reply = "周末营业到晚上十点，节假日照常营业，宠物可以进店，但是需要牵绳或者放在宠物包里，谢谢您的理解和配合。"
        let replyOff = reply.replacingOccurrences(of: "牵绳", with: "牵蝇")
        let asked = "你们周末营业到几点，可以带宠物进店吗"
        // the line just answered, a character off, right over the answer: by its place it is the history's last line
        let history = above + [mine("好的，马上为您查询"), mine(reply), theirs(asked)]
        let window = above + [mine("好的，马上为您查询"), mine(replyOff), theirs(asked.replacingOccurrences(of: "进店吗", with: "进店码")), mine("欢迎周末过来。")]
        XCTAssertEqual(XiaoLanBatch.anchor(window, history: history)?.sure, false)
        XCTAssertTrue(afterSend(window, history).lines.isEmpty)
        // one old line read as two now (the place counts one line too few): its rows are words the history holds
        let rows = above + [mine("好的，马上为您查询"), theirs("你们周末营业到几点，"), theirs("可以带宠物进店吗"), mine("欢迎周末过来。")]
        XCTAssertTrue(afterSend(rows, above + [mine("好的，马上为您查询"), theirs(asked)]).lines.isEmpty)
        // a line of mine read on the other side now is still not theirs; the line under it is
        let flipped = above + [mine("【夹1752长2】收到请忽略"), theirs("【夹1752长4】收到请忽略"), theirs(came), mine("【夹1752长6】收到请忽略")]
        let pick = afterSend(flipped, above + [mine("【夹1752长2】收到请忽略"), mine("【夹1752长4】收到请忽略")])
        XCTAssertEqual(pick.lines.map(\.text), [came], pick.why)
        // 193's case stays: a lone 「1」 over an old reply of mine is not taken because another reply went out under it
        let lone = [theirs("好的谢谢你"), theirs("1"), mine(replyOff), mine("欢迎周末过来。")]
        XCTAssertTrue(afterSend(lone, [theirs("好的谢谢你"), mine(reply)]).lines.isEmpty)
        // 219's case: the same answer given twice; the line found is the older copy (the newer one reads a character
        // off, the line after it too) — what lies between is not news
        let twice = [mine(reply), theirs("那周日呢，周日也是十点吗"), mine(replyOff), theirs("好吧"), mine("欢迎周末过来。")]
        let said = [mine(reply), theirs("那周日呢，周日也是十点吗"), mine(reply), theirs("好的")]
        XCTAssertEqual(XiaoLanBatch.anchor(twice, history: said)?.sure, false)
        XCTAssertTrue(afterSend(twice, said).lines.isEmpty)
    }

    /// The place found surely: as before, whatever follows it.
    func testASurePlaceIsReadAsBefore() {
        let history = above + [mine("【夹1748短3】收到请忽略"), mine("【夹1748短4】收到请忽略")]
        let window = history + [mine("【夹1748短5】收到请忽略"), theirs(came), mine("【夹1748短6】收到请忽略")]
        let pick = afterSend(window, history)
        XCTAssertEqual(pick.lines.filter { !$0.mine }.map(\.text), [came])
        XCTAssertTrue(pick.anchored)
        XCTAssertEqual(pick.why, "after the last line read")
    }

    func testTheSameWords() {
        XCTAssertTrue(XiaoLanBatch.sameWords("好的", "好的。"))
        XCTAssertFalse(XiaoLanBatch.sameWords("在吗", "在码"), "too short to be told alike: the place tells such a line")
        XCTAssertTrue(XiaoLanBatch.sameWords("你们周末营业到几点，可以带宠物进店吗", "可以带宠物进店吗"), "a row of it")
        XCTAssertTrue(XiaoLanBatch.sameWords(long, longOff))
        XCTAssertTrue(XiaoLanBatch.sameWords("可以进店", "可以进庄"), "a short line a character off")
        XCTAssertFalse(XiaoLanBatch.sameWords("到店3人", "到店8人"), "another number is another line")
        XCTAssertFalse(XiaoLanBatch.sameWords("【夹1752长4】收到请忽略", "【夹1752长2】收到请忽略"), "numbered lines are each their own")
        XCTAssertFalse(XiaoLanBatch.sameWords(came, "【夹1752长5】" + long))
        XCTAssertFalse(XiaoLanBatch.sameWords("", "好的"))
    }

    // MARK: the screens of the three times it was lost and of the time it was read (WeCom's window; the other blacked out)

    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "jpg"), name)
        return try Data(contentsOf: url)
    }

    /// The window's lines as paneRead hands them to XiaoLanBatch.pick (its digits and its group names left out).
    private func lines(_ name: String) throws -> [Line] {
        let frame = try fixture(name)
        let crop = try XCTUnwrap(XiaoLanPanes.crop(frame, CGRect(x: 0.4745, y: 0, width: 0.5255, height: 1)))
        let rows = CandidatePicker.rows(in: crop, top: 0, bottom: 1)
        let title = XiaoLanPanes.titleLine(rows)
        guard let read = WatchOCR.screen(crop, title: title, rows: rows, banner: false) else {
            print("DIAG241 \(name): not read as a chat (title 「\(title)」, view \(XiaoLanPanes.view(rows)))")
            return []
        }
        var lines = read.lines.map { Line(sender: XiaoLanPanes.listName($0.sender), text: $0.text, mine: $0.mine, y: $0.y) }
        if let px = WatchOCR.Pixels(crop) {
            let bottom = min(px.inputTop(from: 0.3) ?? 0.93, XiaoLanMediaFind.quickBarTop(rows) ?? 1) - 0.005
            let tops = XiaoLanMediaFind.avatarTops(px, bottom: bottom)
            let merged = XiaoLanMediaFind.oneLinePerAvatar(lines, tops: tops)
            print("DIAG241 \(name): title 「\(read.title)」 \(lines.count) line(s), \(merged.count) after one-per-avatar")
            lines = merged
        }
        for x in lines.suffix(6) {
            print("DIAG241 \(name) line: \(x.mine ? "me" : "them") y \(String(format: "%.3f", x.y ?? -1)) 「\(x.text)」")
        }
        return lines
    }

    /// The read before 大藍's line came in, then the read after 小藍's next line went out under it: 大藍's line is among
    /// the new ones, and no other line of theirs. What this reader made of each screen and which rule took the line is
    /// printed for the build's log (DIAG241 …) — the simulator's reader and the iPad's may differ, and the place may be
    /// sure here.
    func testTheLineBetweenIsTakenOnTheScreensItWasLostOn() throws {
        let pairs = [("echo240-between-a", "echo240-between-c", "12-09 23:05, lost"), ("echo240-between-e", "echo240-between-f", "12-10 02:42, lost"),
                     ("echo240-between-g", "echo240-between-h", "12-10 02:53, lost"), ("echo240-between-i", "echo240-between-j", "12-10 02:49, read")]
        for (before, after, what) in pairs {
            let history = Array(try lines(before).suffix(20)), window = try lines(after)
            XCTAssertFalse(history.isEmpty, "\(before) not read")
            XCTAssertFalse(window.isEmpty, "\(after) not read")
            guard !history.isEmpty, !window.isEmpty else { continue }
            let at = XiaoLanBatch.anchor(window, history: history)
            let old = XiaoLanBatch.pick(window, history: history, opened: .live, justSent: true)
            let pick = afterSend(window, history)
            let new = pick.lines.map { "\($0.mine ? "me" : "them")「\($0.text.prefix(18))」" }
            let place = at.map { "\($0.index) \($0.sure ? "sure" : "not sure")" } ?? "none"
            print("DIAG241 pick \(what): anchor \(place) of \(window.count); new \(new) (\(pick.why)); as 240 read it \(old.lines.filter { !$0.mine }.count) of theirs")
            XCTAssertTrue(pick.lines.contains { !$0.mine && $0.text.contains("iPhone") }, "\(what): 大藍's line not among the new ones: \(new) (\(pick.why))")
            XCTAssertFalse(pick.lines.contains { !$0.mine && !$0.text.contains("iPhone") }, "\(what): a line that is not 大藍's taken for new: \(new)")
        }
    }
}
