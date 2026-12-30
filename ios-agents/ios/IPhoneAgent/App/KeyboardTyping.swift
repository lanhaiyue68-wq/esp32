import Foundation
import UIKit

/// Phase B (specs/004): every reply, report and typed text goes through Lan Agent's keyboard, which puts it straight
/// into the focused field. Phase A on the phone (11-08): with the board attached, all three ways worked and the text
/// landed 0.4 s after the keyboard showed, where the paste hop took 15–40 s and often lost its way.
extension AppModel {
    /// The globe key under every keyboard on this iPhone, bottom left (logs 11-06/11-08 screenshots: 72,1218 of 592x1280).
    static let globeKey = CGPoint(x: 0.122, y: 0.952)

    /// 193 (N66, Echo 193 on the iPad 11-27 21:13: three clicks at the iPhone's (0.122, 0.952) switched nothing — the
    /// iPad's 简体拼音 has 「.?123」 at (0.042, 0.969) and the globe right of it at (0.125, 0.969), lower — and the owner
    /// switched by hand; one click there brought 小藍 at once): on an iPad the globe is one key right of 「.?123」 read at
    /// the keyboard's bottom left (OCR: 「.？123」, 「.3123」), else where it was measured; on a phone, as before.
    static let padGlobeKey = CGPoint(x: 0.125, y: 0.969)
    /// 245: `px`, the screen: the globe is the key right of the numbers key, its middle found between the grey gaps
    /// (Vision.nextKeyCentre) — 简体手写's keys are narrower than 简体拼音's (12-10 on the iPad: its globe 0.068–0.128,
    /// 拼音's 0.093–0.163; the old +0.083 from the numbers key put the click 0.015 off 手写's globe's right edge)
    static func globeSpot(_ rows: [[CandidatePicker.Piece]], pad: Bool, px: WatchOCR.Pixels? = nil) -> CGPoint {
        guard pad else { return globeKey }
        if let numbers = CandidatePicker.numbersKey(rows) {
            let y = Double(numbers.box.midY)
            if let px, let x = Vision.nextKeyCentre(px, x: Double(numbers.box.midX), y: y) { return CGPoint(x: x, y: y) }
            return CGPoint(x: Double(numbers.box.midX) + 0.083, y: y)
        }
        return padGlobeKey
    }

