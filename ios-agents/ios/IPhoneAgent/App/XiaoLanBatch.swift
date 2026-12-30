import Foundation

/// 193 (user 11-27, said many times: 「紅點上的數字是幾就只處理最新那幾條，舊訊息一律不回、不點開」; Echo 192 18:03–18:41:
/// lines read long before were answered and opened again — N52 a list preview not matching, N61 media from the whole
/// window, N60 a file card split in two taking a place, N46 no number read and the old guess taken): the one place that
/// says which lines on a chat's window are this time's new ones. What is reported, what media is opened and which
/// questions quoting a message are looked into all come from these lines; nothing else picks lines.
/// - opened by its red mark, its number read: the newest that many lines of others after my last line;
/// - its number not read (a bare dot, or not told apart): what came after the last line read here, and only after my
///   last line; neither on the window: its newest line alone;
/// - open on the window as a line comes in, back on it after a message was looked at, or opened again for its list
///   line (no mark): only what follows the last line read here; nothing going on from it, nothing new.
@MainActor enum XiaoLanBatch {
    enum Opened: Equatable {
        case mark(Int?)  // by its red mark, the number on it when read
        case live        // open on its window (a line came in there, no mark), or back on it after a message's look
        case missed      // opened again for its list line, no mark
    }

    struct Pick { var lines: [WatchReport.Line]; var anchored: Bool; var why: String }

