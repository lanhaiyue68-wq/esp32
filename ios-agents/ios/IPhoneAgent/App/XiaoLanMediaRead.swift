#if XIAOLAN
import Foundation
import UIKit

/// 188: one voice note, video, picture, file or link read in a chat, opened and looked at before it is reported.
/// 203: the pasteboard's text as read off the main thread (XiaoLanMediaRead.paneReadPasteboard).
final class PasteSlot: @unchecked Sendable { let lock = NSLock(); var done = false; var text: String? }

struct MediaJob {
    var app: XiaoLanOrders.App
    var side: Int
    var chat: String
    var group: Bool
    var sender: String
    var kind: XiaoLanMediaFind.Kind
    var text: String  // the line as read, or the list preview's (「[语音] 7"」)
    var atMe: Bool
    /// Which of its kind on the window, from the bottom (0: the newest), when several came together.
    var rank = 0
    /// 192 (N45): a line of others quoting this message (「这里面讲了什么」), answered with what is seen in it; which of
    /// the lines with those words, from the bottom.
    var question = ""
    var questionRank = 0
    /// 193 (N54): the newest line with words of its own on the window when it was read: the window still showing it is
    /// the chat at its bottom (not jumped to older lines as the keyboard went down).
    var newest = ""
}

/// Frames grabbed while a video plays (main actor only).
@MainActor private final class FrameBox { var frames: [Data] = [] }

/// 188 (user 11-27): 「鏈接點開看，比如抖音快手小紅書鏈接就直接點開…圖片要會看内容，影片要看是什麽還要知道説了什麽，
/// 文件要打開看…語音也要轉文字看到…給別人回消息要引用那條消息回復」. How each opens and closes was measured on the
/// iPad, both apps side by side (docs/plan-188-media.md); where to click comes from XiaoLanMediaFind. A voice note is
/// never played and 「取消转换」 never clicked (user's rule); a picture is never clicked blind (no words to find it by:
/// the chat as it shows goes to the model).
extension AppModel {
    /// The media read in paneRead: each opened, looked at, closed and reported (what was seen, or why not, so the line
    /// is never lost), the other window waiting meanwhile.
    func paneMediaRun(_ state: inout PaneWatchState) async {
        // 193 (N63): after them, what came into their chats meanwhile is read (it may bring media of its own: again,
        // three rounds at most)
        var round = 0
        while !state.media.isEmpty, round < 3, watching, !Task.isCancelled {
            round += 1
            let jobs = state.media
            state.media.removeAll()
            await paneMediaJobs(jobs, &state)
            paneTellHeld(&state)
            await paneReadAfterMedia(jobs, &state)
        }
        paneTellHeld(&state)
    }

    /// 277: what was held is told, whatever became of the look.
    private func paneTellHeld(_ state: inout PaneWatchState) {
        let held = state.heldWords
        state.heldWords.removeAll()
        for h in held where !h.messages.isEmpty {
            ReadLog.append(h.messages)
            watchRead += h.messages.count
            (h.app == .wework ? weworkTool : chatTool).report(h.messages)
            DebugLog.write("watch: \(h.app.rawValue): \(h.chat): \(h.messages.count) message(s) told together")
        }
    }