    /// Lan Agent's keyboard on screen for the focused field. Five globe clicks never brought it up (logs(9) 11-08);
    /// holding the globe key opens the keyboard menu (鍵盤設定…, 简体拼音, English (US), 表情符號, 繁體拼音, Lan Agent),
    /// where a click on "Lan Agent" picks it (user 11-08: a click on the globe shows no menu). Hold the globe once,
    /// then click "Lan Agent"; a menu already open is used as it is. Only while a system keyboard shows: without one, the globe's spot
    /// is the app's own control (WeChat's voice button), so nothing is tapped and the caller focuses the field first.
    func showLanAgentKeyboard(tries: Int = 3, appear: Double = 2.5) async -> Bool {
        if keyboardBridge.onScreen() { return true }
        // D84, y5 on 138 (item 43): iOS held Lan Agent for 5–8 s at a time (y6: 63 times in 43 minutes, thermal serious),
        // so Lan Agent's keyboard, on screen, got no answer and said "連不上 Lan Agent"; it was not taken for a keyboard,
        // the text went in as pinyin (猫 came out 毛), and Codex read "連不上" and gave the item up. Our keyboard on
        // screen gets 8 s to ask again before anything else is tried.
        if let frame = await freshFrame(),
           CandidatePicker.ourKeyboardShown(rows: await CandidatePicker.rowsOffMain(in: frame, top: 0.55, bottom: 1)) {
            if await lanAgentKeyboardUp(within: 8) {
                DebugLog.write("keyboard: Lan Agent's keyboard was on screen and asked again")
                return true
            }
            DebugLog.write("keyboard: Lan Agent's keyboard is on screen and did not ask for 8 s")
        }
        // Live test 11-08: Search's keyboard came up after the opener's 0.8 s, "no keyboard on screen" was decided at
        // once, and "open 时钟" failed with 時鐘 ready to type. A keyboard (or its menu) gets `appear` s to show.
        let deadline = now() + appear
        while now() < deadline {
            if keyboardBridge.onScreen() { return true }
            if let frame = await freshFrame() {
                let rows = await CandidatePicker.rowsOffMain(in: frame, top: 0.3, bottom: 1)
                if CandidatePicker.keyboardUp(in: frame) || CandidatePicker.keyboardMenuOpen(rows: rows)
                    || XiaoLanPanes.keyboardTop(rows) != nil { break }
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        for attempt in 1...tries {
            guard let frame = await freshFrame() else { return keyboardBridge.onScreen() }
            let rows = await CandidatePicker.rowsOffMain(in: frame, top: 0.3, bottom: 1)
            if CandidatePicker.keyboardMenuOpen(rows: rows) {
                if await useKeyboardMenu(rows, attempt) { return true }
                if await ourKeyboardShownNow() { return await lanAgentKeyboardUp(within: 6) }
                continue  // 233: the pick did not take; the menu again
            }
            // 187 (B35, Echo 186, 11-26: the iPad's 简体拼音 — keys read "1 q", a ".?123" key, a row of candidates over
            // it — was on screen and "no keyboard on screen to switch from" three times): its keys as the chat windows tell
            // them (one Latin letter with the digit over it, or a row of digits) count too.
            guard CandidatePicker.keyboardUp(in: frame) || XiaoLanPanes.keyboardTop(rows) != nil else {
                if keyboardBridge.onScreen() { return true }
                DebugLog.write("keyboard: no keyboard on screen to switch from")
                return false
            }
            if await dockInTheWay() { return false }  // 189 (N14)
            let globe = Self.globeSpot(rows, pad: CommandChannel.onPad(), px: WatchOCR.Pixels(frame))  // 193 (N66); 245
            // 184 (Echo 183, 11-26, iPad: from 简体拼音 one click on the globe went straight to 小藍, twice; held, the
            // globe's menu was missed once and its 小藍 row clicked at an estimate the next time): on an iPad the globe is
            // clicked first, up to three times round the keyboards, 小藍 looked for after each; the menu after that.
            if attempt == 1, CommandChannel.onPad() {
                for click in 1...3 {
                    do { try await pointer.tap(globe.x, globe.y) } catch { break }
                    if await lanAgentKeyboardUp(within: 1.2) {
                        DebugLog.write("keyboard: Lan Agent's keyboard on screen after \(click) globe click(s)")
                        return true
                    }
                    // 277 (小藍 276, 12-30 14:10: the first order in 9 h; three globe clicks, 1.2 s each, brought nothing that
                    // answered, and the message was given up): 小藍's keyboard on screen and not asking yet is waited for —
                    // the next click on its globe would put it away
                    if await ourKeyboardShownNow() {
                        if await lanAgentKeyboardUp(within: 6) {
                            DebugLog.write("keyboard: Lan Agent's keyboard on screen after \(click) globe click(s), slow to ask")
                            return true
                        }
                        break
                    }
                }
                DebugLog.write("keyboard: three globe clicks did not bring Lan Agent's keyboard; its menu next")
                continue
            }
            do { try await pointer.longPress(globe.x, globe.y) } catch { return false }
            if await lanAgentKeyboardUp(within: 0.4) {
                DebugLog.write("keyboard: Lan Agent's keyboard on screen after holding the globe key (try \(attempt))")
                return true
            }
            guard let after = await freshFrame() else { continue }
            let menu = await CandidatePicker.rowsOffMain(in: after, top: 0.3, bottom: 1)
            if CandidatePicker.keyboardMenuOpen(rows: menu) {
                if await useKeyboardMenu(menu, attempt) { return true }
                // 233 (大藍 12-06 03:45, the first type after installing 233: Pilot picked in the menu, the keyboard stayed
                // 简体拼音 and the run gave up; picked again by hand at 03:47 it came up in 3.6 s): ours on screen (a slow
                // first start) is waited for; else the menu again, up to `tries`
                if await ourKeyboardShownNow() { return await lanAgentKeyboardUp(within: 6) }
                DebugLog.write("keyboard: the pick did not take (try \(attempt)); the menu again")
                continue
            }
            DebugLog.write("keyboard: no keyboard menu after holding the globe key (try \(attempt))")  // next try: in place
        }
        DebugLog.write("keyboard: Lan Agent's keyboard did not come up after \(tries) tries (is it added in Settings › Keyboards?)")
        return false
    }

    /// 189 (N14, Echo 188 night, 11-27: after a trip to Safari the Dock stayed up at the screen's bottom, and the globe key
    /// was clicked at its estimate (0.122, 0.952) three times, in the Dock's row; the keyboard over it took the clicks, but
    /// an icon there would have opened another app over the windows): the Dock's icons in view (not under a keyboard),
    /// the pointer goes up out of its way first (no click); the Dock still in view, the globe key is not clicked.
    private func dockInTheWay() async -> Bool {
        guard CommandChannel.onPad(), let frame = await freshFrame(), let px = WatchOCR.Pixels(frame) else { return false }
        let icons = XiaoLanRecall.dockIcons(px)
        guard icons.wechat != nil || icons.wework != nil else { return false }
        DebugLog.write("keyboard: the Dock is up at the screen's bottom; the pointer up out of its way before the globe key")
        // 202 (user 11-28: 「你為什麼每一次點過企業微信過後，就立馬上去到那兩個框中間，就相當於屏幕中間的位置」): (0.5, 0.45)
        // is the gap between the two windows, their edges (where a window is dragged and sized): the pointer waits
        // inside WeCom's window instead, over its list, no click
        try? await pointer.point(0.75, 0.45, aim: false, rehome: false)
        try? await Task.sleep(nanoseconds: 800_000_000)
        guard let again = await freshFrame(), let px2 = WatchOCR.Pixels(again) else { return true }
        let still = XiaoLanRecall.dockIcons(px2)
        guard still.wechat != nil || still.wework != nil else { return false }
        DebugLog.write("keyboard: the Dock is still up; the globe key not clicked at its estimate")
        return true
    }

    /// The keyboard menu is open: click "Lan Agent" in it. Without that row (not added, or not read), close the menu
    /// with the globe key once and let the caller fall back, never toggling it open and shut.
    /// D180, n15 over the cloud 11-20 (148): twice the menu was taken for open with no Lan Agent row (thermal serious, the
    /// frames 4 s old, the main thread held 4-5 s), closed at once, and the globe's click went on to the next keyboard:
    /// "shouerlvyou" went in as letters, and the search never ran. Lan Agent was picked from the same menu minutes
    /// before and after. A menu without the row is looked at once more, on a fresh frame, before it is closed.
    private func useKeyboardMenu(_ rows: [[CandidatePicker.Piece]], _ attempt: Int) async -> Bool {
        var found = CandidatePicker.keyboardMenuEntry(rows: rows)
        if found == nil {
            try? await Task.sleep(nanoseconds: 800_000_000)
            if let again = await freshFrame() {
                found = CandidatePicker.keyboardMenuEntry(rows: await CandidatePicker.rowsOffMain(in: again, top: 0.3, bottom: 1))
                if found != nil { DebugLog.write("keyboard: the Lan Agent row showed on a second look (try \(attempt))") }
            }
        }
        guard let entry = found else {
            // 183: what the menu read, for the next miss (11-26 the iPad's 小藍 — Echo row was not matched).
            let read = rows.map { $0.map(\.text).joined() }.filter { !$0.isEmpty }.suffix(12).joined(separator: " | ")
            DebugLog.write("keyboard: the keyboard menu has no Lan Agent row (try \(attempt)); closing it; read: \(read)")
            let globe = Self.globeSpot(rows, pad: CommandChannel.onPad())  // 193 (N66)
            try? await pointer.tap(globe.x, globe.y)
            return false
        }
        do { try await pointer.tap(entry.x, entry.y) } catch { return false }
        let up = await lanAgentKeyboardUp(within: 4)  // first start of the keyboard: up only after ~2-10 s (logs(11))
        DebugLog.write("keyboard: picked Lan Agent in the keyboard menu (try \(attempt)): \(up ? "on screen" : "not reported")")
        return up
    }

    /// 233: Lan Agent's keyboard drawn at the bottom (whether or not it has asked for its words yet).
    private func ourKeyboardShownNow() async -> Bool {
        guard let frame = await freshFrame() else { return false }
        return CandidatePicker.ourKeyboardShown(rows: await CandidatePicker.rowsOffMain(in: frame, top: 0.55, bottom: 1))
    }

    private func lanAgentKeyboardUp(within seconds: Double) async -> Bool {
        let deadline = now() + seconds
        while now() < deadline {
            if keyboardBridge.onScreen() { return true }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return keyboardBridge.onScreen()
    }

    /// `text` into the focused field by Lan Agent's keyboard; false when the keyboard could not be shown or did not
    /// confirm, and the caller falls back to the old ways (pinyin, paste).
    func typeWithLanAgentKeyboard(_ text: String, enter: Bool = false, clear: Bool = false) async -> Bool {
        guard await showLanAgentKeyboard() else { return false }
        let ok = await keyboardBridge.type(text, enter: enter, within: 4, clear: clear)  // 232: clear
        DebugLog.write("keyboard: \(text.count) character(s) \(ok ? "typed" : "not confirmed")")
        // The field takes the text a moment after the keyboard reports it: the board's Return 0.16 s later did not
        // send (logs(11) 11-08); the same Return 9 s later did.
        if ok { try? await Task.sleep(nanoseconds: 600_000_000) }
        return ok
    }

    /// A frame captured after this moment (the screen as it is now).
    func freshFrame() async -> Data? {
        let since = now()
        try? await Task.sleep(nanoseconds: 250_000_000)
        await feed.afterAction(since: since)
        return feed.frame
    }
}