    /// `avatarTops`: the tops of others' avatars on the window, lowest first (XiaoLanMediaFind.avatarTops); `previewY`:
    /// where the line the list's preview showed when the mark was read starts. With them a mark's number counts
    /// messages by their avatars, from that line down (a line OCR gave no words never pulls in an older one; one that
    /// came in after the mark was read is among them).
    static func pick(_ lines: [WatchReport.Line], history: [WatchReport.Line]?, opened: Opened, firstSinceLaunch: Bool = false,
                     seen: Set<String> = [], isEcho: (WatchReport.Line) -> Bool = { _ in false },
                     avatarTops: [Double]? = nil, previewY: Double? = nil, justRead: Bool = false, stale: Bool = false,
                     justSent: Bool = false, afterSend: Bool = false, listenOnly: Bool = false) -> Pick {
        let mineAt = lines.lastIndex { $0.mine }
        let afterMine = mineAt.map { $0 + 1 } ?? 0
        let start = anchor(lines, history: history ?? [])
        func after(_ from: Int, sure: Bool) -> [WatchReport.Line] {
            let tail = Array(lines[min(from, lines.count)...])
            return sure ? tail : tail.filter { !XiaoLanSelf.readBefore($0.text, known: seen) }
        }
        switch opened {
        case .mark(let n?) where n > 0:
            let others = lines[min(afterMine, lines.count)...].filter { !$0.mine && !isEcho($0) }
            // 198 (Echo 197 11-28 05:29: two pictures, the mark read 1 with only the first in; the list's 「[图片]」 then
            // taken for the second, and the first counted old — the reply went to one picture, three times): sure of
            // where the last read ended, more after it than the mark said — the rest came after the mark was read
            if let start, start.sure {
                let since = after(max(start.index, afterMine), sure: true).filter { !$0.mine && !isEcho($0) }
                if since.count > n {
                    return Pick(lines: since, anchored: true,
                                why: "its red mark said \(n); \(since.count) after the last line read (the rest came after the mark)")
                }
            }
            // 193 (Echo 193 11-27 21:14): counted by avatars when n of them show above the ones that came after the preview
            if let tops = avatarTops {
                let later = previewY.map { py in tops.filter { $0 > py + 0.005 }.count } ?? 0
                if tops.count >= later + n {
                    let cut = tops[later + n - 1] - 0.008
                    return Pick(lines: others.filter { ($0.y ?? 1) >= cut }, anchored: start != nil,
                                why: "its red mark said \(n), counted by avatars" + (later > 0 ? " (\(later) more came after its preview)" : ""))
                }
            }
            return Pick(lines: Array(others.suffix(n)), anchored: start != nil, why: "its red mark said \(n)")
        case .mark:
            if let start {
                return Pick(lines: after(max(start.index, afterMine), sure: start.sure), anchored: true,
                            why: "no number read on its mark: what came after the last line read")
            }
            if mineAt != nil {
                return Pick(lines: Array(lines[afterMine...].suffix(5)), anchored: false,
                            why: "no number read on its mark: what came after my last line")
            }
            let theirs = lines.filter { !$0.mine && !isEcho($0) }
            // 277 (小藍 276, 12-30, the desktop away from 01:18: a muted group's mark is a bare dot and the group is read
            // every three minutes; in 27 of 79 reads the last line read had gone off the window, and its newest line alone
            // was told, the others never): a group read here before and only listened to — each of theirs on the window
            // never read here; a picture or a card only when it is the newest (no more of them opened than before)
            if listenOnly, !stale, !(history ?? []).isEmpty {
                let fresh = theirs.enumerated().filter { i, l in
                    i == theirs.count - 1 || (!XiaoLanSelf.readBefore(l.text, known: seen) && !XiaoLanMediaFind.quoteHead(l.text)
                                              && !WatchOCR.mediaLine(l.text))
                }.map(\.element)
                if fresh.count > 1 {
                    return Pick(lines: fresh, anchored: false,
                                why: "no number read on its mark, the last line read gone off the window: all of theirs on it never read here")
                }
            }
            return Pick(lines: Array(theirs.suffix(1)), anchored: false,
                        why: "no number read on its mark, nothing read before or mine on the window: its newest line")
        case .live, .missed:
            if firstSinceLaunch { return Pick(lines: [], anchored: start != nil, why: "open when watching started, no red mark") }
            // 196 (N88; user 11-28 chose 「回覆前再讀一次」): read again right after a read, before any answer, the last
            // lines of that read are surely still on the window: what comes after them, wherever they are, is new
            // 242 (Echo 241 on the iPad, 12-10 05:26, 企微测试群: a five-line message read again 0.5 s after its read came
            // out 98 characters for 96, three of them read another way — not found, and reported a second time): a long
            // line read a little differently is the same line here (`readAgain`)
            if justRead, let end = readEnd(lines, history: history ?? [], readAgain: true) {
                return Pick(lines: Array(lines[end...]), anchored: true, why: "read again right after its read")
            }
            // 211 (Echo 210 11-30 03:00, the night's test: WeCom's back clicked by the window's very top scrolled 主人 up to
            // the day before — a voice note, a video and a picture under 「昨天 22:13」, an 「EchoTest218.docx」 of mine over
            // them taken for the last line read (one is sent every round) — and all three were looked at and answered):
            // `stale`, the window's lowest time label two hours or more back — the chat scrolled up — nothing on it is new
            // without a mark
            if stale {
                return Pick(lines: [], anchored: false, why: "the window shows older lines (its lowest time label two hours or more back): none new")
            }
            guard let start else {
                // 218 (Echo 217, 12-02 21:08, 测试群, the frame kept: 「哈喽」 answered, 「1」…「10」 come in while the answer
                // was typed — 「哈喽」 and 「1」 pushed off the window's top, 「2」…「10」 over my answer at its foot — and
                // nothing 「goes on from the last line read」: none taken): `justSent`, my newest line the answer this
                // pass has just sent — theirs between it and the line of mine before it (or the window's top), none of
                // them a line of the history, came in after the line that was answered: new, read before or not.
                // (What was pushed off the window's top with it is not seen here.)
                if justSent, let mineAt {
                    func key(_ l: WatchReport.Line) -> String { XiaoLanSelf.plain(l.text) + (l.mine ? "|me" : "") }
                    let from = lines[..<mineAt].lastIndex { $0.mine }.map { $0 + 1 } ?? 0
                    let read = Set((history ?? []).map(key))
                    let came = lines[from..<mineAt].filter { !$0.mine && !isEcho($0) && !read.contains(key($0)) && !XiaoLanMediaFind.quoteHead($0.text) }
                    if !came.isEmpty {
                        return Pick(lines: Array(came), anchored: false,
                                    why: "the last line read pushed off the window: theirs over the answer just sent, come in while it was typed")
                    }
                }
                // 198 (B16/B17, Echo 197 11-28 15:41–15:43: 「你工号多少 我要表扬你」 and a 个人名片 came in while 主人 was
                // open — no mark — the last line read not found on the window, and both were lost): theirs under my newest
                // line came after my reply; those never read here before (not a quote box's 「name：…」) are new
                if let mineAt {
                    let fresh = lines[(mineAt + 1)...].filter { l in
                        !l.mine && !isEcho(l) && !XiaoLanSelf.readBefore(l.text, known: seen) && !XiaoLanMediaFind.quoteHead(l.text)
                            // 203b (Echo 203 11-29 03:19: a voice note reported three times, each look after its job — the
                            // last line read gone off the window — taking it for new): with no place to go on from, a media
                            // line read before by its words is old
                            && !(WatchOCR.mediaLine(l.text) && seen.contains(XiaoLanSelf.plain(l.text)))
                    }
                    if !fresh.isEmpty {
                        return Pick(lines: Array(fresh), anchored: false,
                                    why: "the last line read not on the window: theirs after my newest line, never read before (B16)")
                    }
                }
                return Pick(lines: [], anchored: false, why: "nothing on the window goes on from the last line read")
            }
            // 193 (N71, Echo 193 11-27 21:29: 主人 read with no mark, the last line read found only by an older line of
            // the history (not sure); a lone 「1」 above my two old replies — never read before, OCR had given it no
            // words — was taken for new and answered): found not surely, what is new comes after my last line too
            let from = start.sure ? start.index : max(start.index, afterMine)
            let rest = after(from, sure: start.sure)
            // 241 (Echo 240 on the iPad, 12-09 23:05 首爾, 企微测试群: 大藍's line came in a second after the chat was
            // opened for an order, 【协二8】 went out under it, and it was never reported; 12-10 02:42 and 02:53 the same,
            // twice of two, with a four-row line among the last two lines read, and reported when every line was a
            // short one): one of the last two lines read is read another way than before — a long one does it — so
            // the place is 「not sure」 and only what lies under my newest line can be new; that line is the one just
            // sent, at the window's foot, and what came in while it was typed lies over it: kept as read, lost for
            // good. 218's rule was only for a place not found at all. `afterSend` — the read made right after a send,
            // from the history as it was before it (a later read has my line in its history: there the same rule would
            // take a line answered already for new) — and the place not sure: theirs right over the line just sent,
            // under where the reading ended by the lines' places (cameInWhileTyping).
            if !start.sure, afterSend {
                let came = cameInWhileTyping(lines, history: history ?? [], isEcho: isEcho)
                if !came.isEmpty {
                    return Pick(lines: came + rest, anchored: false,
                                why: "the last line read not surely found: theirs right over the line just sent, come in while it was typed")
                }
            }
            return Pick(lines: rest, anchored: true, why: "after the last line read")
        }
    }