    private func paneMediaJobs(_ jobs: [MediaJob], _ state: inout PaneWatchState) async {
        for (n, job) in jobs.enumerated() {
            // 277: the last of its chat looked at (or left): what was seen and the words that came with it, in one go
            defer {
                if !jobs[(n + 1)...].contains(where: { $0.app == job.app && $0.chat == job.chat }),
                   let i = state.heldWords.firstIndex(where: { $0.app == job.app && $0.chat == job.chat }) {
                    let h = state.heldWords.remove(at: i)
                    var one = PaneWatchState()
                    one.heldWords = [h]
                    paneTellHeld(&one)
                }
            }
            let began = now()
            watchStatus = "看\(XiaoLanMediaFind.label(job.kind))：\(job.chat)…"
            // 192 (user 11-27: 「別人發了一個…過一段時間我會問你，你也能知道」): what was seen in a message is kept per chat;
            // a question quoting one already seen is answered from it, nothing opened again
            let memory = "\(job.app.rawValue)|\(job.chat)"
            let key = XiaoLanMediaFind.memoryKey(job.text)
            let known = job.question.isEmpty ? nil : state.mediaSeen[memory]?.last(where: { XiaoLanMediaFind.sameMemory($0.key, key) })
            if known != nil { DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the quoted \(job.kind.rawValue) was seen before; answered from it") }
            let got: (seen: String?, why: String?)
            if let known { got = (known.seen, nil) } else { got = await paneMedia(job) }
            if known == nil, let seen = got.seen {
                state.mediaSeen[memory, default: []].append((key: key, seen: seen))
                if (state.mediaSeen[memory]?.count ?? 0) > 30 { state.mediaSeen[memory]?.removeFirst() }
            }
            // 188 (大藍's joinVoiceText): the words a voice note was turned into show as a line under it next time:
            // kept, so that line is not a new message
            let said = "语音转文字："
            if job.kind == .voice, let seen = got.seen, seen.hasPrefix(said) {
                let key = "\(job.app.rawValue)|\(job.chat)"
                state.echoes[key, default: []].append(String(seen.dropFirst(said.count)))
                if (state.echoes[key]?.count ?? 0) > 20 { state.echoes[key]?.removeFirst() }
                // 189 (N30: 「有优惠吗？」, the words under WeCom's note, went to the server as a line of their own in the
                // same read, and the note after them: two answers): its words reported as a line already, not again
                if state.reportedLines[XiaoLanSelf.plain(String(seen.dropFirst(said.count)))] != nil {
                    DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the voice note's words were reported as a line already; not again")
                    continue
                }
            }
            let text = job.question.isEmpty ? XiaoLanMediaFind.report(job.text, kind: job.kind, seen: got.seen, failed: got.why)
                : XiaoLanMediaFind.quotedReport(question: job.question, quoted: job.text, kind: job.kind, seen: got.seen, failed: got.why)
            let message = ReadMessage(chat: job.chat, group: job.group, sender: job.sender, text: text, atMe: job.atMe)
            let with = state.heldWords.firstIndex { $0.app == job.app && $0.chat == job.chat }  // 277: before the words, told with them
            if let with {
                state.heldWords[with].messages = XiaoLanMediaFind.seenBeforeWords(state.heldWords[with].messages, message)
            } else {
                ReadLog.append([message])
                watchRead += 1
                (job.app == .wework ? weworkTool : chatTool).report([message])
            }
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): \(job.kind.rawValue) "
                + (got.seen == nil ? "not read (\(got.why ?? "-"))" : "read") + " in \(Int(now() - began)) s; " + (with == nil ? "reported" : "kept for its words"))
        }
    }

    func paneMedia(_ job: MediaJob) async -> (seen: String?, why: String?) {
        guard var look = await paneMediaChat(job) else { return (nil, "「\(job.chat)」已经不在窗口里") }
        // 191 (N29; Echo 191 15:25): 小藍's keyboard down first, the chat looked at again once it settles (every kind)
        if await paneMediaKeyboardDown(job, look), let again = await paneMediaChat(job, after: now()) { look = again }
        // 193 (N54, Echo 192 18:12: the keyboard went down, the chat jumped to its 12:40 lines, and the card was clicked
        // where it had been, on an old message): the window must still show the newest line read; else it is looked at
        // again, then scrolled to its bottom; not found, nothing is clicked
        guard let atBottom = await paneMediaAtBottom(job, look) else {
            return (nil, "聊天跳到了旧内容，没找回这一则，没有点开")
        }
        look = atBottom
        if !job.question.isEmpty { return await paneMediaQuoted(job, look) }
        switch job.kind {
        case .voice: return await paneMediaVoice(job, look)
        case .video: return await paneMediaVideo(job, look)
        case .image: return await paneMediaImage(job, look)
        case .file: return await paneMediaFile(job, look)
        case .link: return await paneMediaLink(job, look)
        }
    }

    /// 193 (N54): the job's chat showing its newest line read (or nothing to check by); looked at twice more a second
    /// apart (a keyboard going down moves it), then dragged up twice toward its bottom; nil: not found.
    private func paneMediaAtBottom(_ job: MediaJob, _ look: PaneLook) async -> PaneLook? {
        guard !job.newest.isEmpty else { return look }
        if XiaoLanMediaFind.shows(look.rows, job.newest) { return look }
        var last = look
        for attempt in 0..<4 {
            if attempt >= 2 {
                let ends = XiaoLanPanes.dragEnds(CGPoint(x: 0.6, y: 0.7), CGPoint(x: 0.6, y: 0.3))  // 205: from another spot each time
                let a = XiaoLanPanes.onScreen(ends.a, in: last.rect)
                let b = XiaoLanPanes.onScreen(ends.b, in: last.rect)
                do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: false) } catch { break }
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            // 211 (Echo 210 11-30 00:52, WeChat: the drag's bounce — the chat at its bottom already — still moving as it was
            // looked at): after a drag, the window still first
            if attempt >= 2 { await feed.settled(quiet: 0.4, least: 0.3, most: 2.0) }
            guard let l = await paneMediaChat(job, after: now()) else { return nil }
            if XiaoLanMediaFind.shows(l.rows, job.newest) {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): its newest line found again\(attempt >= 2 ? " after a drag" : "") (N54)")
                return l
            }
            // 203 (Echo 202 11-29 00:37: a voice note, a video, a 名片 and an article sent at once — the newest line read when
            // the voice's job began, my own 「…G6：引用回复」, pushed off the top by them; at the bottom the voice note was
            // there, 「not on the window」, never opened): after the drags toward the bottom, its own kind there is the bottom
            if attempt >= 2, XiaoLanMediaFind.mediaQuoteSpot(l.rows, WatchOCR.Pixels(l.crop), quote: job.text) != nil {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): at the bottom after a drag, its \(job.kind.rawValue) there (N54)")
                return l
            }
            last = l
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): 「\(job.newest.prefix(20))」 not on the window (it jumped to older lines?); nothing clicked (N54)")
        return nil
    }

    // MARK: the chat, back to it, a menu closed

    private func isJobChat(_ l: PaneLook, _ job: MediaJob) -> Bool {
        if case .chat(let t) = l.view { return WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: job.chat) }
        return false
    }

    /// 210 (Echo 209 11-30 23:12, WeChat: the picture closed by a click in place, the chat looked for 0.5 s on — while the
    /// viewer was still sliding away — 「not closed」; the place to close it then clicked on the chat itself opened another
    /// picture, and three backs in that viewer only turned it to the one before; WeChat stuck there 64 s and unwatched
    /// after): after a click that closes something, the job's chat looked for again until it shows, `seconds` at most.
    private func paneMediaChatSoon(_ job: MediaJob, within seconds: Double = 2.5) async -> PaneLook? {
        let end = now() + seconds
        while true {
            if let l = await paneMediaChat(job, after: now()) { return l }
            if now() >= end { return nil }
            try? await Task.sleep(nanoseconds: 400_000_000)
        }
    }

    /// The job's chat on its window now; nil: another page or chat shows there.
    private func paneMediaChat(_ job: MediaJob, after since: Double? = nil) async -> PaneLook? {
        guard let l = await paneLooks(after: since, side: job.side).first(where: { $0.side == job.side }), isJobChat(l, job) else { return nil }
        return l
    }

    /// Back to the job's chat from a page over it (a file's page, a web page): the window's back arrow, up to `most`
    /// times, until the chat shows. Its list showing, nothing more is clicked.
    @discardableResult
    private func paneMediaBack(_ job: MediaJob, most: Int = 3) async -> Bool {
        var waitedOnName = false
        var left = most
        var rechecks = 0  // 212: backs held because the title read as the chat's just before the click
        while left > 0 {
            // 193 (N57): a window not told (a black player, a page dimmed under a sheet) is read where it was, never left
            guard let l = await paneLookInPlace(job.side, after: now()) else {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): no window known on this side; not back (N57)")
                return false
            }
            // 209 (Echo 208 11-29 21:00, WeChat: an article read to its end, and the owner's next message came down as a
            // banner over the window's top, 「OWNER_NAME / 这里面是什么」 — no colon, so no banner to WatchOCR — and its 「OWNER_NAME」
            // read as the window's title: 「back on the chat」, nothing clicked, the article left open 211 s and WeChat
            // unwatched): the chat's name at the top counts only over the chat's own grey (or WeCom's quick bar), as the
            // watch reads a chat; else looked at again once, 3 s on, the banner gone, and the page backed out of
            if isJobChat(l, job) {
                if let px = WatchOCR.Pixels(l.crop), XiaoLanPanes.chatBackground(px) || XiaoLanPanes.weworkBar(l.rows) { return true }
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): back: its name read at the top (\(l.view)), no chat's grey under it")
                if !waitedOnName {
                    waitedOnName = true
                    DebugLog.write("watch: \(job.app.rawValue): \(job.chat): its name at the window's top, no chat under it (a banner over a page?); looked at again in 3 s")
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    continue
                }
            }
            left -= 1
            // 212 (Echo 211 11-30 08:31: Safari across the whole screen — a link taken there, the two apps not brought back
            // (辅助触控's button in the corner, the pointer not seen there) — 「window 0 not told」, and three backs clicked
            // where WeChat's arrow is — the window read 「in place」, where WeChat's had been: Safari's sidebar opened): the
            // screen not split in two, and the other app's window, read where it was, told as neither WeChat's nor
            // WeCom's — another app is across the screen, nothing clicked there (193's black player or dimmed page still
            // has the other app's window beside it, its list or quick bar told)
            if job.side < 2, let f = feed.frame, let px = WatchOCR.Pixels(f), XiaoLanPanes.windows(px).count == 1,
               let beside = await paneLookInPlace(job.side == 0 ? 1 : 0),
               XiaoLanPanes.toldApp(beside.rows, crop: beside.crop) == nil, !XiaoLanPanes.weworkBar(beside.rows) {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the screen not split and the other window neither WeChat's nor WeCom's (another app in front); no back clicked")
                return false
            }
            // 210 (Echo 209 11-30 23:43, WeChat: an article read to its comments, and the back left without a word — the
            // window at once 「a list」 or 「the chat」 — the article left open): which it was, said
            if l.view == .list {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): back: the window reads as a list (\(XiaoLanPanes.titleLine(l.rows))); nothing clicked")
                return false
            }
            // a sheet over the page (WeCom's 「即将离开」, WeChat's 「离开微信」) first: its 取消
            if let cancel = XiaoLanMediaFind.leaveSheet(l.rows) {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a leave sheet over the page on the way back; 取消 (N57)")
                _ = await paneTap(cancel, in: l.rect, wide: 0.04, tall: 0.012)
                continue
            }
            // 212 (Echo 211 11-30 08:15, WeCom: a PDF's 关闭 clicked; WeCom took it away 0.7–2 s later, the chat back on the
            // window by 08:15:26 — and at 08:15:28 the back arrow was clicked on the chat, by one look that had not taken the
            // window for it: out to the list, the picture after it 「not on the window」, three replies unquoted. A page's
            // look takes a second or two to read and the click follows it; the window may be another by then): just before
            // the click the window's top is read once more (its title only, at once); the chat's name there, no back is
            // clicked and the window is looked at whole again (twice at most)
            if rechecks < 2,
               let top = await paneLooks(after: nil, side: job.side, band: (top: 0, bottom: 0.22)).first(where: { $0.side == job.side }),
               isJobChat(top, job) {
                rechecks += 1
                left += 1
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): its title reads the chat's just before a back (the look before: \(l.view)); no back clicked, looked at again")
                continue
            }
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): back from \(l.view), title 「\(XiaoLanPanes.titleLine(l.rows))」")
            guard await paneBackClick(l, job.app.rawValue) else {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the back arrow not clicked on its page (N57)")
                return false
            }
        }
        let back = await paneMediaChat(job, after: now()) != nil
        if !back { DebugLog.write("watch: \(job.app.rawValue): \(job.chat): not back on the chat after \(most) back(s)") }
        return back
    }

    /// 193 (N70, Echo 193 11-27 21:36: WeCom's menu came up with 「引用」 right under the pointer — the press's spot — its
    /// label hidden, so 「no 引用」 and the reply went plain): the menu after a long press; up without `word` (its other
    /// words read: 复制, 转发, 删除…), looked at again with the pointer moved to the window's edge, level with the press
    /// (no click).
    private func paneMenuAfterPress(_ side: Int, _ rect: CGRect, _ word: String, pressedY: Double) async -> PaneLook? {
        guard let menu = await paneLook(side, after: now(), tries: 4, until: { l in
            XiaoLanMediaFind.menuItem(l.rows, word) != nil || XiaoLanMediaFind.menuBand(l.rows) != nil
        }) else { return nil }
        if XiaoLanMediaFind.menuItem(menu.rows, word) != nil || XiaoLanMediaFind.menuBand(menu.rows) == nil { return menu }
        let aside = XiaoLanPanes.onScreen(CGPoint(x: 0.97, y: pressedY), in: rect)
        try? await pointer.point(Double(aside.x), Double(aside.y), aim: false, rehome: false)
        DebugLog.write("watch: a menu up without 「\(word)」 read; the pointer moved off it and the menu read again (N70)")
        return await paneLook(side, after: now(), tries: 3, until: { XiaoLanMediaFind.menuItem($0.rows, word) != nil }) ?? menu
    }

    /// A long-press menu closed by a click on a bare spot of the chat's right edge; none found, nothing clicked.
    private func paneMediaCloseMenu(_ menu: PaneLook) async {
        guard let spot = XiaoLanMediaFind.blankSpot(menu.rows, px: WatchOCR.Pixels(menu.crop)) else {  // 204: bare grey only
            DebugLog.write("watch: a long-press menu open, no bare spot to close it by; left")
            return
        }
        _ = await paneTap(spot, in: menu.rect, wide: 0.02, tall: 0.01)
    }

    /// Pictures (a picture, a video's frames, a web page) to the model; nil: no model, or it said nothing.
    /// 191 (user 11-27: 「搞一個程序，可以自動切換這個模型」): the models of the one key switched by themselves. One
    /// picture: the quick model set in Settings (Seed-2.0-mini) first; a video's frames (three or more): the stronger
    /// sibling (Seed-2.1-lite, Settings.strongerClient) first. One failing, answering nothing, or saying it cannot see
    /// (XiaoLanMediaFind.unsure): the other asked once; both unsure, the longer answer kept.
    func paneMediaLook(_ images: [Data], ask: String, app: XiaoLanOrders.App? = nil) async -> String? {
        guard !images.isEmpty else { return nil }
        // 192 (Echo 191 11-27 16:35: Douyin's page in WeChat said to be 「企业微信内打开」: the iPad's bar over the window
        // shows both apps' names): which app it is, said
        let asked = app.map { XiaoLanMediaFind.appSaid($0) + ask } ?? ask
        let quick: LLMClient?
        do { quick = try await settings.client("actor") } catch {
            DebugLog.write("watch: media: no quick model: \(error.localizedDescription)")
            quick = nil
        }
        let strong = await settings.strongerClient()
        var doubao = [quick, strong].compactMap { $0 }
        if images.count >= 3, let strong { doubao = [strong] + [quick].compactMap { $0 } }
        if doubao.count == 2, doubao[0].model == doubao[1].model { doubao.removeLast() }
        // 193 (lead model; user 11-27: 「Codex 為主或豆包為主，隨時互換」): the lead first, the other when it fails, says
        // nothing, or cannot see. Codex takes one picture a call: a video's frames go to it as one grid.
        let codex = PlusChat.looker()
        typealias Asker = (name: String, ask: () async throws -> String)
        var askers: [Asker] = []
        for who in LeadModel.order(LeadModel.current, codex: codex != nil, doubao: !doubao.isEmpty) {
            if who == .codex, let codex {
                let one = images.count == 1 ? images[0] : XiaoLanPanes.grid(images)
                let said = images.count == 1 ? asked : asked + "（这几张截图已拼成一张：从左到右、从上到下按时间先后。）"
                askers.append((name: "codex", ask: {
                    try await codex.chat(system: XiaoLanMediaFind.lookSystem, text: said, image: one, maxTokens: 400, temperature: 0.2).text
                }))
            } else if who == .doubao {
                askers += doubao.map { client in
                    (name: client.model, ask: {
                        try await client.chat(system: XiaoLanMediaFind.lookSystem, text: asked, images: images, maxTokens: 400).text
                    })
                }
            }
        }
        guard !askers.isEmpty else {
            DebugLog.write("watch: media: the model did not look: no model set")
            return nil
        }
        var kept: [String] = []
        for (i, asker) in askers.enumerated() {
            let started = now()
            do {
                let t = try await asker.ask().trimmingCharacters(in: .whitespacesAndNewlines)
                DebugLog.write(String(format: "watch: media: %@ looked at %ld picture(s) in %.1f s (%@ leads)", asker.name, images.count,
                                      now() - started, LeadModel.current.rawValue))
                if !t.isEmpty, !XiaoLanMediaFind.unsure(t) { return XiaoLanMediaFind.withoutPointer(t) }
                if !t.isEmpty { kept.append(t) }
                DebugLog.write("watch: media: \(asker.name) answered nothing sure\(i + 1 < askers.count ? "; the next model asked" : "")")
            } catch {
                DebugLog.write("watch: media: \(asker.name) did not look: \(error.localizedDescription)\(i + 1 < askers.count ? "; the next model asked" : "")")
            }
        }
        return kept.max { $0.count < $1.count }
    }

    // MARK: each kind

    /// WeChat: its own 「转文字」 beside the note, if it has one and it works; else (WeCom always) the note long-pressed,
    /// 「转文字」 in its menu. The words come under the bubble in a few seconds.
    private func paneMediaVoice(_ job: MediaJob, _ look: PaneLook) async -> (seen: String?, why: String?) {
        let before = Array(look.rows.joined())
        // 189 (N30): turned into words already (by the app, or before): those words, nothing clicked
        // 193 (N47): WeChat's words in their own box under the note (no 「转换完成」) too, told by the window's pixels
        if let words = XiaoLanMediaFind.convertedWords(before, seconds: XiaoLanMediaFind.noteSeconds(job.text), rank: job.rank,
                                                       px: WatchOCR.Pixels(look.crop)) {
            return ("语音转文字：\(words)", nil)
        }
        // 211: none by its length read, WeChat's by its own 「转文字」 (XiaoLanMediaFind.voiceByButton)
        func noteOn(_ rows: [[CandidatePicker.Piece]]) -> CGPoint? {
            if let s = XiaoLanMediaFind.pick(XiaoLanMediaFind.voiceSpots(rows, seconds: XiaoLanMediaFind.noteSeconds(job.text)), rank: job.rank) { return s }
            guard job.app == .wechat, let s = XiaoLanMediaFind.voiceByButton(rows, rank: job.rank) else { return nil }
            DebugLog.write("watch: wechat: \(job.chat): the note's length not read; found by its 「转文字」")
            return s
        }
        guard let bubble = noteOn(look.rows) else {
            return (nil, "没找到语音的泡泡")
        }
        // 192 (N47, Echo 191 11-27 16:21: WeChat's 「转文字」 beside the older of two notes was clicked, on target, twice,
        // and nothing came; the newer note had no such button; the note's long-press menu 「转文字」 turned it at once):
        // the button only when it is this note's own (its row), a few seconds; else, or nothing come, the menu.
        let ownButton = job.app == .wechat ? XiaoLanMediaFind.voiceButton(look.rows, beside: bubble) : nil
        if let button = ownButton {
            if await paneTap(button, in: look.rect, wide: 0.03, tall: 0.008) {
                let words = await paneMediaVoiceWords(job, before: before, most: 3)
                // 219 (12-03 08:05: 「转文字」 clicked, WeChat's 「未识别到文字」 came and went, then the note's menu was
                // opened and its 「转文字」 not read — 「语音菜单里没有「转文字」（可能已经转过）」, which was not so)
                if words == XiaoLanMediaFind.noWordsHeard { return (nil, "微信没听出这段语音里的字（未识别到文字）") }
                if !words.isEmpty { return ("语音转文字：\(words)", nil) }
                DebugLog.write("watch: wechat: \(job.chat): 「转文字」 beside the note clicked, no words in 3 s; its menu tried (N47)")
            }
        }
        guard let chat = await paneMediaChat(job, after: now()), let spot = noteOn(chat.rows) else {
            return (nil, "没找到语音的泡泡")
        }
        let s = XiaoLanPanes.onScreen(spot, in: chat.rect)
        pointer.aimLoosely(0.03 * Double(chat.rect.width), 0.008)
        do { try await pointer.longPress(Double(s.x), Double(s.y), seconds: 0.8) } catch { return (nil, "长按语音失败") }
        // 193 (N47, Echo 192 18:05: the press landed on the note, but the lowest 「转文字」 on the window — the small button
        // beside the bubble — was taken for the menu's and clicked): the menu is up when its other words show (引用, 删除,
        // 收藏…); 「转文字」 only within it, never where the small button was
        guard let menu = await paneMenuAfterPress(job.side, chat.rect, "转文字", pressedY: Double(spot.y)),  // 193 (N70)
              let band = XiaoLanMediaFind.menuBand(menu.rows) else { return (nil, "长按语音后没看到菜单（引用／删除／收藏）") }
        let buttonNow = XiaoLanMediaFind.voiceButton(chat.rows, beside: spot)  // where the small button was before the press
        // 转文字 only where its words are read: a place learned or measured could be 取消转换's (never clicked)
        guard let item = XiaoLanMediaFind.menuItem(menu.rows, "转文字", in: band, avoid: buttonNow) else {
            await paneMediaCloseMenu(menu)
            return (nil, "语音菜单里没有「转文字」（可能已经转过）")
        }
        guard await paneTap(item, in: menu.rect, wide: 0.03, tall: 0.008) else {
            await paneMediaCloseMenu(menu)
            return (nil, "「转文字」没点到")
        }
        let words = await paneMediaVoiceWords(job, before: before, most: 10)
        return words.isEmpty ? (nil, "点了「转文字」，但没读到转出来的字") : ("语音转文字：\(words)", nil)
    }

    /// The words come under the bubble in a few seconds: what is new on the window then (read twice alike, or the last
    /// after `most` seconds); empty: none.
    private func paneMediaVoiceWords(_ job: MediaJob, before: [CandidatePicker.Piece], most: Int) async -> String {
        var last = ""
        for _ in 0..<most {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let l = await paneMediaChat(job, after: now()) else { return "" }
            if XiaoLanMediaFind.noWordsToast(Array(l.rows.joined())) { return XiaoLanMediaFind.noWordsHeard }  // 219
            let words = XiaoLanMediaFind.added(before: before, after: Array(l.rows.joined()),
                                               seconds: XiaoLanMediaFind.noteSeconds(job.text), rank: job.rank)  // 189 (N27/N28)
            if !words.isEmpty && words == last { break }
            last = words
        }
        return last
    }

    /// The thumbnail clicked (over its length label): the player fills the window and plays. Watched and listened to
    /// for its length (three minutes at most): three frames to the model, the sound and subtitles to text
    /// (ScreenListener). Closed: WeCom's ✕ at the top left, WeChat's player dragged down.
    private func paneMediaVideo(_ job: MediaJob, _ look: PaneLook) async -> (seen: String?, why: String?) {
        guard let label = XiaoLanMediaFind.pick(XiaoLanMediaFind.videoLabels(look.rows), rank: job.rank) else {
            return (nil, "没找到视频（缩略图上的时长）")
        }
        guard await paneTap(XiaoLanMediaFind.videoSpot(label), in: look.rect, wide: 0.04, tall: 0.03) else { return (nil, "视频没点到") }
        // 188 night (Echo 188, 11-27 07:09: the player opened, but each of 6 looks first waited for a still screen — a
        // playing video never is — for its full 2.5 s, and the controls with the time had hidden by then; 13 s, "没看到
        // 播放进度"): looked at with no such wait; no time on the second look and the chat gone, one click on the player
        // shows its controls
        var opened: PaneLook?, away: PaneLook?
        for attempt in 0..<4 {
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard let l = await paneLooks(side: job.side).first(where: { $0.side == job.side }) else { continue }
            if XiaoLanMediaFind.playerLength(l.rows) != nil { opened = l; break }
            if !isJobChat(l, job) { away = l }
            if attempt == 1, !isJobChat(l, job) { _ = await paneTap(CGPoint(x: 0.5, y: 0.45), in: l.rect, wide: 0.1, tall: 0.05) }
        }
        // 189 (N34, Echo 189, 11-27 13:12 首爾: WeCom's player opened over OWNER_NAME but its time was never read; 「视频没有
        // 打开」 and closed unseen): the player up (the chat gone) with no time read is watched for the thumbnail's length
        // (10 s when none was read)
        var length = opened.flatMap { XiaoLanMediaFind.playerLength($0.rows) }
        if length == nil, let a = away, await paneMediaChat(job, after: now()) == nil {
            // 205 (Echo 204 11-29 15:07: 「[视频] 0:05」 told 「时长 0:10」 — the line is no clock by itself): the length
            // on its thumbnail first
            let guess = XiaoLanMediaFind.clockSeconds(label.text) ?? XiaoLanMediaFind.clockSeconds(job.text) ?? 10
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the player is up, its time not read; watched for \(guess) s")
            opened = a
            length = guess
        }
        guard let player = opened, let length else {
            if await paneMediaChat(job, after: now()) == nil { await paneMediaCloseVideo(job, rect: look.rect) }
            return (nil, "视频没有打开（没看到播放进度）")
        }
        let eligible = !job.group || WatchSettings.isStudyGroup(job.chat)
        // 255 (owner 12-12): <=120 s watched by XiaoLan (private DM & study whitelist only);
        // 2..10 min -> fast cover capture -> server smart-judges & auto-dispatches 大蓝;
        // >10 min -> fast cover capture + forward original card to owner DM (if from study group) -> ask owner.
        // 284: the owner's own, in his private chat, is watched whole
        let owners = !job.group && WatchSettings.nameMatches(job.chat, in: [WatchSettings.ownerName])
        guard let span = XiaoLanMediaFind.videoSpan(length, eligible: eligible, owner: owners) else {
            let saw = await paneMediaLook([player.crop], ask: "这是聊天里一个视频（时长 \(XiaoLanMediaFind.clock(length))）的画面截图，简明说明视频的标题、作者和主题内容。", app: job.app)
            await paneMediaCloseVideo(job, rect: player.rect)
            var parts = [XiaoLanMediaFind.durationTag(length)]
            if let saw { parts.append("画面：\(saw)") }
            if !eligible {
                parts.append("（非白名单群视频，仅看封面防卡顿）")
            } else if length > XiaoLanMediaFind.videoAskOwnerMin {
                var fwdNote = "超10分钟长视频，等待主人确认是否学习"
                if job.group && job.app == .wechat {
                    let ok = await paneForwardCardToOwner(job, cardCenter: XiaoLanMediaFind.videoSpot(label))
                    fwdNote = ok ? "超10分钟长视频，已转发原视频给主人确认是否学习" : "超10分钟长视频，等待主人确认是否学习"
                }
                parts.append("（\(fwdNote)）")
            } else {
                parts.append("（2到10分钟视频，交由服务端智能判断推大蓝学习）")
            }
            return (parts.joined(separator: "；"), nil)
        }
        let rect = player.rect
        let box = FrameBox()
        box.frames.append(player.crop)
        let looks = XiaoLanMediaFind.videoLooks(span), long = span > XiaoLanMediaFind.videoShortMost
        let grab = Task { @MainActor [weak self] in
            for k in 1...looks {
                // 284: a long one's pictures evenly apart; a short one's as they were
                let wait = long ? Double(span) / Double(looks + 1) : Double(span) * Double(k) / 3.0
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                guard !Task.isCancelled, let frame = self?.feed.frame, let crop = XiaoLanPanes.crop(frame, rect) else { return }
                box.frames.append(crop)
            }
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a video of \(length) s; watched and listened to for \(span) s")
        // 198 (Echo 197 11-28 05:48: the subtitles read were WeChat's list beside WeCom's player): its window's words only
        // 284: a message to send does not wait for the end of a long one (an order of the server's is told failed at 5 min)
        let began = now()
        var stoppedAt: Int?
        let heard = await ScreenListener.listen(seconds: Double(span), frame: { self.feed.frame.flatMap { XiaoLanPanes.crop($0, rect) } },
                                                stop: { long && now() - began > 20 && (self.chatTool.hasDueOrder(besides: job.chat) || self.weworkTool.hasDueOrder(besides: job.chat)) })
        if long, now() - began < Double(span) { stoppedAt = Int(now() - began) }
        grab.cancel()
        let saw = await paneMediaLook(box.frames, ask: "这是聊天里一个视频（\(length)秒）播放时按时间先后的几张截图，说明视频画面里是什么。", app: job.app)
        await paneMediaCloseVideo(job, rect: rect)
        let words = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        guard saw != nil || !words.isEmpty else { return (nil, "视频打开了，但画面和声音都没读到") }
        var parts = [XiaoLanMediaFind.videoWatched(length, span: span, stoppedAt: stoppedAt)]
        if let saw { parts.append("画面：\(saw)") }
        if !words.isEmpty { parts.append("说了：\(words)") }
        return (parts.joined(separator: "；"), nil)
    }

    private func paneMediaCloseVideo(_ job: MediaJob, rect: CGRect) async {
        if job.app == .wework {
            // the ✕ where it worked on this device, else where it was measured; learned or forgotten by what it did
            let width = Double(rect.width)
            let at = XiaoLanSpots.point(.playerClose, app: .wework, width: width) ?? XiaoLanMediaFind.weworkPlayerClose
            _ = await paneSeenTap(XiaoLanPanes.onScreen(at, in: rect), half: (0.015, 0.012))
            if await paneMediaChatSoon(job) != nil {
                XiaoLanSpots.learn(.playerClose, app: .wework, width: width, at: at)
                return
            }
            XiaoLanSpots.missed(.playerClose, app: .wework, width: width)
        } else {
            let ends = XiaoLanPanes.dragEnds(CGPoint(x: 0.5, y: 0.35), CGPoint(x: 0.5, y: 0.75))  // 205
            let a = XiaoLanPanes.onScreen(ends.a, in: rect)
            let b = XiaoLanPanes.onScreen(ends.b, in: rect)
            do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: false) } catch {
                DebugLog.write("watch: wechat: the player not dragged down: \(error.localizedDescription)")
            }
        }
        if await paneMediaChat(job, after: now()) == nil {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the player still up after its close; back")
            await paneMediaBack(job, most: 2)
        }
    }

    /// The picture found as a block beside its sender's avatar (XiaoLanMediaFind.pictureBlocks), clicked: the viewer
    /// fills the window, larger than the thumbnail, its words readable (measured 11-27 on both apps); looked at by the
    /// model, its words read, then closed by one click on its bare part (learned per device). Not found, or not opened:
    /// the chat as it shows goes to the model instead, nothing clicked.
    /// `near` (211): the picture is the one whose middle is nearest that height of the window (a quote's jump), not by rank.
    private func paneMediaImage(_ job: MediaJob, _ first: PaneLook, near: Double? = nil) async -> (seen: String?, why: String?) {
        let thumb = "这是聊天窗口的截图。只说明最下面（最新）那张别人发来的图片的内容，不要复述聊天文字。"
        // the window the picture was looked for on (its block, when found, is a place on that window)
        func fromThumbnail(_ why: String, _ look: PaneLook, _ block: CGRect? = nil) async -> (seen: String?, why: String?) {
            // 198 (Echo 197 11-28 05:29: the first of two pictures not opened, the whole chat sent with 「the lowest
            // picture」 asked, and the second one described): its own block, made larger, when it was found
            if let block, let part = XiaoLanPanes.cropLarger(look.crop, block, scale: 2) {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): picture \(why); its thumbnail in the chat looked at instead")
                guard let saw = await paneMediaLook([part], ask: "这是聊天里一张图片的缩略图（放大过），说明图片的内容。", app: job.app)
                else { return (nil, "大模型没有看图（没设模型或调用失败）") }
                return ("图片内容：\(saw)", nil)
            }
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): picture \(why); the chat's thumbnail looked at instead")
            guard let saw = await paneMediaLook([look.crop], ask: thumb, app: job.app) else { return (nil, "大模型没有看图（没设模型或调用失败）") }
            return ("图片内容：\(saw)", nil)
        }
        func blockOn(_ l: PaneLook) -> CGRect? {
            guard let px = WatchOCR.Pixels(l.crop) else { return nil }
            // 208 review: the words told by what they sit on (a card's are on its white), and no video's thumbnail
            let words = l.rows.joined().map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }
            // 210 (Echo 209 11-30 23:14, WeCom: a phone's product list sent, mostly white, its names chat-sized — taken for
            // a white bubble of words, 「not found as a block」, and the whole chat told for it): its line is a picture's, so
            // none found, looked for once more leniently (only a message of words, a video and a card are none)
            let strict = XiaoLanMediaFind.photoBlocks(px, pieces: words, top: 0.09, bottom: 0.93)
            let blocks = strict.isEmpty ? XiaoLanMediaFind.photoBlocks(px, pieces: words, top: 0.09, bottom: 0.93, lenient: true) : strict
            if strict.isEmpty, !blocks.isEmpty {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the picture found only leniently (a white picture full of print?)")
            }
            if let near { return XiaoLanMediaFind.nearest(blocks, y: near) }  // 211
            return XiaoLanMediaFind.pick(blocks, rank: job.rank)
        }
        var look = first
        var found = blockOn(look)
        // 198 (Echo 197 11-28 05:54: 小藍's keyboard put down, the picture 「not found as a block」 and the whole chat sent):
        // the chat may still be sliding as the keyboard goes; once it is still, looked for once more
        if found == nil {
            await feed.settled(quiet: 0.4, least: 0.6, most: 2)
            if let again = await paneMediaChat(job, after: now()) { look = again; found = blockOn(again) }
        }
        guard var block = found else { return await fromThumbnail("not found as a block", look) }
        // 209 (Echo 208 11-29 20:59, WeChat: the picture found at (0.138, 0.715), a file card came in as it was aimed at, the
        // chat moved up under the pointer, and the click opened the file's page — told for the picture): the chat looked at
        // once more just before the click, the picture's block taken off that look; gone from it, told from the thumbnail
        if let fresh = await paneMediaChat(job, after: now()) {
            guard let again = blockOn(fresh) else { return await fromThumbnail("gone from its place before the click", fresh) }
            if abs(Double(again.midY - block.midY)) > 0.01 {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the picture moved (\(String(format: "%.3f → %.3f", block.midY, again.midY))) before the click; clicked where it is now")
            }
            (look, block) = (fresh, again)
        }
        let width = Double(look.rect.width)
        let author = XiaoLanMediaFind.cardAuthor(look.rows, in: block)  // 191: a 视频号 card's
        // 238: a live room's card is no picture; said for what it is, nothing clicked
        if XiaoLanMediaFind.liveCard(look.rows, in: block) {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the picture is a live room's card (直播中); not clicked")
            return ("视频号直播卡片（\(author ?? "正在直播")）：对方分享了一个正在直播的直播间，没有点进去", nil)
        }
        guard await paneTap(CGPoint(x: block.midX, y: block.midY), in: look.rect, wide: Double(block.width) / 3, tall: Double(block.height) / 3),
              let viewer = await paneLook(job.side, after: now(), tries: 6, until: { !self.isJobChat($0, job) }), !isJobChat(viewer, job)
        else { return await fromThumbnail("not opened", look, block) }
        try? await Task.sleep(nanoseconds: 800_000_000)  // the full picture loads
        let shown = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? viewer
        // 208 (Echo 207 11-29 18:14: a share's bubble clicked for the picture, an article opened with WeChat's 「即将打开
        // 公众号…」 取消 / 允许 over it, and three backs that never reached the chat): a dialog to go on is no picture's —
        // cancelled, backed out of, the picture told from the chat
        // 209: a file's own page (预览 and 下载) is no picture's either — another message clicked
        if XiaoLanMediaFind.goOnDialog(shown.rows) || XiaoLanMediaFind.filePage(shown.rows) {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the click on the picture opened a dialog, no picture (\(String(format: "%.3f, %.3f", block.midX, block.midY))); cancelled, back")
            await paneMediaCancelSheet(job)
            await paneMediaBack(job)
            return await fromThumbnail("opened no picture", look)
        }
        // 238: a live room opened all the same (its card's mark not read): left by its ✕ (paneBackClick), nothing looked at
        if XiaoLanMediaFind.liveRoom(shown.rows, chatGrey: WatchOCR.Pixels(shown.crop).map(XiaoLanPanes.chatBackground) ?? false) {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the click on the picture opened a live room; left by its ✕")
            await paneMediaBack(job)
            return ("视频号直播卡片（\(author ?? "正在直播")）：对方分享了一个正在直播的直播间，没有看", nil)
        }
        if XiaoLanMediaFind.channelsPlayer(shown.rows, author: author, jobText: job.text) {
            return await paneMediaChannels(job, shown, author: author ?? "视频号", cardCenter: CGPoint(x: block.midX, y: block.midY))
        }
        let text = XiaoLanMediaFind.pageText(shown.rows, from: 0.06, most: 300)
        let saw = await paneMediaLook([shown.crop], ask: "这是聊天里点开放大的一张图片，说明图片的内容。", app: job.app)
        // 195 (user 11-28: 「點開圖片的時候再關閉圖片鼠標不需要移動，只需要在原來的位置再點一下就行了」): closed by one
        // click where the pointer still rests, on the picture it opened; the chat back, done. Else one click on its bare
        // part (where it worked here, else where it was measured); else the back
        var closed = false
        // 198 (Echo 197 11-28 05:46: WeCom's viewer did not close on a click on its picture, ~1.5 s lost before its learned
        // close did): in WeCom the place learned to close it goes first; WeChat's closes by a click in place
        if job.app == .wechat || XiaoLanSpots.point(.imageClose, app: job.app, width: width) == nil {
            do {
                try await pointer.clickInPlace()
                closed = await paneMediaChatSoon(job) != nil
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): picture closed by a click in place: \(closed ? "back on the chat" : "not closed")")
            } catch {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the click in place failed: \(error.localizedDescription)")
            }
        }
        if !closed, let at = XiaoLanSpots.point(.imageClose, app: job.app, width: width) {
            _ = await paneTap(at, in: shown.rect, wide: 0.05, tall: 0.03)
            if await paneMediaChatSoon(job) != nil {
                XiaoLanSpots.learn(.imageClose, app: job.app, width: width, at: at)
            } else {
                XiaoLanSpots.missed(.imageClose, app: job.app, width: width)
                await paneMediaBack(job)
            }
        } else if !closed {
            await paneMediaBack(job)
        }
        guard saw != nil || !text.isEmpty else { return (nil, "图片打开了，但没看出内容（没设模型或调用失败）") }
        // 193 (N53): an ID, a card, a statement: what it is only — its words not sent, digit runs masked
        if XiaoLanMediaFind.sensitive((saw ?? "") + text) {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a picture of an ID, a card or a statement: its words left out, numbers masked (N53)")
            guard let saw else { return ("图片内容：证件、银行卡或账单类图片（内容不转述）", nil) }
            return ("图片内容：\(XiaoLanMediaFind.masked(saw))", nil)
        }
        var parts: [String] = []
        if let saw { parts.append("图片内容：\(saw)") }
        if !text.isEmpty { parts.append("图上文字：\(text)") }
        return (parts.joined(separator: "；"), nil)
    }

    /// 288: back from what was taken for a 视频号 page. Its arrow not leading back, it may be a picture of one (a long
    /// screenshot has no black at its ends: XiaoLanPanes.pictureOpen does not tell it): one click on it, which closes a
    /// picture and only pauses a 视频号.
    private func paneLeaveChannels(_ job: MediaJob) async {
        if await paneMediaBack(job) { return }
        guard let l = await paneLookInPlace(job.side, after: now()), l.view != .list, !isJobChat(l, job),
              !XiaoLanPanes.incomingCall(l.rows), XiaoLanMediaFind.leaveSheet(l.rows) == nil else { return }
        _ = await paneTap(XiaoLanPanes.pictureShut(wework: job.app == .wework, width: Double(l.rect.width)), in: l.rect, wide: 0.1, tall: 0.04)
        let back = await paneMediaChatSoon(job) != nil
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a click on it as on a picture: \(back ? "back on the chat" : "still open")")
    }

    /// 255 (owner 12-12): Tiered 视频号 handling (private DM & study_groups whitelist only):
    /// - <= 120 s (2 min): XiaoLan watches & listens cleanly
    /// - 121..600 s (2..10 min): quick cover/title/author/duration capture -> server smart-judges & auto-dispatches 大蓝
    /// - > 600 s (> 10 min): quick capture + forward original card to owner DM (if from study group) -> ask owner
    /// - Ordinary non-study groups: quick cover only (never block iPad)
    private func paneMediaChannels(_ job: MediaJob, _ player: PaneLook, author: String, cardCenter: CGPoint) async -> (seen: String?, why: String?) {
        let title = XiaoLanMediaFind.pageText(player.rows.map { row in row.filter { Double($0.box.midY) > 0.65 } }, from: 0.65, most: 240)
        let detected = XiaoLanMediaFind.channelsDuration(player.rows)
        let eligible = !job.group || WatchSettings.isStudyGroup(job.chat)
        var parts = ["视频号（\(author)）"]
        if let d = detected { parts.append(XiaoLanMediaFind.durationTag(d)) }
        if !title.isEmpty { parts.append("标题和文字：\(title)") }
        let tooLong = (detected ?? 0) > XiaoLanMediaFind.channelsOwnerShortMost
        if !eligible || tooLong {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): 视频号 of \(author) (\(detected.map { "\($0)s" } ?? "unknown"), eligible=\(eligible)); quick cover capture")
            let saw = await paneMediaLook([player.crop],
                                          ask: "这是微信视频号播放界面截图，简明写出视频号作者、完整标题、时长和当前画面主题。", app: job.app)
            await paneLeaveChannels(job)
            if let saw { parts.append("画面：\(saw)") }
            if !eligible {
                parts.append("（非白名单群视频号，仅看封面防卡顿）")
            } else if let d = detected, d > XiaoLanMediaFind.videoAskOwnerMin {
                var fwdNote = "超10分钟视频号，等待主人确认是否学习"
                if job.group && job.app == .wechat {
                    let ok = await paneForwardCardToOwner(job, cardCenter: cardCenter)
                    fwdNote = ok ? "超10分钟视频号，已转发原视频给主人确认是否学习" : "超10分钟视频号，等待主人确认是否学习"
                }
                parts.append("（\(fwdNote)）")
            } else {
                parts.append("（2到10分钟视频号，交由服务端智能判断推大蓝学习）")
            }
            return (parts.joined(separator: "；"), nil)
        }
        let span = min(max((detected ?? 45) + 4, 15), XiaoLanMediaFind.channelsOwnerShortMost)
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): short 视频号 of \(author) (<=2m); watching \(span) s")
        let watched = await paneMediaWatch(rect: player.rect, seconds: span, ended: { line in
            line.contains("重播") || line.contains("再看一遍") || line.contains("下一个视频")
        })
        let saw = await paneMediaLook([player.crop] + watched.frames,
                                      ask: "这是聊天里点开的一个短视频号截图，说明视频的标题、主讲内容和关键画面。", app: job.app)
        await paneLeaveChannels(job)
        if let saw { parts.append("画面：\(saw)") }
        if !watched.heard.isEmpty { parts.append("说了：\(watched.heard)") }
        guard parts.count > 1 else { return (nil, "视频号视频打开了，但画面和声音都没读到（\(author)）") }
        return (parts.joined(separator: "；"), nil)
    }

    /// 255 (owner 12-12): Forward a >10-minute video / 视频号 card from a study whitelist group directly to 主人
    /// in WeChat (long-press card -> 转发 -> select/search 主人 -> 发送), bounded & safe so iPad never gets stuck.
    private func paneForwardCardToOwner(_ job: MediaJob, cardCenter: CGPoint, ownerChat: String = WatchSettings.ownerName) async -> Bool {
        guard job.app == .wechat, let chat = await paneMediaChat(job, after: now()) else { return false }
        let pt = XiaoLanPanes.onScreen(cardCenter, in: chat.rect)
        do { try await pointer.longPress(Double(pt.x), Double(pt.y), seconds: 0.85) } catch { return false }
        guard let menu = await paneMenuAfterPress(job.side, chat.rect, "转发", pressedY: Double(cardCenter.y)),
              let fwdBtn = XiaoLanMediaFind.menuItem(menu.rows, "转发") else {
            if let cur = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) {
                await paneMediaCloseMenu(cur)
            }
            return false
        }
        guard await paneTap(fwdBtn, in: menu.rect, wide: 0.04, tall: 0.018) else { return false }
        // Wait for WeChat's "选择聊天" / "选择" forward picker
        guard var picker = await paneLook(job.side, after: now(), tries: 6, until: { l in
            let all = l.rows.joined()
            return all.contains(where: { $0.text.contains("选择") || $0.text.contains("最近聊天") || $0.text.contains("搜索") || $0.text.contains(ownerChat) })
        }) else {
            await paneMediaBack(job)
            return false
        }
        var target = XiaoLanMediaFind.pickExactForwardTarget(in: picker.rows, ownerChat: ownerChat)
        if target == nil,
           let searchBox = picker.rows.joined().first(where: { Double($0.box.midY) < 0.22 && $0.text.contains("搜索") }) {
            let sp = CGPoint(x: Double(searchBox.box.midX), y: Double(searchBox.box.midY))
            if await paneTap(sp, in: picker.rect, wide: 0.12, tall: 0.015),
               await showLanAgentKeyboard(),
               await keyboardBridge.type(ownerChat, enter: false, within: 3, dismiss: true) {
                if let afterSearch = await paneLook(job.side, after: now(), tries: 5, until: { XiaoLanMediaFind.pickExactForwardTarget(in: $0.rows, ownerChat: ownerChat) != nil }) {
                    picker = afterSearch
                    target = XiaoLanMediaFind.pickExactForwardTarget(in: afterSearch.rows, ownerChat: ownerChat)
                }
            }
        }
        guard let target else {
            // Cancel cleanly back to study group chat (0 matches or >1 ambiguous matches)
            if let cancel = picker.rows.joined().first(where: { Double($0.box.midY) < 0.12 && ($0.text == "取消" || $0.text == "关闭") }) {
                _ = await paneTap(CGPoint(x: Double(cancel.box.midX), y: Double(cancel.box.midY)), in: picker.rect, wide: 0.04, tall: 0.015)
            } else {
                await paneMediaBack(job)
            }
            return false
        }
        guard await paneTap(CGPoint(x: Double(target.box.midX), y: Double(target.box.midY)), in: picker.rect, wide: 0.18, tall: 0.018) else {
            await paneMediaBack(job)
            return false
        }
        // Confirm dialog: verify exact recipient on confirm sheet BEFORE tapping 「发送」 (BUG 02 fix)
        guard let confirm = await paneLook(job.side, after: now(), tries: 5, until: { l in
            XiaoLanMediaFind.forwardSendButton(l.rows) != nil
        }), let sendBtn = XiaoLanMediaFind.forwardSendButton(confirm.rows) else {
            await paneMediaBack(job)
            return false
        }
        guard XiaoLanMediaFind.confirmSheetMatchesOwner(rows: confirm.rows, ownerChat: ownerChat) else {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): forward confirm recipient mismatch for \(ownerChat); cancelling safely")
            if let cancelBtn = confirm.rows.joined().first(where: { $0.text == "取消" || $0.text == "關閉" || $0.text == "关闭" }) {
                _ = await paneTap(CGPoint(x: Double(cancelBtn.box.midX), y: Double(cancelBtn.box.midY)), in: confirm.rect, wide: 0.05, tall: 0.016)
            } else {
                await paneMediaBack(job)
            }
            return false
        }
        let sent = await paneTap(CGPoint(x: Double(sendBtn.box.midX), y: Double(sendBtn.box.midY)), in: confirm.rect, wide: 0.05, tall: 0.016)
        _ = await paneMediaChatSoon(job, within: 2.0)
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): forwarded >10m video card to \(ownerChat): \(sent ? "ok" : "failed")")
        return sent
    }

    /// WeCom: the card opens a preview on the window, 「关闭」 at its top left. WeChat: the file's page (预览, 下载) →
    /// 预览 → a sheet rising, whose ∨ at the top left once makes it the whole page; two backs to the chat. The words
    /// read off the page (OCR) are its content.
    /// 192 (N45): `at`, a quote of the file to click instead of its card (measured 11-27 16:00: the same page opens).
    private func paneMediaFile(_ job: MediaJob, _ look: PaneLook, at: CGPoint? = nil) async -> (seen: String?, why: String?) {
        // 209: a quote's line (given) aimed over its middle; a card is tall enough as it is
        guard let card = at.map({ XiaoLanPanes.onText($0, in: look.rect) }) ?? XiaoLanMediaFind.fileCard(look.rows, hint: job.text) else { return (nil, "没找到文件卡片") }
        guard await paneTap(card, in: look.rect, wide: 0.1, tall: 0.01) else { return (nil, "文件没点到") }
        var words = ""
        let width = Double(look.rect.width)
        if job.app == .wework {
            guard let page = await paneLook(job.side, after: now(), tries: 8, until: { XiaoLanMediaFind.leadButton($0.rows, "关闭", bottom: 0.12) != nil }),
                  XiaoLanMediaFind.leadButton(page.rows, "关闭", bottom: 0.12) != nil else {  // 211: read joined to the name too
                await paneMediaBack(job)
                return (nil, "文件没有打开")
            }
            try? await Task.sleep(nanoseconds: 1_500_000_000)  // the document draws
            var shown = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? page
            words = XiaoLanMediaFind.pageText(shown.rows, from: 0.08)
            if let wide = await paneMediaWidePage(job, shown, from: 0.08) {  // 192 (N50)
                words = wide
            } else {
                // 204: read down to its end
                let down = await paneMediaScrollRead(job, shown, from: 0.08)
                if down.text.count > words.count { words = down.text + (down.end ? "" : "\n（只读了前 \(down.screens) 屏）") }
                shown = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? shown
            }
            // 关闭 where its words are read (kept for this device), else where it was learned or measured
            let found = XiaoLanMediaFind.leadButton(shown.rows, "关闭", bottom: 0.12)  // 211
            if let close = found ?? XiaoLanSpots.point(.fileClose, app: .wework, width: width) {
                _ = await paneTap(close, in: shown.rect, wide: 0.03, tall: 0.01)
                if await paneMediaChatSoon(job) != nil {
                    XiaoLanSpots.learn(.fileClose, app: .wework, width: width, at: close)
                } else {
                    if found == nil { XiaoLanSpots.missed(.fileClose, app: .wework, width: width) }
                    await paneMediaBack(job)
                }
            } else {
                await paneMediaBack(job)
            }
        } else {
            guard let info = await paneLook(job.side, after: now(), tries: 8, until: { XiaoLanMediaFind.button($0.rows, "预览", top: 0.4) != nil }),
                  let preview = XiaoLanMediaFind.button(info.rows, "预览", top: 0.4) else {
                await paneMediaBack(job)
                return (nil, "文件没有打开（没看到「预览」）")
            }
            XiaoLanSpots.learn(.filePreview, app: .wechat, width: width, at: preview)  // where WeChat's file page puts it here
            if await paneTap(preview, in: info.rect, wide: 0.04, tall: 0.01),
               let sheet = await paneLook(job.side, after: now(), tries: 6, until: { XiaoLanMediaFind.button($0.rows, "预览", bottom: 0.3) != nil }),
               let title = XiaoLanMediaFind.button(sheet.rows, "预览", bottom: 0.3) {
                // 188 night (Echo 188, 11-27 06:05: the ∨ closed a preview already shown in full, and the file's page was
                // read instead): what the preview shows is read first; the ∨ only when it shows little, and its page kept
                // only when it shows more
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                let first = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? sheet
                words = XiaoLanMediaFind.pageText(first.rows, from: Double(title.y) + 0.03)
                var top = Double(title.y) + 0.03
                var base = first
                // 211 (Echo 210 11-30 02:25, the night's test: the preview read 1.2 s on while the PDF still loaded — under
                // three lines — so its ∨ was clicked, which closed the sheet; the file's page was then read down for the
                // file, 「文件大小 … 预览 下载」 told as its content): a preview showing little looked at once more 1.5 s on
                if words.split(separator: "\n").count < 3 {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    if let again = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }),
                       XiaoLanMediaFind.button(again.rows, "预览", bottom: 0.3) != nil {
                        let more = XiaoLanMediaFind.pageText(again.rows, from: top)
                        if more.count > words.count { (words, base) = (more, again) }
                    }
                }
                if words.split(separator: "\n").count < 3 {
                    let grow = XiaoLanSpots.point(.sheetGrow, app: .wechat, width: width).map { Double($0.x) } ?? XiaoLanMediaFind.wechatSheetGrow
                    _ = await paneTap(CGPoint(x: grow, y: Double(title.y)), in: sheet.rect, wide: 0.02, tall: 0.01)
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    let shown = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? first
                    let more = XiaoLanMediaFind.pageText(shown.rows, from: 0.08)
                    let filePage = more.contains("文件大小") && more.contains("下载")
                    if !filePage, more.count > words.count { (words, top, base) = (more, 0.08, shown) }
                }
                // 192 (N50): a page wider than the window read in parts
                if let last = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }),
                   let wide = await paneMediaWidePage(job, last, from: top), wide.count > words.count, !XiaoLanMediaFind.filePageWords(wide) {
                    words = wide
                } else if !(words.contains("文件大小") && words.contains("下载")) {
                    // 204: from the preview down to its end
                    let down = await paneMediaScrollRead(job, base, from: top)
                    if down.text.count > words.count, !XiaoLanMediaFind.filePageWords(down.text) {  // 211
                        words = down.text + (down.end ? "" : "\n（只读了前 \(down.screens) 屏）")
                    }
                }
            }
            await paneMediaBack(job)
        }
        let name = XiaoLanMediaFind.fileName(job.text) ?? ""
        let named = name.isEmpty ? "" : "文件名：\(name)；"
        guard !words.isEmpty else { return (nil, "\(named)文件打开了，但没读到里面的字") }
        // 193 (N53): a statement or a card's file: its digit runs masked
        if XiaoLanMediaFind.sensitive(name + words) {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a file of a statement, a card or an ID: numbers masked (N53)")
            return ("\(named)内容（数字已遮掉）：\(XiaoLanMediaFind.masked(words))", nil)
        }
        return ("\(named)内容：\(words)", nil)
    }

    /// 192 (N50, Echo 191 11-27 16:26, the user: 「打開這個WORD文檔的時候，它有一些字沒有顯示出來，這個時候呢你就稍微拖一下，
    /// 讓他把字顯示完」): a preview wider than its window read in parts, dragged left (at most four drags, until nothing
    /// new shows), its lines joined at their heights; nil when it fits its window.
    private func paneMediaWidePage(_ job: MediaJob, _ shown: PaneLook, from top: Double) async -> String? {
        guard XiaoLanMediaFind.cutOnRight(shown.rows, from: top) else { return nil }
        var parts = [XiaoLanMediaFind.pieces(shown.rows, top: top, bottom: 0.97)]
        var look = shown
        for _ in 0..<4 {
            let ends = XiaoLanPanes.dragEnds(CGPoint(x: 0.8, y: 0.55), CGPoint(x: 0.4, y: 0.55))  // 205
            let a = XiaoLanPanes.onScreen(ends.a, in: look.rect)
            let b = XiaoLanPanes.onScreen(ends.b, in: look.rect)
            do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: false) } catch { break }
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard let next = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) else { break }
            let before = XiaoLanMediaFind.joinWide(parts)
            parts.append(XiaoLanMediaFind.pieces(next.rows, top: top, bottom: 0.97))
            look = next
            if XiaoLanMediaFind.joinWide(parts) == before { break }  // nothing new: its right edge reached
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a page wider than its window read in \(parts.count) parts (N50)")
        return String(XiaoLanMediaFind.joinWide(parts).joined(separator: "\n").prefix(800))
    }

    /// 204 (user 11-29: 「為什麼文件 PDF 只是打開，不去翻頁看，也就是往下滑看完」「從預覽打開，然後往下滑著看…公衆號打開也是的」):
    /// a document or an article read down to its end — a screen's words, a slow drag up of half the window (the
    /// pointer's curve as every move's), the next screen's words joined on (scrollJoin) — until the window stops changing
    /// (its end) or `most` screens. The words (at most `chars`), the screens read, and whether its end was reached.
    func paneMediaScrollRead(_ job: MediaJob, _ first: PaneLook, from top: Double, most: Int = XiaoLanMediaFind.scrollMost,
                             chars: Int = 6000) async -> (text: String, screens: Int, end: Bool) {
        func lines(_ l: PaneLook, _ from: Double) -> [String] {
            XiaoLanMediaFind.pageText(l.rows, from: from, most: 100_000).split(separator: "\n").map(String.init)
        }
        var have = lines(first, top)
        var look = first, screens = 1, end = false, idle = 0
        while screens < most, have.joined().count < chars {
            let before = WatchOCR.Pixels(look.crop).map(XiaoLanMediaFind.signature) ?? []
            // 224 (Echo 223, 12-04: two sections of an article never read; measured, the page goes ~1.4 times as far as a
            // held drag's pointer even at its slow step): a third of the window a drag, not half — the screens overlap
            let ends = XiaoLanPanes.dragEnds(CGPoint(x: 0.5, y: 0.72), CGPoint(x: 0.5, y: 0.38))  // 205: from another spot each time
            let a = XiaoLanPanes.onScreen(ends.a, in: look.rect)
            let b = XiaoLanPanes.onScreen(ends.b, in: look.rect)
            do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: true) } catch { break }
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard let next = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) else { break }
            if XiaoLanMediaFind.sameSignature(before, WatchOCR.Pixels(next.crop).map(XiaoLanMediaFind.signature) ?? []) {
                end = true
                break
            }
            let nextLines = lines(next, max(0.08, top))
            // 224: a screen whose lines join none of the last screen's: a part of the page may have gone by unread
            if !XiaoLanMediaFind.scrollOverlaps(have, nextLines), !nextLines.isEmpty {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): screen \(screens + 1) joins none of the lines before it (a part gone by unread?)")
            }
            let joined = XiaoLanMediaFind.scrollJoin(have, nextLines)
            // a screen that brings nothing new (a picture, an advert moving at the page's foot): two in a row end it
            idle = joined.count == have.count && joined.last == have.last ? idle + 1 : 0
            have = joined
            look = next
            screens += 1
            if idle >= 2 {
                end = true
                break
            }
        }
        let text = have.joined(separator: "\n")
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): read down \(screens) screen(s)\(end ? " to its end" : ""), \(text.count) characters")
        return (text.count > chars ? String(text.prefix(chars)) + "…" : text, screens, end)
    }

    /// 192 (N45, measured 11-27 15:59–16:00): the quote under the question clicked opens what it quotes — a link's
    /// message to its full text (as 「更多」 does: its blue address clicked there), a file to its page (预览, 下载),
    /// anything else to its own viewer — read as that message would be, then back on the chat.
    private func paneMediaQuoted(_ job: MediaJob, _ look: PaneLook) async -> (seen: String?, why: String?) {
        var look = look
        func quoteOn(_ l: PaneLook) -> (text: String, at: CGPoint)? {
            let px = WatchOCR.Pixels(l.crop)
            return XiaoLanMediaFind.quoteUnder(l.rows, line: job.question, rank: job.questionRank,
                                               pictureHead: job.app == .wework, isBox: { box in
                guard let px else { return false }
                return XiaoLanMediaFind.onQuote(box, px)  // 193: WeCom's box (248) too
            })
        }
        var found = quoteOn(look)
        // 218 (Echo 217, 12-02 17:51, WeChat: 「这里面是什么」 quoting a picture, the chat's newest line, told at its read
        // (「quotes a image: 「OWNER_NAME：」」) — then the voice note over it was turned to words, its bubble grew two lines, and
        // eight seconds on the question's box was no longer found: 「没在聊天里找到这句引用的那条」 in 0 s, the picture never
        // looked at): not found, the chat is taken to its foot (one drag up), then two drags back toward older lines, the
        // window looked at after each; the pointer seen at each drag's start as every drag's is
        if found == nil {
            for (n, ends) in [(CGPoint(x: 0.5, y: 0.70), CGPoint(x: 0.5, y: 0.40)), (CGPoint(x: 0.5, y: 0.35), CGPoint(x: 0.5, y: 0.65)),
                              (CGPoint(x: 0.5, y: 0.35), CGPoint(x: 0.5, y: 0.65))].enumerated() {
                let e = XiaoLanPanes.dragEnds(ends.0, ends.1)
                let a = XiaoLanPanes.onScreen(e.a, in: look.rect), b = XiaoLanPanes.onScreen(e.b, in: look.rect)
                do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: true) } catch { break }
                await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
                guard let next = await paneMediaChat(job, after: now()) else { break }
                look = next
                found = quoteOn(look)
                if found != nil {
                    DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the question 「\(job.question.prefix(20))」 and its quote found after \(n + 1) drag(s) (\(n == 0 ? "toward the chat's foot" : "back up the chat"))")
                    break
                }
            }
        }
        guard let q = found else {
            let low = look.rows.joined().filter { Double($0.box.midY) > 0.45 }.map { "「\($0.text.prefix(14))」@" + String(format: "%.2f", Double($0.box.midY)) }
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): no quote found for 「\(job.question.prefix(20))」; the window's lower lines: \(low.joined(separator: " ").prefix(300))")
            return (nil, "没在聊天里找到这句引用的那条")
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): 「\(job.question.prefix(20))」 quotes a \(job.kind.rawValue) 「\(q.text.prefix(30))」; its quote clicked")
        // 193 (measured 11-27 19:55): WeCom's quote takes the chat to the message it quotes, opening nothing
        // 211: a picture's quote too (measured 11-30 01:22: it takes the chat to the picture, opening nothing)
        if job.app == .wework, job.kind == .file || job.kind == .link || job.kind == .image,
           let r = await paneMediaQuotedJump(job, look, quote: q) {
            await paneMediaEnsureChat(job)
            return r
        }
        let r: (seen: String?, why: String?)
        switch job.kind {
        case .link where XiaoLanMediaFind.cardQuoteTitle(job.text) != nil:
            // 211 (Echo 210 11-30 00:56, WeChat: an article's card quoted): the quote clicked opens the article; read as the
            // card's page
            let title = XiaoLanMediaFind.cardQuoteTitle(job.text) ?? ""
            guard await paneTap(XiaoLanPanes.onText(q.at, in: look.rect), in: look.rect, wide: 0.05, tall: 0.008),
                  let opened = await paneLook(job.side, after: now(), tries: 8, until: { !self.isJobChat($0, job) }), !isJobChat(opened, job) else {
                return (nil, "点了引用的卡片，没有打开（「\(title.prefix(20))」）")
            }
            r = await paneMediaPage(job, opened, url: "", card: title)
        case .link:
            r = await paneMediaFolded(job, look, more: q.at, url: XiaoLanMediaFind.url(in: job.text) ?? "")
        case .file:
            r = await paneMediaFile(job, look, at: q.at)
        case .voice:  // a voice note is never played (user's rule): only what was seen of it before can answer
            return (nil, "引用的是语音，之前没转过文字，不点开播放")
        case .image:
            // 198 (Echo 197 11-28 05:30): the quote's thumbnail clicked opens that picture in the viewer; looked at as a
            // picture (not as a page), closed by a click where the pointer rests (user 11-28's rule for pictures)
            guard await paneTap(XiaoLanPanes.onText(q.at, in: look.rect), in: look.rect, wide: 0.05, tall: 0.008),  // 209: a quote's line, over its middle
                  let opened = await paneLook(job.side, after: now(), tries: 6, until: { !self.isJobChat($0, job) }), !isJobChat(opened, job) else {
                return (nil, "点了引用，没有打开")
            }
            try? await Task.sleep(nanoseconds: 800_000_000)  // the full picture loads
            let shown = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? opened
            let saw = await paneMediaLook([shown.crop], ask: "这是聊天里点开放大的一张图片，说明图片的内容。", app: job.app)
            try? await pointer.clickInPlace()
            if let saw {
                r = (XiaoLanMediaFind.sensitive(saw) ? "图片内容：\(XiaoLanMediaFind.masked(saw))" : "图片内容：\(saw)", nil)
            } else {
                r = (nil, "图片打开了，但没看出内容（没设模型或调用失败）")
            }
        default:
            guard await paneTap(XiaoLanPanes.onText(q.at, in: look.rect), in: look.rect, wide: 0.05, tall: 0.008),  // 209: a quote's line, over its middle
                  let opened = await paneLook(job.side, after: now(), tries: 6, until: { !self.isJobChat($0, job) }), !isJobChat(opened, job) else {
                return (nil, "点了引用，没有打开")
            }
            r = await paneMediaPage(job, opened, url: "")
        }
        await paneMediaEnsureChat(job)
        return r
    }

    /// 193 (measured on the iPad 11-27 19:55: WeCom's quote of 「账户交易明细(1).xls」 clicked took the chat up to the file's
    /// own card, 「回到引用位置」 at the right, nothing opened; the card clicked opened its preview, 关闭, then 「回到引用位置」
    /// back to the question): the quoted message itself opened there as its kind's job would, then back down. nil: the
    /// chat did not move to it (the caller goes on as for WeChat).
    private func paneMediaQuotedJump(_ job: MediaJob, _ look: PaneLook, quote q: (text: String, at: CGPoint)) async -> (seen: String?, why: String?)? {
        guard await paneTap(XiaoLanPanes.onText(q.at, in: look.rect), in: look.rect, wide: 0.05, tall: 0.008),  // 209: a quote's line, over its middle
              let jumped = await paneLook(job.side, after: now(), tries: 4, until: { l in
                  XiaoLanMediaFind.backToQuote(l.rows) != nil || !self.isJobChat(l, job)
              }) else { return nil }
        if !isJobChat(jumped, job) {  // it opened over the chat at once (as WeChat's does): read as its page
            DebugLog.write("watch: wework: \(job.chat): its quote opened a page at once; read there")
            return await paneMediaPage(job, jumped, url: XiaoLanMediaFind.url(in: q.text) ?? "")
        }
        guard XiaoLanMediaFind.backToQuote(jumped.rows) != nil else { return nil }  // nothing moved: as before
        DebugLog.write("watch: wework: \(job.chat): its quote took the chat to the \(job.kind.rawValue) it quotes; opened there")
        var quoted = job
        quoted.text = q.text
        quoted.rank = 0
        quoted.newest = ""
        let r: (seen: String?, why: String?)
        if job.kind == .file {
            let px = WatchOCR.Pixels(jumped.crop)
            if let card = XiaoLanMediaFind.fileCard(jumped.rows, hint: q.text, exclude: { box in px.map { XiaoLanMediaFind.onQuote(box, $0) } ?? false }) {
                r = await paneMediaFile(quoted, jumped, at: card)
            } else {
                r = (nil, "跳到了引用的那条，但没找到「\(q.text.prefix(20))」的文件卡片")
            }
        } else if job.kind == .image {
            // 211 (measured on the iPad 11-30 01:22–01:24: the quoted picture brought to the chat's middle, tinted orange for
            // about a second): once its tint is gone, the picture nearest the chat's middle opened as an image's job would
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            let still = await paneMediaChat(job, after: now()) ?? jumped
            r = await paneMediaImage(quoted, still, near: 0.48)
        } else {
            r = await paneMediaLink(quoted, jumped)
        }
        // back down to the question
        if let l = await paneMediaChat(job, after: now()), let back = XiaoLanMediaFind.backToQuote(l.rows) {
            _ = await paneTap(back, in: l.rect, wide: 0.05, tall: 0.01)
        }
        return r
    }

    /// The address's own line clicked: the app's browser over the chat; its words and a look by the model, then back
    /// (up to three backs). 191 (Echo 190, 11-27 首爾 15:06–15:18, the owner's four shares measured by hand):
    /// - N29: 小藍's keyboard left up after a reply took the link's first click (the second opened it): put down first,
    ///   and a click that opens nothing is made once more on the address's start;
    /// - N38: the line clicked is the job's own (its address read alike), not the rank's (Kuaishou's report, Xiaohongshu's
    ///   line clicked);
    /// - N37: a folded share (「…更多」) opened to its full text and its blue address clicked there; an address WeChat left
    ///   unlinked (Kuaishou's, black even in the full text) copied by WeChat's 「复制」 and opened in Safari;
    /// - a page that only sends you to the app (Douyin's 「抱歉出错了」) opened in Safari by its ··· 「用默认浏览器打开」; a
    ///   page with a video (Xiaohongshu's) started by a click on it, watched and listened to.
    private func paneMediaLink(_ job: MediaJob, _ look: PaneLook) async -> (seen: String?, why: String?) {
        if let title = XiaoLanMediaFind.cardTitle(job.text) { return await paneMediaCard(job, look, title: title) }  // 198
        var chat = look
        guard var piece = XiaoLanMediaFind.linkLine(chat.rows, text: job.text, rank: job.rank) else {
            return (nil, "没在聊天里找到网址")
        }
        let url = XiaoLanMediaFind.url(in: job.text) ?? XiaoLanMediaFind.url(in: piece.text) ?? ""
        // 192 (N38 still, Echo 191 15:38: Douyin's job clicked Kuaishou's line; the same rows matched right off the device)
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the link's line 「\(piece.text)」 of \(XiaoLanMediaFind.linkBubbles(chat.rows).map { "「\($0.words.prefix(40))」" }.joined()) for 「\(job.text.prefix(60))」")
        if let more = XiaoLanMediaFind.moreSpot(chat.rows, from: piece) {
            let r = await paneMediaFolded(job, chat, more: more, url: url)
            await paneMediaEnsureChat(job)
            return r
        }
        var opened: PaneLook?
        for attempt in 0..<2 {
            let first = attempt == 0
            // 192 (N49): the first click on the address's own characters (its middle), the second on its start
            let onAddress = XiaoLanMediaFind.hostRun(piece.text) != nil
            // 208 review (Echo 204–207 11-28 and 11-29: of 18 links 5 took nothing at the first click — a line of
            // text clicked at its middle lands under it half the time, XiaoLanPanes.textLift): the first click aimed
            // over the address's middle so it lands on the line; the second on its start as before
            let spot = first ? XiaoLanPanes.onText(XiaoLanMediaFind.addressMiddle(piece), in: chat.rect) : XiaoLanMediaFind.addressStart(piece)
            let wide = first && !onAddress ? min(0.2, Double(piece.box.width) / 2) : min(first ? 0.03 : 0.01, Double(piece.box.width) / 8)
            // 210 (Echo 209 11-30 23:31, WeCom: the address's line clicked with the pointer seen 0.007 under its middle — inside
            // the usual 0.008 — its click by the line's foot, and nothing opened): a line of text clicked within 0.005 of it
            pointer.aimTightly(min(wide * Double(chat.rect.width), 0.012), 0.005)
            guard await paneTap(spot, in: chat.rect, wide: wide, tall: 0.005) else { return (nil, "网址没点到") }
            if let p = await paneLook(job.side, after: now(), tries: first ? 8 : 6, until: { !self.isJobChat($0, job) }),
               !isJobChat(p, job) {
                opened = p
                break
            }
            guard first, let again = await paneMediaChat(job, after: now()),
                  let next = XiaoLanMediaFind.linkLine(again.rows, text: job.text, rank: job.rank) else { break }
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the link's click opened nothing (\(url)); clicked again on its start")
            (chat, piece) = (again, next)
        }
        guard let page = opened else { return await paneMediaCopyToSafari(job, chat, piece, url: url) }
        let r = await paneMediaPage(job, page, url: url)
        // 208: WeCom's browser refused the page's jump: back to the chat, the message copied (WeCom's 「复制」), Safari
        if r.why == wecomJumpRefused {
            if let again = await paneMediaChat(job, after: now()),
               let line = XiaoLanMediaFind.linkLine(again.rows, text: job.text, rank: job.rank) {
                let s = await paneMediaCopyToSafari(job, again, line, url: url)
                await paneMediaEnsureChat(job)
                return s
            }
            await paneMediaEnsureChat(job)
            return (nil, "企业微信不支持跳转外部应用，回到聊天后没找到网址（\(url)）")
        }
        await paneMediaEnsureChat(job)
        return r
    }

    /// 198 (user 11-28: 公眾號文章、分享卡片點開讀; walked 16:15–16:18, docs/shots-2026-11-28-cards): a card with no
    /// address (「[链接] 标题」, XiaoLanMediaFind.cardLines) clicked on its title; WeChat's own page for it (an article: <
    /// and ⋯ at its top, its title, pictures, words, its account) read as a link's page is, and left by its back arrow.
    private func paneMediaCard(_ job: MediaJob, _ look: PaneLook, title: String) async -> (seen: String?, why: String?) {
        var look = look
        for attempt in 0..<2 {
            var found = XiaoLanMediaFind.cardSpot(look.rows, title: title, rank: job.rank)
            if found == nil {
                // 276: not on this reading of the window — what was read is logged, and the window read once more
                let read = look.rows.joined().suffix(14).map { "「\($0.text.prefix(14))」" }.joined()
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the card 「\(title.prefix(20))」 not among \(read); the window read once more")
                try? await Task.sleep(nanoseconds: 600_000_000)
                if let again = await paneMediaChatSoon(job) {
                    look = again
                    found = XiaoLanMediaFind.cardSpot(look.rows, title: title, rank: job.rank)
                }
            }
            guard let spot = found else {
                return (nil, "没在聊天里找到这张卡片（「\(title.prefix(20))」）")
            }
            guard await paneTap(spot, in: look.rect, wide: 0.05, tall: 0.006),
                  let page = await paneLook(job.side, after: now(), tries: 8, until: { !self.isJobChat($0, job) }), !isJobChat(page, job) else {
                await paneMediaEnsureChat(job)
                return (nil, "点了卡片，没有打开（「\(title.prefix(20))」）")
            }
            // 218 (Echo 217, 12-02 18:01, WeCom: a link's card and a file's card under it, more lines coming in — 「the
            // card 「别再当微信群和AI的传话筒了！…」 opened」, and the page it read was 「20个项目落地玩法合集.doc」, the file: the
            // chat had moved up under the click; the link's reply told of the file): a file's own page (its title a file's
            // name that the card's title does not hold) is not the card's — back, the card found again where it is now
            if attempt == 0, case .chat(let t) = page.view, XiaoLanMediaFind.fileOpenedFor(card: title, pageTitle: t) {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the card's click opened a file (「\(t.prefix(30))」), not the card — the chat moved under it; back, and the card found again")
                await paneMediaEnsureChat(job)
                guard let again = await paneMediaChatSoon(job) else { return (nil, "点卡片时打开了别的文件，返回后没回到聊天") }
                look = again
                continue
            }
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the card 「\(title.prefix(30))」 opened")
            let r = await paneMediaPage(job, page, url: "", card: title)
            await paneMediaEnsureChat(job)
            return r
        }
        return (nil, "点卡片两次都打开了别的文件（「\(title.prefix(20))」）")
    }

    /// 191 (N29): 小藍's keyboard put down before a message is clicked; true when it was up.
    private func paneMediaKeyboardDown(_ job: MediaJob, _ look: PaneLook) async -> Bool {
        // 204 (Echo 204 11-29 14:37: WeChat reopened OWNER_NAME with iOS's 拼音 keyboard up, the new 3" note under it, and the
        // old note above it pressed instead): a system keyboard is put down too — switched to 小藍, which puts itself down
        if !keyboardBridge.onScreen(), !CandidatePicker.ourKeyboardShown(rows: look.rows) {
            var system = XiaoLanPanes.keyboardTop(look.rows) != nil
            if !system, let frame = feed.frame { system = await CandidatePicker.keyboardUpOffMain(in: frame) }
            guard system else { return false }
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a system keyboard up before a message's click; switched to 小藍 and put down first")
            if await showLanAgentKeyboard() {
                _ = await keyboardBridge.type("", enter: false, within: 2, dismiss: true)
                _ = await smallKeyboard(up: false, within: 1.5)
            }
            await feed.settled(quiet: 0.3, least: 0.3, most: 2)
            return true
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): 小藍's keyboard up before a message's click; put down first")
        _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
        _ = await smallKeyboard(up: false, within: 1.0)
        // 191 (Echo 191 15:25: the chat slid down ~0.2 as the keyboard went, and the line read before it went was
        // clicked: 视频号's card was pressed for Douyin's link): the chat still before it is looked at again
        await feed.settled(quiet: 0.3, least: 0.3, most: 2)
        return true
    }

    /// 191: back on the job's chat — back arrows (paneMediaBack), then a full text (white, no title bar) closed by a
    /// click on its bare bottom. A list, or anything with a title bar, is left alone.
    private func paneMediaEnsureChat(_ job: MediaJob) async {
        if await paneMediaChat(job, after: now()) != nil { return }
        // 204 (Echo 204 11-29 14:44, WeCom: a PDF's preview closed by its 关闭, the chat looked at while it slid back in —
        // not told — and a back more took WeCom to its list; the two links after it 「不在窗口里」): looked at once more
        // before any back
        try? await Task.sleep(nanoseconds: 800_000_000)
        if await paneMediaChat(job, after: now()) != nil { return }
        if await paneMediaBack(job) { return }
        guard let l = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }), !isJobChat(l, job),
              l.view != .list, !l.rows.joined().contains(where: { Double($0.box.midY) < 0.08 }) else { return }
        _ = await paneTap(CGPoint(x: 0.5, y: 0.9), in: l.rect, wide: 0.05, tall: 0.02)
        if await paneMediaChat(job, after: now()) == nil {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): not back on the chat after a message's full text")
        }
    }

    /// 191 (N37, measured 11-27 15:12–15:16): 「更多」 opens the whole message over the window (white, no title bar).
    /// Douyin's address there is blue, a link, and opens its page; Kuaishou's is black, plain words, and a click on it
    /// only closes the text: then WeChat's own copy of the message goes to Safari.
    private func paneMediaFolded(_ job: MediaJob, _ chat: PaneLook, more: CGPoint, url: String, retry: Bool = true) async -> (seen: String?, why: String?) {
        // 208 (Echo 207 11-29 17:48–17:53, WeChat's Douyin share, 「更多」 at (0.365, 0.786) clicked three times: landed
        // (0.358, 0.786) it opened; landed 0.007 and 0.008 under it nothing did — the usual landing is within 0.008, and
        // the words' link is about as tall as their letters): landed within 0.004 up or down; nothing opened, once more
        // 208 review (207 held WeCom's name to ±0.004 about its middle and the corrections never settled; measured on
        // the iPad, 15 clicks on this 「更多」: the pointer seen 0.003–0.018 over the words' middle opened it, nine of nine;
        // seen 0.002 or more under it, nothing, six of six — XiaoLanPanes.textLift): aimed 0.009 of the screen over its
        // middle, within 0.006 — seen from 0.015 to 0.003 over it
        var opened: PaneLook?
        let upper = XiaoLanPanes.onText(more, in: chat.rect)
        for attempt in 0..<2 where opened == nil {
            pointer.aimTightly(0.006, 0.006)
            guard await paneTap(upper, in: chat.rect, wide: 0.006, tall: 0.006) else { break }
            if let l = await paneLook(job.side, after: now(), tries: 6, until: { !self.isJobChat($0, job) }), !isJobChat(l, job) {
                opened = l
            } else if attempt == 0 {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): 「更多」 clicked, its full text not open; once more")
            }
        }
        guard let opened else {
            return (nil, "点了「更多」，全文没有打开")
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let full = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? opened
        let words = XiaoLanMediaFind.pageText(full.rows, from: 0.02, most: 400)
        let address = XiaoLanMediaFind.url(in: words) ?? url
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a folded message opened to its full text (\(address))")
        func withWords(_ r: (seen: String?, why: String?)) -> (seen: String?, why: String?) {
            guard !words.isEmpty else { return r }
            if let seen = r.seen { return ("全文：\(words)；\(seen)", nil) }
            return (nil, "\(r.why ?? "")（全文：\(words)）")
        }
        guard let line = Array(full.rows.joined()).first(where: { $0.text.range(of: "http", options: .caseInsensitive) != nil }) else {
            await paneMediaEnsureChat(job)
            return words.isEmpty ? (nil, "全文没读到字") : ("全文：\(words)（里面没有网址）", nil)
        }
        let before = Set(full.rows.joined().map(\.text))
        guard await paneTap(XiaoLanMediaFind.addressStart(line), in: full.rect, wide: 0.006, tall: 0.005) else {
            return withWords((nil, "全文里的网址没点到"))
        }
        // a page over it (none of the full text's words), or the chat again (no link there: the click closed the text)
        let after = await paneLook(job.side, after: now(), tries: 8, until: { l in
            self.isJobChat(l, job) || (!l.rows.isEmpty && !l.rows.joined().contains { before.contains($0.text) })
        })
        if let page = after, !isJobChat(page, job), !page.rows.joined().contains(where: { before.contains($0.text) }) {
            return withWords(await paneMediaPage(job, page, url: address))
        }
        await paneMediaEnsureChat(job)
        guard let again = await paneMediaChat(job, after: now()),
              let piece = XiaoLanMediaFind.linkLine(again.rows, text: job.text, rank: job.rank) else {
            return withWords((nil, "全文里的网址点不开，回聊天后没找到那条消息"))
        }
        // 212 (Echo 211 11-30 08:30, WeChat's Douyin share: its full text open, the click on its address only closed the
        // text — the same message's address had opened its page 18 min before — so it was copied to Safari, and the two
        // apps were not brought back from there): the full text opened and its address clicked once more first
        if retry, let more = XiaoLanMediaFind.moreSpot(again.rows, from: piece) {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the click on the full text's address closed it; opened and clicked once more")
            return await paneMediaFolded(job, again, more: more, url: url, retry: false)
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the full text's address is no link (\(address)); copied instead")
        return withWords(await paneMediaCopyToSafari(job, again, piece, url: address))
    }

    /// A link's page opened over the chat: read (WeChat's blocked or app-only page: in Safari), then back.
    /// 198: `card`, a card's title: its page (no address to take to Safari) read and told as the card's.
    private func paneMediaPage(_ job: MediaJob, _ page: PaneLook, url: String, card: String? = nil) async -> (seen: String?, why: String?) {
        try? await Task.sleep(nanoseconds: 2_500_000_000)  // the page loads
        var shown = await paneLooks(after: now(), side: job.side).first { $0.side == job.side } ?? page
        // 192 (N41; user 11-27: 「可能離開微信打開第三方這種…你都要點取消」): that sheet first
        if await paneMediaCancelLeave(job), let again = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) {
            shown = again
        }
        // 208 (Echo 207 11-29, WeCom: an article looked at 2.5 s after its click, still loading — its spinner told for
        // its content): a page with hardly any words, or a loading word, looked at again each second, 8 s more at most
        var waited = 0
        while waited < 8, XiaoLanMediaFind.pageStillLoading(shown.rows), !XiaoLanMediaFind.jumpRefused(shown.rows),
              !XiaoLanMediaFind.linkBlocked(shown.rows), !XiaoLanMediaFind.appOnlyPage(shown.rows),
              XiaoLanMediaFind.pageVideoSpot(shown.rows) == nil {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            waited += 1
            if let again = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) { shown = again }
        }
        if waited > 0 {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): the page looked at again for \(waited) s while it loaded (\(XiaoLanMediaFind.pageStillLoading(shown.rows) ? "still few words" : "its words in"))")
        }
        // 208 (Echo 207 11-29 17:52: 「不支持跳转外部应用」 read and told for Douyin's page; the owner 11-29: 「企微的鏈接點進去
        // 顯示不支持跳轉，你點一下返回他就看到了，一般點進去是有個自動二次跳轉」; walked on the iPad 11-29 22:0x: Douyin's page
        // shows ~2 s after the click, WeCom's refusal over it 1.5–3 s later; one back and Douyin's page is there again,
        // stays, and its video plays to 「去抖音重播」): a page of an app's (its video's marks) not refused yet is looked
        // at 3 s more for that second jump; refused, one back and the page under it is read as any page — no page
        // there, the link goes to Safari by its copy (paneMediaLink)
        if job.app == .wework, card == nil {
            var forJump = 0
            // 210 (Echo 209 11-30 23:40, WeCom: Douyin's page still loading — no video's marks yet — read at once, and the
            // refusal came over it 2 screens in): an app's share (douyin, kuaishou, xhslink…) waited for its jump in any case
            let appLink = XiaoLanMediaFind.appShareLink(url)
            while forJump < (appLink ? 4 : 3), !XiaoLanMediaFind.jumpRefused(shown.rows),
                  appLink || XiaoLanMediaFind.pageVideoSpot(shown.rows) != nil {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                forJump += 1
                if let again = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) { shown = again }
            }
            if XiaoLanMediaFind.jumpRefused(shown.rows) {
                guard let under = await paneMediaPastRefusal(job, shown) else {
                    await paneMediaBack(job)
                    return (nil, wecomJumpRefused)
                }
                shown = under
            }
        }
        // 188 (user 11-27: 「出現現在這個畫面就複製下來去瀏覽器看」): WeChat would not open it → Safari
        if job.app == .wechat, card == nil, XiaoLanMediaFind.linkBlocked(shown.rows) {
            return await paneMediaSafari(job, shown, url: url)
        }
        // 191 (user 11-27: 「點開過后…右上角那個三個點…選擇那個瀏覽器打開」)
        if job.app == .wechat, card == nil, XiaoLanMediaFind.appOnlyPage(shown.rows) {
            return await paneMediaDefaultBrowser(job, shown, url: url)
        }
        var words = XiaoLanMediaFind.pageText(shown.rows, from: 0.04, most: 500)
        var parts: [String] = []
        var frames = [shown.crop]
        // 204 (user 11-29: 「公衆號打開也是的」): a page with no video read down to its end
        if XiaoLanMediaFind.pageVideoSpot(shown.rows) == nil {
            let down = await paneMediaScrollRead(job, shown, from: 0.04)
            if down.text.count > words.count { words = down.text + (down.end ? "" : "\n（只读了前 \(down.screens) 屏）") }
        }
        // 208: WeCom's refusal come over the page while it was read (a second jump later than the 3 s waited): one back
        if job.app == .wework, card == nil, words.contains("不支持跳转"),
           let late = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }), XiaoLanMediaFind.jumpRefused(late.rows) {
            guard let under = await paneMediaPastRefusal(job, late) else {
                await paneMediaBack(job)
                return (nil, wecomJumpRefused)
            }
            shown = under
            words = XiaoLanMediaFind.pageText(under.rows, from: 0.04, most: 500)
            frames = [under.crop]
        }
        // 191 (user 11-27: 「中間有一個那個播放的按鈕，你點一下它就可以播放」); 192 (user: 「你試試能不能播放完」; Douyin's
        // 3:01 ran to its end in WeChat, 11-27 15:45): watched to its end (「重播」 or the 「离开微信」 sheet), 3 min at most
        if let spot = XiaoLanMediaFind.pageVideoSpot(shown.rows) {
            _ = await paneTap(spot, in: shown.rect, wide: 0.05, tall: 0.03)
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a video on the page; played, watched and listened to until it ends")
            let watched = await paneMediaWatch(rect: shown.rect, seconds: XiaoLanMediaFind.videoMost,
                                               ended: { XiaoLanMediaFind.videoOver($0) || $0.contains("不支持跳转") })  // 208
            frames += watched.frames
            if !watched.heard.isEmpty { parts.append("视频说了：\(watched.heard)") }
            _ = await paneMediaCancelLeave(job)  // the sheet its end raised
        }
        let ask = card.map { "这是聊天里一张分享卡片（「\($0)」）点开后的页面截图（有视频时是播放中按时间先后的几张），说明标题、作者或公众号和主要内容。" }
            ?? "这是聊天里点开的链接网页（\(url)）的截图（有视频时是播放中按时间先后的几张），说明网页的标题和主要内容。"
        let saw = await paneMediaLook(frames, ask: ask, app: job.app)
        await paneMediaBack(job)
        // 210 (Echo 209 11-30 23:39 and 23:43, WeChat: an article read down to its comments, its back left without a click,
        // the article left open, the watch's next jobs 「那一边没有打开聊天」): still no chat after it, the window's back arrow
        // clicked straight, once — not on the app's own list (its tab bar)
        if await paneMediaChatSoon(job, within: 1.5) == nil,
           let l = await paneLookInPlace(job.side, after: now()), XiaoLanPanes.app(l.rows) == nil {
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): not back on the chat after the page (\(l.view)); its back arrow once more")
            _ = await paneBackClick(l, job.app.rawValue)
            if await paneMediaChatSoon(job) == nil { await paneMediaEnsureChat(job) }
        }
        if let saw { parts.insert("网页：\(saw)", at: 0) }
        if !words.isEmpty { parts.append("网页文字：\(words)") }
        guard !parts.isEmpty else { return (nil, "网页打开了，但没读到内容（\(card.map { "卡片「\($0.prefix(20))」" } ?? url)）") }
        return (parts.joined(separator: "；"), nil)
    }

    /// Watched and listened to for `seconds`: the sound and subtitles to text (ScreenListener), two frames of `rect` on
    /// the way.
    /// 192 (N42): only this window's picture is listened to (its subtitles), until `ended` says the video is over.
    private func paneMediaWatch(rect: CGRect, seconds: Int, ended: ((String) -> Bool)? = nil) async -> (heard: String, frames: [Data]) {
        let box = FrameBox()
        let grab = Task { @MainActor [weak self] in
            for k in 1...2 {
                try? await Task.sleep(nanoseconds: UInt64(Double(seconds) * Double(k) / 3.0 * 1_000_000_000))
                guard !Task.isCancelled, let frame = self?.feed.frame, let crop = XiaoLanPanes.crop(frame, rect) else { return }
                box.frames.append(crop)
            }
        }
        let heard = await ScreenListener.listen(seconds: Double(seconds), frame: { self.feed.frame.flatMap { XiaoLanPanes.crop($0, rect) } },
                                                ended: ended)
        grab.cancel()
        return (heard.trimmingCharacters(in: .whitespacesAndNewlines), box.frames)
    }

    /// 192 (N41): WeChat's 「可能离开微信，打开第三方应用」 sheet on the job's window: its 取消 (never 继续: Kuaishou's
    /// went to a page to download the app, 11-27 15:37). True when one was there.
    private func paneMediaCancelLeave(_ job: MediaJob) async -> Bool {
        // 193 (N56/N57): WeCom's 「即将离开，打开"小红书"」 too, on a page dimmed under it (read where the window was)
        guard let l = await paneLookInPlace(job.side, after: now()),
              let cancel = XiaoLanMediaFind.leaveSheet(l.rows) else { return false }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a sheet to leave the app (「\(l.rows.joined().first { XiaoLanMediaFind.leaveWords($0.text) }?.text ?? "")」); 取消")
        _ = await paneTap(cancel, in: l.rect, wide: 0.04, tall: 0.012)
        try? await Task.sleep(nanoseconds: 500_000_000)
        return true
    }

    /// 191 (measured 11-27 15:12, Douyin's 「抱歉出错了」 page): its ··· at the window's top right; 「用默认浏览器打开」 at
    /// the end of the menu's first row, its label cut by the window's edge, its icon over it; Safari over the whole
    /// screen ~5 s after, the page there with its player (「00:00 / 03:01」). Read there (paneSafariRead).
    private func paneMediaDefaultBrowser(_ job: MediaJob, _ page: PaneLook, url: String) async -> (seen: String?, why: String?) {
        // 192 (N40, Echo 191 15:35: the status bar's words, at the window's very top, were taken for the title and 0.016
        // was clicked, unseen, nothing): level with the back arrow, as wide as the ··· button
        let dots = CGPoint(x: 0.93, y: Double(XiaoLanPanes.back.y))
        guard await paneTap(dots, in: page.rect, wide: 0.05, tall: 0.02),
              let menu = await paneLook(job.side, after: now(), tries: 5, until: { XiaoLanMediaFind.defaultBrowserItem($0.rows) != nil }),
              let item = XiaoLanMediaFind.defaultBrowserItem(menu.rows) else {
            await paneMediaCancelSheet(job)
            await paneMediaBack(job)
            return (nil, "网页要在 App 里看，「···」里没找到「用默认浏览器打开」（\(url)）")
        }
        let icon = CGPoint(x: min(Double(item.box.minX) + 0.03, 0.97), y: Double(item.box.midY) - 0.045)
        _ = await paneTap(icon, in: menu.rect, wide: 0.01, tall: 0.01)
        guard let shown = await paneSafariFrame(most: 10) else {
            await paneMediaCancelSheet(job)
            await paneMediaBack(job)
            return (nil, "点了「用默认浏览器打开」，Safari 没有出来（\(url)）")
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a page only for its app, opened in Safari by ··· (\(url))")
        return await paneSafariRead(job, url: url, shown: shown)
    }

    /// 208: WeCom's 「不支持跳转外部应用」 (a page's own second jump, refused) left by one back; the page under it — nil
    /// when the back was not clicked, or the chat, a list or the refusal shows after it.
    private func paneMediaPastRefusal(_ job: MediaJob, _ refused: PaneLook) async -> PaneLook? {
        DebugLog.write("watch: wework: \(job.chat): 「不支持跳转外部应用」 over the page (its second jump); one back to the page under it")
        guard await paneBackClick(refused, job.app.rawValue) else { return nil }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        guard let under = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }),
              !isJobChat(under, job), under.view != .list, !XiaoLanMediaFind.jumpRefused(under.rows) else {
            DebugLog.write("watch: wework: \(job.chat): no page under the refusal after the back")
            return nil
        }
        return under
    }

    /// A ··· sheet left up: its 「取消」.
    private func paneMediaCancelSheet(_ job: MediaJob) async {
        guard let l = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }),
              let cancel = XiaoLanMediaFind.button(l.rows, "取消") else { return }
        _ = await paneTap(cancel, in: l.rect, wide: 0.03, tall: 0.008)
    }

    /// WeChat's 「如需浏览，请长按网址复制后使用浏览器访问」 (measured 11-27): the address pressed long, 「打开链接」 in its
    /// menu opens Safari over the whole screen (no copying needed; copying works too: from 「https」, Shift+Cmd+→,
    /// Cmd+C). Read there — its words, a look by the model, and a video on it played and listened to — then WeChat and
    /// WeCom called back side by side (paneRecall: 辅助触控 → the Dock's WeCom → WeChat) and the page closed by its ✕.
    private func paneMediaSafari(_ job: MediaJob, _ page: PaneLook, url: String) async -> (seen: String?, why: String?) {
        let width = Double(page.rect.width)
        guard let address = XiaoLanMediaFind.addressLine(page.rows) else {
            await paneMediaClosePage(job)
            return (nil, "微信挡了这个链接，页面上没找到网址（\(url)）")
        }
        let pressed = CGPoint(x: address.box.midX, y: address.box.midY)
        let s = XiaoLanPanes.onScreen(pressed, in: page.rect)
        pointer.aimLoosely(0.05 * Double(page.rect.width), 0.008)
        do { try await pointer.longPress(Double(s.x), Double(s.y), seconds: 0.9) } catch {
            await paneMediaClosePage(job)
            return (nil, "微信挡了这个链接，长按网址失败")
        }
        let menu = await paneLook(job.side, after: now(), tries: 4, until: { XiaoLanMediaFind.menuItem($0.rows, "打开链接") != nil })
        let found = menu.flatMap { XiaoLanMediaFind.menuItem($0.rows, "打开链接") }
        // a missed 打开链接 opens 翻译 or 搜一搜 at worst (nothing is lost): the learned or measured place is tried
        guard let open = found ?? XiaoLanSpots.point(.menuOpenLink, app: .wechat, width: width, from: pressed) else {
            await paneMediaClosePage(job)
            return (nil, "微信挡了这个链接，长按网址后没看到「打开链接」")
        }
        _ = await paneTap(XiaoLanPanes.onText(open, in: page.rect), in: page.rect, wide: 0.03, tall: 0.008)  // 209: over its middle
        // Safari over the whole screen within ~8 s, its page loaded ~4 s after (measured 11-27)
        guard let shown = await paneSafariFrame() else {
            if found == nil { XiaoLanSpots.missed(.menuOpenLink, app: .wechat, width: width) }
            await paneMediaClosePage(job)
            return (nil, "微信挡了这个链接，点「打开链接」后 Safari 没有出来（\(url)）")
        }
        if let taught = XiaoLanSpots.taught(.menuOpenLink, found: open, from: pressed) {
            XiaoLanSpots.learn(.menuOpenLink, app: .wechat, width: width, at: taught)
        }
        DebugLog.write("watch: wechat: \(job.chat): a link WeChat would not open, opened in Safari (\(url))")
        return await paneSafariRead(job, url: url, shown: shown)
    }

    /// Safari over the screen (its name, or with `link` its domain, at the top), looked for each second; nil after `most`.
    private func paneSafariFrame(link: String? = nil, most: Int = 8) async -> Data? {
        for _ in 0..<most {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let f = feed.frame else { continue }
            let top = await CandidatePicker.rowsOffMain(in: f, top: 0, bottom: 0.08)
            if XiaoLanMediaFind.safariShown(top, link: link) { return f }
        }
        return nil
    }

    /// 191 (N29, N37; user 188: 「點不開就複製鏈接到瀏覽器打開看」): the address WeChat or WeCom left unopened (Kuaishou's,
    /// never a link in WeChat). Its message pressed long, 「复制」 in the bubble's menu (the app's own copy of the whole
    /// message: an address is never copied off the OCR), the address taken from that copy, and Safari opened on it by
    /// Echo. Nothing is read unless the pasteboard took a new copy. iOS asks the first time (「允许粘贴」); after that
    /// 设置 › Echo › 从其他 App 粘贴 shows, set to 允许 (it is not listed before the first ask).
    /// 203: the pasteboard's text read off the main thread, iOS's paste question (when it shows) answered 允许粘贴 meanwhile
    /// (the owner's rule: iOS's permission windows on the iPad are allowed); nil after 15 s.
    func paneReadPasteboard() async -> String? {
        let slot = PasteSlot()
        DispatchQueue.global(qos: .userInitiated).async {
            let s = UIPasteboard.general.string
            slot.lock.lock(); slot.text = s; slot.done = true; slot.lock.unlock()
        }
        var answered = false
        for _ in 0..<50 {
            slot.lock.lock(); let done = slot.done, text = slot.text; slot.lock.unlock()
            if done { return text }
            if !answered, await paneAllowPaste() { answered = true }
            try? await Task.sleep(nanoseconds: 300_000_000)
        }
        DebugLog.write("watch: the copy not read in 15 s (iOS's paste question not answered)")
        return nil
    }

    /// 203: iOS's 「允许粘贴」 on the screen clicked, on the pointer seen there. True when clicked.
    func paneAllowPaste() async -> Bool {
        guard let frame = feed.frame else { return false }
        let pieces = await CandidatePicker.rowsOffMain(in: frame, top: 0.1, bottom: 0.95).joined()
        guard let allow = pieces.first(where: { p in
            ["允许粘贴", "允許貼上", "允许粘贴。", "AllowPaste"].contains(p.text.filter { !$0.isWhitespace })
        }) else { return false }
        DebugLog.write("watch: iOS asks to paste the copy; 允许粘贴 clicked (the owner's rule: allow)")
        return await paneSeenTap(CGPoint(x: allow.box.midX, y: allow.box.midY), half: (0.08, 0.012))
    }

    private func paneMediaCopyToSafari(_ job: MediaJob, _ chat: PaneLook, _ piece: CandidatePicker.Piece, url: String) async -> (seen: String?, why: String?) {
        let failed = "点了网址没有打开（\(url)）"
        let pressed = XiaoLanPanes.onScreen(CGPoint(x: piece.box.midX, y: piece.box.midY), in: chat.rect)
        let before = await MainActor.run { UIPasteboard.general.changeCount }
        // 210 (Echo 209 11-30 23:50, WeChat: the share's full text closed, the message pressed 1.4 s on while it still slid
        // away — no menu, 「长按后没看到「复制」」; pressed by hand on a still chat, its menu came at once): pressed on a still
        // window, and once more should no menu with 复制 come
        await feed.settled(quiet: 0.4, least: 0.5, most: 2.0)
        var pressMenu: PaneLook?
        for attempt in 0..<2 where pressMenu.flatMap({ XiaoLanMediaFind.copyItem($0.rows) }) == nil {
            if attempt == 1 {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): no 复制 after the long press; pressed once more")
                if let l = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }), XiaoLanMediaFind.menuBand(l.rows) != nil {
                    await paneMediaCloseMenu(l)
                }
                await feed.settled(quiet: 0.4, least: 0.5, most: 2.0)
            }
            pointer.aimLoosely(0.03 * Double(chat.rect.width), 0.008)
            do { try await pointer.longPress(Double(pressed.x), Double(pressed.y), seconds: 0.8) } catch {
                return (nil, failed + "，长按网址也失败")
            }
            pressMenu = await paneLook(job.side, after: now(), tries: 4, until: { XiaoLanMediaFind.copyItem($0.rows) != nil })
        }
        guard let menu = pressMenu, let copy = XiaoLanMediaFind.copyItem(menu.rows) else {
            if let l = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) { await paneMediaCloseMenu(l) }
            return (nil, failed + "，长按后没看到「复制」")
        }
        guard await paneTap(XiaoLanPanes.onText(copy, in: menu.rect), in: menu.rect, wide: 0.02, tall: 0.008) else {  // 209: over its middle
            await paneMediaCloseMenu(menu)
            return (nil, failed + "，「复制」没点到")
        }
        var copied = false
        for _ in 0..<6 where !copied {
            try? await Task.sleep(nanoseconds: 250_000_000)
            copied = await MainActor.run { UIPasteboard.general.changeCount } != before
        }
        guard copied else { return (nil, failed + "，复制网址没成功") }
        // 203 (Echo 202 11-29 01:40, user: 「小蘭想從微信粘貼這個。你要給他點一下允許」: iOS's 「"小蓝"想从"微信"粘贴 / 允许粘贴」
        // stops the thread that reads the copy till it is answered — read on the main thread, Echo stood still, the
        // board with it, and nothing could click it): read off the main thread, the question answered meanwhile
        let copiedText = await paneReadPasteboard()
        guard let copiedText else {
            return (nil, failed + "，复制了但小蓝读不到剪贴板（iPad 设置 › Echo › 从其他 App 粘贴 › 允许）")
        }
        guard let address = XiaoLanMediaFind.url(in: copiedText), let start = XiaoLanMediaFind.safariURL(address) else {
            return (nil, failed + "，复制的消息里没有网址")
        }
        // x-safari- not taken: the plain address (the default browser, Safari unless changed)
        CommandChannel.lastActedAt = Date().timeIntervalSince1970  // 219: Echo's own doing, no hand's

        var safari = await UIApplication.shared.open(start)
        if !safari, let plain = URL(string: String(start.absoluteString.dropFirst("x-safari-".count))) {
            safari = await UIApplication.shared.open(plain)
        }
        guard safari else { return (nil, failed + "，小蓝打不开 Safari") }
        guard let shown = await paneSafariFrame(link: address, most: 10) else {
            await paneBackSideBySide(job)
            return (nil, failed + "，Safari 没有出来")
        }
        DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a link not opened in the chat, copied and opened in Safari (\(address))")
        return await paneSafariRead(job, url: address, shown: shown)
    }

    /// Safari's page read (its loading ~4 s waited for): a video on it played and listened to, its words, a look by the
    /// model; then WeChat and WeCom called back side by side and WeChat's page, if one, closed.
    private func paneSafariRead(_ job: MediaJob, url: String, shown: Data) async -> (seen: String?, why: String?) {
        var rows: [[CandidatePicker.Piece]] = []
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        var frame: Data? = feed.frame ?? shown
        if let f = frame { rows = await CandidatePicker.rowsOffMain(in: f, top: 0.06, bottom: 1) }
        // 198 (Echo 197 11-28 05:50: Douyin's page looked at while it read 「正在加载」, blank — the model described Safari
        // itself): still loading or nearly wordless, looked at again each second, 8 s more at most
        for _ in 0..<8 where XiaoLanMediaFind.pageLoading(rows) || XiaoLanMediaFind.pageNearlyWordless(rows) {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            frame = feed.frame ?? frame
            if let f = frame { rows = await CandidatePicker.rowsOffMain(in: f, top: 0.06, bottom: 1) }
        }
        if XiaoLanMediaFind.pageLoading(rows) { DebugLog.write("watch: \(job.app.rawValue): \(job.chat): Safari's page still loading after 12 s (\(url))") }
        var parts: [String] = []
        // a video on the page (its time 「00:01/01:42」): played from its ▶ (left of the time) and listened to
        if let length = XiaoLanMediaFind.playerLength(rows),
           let time = rows.joined().first(where: { $0.text.contains("/") && XiaoLanMediaFind.playerLength([[$0]]) != nil }) {
            let span = max(1, min(length, XiaoLanMediaFind.videoMost))
            let play = CGPoint(x: max(0.01, Double(time.box.minX) - 0.025), y: Double(time.box.midY))
            pointer.aimLoosely(0.012, 0.008)
            try? await pointer.tap(Double(play.x), Double(play.y), aim: false)
            DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a video of \(length) s in Safari; played and listened to for \(span) s")
            let heard = await ScreenListener.listen(seconds: Double(span), frame: { self.feed.frame })
            let words = heard.trimmingCharacters(in: .whitespacesAndNewlines)
            parts.append("视频时长 \(XiaoLanMediaFind.clock(length))" + (length > span ? "（只听了前 \(span / 60) 分钟）" : ""))
            if !words.isEmpty { parts.append("视频说了：\(words)") }
        }
        // 198 (Echo 197 11-28 05:50: the status bar, Safari's other tab 「已登录 Codex」, the battery and the VPN went to the
        // model): the page only, under Safari's bars; the browser itself is not described
        let page = frame.flatMap { XiaoLanPanes.crop($0, CGRect(x: 0, y: 0.1, width: 1, height: 0.9)) } ?? frame
        var saw: String?
        if !XiaoLanMediaFind.pageLoading(rows) {
            saw = await paneMediaLook(page.map { [$0] } ?? [], ask: "这是聊天里一个链接在浏览器打开后的网页内容截图（\(url)），说明网页的标题和主要内容。不要描述浏览器本身、其他标签页、电量、网络或时间。", app: job.app)
        }
        let text = XiaoLanMediaFind.pageText(rows, from: 0.12, most: 500)  // 198: under Safari's tabs and address bar
        if let saw { parts.insert("网页（Safari）：\(saw)", at: 0) }
        if !text.isEmpty { parts.append("网页文字：\(text)") }
        // back side by side, then WeChat's page closed
        // 188 night (Echo 188, 11-27 06:18: both windows came back, but WeChat's showed the blocked page — no tab bar, no
        // chat — so its app was not told, "not called back", the second try missed the Dock, the page was never closed
        // and every WeChat order after failed: "屏幕上没有微信的窗口"): the page closed first, then both looked for
        // 191 (measured 11-27: three tabs left after one test, each 打开 a new one): its tab closed
        try? await pointer.key("cmd+w")
        try? await Task.sleep(nanoseconds: 300_000_000)
        await paneBackSideBySide(job)
        guard !parts.isEmpty else { return (nil, "Safari 打开了，但网页一直没加载出来（\(url)）") }
        return (parts.joined(separator: "；"), nil)
    }

    /// After Safari: WeChat and WeCom called back side by side, the job's web page (if one is over the chat) closed;
    /// both not seen, called back once more.
    private func paneBackSideBySide(_ job: MediaJob) async {
        _ = await paneRecall(attempt: 1)
        await paneMediaClosePage(job)
        let looks = await paneLooks(after: now())
        let told = Set(looks.compactMap { XiaoLanPanes.toldApp($0.rows, crop: $0.crop) })
        // 198 (Echo 197 11-28 05:50: both were back, WeChat on its chat under the Dock and not told, and the Dock was
        // clicked once more): two windows of theirs — told, WeCom's bar, or a chat's background — are both back
        let theirs = looks.filter { l in
            XiaoLanPanes.toldApp(l.rows, crop: l.crop) != nil || XiaoLanPanes.weworkBar(l.rows)
                || (WatchOCR.Pixels(l.crop).map { XiaoLanPanes.chatBackground($0) } ?? false)
        }
        if !(told.contains(.wechat) && told.contains(.wework)), theirs.count < 2 {
            DebugLog.write("watch: \(job.app.rawValue): after Safari only \(told.map { "\($0)" }.sorted().joined(separator: ", ")) seen; called back once more")
            if await paneRecall(attempt: 2) { await paneMediaClosePage(job) }
        }
    }

    /// WeChat's web page closed by its ✕ (top left: where it worked here, else where it was measured), the chat under it.
    private func paneMediaClosePage(_ job: MediaJob) async {
        guard let l = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }), !isJobChat(l, job) else { return }
        let width = Double(l.rect.width)
        guard let at = XiaoLanSpots.point(.pageClose, app: job.app, width: width) else { await paneMediaBack(job); return }
        _ = await paneTap(at, in: l.rect, wide: 0.03, tall: 0.012)
        if await paneMediaChatSoon(job) != nil {
            XiaoLanSpots.learn(.pageClose, app: job.app, width: width, at: at)
        } else {
            XiaoLanSpots.missed(.pageClose, app: job.app, width: width)
            await paneMediaBack(job)
        }
    }

    // MARK: a reply quoting its line

    /// 188 (user 11-27: 「給別人回消息要引用那條消息回復」): the line answered long-pressed and 「引用」 clicked, so the
    /// reply goes as its quote (WeChat: the field empty, 小藍's keyboard up; WeCom: the field holding 「@名字」, 简体拼音
    /// up). False: nothing quoted (a menu opened is closed), the reply goes plain.
    func paneQuote(_ quote: String, _ shown: PaneLook, _ who: String, fromEnd: Int = 1) async -> Bool {
        var look = shown
        // 188: a voice note, video, picture, file or link is quoted by its own place on the window
        var media = XiaoLanMediaFind.mediaQuoteSpot(look.rows, WatchOCR.Pixels(look.crop), quote: quote, fromEnd: fromEnd)
        // 193 (N72, Echo 193 11-27 21:35: the second reply's line was under 小藍's keyboard, left up by the first send —
        // 「not on the window; replied without a quote」): not found with 小藍's keyboard up, it is put down and looked for again
        // 198 (Echo 197 11-28 05:52, user: 「他點到了鍵盤上的複製」: the file's line was found in a look from before 小藍's
        // keyboard came up and long-pressed there — on the keyboard's paste key, the copied Douyin link went into the
        // field and the file was never opened): 小藍's keyboard on the screen now, it is put down and the line looked for
        // again, found before or not
        if keyboardBridge.onScreen() || (media == nil && XiaoLanMediaFind.quoteSpot(look.rows, quote: quote, px: WatchOCR.Pixels(look.crop)) == nil
            && CandidatePicker.ourKeyboardShown(rows: look.rows)) {
            DebugLog.write("watch: \(who): 小藍's keyboard up before the long press to quote; put down and the line looked for again (N72)")
            _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
            _ = await smallKeyboard(up: false, within: 1.0)
            // 198 (Echo 198 11-28 17:57: looked at again at once, the chat still sliding down after the keyboard: 「not
            // on the window; replied without a quote」, found when still a minute later): looked at once it stops
            await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
            if let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                look = again
                media = XiaoLanMediaFind.mediaQuoteSpot(look.rows, WatchOCR.Pixels(look.crop), quote: quote, fromEnd: fromEnd)
            }
        }
        var found = media ?? XiaoLanMediaFind.quoteSpot(look.rows, quote: quote, px: WatchOCR.Pixels(look.crop))
        if found == nil {  // 198: a chat just opened may still be moving: once more when it stops
            await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
            if let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                look = again
                media = XiaoLanMediaFind.mediaQuoteSpot(look.rows, WatchOCR.Pixels(look.crop), quote: quote, fromEnd: fromEnd)
                found = media ?? XiaoLanMediaFind.quoteSpot(look.rows, quote: quote, px: WatchOCR.Pixels(look.crop))
            }
        }
        // 195 (N77): digits OCR gives no words now (a lone 「3」) found by others' bubbles read as digits
        if found == nil, let px = WatchOCR.Pixels(look.crop), let d = XiaoLanMediaFind.digitSpot(px, rows: look.rows, quote: quote) {
            DebugLog.write("watch: \(who): 「\(quote)」 in no words read; its bubble found by its digits' pixels (N77)")
            found = d
        }
        // 212 (Echo 211 11-30 09:56–09:58, WeCom: eleven messages answered in a row — every reply sent pushed the later
        // ones' lines up, the last, 「这里发的是什么」, ten replies off the window: 「not on the window; replied without a
        // quote」; the owner: 「他回我的時候沒有引用那句話」): a line of words (four or more — a short one or a kind's tag
        // has older twins up there) looked for in the chat's older lines: dragged down three times at most, ~0.4 of the
        // window each, held (no fling), the pointer seen at each drag's start; the send takes the chat to its bottom again
        // 213 (Echo 212 11-30 13:33–13:40, the owner's test again — ten 「1」…「10」 and a picture to WeCom; a Douyin share,
        // a video and 「1」…「4」 to WeChat: 212 looked up the chat only for a line of four characters or more that is no
        // kind's, so none of these was looked for — 「3」…「10」, the picture, the share and the video all answered
        // unquoted. On the iPad 212's drag found 「引用测试原句甲乙丙丁」 one drag up and quoted it): any line is looked for
        // up there the way it is on the window — its kind's place, its words, a lone digit by its pixels. Going up from
        // the chat's bottom the first one found is the newest of its like; only a kind's `fromEnd`-th (not its newest)
        // is left alone, for the ones under it may be off the window.
        let quoteHead = quote.split(separator: "\n").first.map { String($0) } ?? quote
        // 218 (Echo 217, 12-02 17:52, WeChat: a voice note's answer came after three others' — a video's, a link's and a
        // file's, each with its quote box — and a question under it; three drags, 0.35 of the screen each with the
        // keyboard up, stopped short of the note: 「the line to quote (「[语音]」) is not on the window」; the chat as it
        // stood, kept 20:17, has the note two screens up): up to six drags
        if found == nil, XiaoLanMediaFind.kind(of: quoteHead) == nil || fromEnd <= 1 {
            for drag in 1...6 {
                let ends = XiaoLanPanes.dragEnds(CGPoint(x: 0.5, y: 0.32), CGPoint(x: 0.5, y: 0.72))
                let a = XiaoLanPanes.onScreen(ends.a, in: look.rect), b = XiaoLanPanes.onScreen(ends.b, in: look.rect)
                do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: true) } catch { break }
                await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
                guard let up = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) else { break }
                look = up
                let upx = WatchOCR.Pixels(look.crop)
                media = XiaoLanMediaFind.mediaQuoteSpot(look.rows, upx, quote: quote, fromEnd: fromEnd)
                found = media ?? XiaoLanMediaFind.quoteSpot(look.rows, quote: quote, px: upx)
                if found == nil, let upx, let d = XiaoLanMediaFind.digitSpot(upx, rows: look.rows, quote: quote) { found = d }
                if found != nil {
                    DebugLog.write("watch: \(who): the line to quote (「\(quote.prefix(20))」) found \(drag) drag(s) up the chat")
                    break
                }
            }
        }
        guard var spot = found else {
            DebugLog.write("watch: \(who): the line to quote (「\(quote.prefix(20))」) is not on the window; replied without a quote")
            return false
        }
        // 198 (Echo 197 11-28 05:45: WeCom's voice note quoted by its words — the grey box of its 转文字 under the bubble,
        // whose menu has only 复制 转发 收藏 — and the reply went unquoted): words right under a voice bubble (its 「5"」
        // within 0.06 above) are that note's; the bubble itself is pressed
        if media == nil, let bubble = XiaoLanMediaFind.voiceSpots(look.rows)
            .filter({ Double($0.y) < Double(spot.y) && Double(spot.y) - Double($0.y) < 0.06 }).max(by: { $0.y < $1.y }) {
            DebugLog.write("watch: \(who): 「\(quote.prefix(12))」 is a voice note's words; its bubble pressed to quote")
            spot = bubble
        }
        // 210 (Echo 209 11-30 23:14, WeCom: the voice note's bubble found, a video came in while the reply was typed, the
        // chat moved up under it, and the press landed on the video — the reply quoted the video): the chat looked at once
        // more just before the press, the line found again there pressed where it is now
        func spotOn(_ l: PaneLook) -> CGPoint? {
            let px = WatchOCR.Pixels(l.crop)
            let m = XiaoLanMediaFind.mediaQuoteSpot(l.rows, px, quote: quote, fromEnd: fromEnd)
            guard var p = m ?? XiaoLanMediaFind.quoteSpot(l.rows, quote: quote, px: px) else { return nil }
            if m == nil, let b = XiaoLanMediaFind.voiceSpots(l.rows)
                .filter({ Double($0.y) < Double(p.y) && Double(p.y) - Double($0.y) < 0.06 }).max(by: { $0.y < $1.y }) { p = b }
            return p
        }
        if let fresh = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }), let again = spotOn(fresh) {
            if abs(Double(again.y) - Double(spot.y)) > 0.01 {
                DebugLog.write("watch: \(who): the line to quote moved (\(String(format: "%.3f → %.3f", Double(spot.y), Double(again.y)))) before the press; pressed where it is now")
            }
            (look, spot) = (fresh, again)
        }
        let s = XiaoLanPanes.onScreen(spot, in: look.rect)
        // 196 (speed; Echo 195 11-28: a third of the long presses were corrected, ~0.9 s each, the pointer seen 0.010 off
        // in height on a bubble ~0.04 tall): within 0.012 of its middle is on the bubble (a line's bubble is ≥ 0.035 tall)
        // 251 (Echo 250 12-11 07:01Z: pointer unseen during longPress to quote clicked blind onto the Dock / Echo under
        // WeChat, switching to Echo): require seen pointer before long-pressing; if unseen, reply without a quote.
        pointer.aimLoosely(0.04 * Double(look.rect.width), 0.012)
        pointer.seenOnly = true
        do { try await pointer.longPress(Double(s.x), Double(s.y), seconds: 0.8) } catch {
            DebugLog.write("watch: \(who): the long press to quote failed: \(error.localizedDescription)")
            return false
        }
        // 引用 only where its words are read: WeChat's menu has 删除 beside it, so a learned or measured place is never
        // clicked blind (it is kept, for the record and /spots)
        let pressed = await paneMenuAfterPress(look.side, look.rect, "引用", pressedY: Double(spot.y))  // 193 (N70)
        var read = pressed.flatMap { XiaoLanMediaFind.menuItem($0.rows, "引用") }
        // 208 review: 「引用」 read 「5用」 or 「51用」 (WeCom, 11-29) is the item all the same
        if read == nil, let m = pressed, let band = XiaoLanMediaFind.menuBand(m.rows),
           let loose = XiaoLanMediaFind.quoteItemLoose(m.rows, in: band) {
            DebugLog.write("watch: \(who): 「引用」 read loosely (an item ending in 用) at (\(String(format: "%.3f, %.3f", Double(loose.x), Double(loose.y))))")
            read = loose
        }
        // 195 (N70b): 「引用」 still not read, its place between the neighbours read
        if read == nil, let m = pressed, let band = XiaoLanMediaFind.menuBand(m.rows), let slot = XiaoLanMediaFind.quoteSlot(m.rows, in: band) {
            DebugLog.write("watch: \(who): 「引用」 not read; its place by its neighbours (\(String(format: "%.3f, %.3f", Double(slot.x), Double(slot.y)))) clicked (N70b)")
            read = slot
        }
        guard let menu = pressed, let item = read else {
            // 195 (N87): what the menu's rows were read as, to see why 「引用」 was not among them
            if let m = pressed, let band = XiaoLanMediaFind.menuBand(m.rows) {
                let words = m.rows.joined().filter { band.contains(Double($0.box.midY)) }
                    .map { "「\($0.text)」@" + String(format: "%.3f,%.3f", Double($0.box.midX), Double($0.box.midY)) }
                DebugLog.write("watch: \(who): the menu read as \(words.joined(separator: " ")) (N87)")
            }
            if let l = await paneLooks(side: look.side).first(where: { $0.side == look.side }) { await paneMediaCloseMenu(l) }
            DebugLog.write("watch: \(who): no 引用 after the long press; replied without a quote")
            return false
        }
        let inferred = XiaoLanMediaFind.menuItem(menu.rows, "引用") == nil
        guard await paneTap(XiaoLanPanes.onText(item, in: menu.rect), in: menu.rect, wide: 0.03, tall: 0.008) else {  // 209: aimed over the words' middle (XiaoLanPanes.textLift; 「引用」 measured 11-29: its middle took nothing, 0.009 over it took)
            await paneMediaCloseMenu(menu)
            return false
        }
        let app = XiaoLanPanes.chatApp(look.rows, crop: look.crop)
        if !inferred, let taught = XiaoLanSpots.taught(.menuQuote, found: item, from: spot) {
            XiaoLanSpots.learn(.menuQuote, app: app, width: Double(look.rect.width), at: taught)
        }
        // 196 (speed; user 11-28 「其他地方能不能提提速」; Echo 195 11-28 01:09: 1.8 s of each quoted reply went on looking
        // for its quote bar, though a 「引用」 read and clicked counts as quoted either way, and the send looks at the window
        // again anyway): only a place found by its neighbours waits for the bar
        if !inferred {
            DebugLog.write("watch: \(who): 「\(quote.prefix(20))」 quoted")
            return true
        }
        // 218: a picture's or a video's bar has no words of the quote on it (XiaoLanMediaFind.mediaQuoteBar)
        let wordless = media != nil
        func barOn(_ l: PaneLook) -> Bool {
            if XiaoLanMediaFind.quoteBar(l.rows, quote: quote) != nil { return true }
            guard wordless else { return false }
            let field = WatchOCR.Pixels(l.crop).flatMap { XiaoLanPanes.inputField($0) }.map { Double($0.y) }
            return XiaoLanMediaFind.mediaQuoteBar(l.rows, fieldY: field) != nil
        }
        let bar = await paneLook(look.side, after: now(), tries: 4, until: { barOn($0) })
        let shown = bar.map { barOn($0) } ?? false
        // 195 (N70b): the place by its neighbours clicked and no quote bar came: not taken as quoted (another item may
        // have been hit). A menu still up is closed; another titled page on the window (a 转发 or 添加至 page) is backed
        // out of once; the reply goes plain.
        if inferred, !shown {
            var after = bar
            if after == nil { after = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) }
            if let l = after {
                if XiaoLanMediaFind.menuBand(l.rows) != nil {
                    await paneMediaCloseMenu(l)
                } else if case .chat = l.view, !XiaoLanPanes.sameChat(l.view, look.view) {
                    // another titled page (not a window told nothing of: nothing clicked blind)
                    DebugLog.write("watch: \(who): another page on the window after the place by its neighbours was clicked; back once (N70b)")
                    _ = await paneBackClick(l, who)
                }
            }
            DebugLog.write("watch: \(who): 「\(quote.prefix(20))」: the place by its neighbours clicked, no quote bar seen; replied without a quote (N70b)")
            return false
        }
        DebugLog.write("watch: \(who): 「\(quote.prefix(20))」 quoted" + (shown ? "" : " (its bar not seen)"))
        return true
    }

    // MARK: test channel

    /// POST /media {"do":"read"}: one kind read on the chat open on `side`, as the watch would (watch off).
    func paneMediaTest(side: Int, kind: XiaoLanMediaFind.Kind, text: String) async -> (seen: String?, why: String?) {
        guard let l = await paneLooks(side: side).first(where: { $0.side == side }), case .chat(let t) = l.view else {
            return (nil, "那一边没有打开聊天")
        }
        let titled = WatchOCR.titled(t)
        let job = MediaJob(app: XiaoLanPanes.chatApp(l.rows, crop: l.crop), side: side, chat: titled.name, group: titled.group, sender: "",
                           kind: kind, text: text, atMe: false)
        return await paneMedia(job)
    }

    /// POST /media {"do":"quote"}: the line quoted on `side` (nothing typed or sent).
    func paneQuoteTest(side: Int, quote: String) async -> Bool {
        guard let l = await paneLooks(side: side).first(where: { $0.side == side }) else { return false }
        return await paneQuote(quote, l, "test")
    }
}
#endif

/// 208: paneMediaPage's word to paneMediaLink that WeCom's browser refused the page's jump to its app.
private let wecomJumpRefused = "企业微信不支持跳转外部应用"