    /// 245: theirs under my newest line on the window; nil with no line of mine on it.
    static func theirsAfterMine(_ lines: [WatchReport.Line]) -> Int? {
        guard let i = lines.lastIndex(where: { $0.mine }) else { return nil }
        return lines[(i + 1)...].filter { !$0.mine }.count
    }

    /// 245 (12-10 09:54–09:55 on the iPad: one picture read 「[视频号] DEYKWS」, 「[视频号] OAXNNC」, 「[图片]」 at the reads
    /// after its looks, answered three times): the read right after a chat's media were looked at finds only media lines
    /// new (a picture, a video, a voice note, a link, a file) and as many lines of theirs under my newest line as when the
    /// media were found (`looked`): nothing came in — a new message is one more there. Not with no line of mine on the
    /// window either time, nor with words of theirs among the new ones.
    static func sameAsLooked(_ lines: [WatchReport.Line], fresh: [WatchReport.Line], looked: Int?) -> Bool {
        guard let looked, let now = theirsAfterMine(lines), now == looked else { return false }
        let theirs = fresh.filter { !$0.mine }
        return !theirs.isEmpty && theirs.allSatisfy { XiaoLanMediaFind.kind(of: $0.text) != nil }
    }

    /// 241: two readings of the same words, whichever side each was read on: the same; one within the other (three
    /// characters or more — a row of it); as long as each other with a character in ten read another way (one at the
    /// least, no digit: XiaoLanSelf.readBefore's measure); or alike (six or more, XiaoLanMediaFind.likeness 0.75, the
    /// digits of both the same).
    static func sameWords(_ a: String, _ b: String) -> Bool {
        let p = Array(XiaoLanSelf.plain(a)), q = Array(XiaoLanSelf.plain(b))
        guard !p.isEmpty, !q.isEmpty else { return false }
        if p == q { return true }
        let n = min(p.count, q.count)
        guard n >= 3 else { return false }
        let (short, long) = p.count <= q.count ? (String(p), String(q)) : (String(q), String(p))
        if long.contains(short) { return true }
        if p.count == q.count {
            let differ = zip(p, q).filter { $0 != $1 }
            if differ.count <= max(1, n / 10), !differ.contains(where: { $0.isNumber || $1.isNumber }) { return true }
        }
        // alike only with the same digits in both: 「【…长4】收到请忽略」 and 「【…长2】收到请忽略」 are two lines
        return n >= 6 && p.filter(\.isNumber) == q.filter(\.isNumber) && XiaoLanMediaFind.likeness(short, long) >= 0.75
    }

    /// 241: the lines of theirs right over my newest line — the one just sent — that came in after the last read; for
    /// the read made right after the send only (the history is the one from before it).
    /// Where that read ended is told by place, not by words: the newest of the history's last eight lines found over
    /// my newest line (three characters or more, as `anchor` has it; no 「[视频] 0:03」, whose words another video has
    /// too), and as many lines under it as the history had after it — those are the old ones, read another way now. From my newest line up to there: theirs, till a line
    /// of mine or a line with the words of the line found or of one after it (`sameWords`: an old line in two rows
    /// now, or read on the other side, is no news; a message with no words of its own — 「[图片]」 — is told by its
    /// place alone, as XiaoLanSelf.readBefore has it). The same sentence said again in an older part of the chat does
    /// not make a line old: its place does. None when the line found shows again under itself in other words (219: the
    /// one found may be an older copy of the same sentence). A quote's head and a voice note's words are left out, as
    /// 218's rule leaves them.
    static func cameInWhileTyping(_ lines: [WatchReport.Line], history: [WatchReport.Line],
                                  isEcho: (WatchReport.Line) -> Bool = { _ in false }) -> [WatchReport.Line] {
        guard let mineAt = lines.lastIndex(where: { $0.mine }), mineAt > 0, !history.isEmpty else { return [] }
        func key(_ l: WatchReport.Line) -> String { XiaoLanSelf.plain(l.text) + (l.mine ? "|me" : "") }
        for k in stride(from: history.count - 1, through: max(0, history.count - 8), by: -1)
        where XiaoLanSelf.plain(history[k].text).count >= 3 && !WatchOCR.mediaLine(history[k].text) {
            let found = history[k], want = key(found)
            guard let i = lines[..<mineAt].lastIndex(where: { key($0) == want }) else { continue }
            if lines[(i + 1)..<mineAt].contains(where: { $0.mine == found.mine && sameWords($0.text, found.text) }) { return [] }
            let old = history[k...]
            let floor = i + 1 + (history.count - 1 - k)
            var came: [WatchReport.Line] = []
            var j = mineAt - 1
            while j >= floor {
                let l = lines[j]
                if l.mine { break }
                let media = WatchOCR.mediaLine(l.text)
                if !media, old.contains(where: { sameWords($0.text, l.text) }) { break }
                // (「[视频] 0:03」 has a colon as a quote's 「name：」 has: a media line is no quote's head)
                if !isEcho(l), media || !XiaoLanMediaFind.quoteHead(l.text) { came.insert(l, at: 0) }
                j -= 1
            }
            return came
        }
        return []
    }

    /// 218 (Echo 217, 12-02 21:04, WeChat: a picture read and answered, three more came in as the chat was left — no red
    /// mark, its list line 「[图片]」 — and the chat was not opened for them: 193's rule, 「a preview that is only a
    /// kind's tag, such a message among the last lines read there」, took them for the picture already read): the list's
    /// tag is the message already read only when no line of mine follows the last such message read there — had it been
    /// answered, the answer would be the list's line. (193's own case stays: a voice note's words under it are not mine.)
    static func tagAlreadyRead(_ kind: XiaoLanMediaFind.Kind, history: [WatchReport.Line]) -> Bool {
        let recent = Array(history.suffix(8))
        guard let i = recent.lastIndex(where: { XiaoLanMediaFind.kind(of: $0.text) == kind }) else { return false }
        return !recent[(i + 1)...].contains { $0.mine }
    }

    /// 218 (user 12-02: 「來一堆消息的話，要能都收到…尤其是群消息」「你可以不回，但是你要知道」; 测试群 21:08 and 企微测试群
    /// 21:46: a burst of 「1」…「10」 came in while an answer was typed, the last line read pushed off the window's top,
    /// 「nothing on the window goes on from the last line read」): the window does not go on from the reading — neither its
    /// last lines one after another nor a sure place — and shows lines of others the history does not hold, two or more:
    /// the chat is to be looked up till the reading's end shows (AppModel.paneBackfill).
    static func needsBackfill(_ lines: [WatchReport.Line], history: [WatchReport.Line]) -> Bool {
        guard history.count >= 2, !lines.isEmpty else { return false }
        if readEnd(lines, history: history) != nil { return false }
        if let a = anchor(lines, history: history), a.sure { return false }
        func key(_ l: WatchReport.Line) -> String { XiaoLanSelf.plain(l.text) + (l.mine ? "|me" : "") }
        let read = Set(history.map(key))
        return lines.filter { !$0.mine && !read.contains(key($0)) }.count >= 2
    }

    /// 219: two lines of the same side with the same words, or six or more of them the same at their start or their
    /// end — one sentence read twice (a character dropped or added), or said twice.
    static func alike(_ a: WatchReport.Line, _ b: WatchReport.Line) -> Bool {
        guard a.mine == b.mine else { return false }
        let p = Array(XiaoLanSelf.plain(a.text)), q = Array(XiaoLanSelf.plain(b.text))
        if p == q { return true }
        let n = min(p.count, q.count)
        guard n >= 6 else { return false }
        var head = 0
        while head < n, p[head] == q[head] { head += 1 }
        var tail = 0
        while tail < n, p[p.count - 1 - tail] == q[q.count - 1 - tail] { tail += 1 }
        return head >= 6 || tail >= 6
    }

    /// 196 (N88): where the last lines of a read just made (up to three, at least two) show, one after another, on the
    /// window, the lowest such place: the index after them; nil: not shown so.
    /// 242 `readAgain` (the read made just before, the window unmoved): a line 15 characters or longer is the same as
    /// one of the read's though read a little differently — the same digits in the same order (「长2」 and 「长3」 never
    /// are) and 8 % of its characters or two, whichever is more, read another way; a shorter line only as it was read.
    static func readEnd(_ lines: [WatchReport.Line], history: [WatchReport.Line], readAgain: Bool = false) -> Int? {
        func key(_ l: WatchReport.Line) -> String { XiaoLanSelf.plain(l.text) + (l.mine ? "|me" : "") }
        let k = min(3, history.count)
        guard k >= 2, lines.count >= k else { return nil }
        let want = history.suffix(k).map(key), cur = lines.map(key)
        for i in stride(from: cur.count - k, through: 0, by: -1) where Array(cur[i..<(i + k)]) == want { return i + k }
        guard readAgain else { return nil }
        let old = Array(history.suffix(k))
        for i in stride(from: lines.count - k, through: 0, by: -1)
        where (0..<k).allSatisfy({ readAlike(lines[i + $0], old[$0]) }) { return i + k }
        return nil
    }

    /// 0–9 only: 一二三 are words too, and 一 is read as a dash often enough.
    private static func digits(_ c: [Character]) -> [Character] { c.filter { $0.isASCII && $0.isNumber } }

    /// 242: the same line read twice a moment apart (`readEnd`'s `readAgain`).
    static func readAlike(_ a: WatchReport.Line, _ b: WatchReport.Line) -> Bool {
        guard a.mine == b.mine else { return false }
        let p = Array(XiaoLanSelf.plain(a.text)), q = Array(XiaoLanSelf.plain(b.text))
        if p == q { return true }
        guard min(p.count, q.count) >= 15, digits(p) == digits(q) else { return false }
        let most = max(2, max(p.count, q.count) * 8 / 100)
        guard abs(p.count - q.count) <= most else { return false }
        // edit distance, given up past `most`
        var row = Array(0...q.count)
        for i in 1...p.count {
            var prev = row[0]
            row[0] = i
            var least = row[0]
            for j in 1...q.count {
                let up = row[j]
                row[j] = p[i - 1] == q[j - 1] ? prev : min(prev, row[j - 1], up) + 1
                prev = up
                least = min(least, row[j])
            }
            if least > most { return false }
        }
        return row[q.count] <= most
    }

    /// Where the new lines start on the window: after the history's end at its top or anywhere on it (sure); else
    /// after the newest of the history's last eight lines long enough to know (three characters or more) that shows,
    /// the history's later lines right after it skipped (not sure: lines read before are left out of what follows too).
    /// 193 (N52: the history ended on a voice note, 「3"」, too short to find, and its words had come in under it).
    static func anchor(_ lines: [WatchReport.Line], history: [WatchReport.Line]) -> (index: Int, sure: Bool)? {
        guard !history.isEmpty, !lines.isEmpty else { return nil }
        func key(_ l: WatchReport.Line) -> String { XiaoLanSelf.plain(l.text) + (l.mine ? "|me" : "") }
        // the history's end at the window's top (WatchReport.new's way, up to two lines down): two lines or more, or one
        // long one — a single short line (「[语音] 3"」) matches older lines too (N52: the window's third line, an older
        // note of the same length, was taken for the history's end, and the picture and notes after it for new)
        let cur = lines.map(key), old = history.map(key)
        var best: (end: Int, run: Int)?
        for skip in 0...min(2, cur.count) {
            for run in stride(from: min(old.count, cur.count - skip), through: 1, by: -1)
            where Array(old.suffix(run)) == Array(cur[skip..<(skip + run)]) {
                if run > (best?.run ?? 0) { best = (skip + run, run) }
                break
            }
        }
        // 219 (218 on the iPad, 12-03 09:02–09:03, WeChat's 主人: 「托底测试」, answered eight minutes before, reported
        // again and answered again, then with the two lines under it twice more. Every answer there was the same
        // sentence — the server's, as a real one's 「这个我确认一下再回复您」 — and the same sentence is not read the same
        // twice (the log: 「…具体的需求…」, 「…具体需求…」): the history's last line, that sentence, matched an OLDER copy
        // of it in the window's first three lines — alone, the lines round the true one read a character off — and
        // everything under the older copy was new, surely): a single line is where the reading ended only when no
        // other line on the window is like it (`alike`); with one, the place is not sure
        let last = history[history.count - 1]
        func alone(_ at: Int) -> Bool { !lines.indices.contains { $0 != at && alike(lines[$0], last) } }
        if let best, best.run >= 2 || (XiaoLanSelf.plain(last.text).count >= 6 && alone(best.end - 1)) { return (best.end, true) }
        if let after = XiaoLanSelf.afterAnchor(lines, history: history) {
            // afterAnchor has the line before agree too, but for a match on the window's first line (none before it)
            let at = lines.count - after.count - 1
            if (at >= 1 && history.count >= 2) || alone(at) { return (lines.count - after.count, true) }
        }
        // 218 (Echo 217, 12-02 21:08, 测试群: 「哈喽」 read and answered, and 「1」…「10」 came in while the answer was
        // typed — over it on the window. The last line read, 「哈喽」, is too short to go on from by itself (afterAnchor
        // wants three characters), so the place was 「not sure」, only what lay under my newest line could be new, and
        // of that only what was never read before — 「1」…「10」 had all been read in that group on other days: ten lines
        // lost, 「quiet; back to the list」; the owner: 「來一堆消息的話，要能都收到」): the history's last lines found one
        // after another on the window (readEnd: its last three, two at the least) are where the reading ended, surely,
        // however short each is — what follows them is new, read before or not
        if let end = readEnd(lines, history: history) { return (end, true) }
        for k in stride(from: history.count - 1, through: max(0, history.count - 8), by: -1)
        where XiaoLanSelf.plain(history[k].text).count >= 3 {
            let want = key(history[k])
            guard let i = lines.lastIndex(where: { key($0) == want }) else { continue }
            let later = Set(history[(k + 1)...].map(key))
            var j = i + 1
            while j < lines.count, later.contains(key(lines[j])) { j += 1 }
            return (j, false)
        }
        return nil
    }
}
