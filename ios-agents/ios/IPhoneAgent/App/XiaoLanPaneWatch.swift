#if XIAOLAN
import UIKit

/// 261: what became of an album copy's removal (XiaoLanMedia.cleanTemporaryPhoto); nil while iOS still asks.
@MainActor final class AlbumRemoval { var done: Bool? }

/// 172: 小藍's watch on an iPad: WeChat and WeCom side by side, both looked at on every pass (XiaoLanPanes), no model,
/// as 智微兔 and 智企微行 work (docs/xiaolan-engine-logic.md): a red mark on a chat list opens that chat; its new messages
/// are read on the device and reported to that app's server (type 101 and the QA callback); the server's replies and
/// orders come back as commands and are typed in that app's window; then back to the list.
struct PaneWatchState {
        /// 277: the last send picked its 「@」 from the group's own list.
        var mentioned = false
    var groupRoutes: [GroupRoute] = []
    /// Which app each side holds (0 left, 1 right, 2 the whole screen), from its tab bar when last on a list.
    var apps: [Int: XiaoLanOrders.App] = [:]
    /// 213: which app each side held when both windows were last told by their own signs — kept between watches
    /// (`XiaoLanPanes.savedSides`), read on the first telling; nil: not read yet.
    var hint: [Int: XiaoLanOrders.App]?
    /// What was read last in each chat ("wechat|测试群"), for what is new.
    var history: [String: [WatchReport.Line]] = [:]
    /// Since when each side has been in a chat with nothing new (back to the list after a while).
    var quietSince: [Int: Double] = [:]
    /// 218: when each chat (app|name) was last read, and when it was last looked up for lines pushed off its window.
    var readAt: [String: Double] = [:]
    /// 251: chats confirmed to be group chats when opened (used to batch quiet learning in non-chime-in groups).
    var knownGroups: Set<String> = []
    var quietGroupWaitSaid: Set<String> = []
    var backfilledAt: [String: [Double]] = [:]
    var frontSince: Double?, lastHop = -Double.infinity, hopped = false
    /// 192 (B26): one window theirs, the other neither theirs nor Echo's: logged once while it lasts.
    var oddSideLogged = false
    /// 180: what each side showed that is no chat of WeChat or WeCom (logged once, left alone).
    var notChat: [Int: String] = [:]
    /// 181: what 小藍 sent lately, to know the owner's other account when its line shows up on the other side.
    var sent: [XiaoLanSelf.Sent] = []
    /// 181: the windows whose app could not be told, logged once each.
    var untold: Set<String> = []
    /// 198 (B2): each chat's window width (a fraction of the screen) at its last read.
    var readWidth: [String: Double] = [:]
    /// 198: whether paneSend's last message went as a quote (204 says so when its original line was not found).
    var lastQuoted = false
    /// 253 (Plan B): true when quoting was intentionally skipped because the target message was already the bottom-most bubble.
    var lastQuoteSkipped = false
    /// 198: since when one app alone has been in view while both are watched (paneNoAppsCheck brings the other back).
    var oneAppSince: Double?
    /// 218: the owner was told that WeChat's window is too wide to be read (once a watch).
    var tooWideSaid = false
    /// 218: when Echo's Dock icon was last looked for; the sharing's own tries to come back.
    var echoDockLookedAt = 0.0
    var echoDockSeenAt = -Double.infinity
    var reshareTries = 0
    var reshareAt = 0.0
    /// 225: the system stopped the sharing (not the owner by Echo's own button): Echo shares again, all three tries
    var reshareWanted = false
    /// 218: each side's view at the last pass and when it was looked at; since when a hand is taken to work the iPad,
    /// and since when the screen has been still meanwhile (its picture's signature then).
    var viewKeys: [Int: String] = [:]
    var viewKeysAt = 0.0
    var wasActive = false
    var handSince: Double?
    var handStillSince = 0.0
    var handSig: [UInt8] = []
    /// 218: since when each side has shown a call coming in (said once a call).
    var callSince: [Int: Double] = [:]
    /// 198: when each side's list was pulled down for an unread its title showed and no row did (panePullList).
    var pulled: [Int: [Double]] = [:]
    /// 186: when a system keyboard over a side's chat was last switched to 小藍 to be put down.
    var keyboardDown: [Int: Double] = [:]
    /// 198 (B12): when 小藍's own keyboard over a side's chat was last put down (once in 5 s).
    var ourKeyboardDown: [Int: Double] = [:]
    var loggedOut: [String: Double] = [:]  // 199: an app on its QR code page (app → since)
    /// 183: the chats whose history came from an earlier launch (PaneHistory), not read since.
    var loaded: Set<String> = []
    /// 192 (user 11-27: 「過一段時間我會問你，你也能知道」): what was seen in each chat's media ("app|chat"), by its key.
    var mediaSeen: [String: [(key: String, seen: String)]] = [:]
    /// 183: every line's words read in each chat since the launch (XiaoLanSelf.plain), for a screen that does not go on
    /// from the history (scrolled up).
    var seen: [String: Set<String>] = [:]
    /// 183: since when no window of WeChat or WeCom has been on the screen, and whether the owner was told.
    var noAppsSince: Double?, noAppsTold = false
    /// 184 (C15b): how often 小藍 tried to bring the two windows back itself since they went, and when last.
    var recallTries = 0, lastRecall = -Double.infinity
    /// 287: when Echo's own notice last asked for Echo to be brought to the front (paneAskFront).
    var askedFrontAt = -Double.infinity
    /// 184 (C13): when a red mark's row was clicked on each side and the chat was not seen open then.
    var markTapped: [Int: Double] = [:]
    /// 185 (B17): the 取消 of a search page clicked in vain on each side in a row, and until when it is left alone.
    var cancelFails: [Int: Int] = [:], cancelPause: [Int: Double] = [:]
    /// 184: the windows left on a news or team account's page (its back missed): back again on the next look.
    var systemOpen: Set<Int> = []
    /// 238: when each news, team or service account was last opened for its mark (「app|name」), and those said left.
    var systemOpenedAt: [String: Double] = [:]
    var systemLeftSaid: Set<String> = []
    /// 240 (XiaoLanPanes.BareMark): the rows ("wechat|name") whose chat was opened by a bare mark, and those said to
    /// be left with a mark that stayed.
    var bareMarks: [String: XiaoLanPanes.BareMark] = [:]
    var bareMarkSaid: Set<String> = []
    var deskCleared: [String: (preview: String?, at: Double)] = [:]  // 266: marks taken off chats the desktop has read
    var deskOpen: [Int: Double] = [:]  // 266: since when a chat has been left open while the desktop reads
    /// 238: the title's unread number of each side when only such accounts' marks were left in view.
    var systemLeftTitle: [Int: Int] = [:]
    /// 204: since when each side has shown a page with no title (no list, chat or search), and its backs tried for it.
    var titleless: [Int: Double] = [:], titlelessBacks: [Int: (n: Int, at: Double)] = [:]
    /// 213: when each side's first tab was last clicked to bring it back from another tab of its bar.
    var tabBack: [Int: Double] = [:]
    /// 188: voice notes, videos, pictures, files and links read and not reported yet: opened, looked at and reported
    /// right after the read (XiaoLanMediaRead), the other window waiting meanwhile.
    var media: [MediaJob] = []
    /// 277: words of a private chat that came with something to open and look at: reported right after it (paneMediaJobs).
    var heldWords: [(app: XiaoLanOrders.App, chat: String, messages: [ReadMessage])] = []
    var mediaFound: [String: (theirs: Int?, at: Double)] = [:]  // 245: theirs under my newest line when a chat's media were found
    /// 188 (user 11-27): what WeCom's window shows this pass (its marked chats, the chat it has open), and when WeChat
    /// first saw each WeCom group's mark: WeChat leaves such a mark to WeCom first.
    var weworkMarked: Set<String> = [], weworkOpen: String?
    /// 250: chats actually seen on the right-side WeCom pane (list rows or open chat); WeChat only defers a WeCom-logo
    /// group to WeCom when it is shared with the right pane (otherwise WeChat handles & reports it normally).
    var weworkSeenChats: Set<String> = []
    var weworkNotOnRight: Set<String> = []
    var weworkProbeSince: [String: Double] = [:]
    var leftToWeCom: [String: Double] = [:]
    var weComClearedAt: [String: Double] = [:]  // 245: when WeChat last opened a WeCom group to clear its mark

    @MainActor func isSharedWeComGroup(_ name: String) -> Bool {
        XiaoLanPanes.isSharedWeComGroup(name, weworkSeen: weworkSeenChats, historyKeys: Array(history.keys))
    }
    /// 188 (user 11-27: 「先收到的消息先回」): when each chat's red mark was first seen ("wechat|测试群"), so the one that
    /// came first is opened first, whichever window it is in; looked at during the waits for a reply too.
    var markSeen: [String: Double] = [:]
    var lastMarkNote = -Double.infinity
    /// 188 (大藍's joinVoiceText): per chat, the words its voice notes were turned into here: their lines are no news.
    var echoes: [String: [String]] = [:]
    /// 188 (大藍's missedLine): when each chat was left for the list, and the list preview already opened again for.
    var leftAt: [String: Double] = [:]
    /// 215: every reading of the list line opened again for since something new was last read there (the latest alone
    /// did not end it when two readings took turns).
    var missedOpened: [String: [String]] = [:]
    /// 236: when a sheet's ⤢ was last clicked on each side (once in 20 s: one that did nothing ends at the ✕).
    var sheetOpened: [Int: Double] = [:]
    /// 189 (N16): texts typed by 小藍 so far (an order failed with this unchanged typed nothing), and the orders
    /// already sent once more.
    var typed = 0
    /// 242: the texts 小藍 typed itself lately, and the chats it did something else in (XiaoLanSelf.handTyped).
    var typedTexts: [XiaoLanSelf.Sent] = []
    var otherOrders: [XiaoLanSelf.Sent] = []
    var retried: [String: Int] = [:]  // 189 (N33): how often each order went again
    /// 189 (speed): where the input field is in the window whose line waits for its QA reply (the pointer goes there
    /// meanwhile, no click).
    var replyField: (side: Int, at: CGPoint)?
    var replyPrivate: (app: XiaoLanOrders.App, chat: String)?  // 245: the private chat whose reply is coming
    var prepared: (app: XiaoLanOrders.App, chat: String, side: Int, at: Double)?  // 245: its field clicked meanwhile
    /// 189 (speed): the window as it showed my line just sent, while the next order is for the same chat (no new look).
    var lastShown: (app: XiaoLanOrders.App, chat: String, look: AppModel.PaneLook, at: Double)?
    /// 189 (N20): the title of the chat each side was last read in with no banner over its top.
    var openChat: [Int: String] = [:]
    /// 189 (N22): the words of lines reported as someone else's (XiaoLanSelf.plain), and when.
    var reportedLines: [String: Double] = [:]
    /// 193 (N65): the screen sharing's stream started again once for a silence (a second silence stops the watch).
    var shareRestarted = false
    /// 189 (N32): per chat, the links opened lately (XiaoLanMediaFind.linkKey), and when.
    var linksSeen: [String: [(key: String, at: Double)]] = [:]
}

@MainActor private var paneHeldTurn = 0
/// 188: each window's last full read and its grey grid, for a window unchanged since then (paneLooks(reuse:)).
@MainActor private var paneLookCache: [Int: (sig: [UInt8], look: AppModel.PaneLook, at: Double)] = [:]
/// 241: the window last said to lie under the other's shadow (its word in the log once a change).
@MainActor private var paneShadowSaid: Int?
/// 265: the title last read by its band alone (CandidatePicker.titleBand), its word in the log once a title.
@MainActor private var paneTitleBandSaid: String?
/// 287: when a back arrow last left the two windows out of view; they are looked for at once then, not after 30 s.
@MainActor private var paneWindowsGoneAt = -Double.infinity

extension AppModel {
    /// A window seen once: where it is, its picture and words, what it shows.
    struct PaneLook { var side: Int; var rect: CGRect; var crop: Data; var rows: [[CandidatePicker.Piece]]; var view: XiaoLanPanes.View }

    func paneWatchLoop() async {
        OrderDownload.sweep(in: XiaoLanMedia.folder)
        var state = PaneWatchState()
        WatchOCR.bannerClock = { Date().timeIntervalSince1970 }  // 243 (WatchOCR.stuckBanner)
        // 219 (218 on the iPad, 12-03 07:23: 「開始守候」 pressed on Echo's own page taken for 「a hand on the iPad」, the
        // watch paused 30 s at its start): Echo in front when the watch starts is where it was started, no hand
        state.wasActive = UIApplication.shared.applicationState == .active
        state.history = PaneHistory.load()  // 183: what was read before a restart is not new again
        // 218: stopped less than five minutes ago, the watch goes on from the lines last read (PaneHistory.goesOn)
        let lately = PaneHistory.goesOn(aliveAt: PaneHistory.aliveAt)
        state.loaded = lately ? [] : Set(state.history.keys)
        if lately { DebugLog.write("watch: running again within five minutes of its last pass; an open chat is read on from its last line read, not kept as read") }
        var waitingLogged = false
        var shareGoneSince: Double?, shareGoneTold = false  // 195 (N79)
        DebugLog.write("watch: 小藍 side by side: WeChat and WeCom both watched, either side, no model")
        OrderLedger.evidence = { [weak self] in self?.feed.frame }  // 199: the screen kept with an order that did not go
        // 195 (N79b): the watch's own notices (the sharing gone, a reply not sent) need iOS's leave; asked once if never
        Task { @MainActor [weak self] in
            guard let self else { return }
            let allowed = await self.notifier.ensurePermission()
            DebugLog.write("watch: notifications \(allowed)" + (allowed == "allowed" ? "" : ": the owner will not see the watch's notices"))
        }
        // 214 (Echo 213 on the iPad, 12-01 00:05: installed over 212, iOS asked for the photo library again at the
        // first picture's order — no one by the iPad, the watch stood still under the question for five minutes, both
        // apps unread, the order timed out): never answered and Echo in front, it is asked now, when the one who started
        // the watch is there, and nothing is clicked until it is answered (a click under it could answer it).
        if XiaoLanMedia.photosNeverAsked, UIApplication.shared.applicationState == .active {
            DebugLog.write("watch: iOS asks for the photo library first; the watch goes on when it is answered")
            let photos = await XiaoLanMedia.photosAllowed()
            DebugLog.write("watch: adding to the photo library " + (photos ? "allowed" : "NOT allowed: a picture's or a video's order will fail (设置 › 小藍 › 照片)"))
        }
        while watching && !Task.isCancelled {
            // 199 (the kernel's 「设备占用 排队等候」「令牌持锁」; Echo 198 11-28 17:58: a tap by hand on the list as the watch
            // opened the same row — its own click then landed in the opened chat, on a picture): while a hand drives the
            // iPad through the test channel, the watch and its orders wait (parked here, between steps)
            if DeviceLock.heldByHand {
                DeviceLock.parked = true
                watchStatus = "有人在手动操作，守候先让开…"
                try? await Task.sleep(nanoseconds: 300_000_000)
                continue
            }
            DeviceLock.parked = false
            // 218 (user 12-02 22:10): a hand on the iPad — nothing read, clicked or sent — till the screen has been still for
            // the seconds set (守候設定)
            // 224 (Echo 223 on the iPad, 12-04 00:32Z: a hand seen as the owner went back to Echo, then the sharing stopped;
            // with no picture the stillness was never judged, the pause never ended, and the sharing's own steps further
            // down — the owner told at 20 s, Echo sharing again at 75 s — never ran: 3 minutes, not a line in the log): with
            // no picture the pause waits for nothing here — no order, no reply, no click: the sharing's steps below run
            let handNoPicture = state.handSince != nil && !XiaoLanPanes.handPauseJudged(picture: feed.watchable)
            if state.handSince != nil, !handNoPicture {
                if paneHandStillLong(&state) {
                    DebugLog.write("watch: the screen still for \(WatchSettings.handPause) s; the watch goes on")
                    state.handSince = nil
                    state.viewKeys = [:]
                } else {
                    watchStatus = "有人在手动操作，守候先暂停；画面停 \(WatchSettings.handPause) 秒没动就接着守"
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    continue
                }
            }
            if !handNoPicture, let order = paneNextOrder() {  // 188: in the order the messages came, both apps together
                // 251 (Echo 250 12-11 07:02Z: when Echo came in front while a reply order was queued, 4 retries burned 75 s
                // before the loop reached paneLeaveEcho): bring WeChat/WeCom back first if Echo is covering them.
                if UIApplication.shared.applicationState == .active, board.connected, feed.watchable,
                   !(await paneLeaveEcho(&state)) {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    continue
                }
                await paneOrder(order, &state)
                continue
            }
            // 187 (user 11-27: "各位先收到一個消息…點進去了，正在要回呢，然後啟微又收到了一個消息。那這個時候呢先把各位的
            // 回了，然後再去點啟微的…反過來也是一樣的"): while a line just read waits for its QA reply (15 s at most), nothing
            // else is looked at; its chat stays open and the reply, an order, goes in first.
            if !handNoPicture, repliesComing {
                // 189 (speed; user 11-27 「還有辦法壓縮時間嗎」): while the server thinks, the pointer goes to the field the
                // reply is typed in (no click): the send's own move is then a few units, ~1 s off each reply
                if let f = state.replyField {
                    state.replyField = nil
                    if let p = state.replyPrivate {  // 245
                        state.replyPrivate = nil
                        if await panePrepareField(p.app, p.chat, side: f.side, &state) { continue }
                    }
                    do {
                        try await pointer.point(Double(f.at.x), Double(f.at.y), aim: false, rehome: false)
                        DebugLog.write(String(format: "watch: a reply on its way; the pointer at the field (%.3f, %.3f) meanwhile", f.at.x, f.at.y))
                    } catch {
                        DebugLog.write("watch: the pointer not moved to the field: \(error.localizedDescription)")
                    }
                    continue
                }
                // 188: the marks that come meanwhile are noted (not opened), so they go in the order they came
                if now() - state.lastMarkNote > 1.0, board.connected, feed.watchable {
                    state.lastMarkNote = now()
                    let seen = await paneLooks(reuse: true)  // an order coming meanwhile waits for no reading
                    paneNoteMarks(seen, &state)
                }
                try? await Task.sleep(nanoseconds: 200_000_000)
                continue
            }
            // 245: a field made ready for a reply that did not come (the server answered nothing): 小藍's keyboard down
            if let p = state.prepared {
                state.prepared = nil
                if keyboardBridge.onScreen() {
                    DebugLog.write("watch: \(p.app.rawValue): \(p.chat): no reply came for the field made ready; 小藍's keyboard put down")
                    _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
                    _ = await smallKeyboard(up: false, within: 1.0)
                }
            }
            guard board.connected, feed.watchable else {
                watchStatus = String(localized: "Waiting for the board and Screen Mirroring…")
                if !waitingLogged { waitingLogged = true; DebugLog.write("watch: waiting for the board and screen sharing") }
                // 195 (N79, Echo 194 11-28 00:43: sharing stopped by hand, the watch waited — no blind clicks — but only
                // Echo's own screen said so): the sharing gone over 20 s, the owner is told once; back, the watch goes on
                if board.connected, !feed.watchable {
                    let since = shareGoneSince ?? now()
                    shareGoneSince = since
                    // 218 (user 12-02: 「屏幕共享斷了，能不能讓它自動開？…誰也不能說天天在這守著」): stopped by the system
                    // (a video call coming in), shared again by Echo itself — a call let ring out first (75 s), three
                    // tries a minute apart
                    // 225 (224 on the iPad 12-04 02:47Z: one try, then none for minutes — the try's own sheet took the
                    // stopped stream with it, so 「resharable」 was false after): the system's stop kept for all three
                    if feed.resharable { state.reshareWanted = true }
                    if state.reshareWanted, now() - since >= 75, state.reshareTries < 3, now() - state.reshareAt >= 60 {
                        state.reshareTries += 1
                        state.reshareAt = now()
                        // the Dock in view within ten minutes before the sharing went: Echo's icon is still where it was seen
                        if await paneReshare(attempt: state.reshareTries, dockSeen: now() - state.echoDockSeenAt < 600) { continue }
                    } else if state.reshareWanted, state.reshareTries >= 3, now() - state.reshareAt >= 600 {
                        // 287: three tries and no more left it so till a hand came. Every ten minutes on: Echo's notice, the
                        // iPad's rule brings Echo to the front, and there it shares with every click seen (paneShareSeen)
                        state.reshareTries += 1
                        state.reshareAt = now()
                        state.askedFrontAt = now()
                        notifier.post(.mirroring, title: "小蓝的屏幕共享停了",
                                      body: "请回到 Echo 重新共享整个屏幕，守候会自己接着做。", run: "xiaolan-watch")
                        for _ in 0..<40 where UIApplication.shared.applicationState != .active { try? await Task.sleep(nanoseconds: 200_000_000) }
                        if await paneShareSeen("no screen sharing", attempt: state.reshareTries) { continue }
                    }
                    if !shareGoneTold, XiaoLanPanes.shareGoneSay(now() - since) {
                        shareGoneTold = true
                        state.askedFrontAt = now()  // 287: the iPad's rule opens Echo at this notice; no hand
                        DebugLog.write("watch: no screen sharing for 20 s; the owner told (N79)")
                        notifier.post(.mirroring, title: "小蓝的屏幕共享停了",
                                      body: "请回到 Echo 重新共享整个屏幕，守候会自己接着做。", run: "xiaolan-watch")
                    }
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                continue
            }
            state.reshareTries = 0  // 218
            state.reshareWanted = false  // 225
            if now() - state.echoDockLookedAt > 60, let f = feed.frame, let px = WatchOCR.Pixels(f) {  // 218
                state.echoDockLookedAt = now()
                if let at = XiaoLanRecall.echoIcon(px) { XiaoLanRecall.echoDockAt = at; state.echoDockSeenAt = now() }
            }
            if shareGoneTold { DebugLog.write("watch: screen sharing back; the watch goes on (N79)") }
            let shareWasGone = shareGoneSince != nil
            (shareGoneSince, shareGoneTold) = (nil, false)
            if shareWasGone { await paneShareBackOpen(&state) }
            waitingLogged = false
            if await paneShareLost(&state) { break }  // 193 (N65)
            // 218: Echo's own page brought to the front by no doing of its own (a hand, a notice tapped) is a hand
            let active = UIApplication.shared.applicationState == .active
            if active, !state.wasActive, WatchSettings.handPause > 0, now() - CommandChannel.lastActedAt > 3,
               now() - state.askedFrontAt > XiaoLanPanes.noticeOpensWithin {  // 287: its own notice opened it
                state.wasActive = true
                paneHandSeen("Echo's own page came to the front with no click of Echo's", &state)
                continue
            }
            state.wasActive = active
            if UIApplication.shared.applicationState == .active {
                // 183: on the iPad Echo shows beside or behind the two windows; with both in view the watch goes on.
                guard await paneLeaveEcho(&state) else {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    continue
                }
            } else {
                state.frontSince = nil
            }
            watchStatus = "正在同时守候微信和企业微信…"
            // 183 (Echo 182 overnight, 11-26: "【小益心山』104上1VULO" read off a window still scrolling): read at rest.
            await feed.settled(quiet: 0.2, least: 0, most: 0.8)
            let looks = await paneLooks(reuse: true)  // 188: a window unchanged since the last pass is not read again
            if paneNoteHand(looks, &state) { continue }  // 218
            paneTell(looks, &state)
            paneNoteWeCom(looks, &state)  // 188
            PaneHistory.beat()  // 218
            paneNoteMarks(looks, &state)  // 188
            await paneNoAppsCheck(looks, &state)
            paneNoteLoggedOut(looks, &state)  // 199
            for look in paneByTurn(looks, state) {
                guard watching, !Task.isCancelled else { break }
                if let app = state.apps[look.side], state.loggedOut[app.rawValue] != nil { continue }  // 199: nothing clicked on a QR page
                if let app = state.apps[look.side], WatchSettings.leftAlone(app) { continue }  // 200: WeChat's window left alone; 218: WeCom's too when only WeChat is watched
                // 218 (the owner's rule: a call is not answered, not refused, not asked about — left till it ends): a call
                // coming in on this window; nothing on it is read or clicked while it shows
                if XiaoLanPanes.incomingCall(look.rows) {
                    if state.callSince[look.side] == nil {
                        state.callSince[look.side] = now()
                        DebugLog.write("watch: a call is coming in on side \(look.side); its window is left alone till the call ends")
                    }
                    watchStatus = "有来电，小蓝不接也不挂，等它结束"
                    continue
                }
                if let since = state.callSince.removeValue(forKey: look.side) {
                    DebugLog.write(String(format: "watch: the call on side %ld is over after %.0f s; its window is watched again", look.side, now() - since))
                }
                // 218: WeChat across the whole screen is not read or clicked by this build (XiaoLanPanes.tooWide); said once
                if XiaoLanPanes.tooWide(look.rect, app: state.apps[look.side]) {
                    watchStatus = "微信现在占了整个屏幕宽：这一版只会操作半屏的微信，请把微信窗口缩成半屏"
                    if !state.tooWideSaid {
                        state.tooWideSaid = true
                        DebugLog.write(String(format: "watch: WeChat's window is %.2f of the screen wide; not read or clicked (read in half a screen only); the owner told", Double(look.rect.width)))
                        notifier.post(.failed, title: "小蓝看不了全屏的微信",
                                      body: "微信现在占了整个屏幕宽，这一版只会操作半屏的微信。请把微信窗口缩成半屏（另一半放企业微信或别的 App）。", run: "xiaolan-watch")
                    }
                    continue
                }
                // 183 (Echo 182 overnight, 11-26: an order waited 13–25 s for the other window's back to its list): an
                // order first; the rest of the pass waits.
                if ordersWaiting || repliesComing { break }  // 187: a reply on its way goes before the other window
                await paneHandle(look, &state)
            }
            // 198 (user 11-28): a friend request accepted when its app's switch is on and its time has come
            if watching, !ordersWaiting, !repliesComing { await paneAutoAccept(looks, &state) }
            // 182 (user 11-26: "速度太慢了…跟安卓機比差遠了"): a shorter rest between passes (was 0.7 s).
            try? await Task.sleep(nanoseconds: 350_000_000)
        }
    }

    /// Echo itself in front while watching (11-25: iOS asked about the local network as the watch started; or the
    /// owner looks at Echo): back to WeChat by its URL, at once the first time, then after 8 s in front.
    /// Returns true when both apps' windows are in view anyway (the watch goes on).
    /// 183 (Echo 182, 11-26: after iOS asked about the local network Echo stayed full screen behind WeChat's window,
    /// "WeChat opened by its URL: no" every 5 s for minutes: in iPadOS's windows Echo showing at all is .active, so
    /// the wait for .background never ended, and WeCom stayed behind Echo): the apps not in view are opened by their
    /// URLs (WeCom first, then WeChat), no wait for Echo to leave.
    private func paneLeaveEcho(_ state: inout PaneWatchState) async -> Bool {
        let looks = await paneLooks()
        let told = Set(looks.compactMap { XiaoLanPanes.toldApp($0.rows, crop: $0.crop) })
        if told.contains(.wechat) && told.contains(.wework) { state.frontSince = nil; return true }
        // 219 (218 on the iPad, 12-03 08:58: 只守企微 chosen on Echo's page, WeCom opened by its URL over Echo, WeChat behind
        // Echo — 「Echo in front while watching; opened by URL:」 every 10 s, nothing read): every app watched in view is
        // enough; one left alone is not looked for
        let wanted = Set([XiaoLanOrders.App.wechat, .wework].filter { !WatchSettings.leftAlone($0) })
        if !wanted.isEmpty, wanted.isSubset(of: told) { (state.frontSince, state.oddSideLogged) = (nil, false); return true }
        // 185 (B9, Echo 184, 11-26: WeChat left in a chat with the keyboard up was not told, and weixin:// was opened
        // every 11 s for minutes): two windows of the apps' own (told, or a chat of theirs) are both in view.
        // 187 (Echo 186, 11-27: WeCom left in its search, "Echo in front… opened by URL: wxwork://" every 11 s for minutes,
        // the search never closed): a window with 取消 at its top (a search) is one of theirs; the watch closes it.
        let theirs = looks.filter { l in
            XiaoLanPanes.toldApp(l.rows, crop: l.crop) != nil || XiaoLanPanes.weworkBar(l.rows)
                || XiaoLanPanes.cancelButton(l.rows) != nil
                || (WatchOCR.Pixels(l.crop).map { XiaoLanPanes.chatBackground($0) } ?? false)
        }
        if theirs.count >= 2 { (state.frontSince, state.oddSideLogged) = (nil, false); return true }
        // 192 (B26, Echo 185 11-26 21:40: WeCom left on its real-name check, neither a chat nor a list, so only one
        // window was theirs; the apps were opened by URL every 11 s and the watch never began): two windows, one of
        // theirs and the other no page of Echo's, is watching as it is; the side it knows is watched, the other left
        // alone (it shows as no chat, logged once).
        if theirs.count == 1, looks.count >= 2, !looks.contains(where: { XiaoLanPanes.echoWindow($0.rows) }) {
            if !state.oddSideLogged {
                state.oddSideLogged = true
                DebugLog.write("watch: one window is WeChat's or WeCom's, the other neither (nor Echo): watching the one (B26)")
            }
            state.frontSince = nil
            return true
        }
        let t = now()
        if state.frontSince == nil { state.frontSince = t }
        guard let since = state.frontSince, t - since >= (state.hopped ? 8 : 1), t - state.lastHop >= 5 else { return false }
        state.lastHop = t
        var opened: [String] = []
        for (app, link) in [(XiaoLanOrders.App.wework, "wxwork://"), (.wechat, "weixin://")]
        where !told.contains(app) && !WatchSettings.leftAlone(app) {  // 200: WeChat left alone; 218: either app not watched
            guard let url = URL(string: link) else { continue }
            CommandChannel.lastActedAt = Date().timeIntervalSince1970  // 219: Echo's own doing, no hand's

            let ok = await UIApplication.shared.open(url)
            opened.append("\(link) \(ok ? "yes" : "no")")
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        CommandChannel.lastActedAt = Date().timeIntervalSince1970  // 219
        DebugLog.write("watch: Echo in front while watching; opened by URL: \(opened.joined(separator: ", "))")
        (state.hopped, state.frontSince) = (true, nil)
        return false
    }

    /// 183 (Echo 181, 11-26: the iPad left on Settings full screen; the board's Cmd+H, Cmd+Tab, Esc do nothing on this
    /// iPad, and Echo may not push the screen's edges to go home or switch apps): no window of WeChat or WeCom for 30 s,
    /// the owner is told once (a notification and the watch's status) to bring them back side by side.
    /// 184 (C15b; user 11-26: "不要叫他手動切"): first 小藍 brings them back itself (paneRecall), up to three times 20 s
    /// apart; the owner is told only when that did not work.
    private func paneNoAppsCheck(_ looks: [PaneLook], _ state: inout PaneWatchState) async {
        let appShown = looks.contains { l in
            XiaoLanPanes.toldApp(l.rows, crop: l.crop) != nil || (WatchOCR.Pixels(l.crop).map { XiaoLanPanes.chatBackground($0) } ?? false)
        }
        // 198 (Echo 197 11-28 05:37, user 「個微沒有打開」: after the sharing came back WeChat's icon was clicked but only
        // WeCom came back, and with one app in view the watch went on for good — WeCom's player then stuck over it and
        // every reply failed): both watched, one window and one app alone in view for 10 s is brought back as none is
        let told = Set(looks.compactMap { XiaoLanPanes.toldApp($0.rows, crop: $0.crop) })
        // 200: WeChat's watch off, WeCom alone in view is as it should be
        if WatchSettings.weworkOn, !WatchSettings.wechatOff, looks.count == 1, told.count == 1,
           UIApplication.shared.applicationState != .inactive {
            let t = now()
            if state.oneAppSince == nil { state.oneAppSince = t }
            guard let since = state.oneAppSince, t - since > XiaoLanPanes.goneWait(10, since: t - paneWindowsGoneAt) else { return }
            if XiaoLanPanes.recallDue(tries: state.recallTries, sinceLast: t - state.lastRecall) {
                watchCovered = true
                state.recallTries += 1
                DebugLog.write("watch: only \(told.first.map(\.rawValue) ?? "") in view for 10 s while both are watched; the other brought back")
                if await paneRecall(attempt: state.recallTries) {
                    (state.oneAppSince, state.noAppsTold, state.recallTries) = (nil, false, 0)
                    watchCovered = false
                    return
                }
                state.lastRecall = now()
                paneAskFront(&state)
                if state.recallTries < 3 { return }
            }
            guard !state.noAppsTold else { return }
            state.noAppsTold = true
            state.askedFrontAt = now()  // 287: the iPad's rule opens Echo at this notice too; no hand
            watchStatus = "只看到一个 App 的窗口：小蓝自己切回没成功，请手动切回微信＋企业微信左右分屏"
            DebugLog.write("watch: one app alone in view; brought back itself: no; the owner is asked")
            notifier.post(.failed, title: "小蓝只看到一个 App",
                          body: "微信和企业微信应该左右分屏，现在只看到一个。小蓝自己切回试了 3 次没成功，请手动切回。", run: "xiaolan-watch")
            return
        }
        state.oneAppSince = nil
        guard !appShown else {
            if watchCovered { DebugLog.write("watch: WeChat or WeCom in view again; the watch goes on") }
            watchCovered = false
            (state.noAppsSince, state.noAppsTold, state.recallTries) = (nil, false, 0)
            return
        }
        // 185 (B2, Echo 184, 11-26: iOS's local network question over Echo made it inactive; 30 s later 小藍 went for
        // 辅助触控's button): a system question over Echo is no app over the windows; nothing is clicked for it.
        if UIApplication.shared.applicationState == .inactive { return }
        let t = now()
        if state.noAppsSince == nil { state.noAppsSince = t }
        guard let since = state.noAppsSince, t - since > XiaoLanPanes.goneWait(30, since: t - paneWindowsGoneAt) else { return }
        if XiaoLanPanes.recallDue(tries: state.recallTries, sinceLast: t - state.lastRecall) {
            watchCovered = true  // 287: told to the server too
            state.recallTries += 1
            if await paneRecall(attempt: state.recallTries) {
                (state.noAppsSince, state.noAppsTold, state.recallTries) = (nil, false, 0)
                watchCovered = false
                return
            }
            state.lastRecall = now()
            paneAskFront(&state)
            if state.recallTries < 3 { return }
        }
        watchStatus = "看不到微信和企业微信的窗口：小蓝自己切回没成功，请手动切回微信＋企业微信左右分屏"
        guard !state.noAppsTold else { return }
        state.noAppsTold = true
        state.askedFrontAt = now()  // 287
        DebugLog.write("watch: no window of WeChat or WeCom on the screen for 30 s; brought back itself: no; the owner is asked")
        notifier.post(.failed, title: "小蓝看不到微信和企业微信",
                      body: "屏幕被别的 App 盖住了，小蓝用辅助触控自己切回试了 3 次没成功。请手动切回微信和企业微信左右分屏。", run: "xiaolan-watch")
    }

    /// 287 (285 on the iPad 12-31 12:14Z: the Home Screen over both windows, 辅助触控's button not seen on it, and nothing else
    /// was tried): Echo's own notice. The iPad's rule 「收到 Echo
    /// 的通知 → 打开 Echo」 brings Echo to the front with no pointer (12-28, three of three, 1.5 s), and Echo in front opens
    /// both apps by their URLs (paneLeaveEcho). With no such rule it is a notice to the owner, as it was.
    private func paneAskFront(_ state: inout PaneWatchState) {
        guard UIApplication.shared.applicationState != .active, now() - state.askedFrontAt >= XiaoLanPanes.noticeAgain else { return }
        state.askedFrontAt = now()
        DebugLog.write("watch: not brought back by a click; Echo's own notice asks for Echo in front")
        notifier.post(.mirroring, title: "小蓝被别的画面盖住了",
                      body: "小蓝正在自己回到微信和企业微信。如果一直没回来，请打开 Echo。", run: "xiaolan-watch")
    }

    /// 192 (N46, Echo 191 15:58: 主人's mark showed 「2」, not among the window's words): the number on a chat's red
    /// mark — from the window's words, else its corner read alone four times larger (Vision on the iPad, no model).
    func paneMarkCount(_ look: PaneLook, name: String) async -> Int? {
        if let n = XiaoLanPanes.markCount(look.rows, name: name) { return n }
        guard let row = XiaoLanPanes.entries(look.rows).first(where: { $0.name == name }) else { return nil }
        // 193 (N46, Echo 192 18:24 and 18:28: the corner read alone gave no words at all, twice): off its pixels first
        if let px = WatchOCR.Pixels(look.crop),
           let n = XiaoLanBadge.number(px, in: XiaoLanPanes.badgeArea(row.box).insetBy(dx: -0.012, dy: -0.01)) {
            DebugLog.write("watch: \(name)'s red mark read off its pixels: \(n)")
            return n
        }
        guard let corner = XiaoLanPanes.cropLarger(look.crop, XiaoLanPanes.badgeArea(row.box)) else { return nil }
        let read = await CandidatePicker.rowsOffMain(in: corner, top: 0, bottom: 1)
        let n = read.joined().compactMap { XiaoLanPanes.markNumber($0.text) }.first
        DebugLog.write("watch: \(name)'s red mark read alone: \(n.map { String($0) } ?? "no number") (\(read.joined().map(\.text).joined(separator: " ")))")
        return n
    }

    /// 193 (N63, Echo 192 18:27–18:42: while Echo was on a Douyin page, a question quoting the link, a voice note and a
    /// recall came into 主人; WeChat counted them read — no red mark — and nothing went back for them): back on a chat
    /// after its media were looked at, what follows the last line read there is read at once, as an open chat's is.
    func paneReadAfterMedia(_ jobs: [MediaJob], _ state: inout PaneWatchState) async {
        var done = Set<String>()
        for job in jobs where done.insert("\(job.side)|\(job.chat)").inserted {
            guard var l = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }) else { continue }
            // 204 (Echo 203 11-29 12:38: a voice's menu left up after its read failed; the dark menu read as a new picture,
            // whose click hit the menu's 转文字, and a picture of the menu was reported): a menu still up is closed first
            if XiaoLanMediaFind.menuBand(l.rows) != nil {
                DebugLog.write("watch: \(job.app.rawValue): \(job.chat): a long-press menu still up after its media; closed before the read")
                _ = await paneClosePressMenu(l)
                guard let again = await paneLooks(after: now(), side: job.side).first(where: { $0.side == job.side }),
                      XiaoLanMediaFind.menuBand(again.rows) == nil else { continue }
                l = again
            }
            guard case .chat(let shown) = l.view else { continue }
            let title = XiaoLanPanes.typingTitle(shown) ? job.chat : shown
            guard WatchChatOpen.sameChat(WatchOCR.titled(title).name, listName: job.chat),
                  let px = WatchOCR.Pixels(l.crop), XiaoLanPanes.chatBackground(px) || XiaoLanPanes.weworkBar(l.rows) else { continue }
            let n = paneRead(job.app, l, title: title, fromMark: false, afterMedia: true, &state)
            if n > 0 { DebugLog.write("watch: \(job.app.rawValue): \(job.chat): \(n) came in while its media were looked at (N63)") }
        }
    }

    /// 193 (N57, Echo 192 18:17 and 18:31: a 视频号 player — black — and a page dimmed under WeCom's 「即将离开」 sheet were
    /// not told as windows, and the media's way back gave up without a word): this side's window as it is now, else read
    /// in place where it was last told.
    func paneLookInPlace(_ side: Int, after since: Double? = nil) async -> PaneLook? {
        if let l = await paneLooks(after: since, side: side).first(where: { $0.side == side }) { return l }
        guard let r = paneLookCache[side]?.look.rect, let frame = feed.frame, let crop = XiaoLanPanes.crop(frame, r) else { return nil }
        let rows = await CandidatePicker.rowsOffMain(in: crop, top: 0, bottom: 1)
        DebugLog.write("watch: window \(side) not told on the screen; read in place where it was")
        return PaneLook(side: side, rect: r, crop: crop, rows: rows, view: XiaoLanPanes.view(rows))
    }

    /// 193 (N65, Echo 192 18:33–18:36: the iPad's screen sharing stopped by itself, Echo still said 「整屏取屏中」, no frame
    /// came for minutes and every click after was blind): no frame nor idle note for 20 s while sharing is on, the pointer
    /// is moved a little (it always makes one); still nothing in 3 s, the stream is started again once; still nothing,
    /// the watch stops and the owner is told to share the screen again. True: the watch was stopped.
    func paneShareLost(_ state: inout PaneWatchState) async -> Bool {
        guard feed.isNative, feed.sharingActive else { return false }
        let quiet = now() - feed.lastEventAt
        guard XiaoLanPanes.shareQuiet(quiet) else { state.shareRestarted = false; return false }
        let before = feed.lastEventAt
        _ = try? await board.commands.send("move 8 0")
        try? await Task.sleep(nanoseconds: 120_000_000)
        _ = try? await board.commands.send("move -8 0")
        for _ in 0..<15 {
            try? await Task.sleep(nanoseconds: 200_000_000)
            if feed.lastEventAt > before { return false }
        }
        if !state.shareRestarted {
            state.shareRestarted = true
            DebugLog.write(String(format: "watch: no frame from the screen sharing for %.0f s, none after the pointer moved; the stream started again (N65)", quiet))
            _ = feed.restartCapture()
            return false
        }
        DebugLog.write(String(format: "watch: no frame from the screen sharing for %.0f s, the stream started again in vain: sharing lost; the watch stops (N65)", quiet))
        notifier.post(.failed, title: "小蓝的屏幕共享断了",
                      body: "已经很久收不到画面，小蓝先停止守候，免得盲点。请回到 Echo 重新共享整个屏幕，再开始守候。", run: "xiaolan-watch")
        // 287: stopped by itself, so it also starts by itself: the dead stream let go, then as after a relaunch
        stopWatch("屏幕共享断了，请重新共享整个屏幕", itself: true)
        feed.stopNativeSharing()
        resumeWatchAfterRelaunch(relaunched: false)
        return true
    }

    /// 184 (C15b): the two windows brought back as by hand (XiaoLanRecall): 辅助触控's button when the Dock is not in
    /// view, then the Dock's WeCom, then WeChat; every click only on the pointer seen there (paneSeenTap). True when both
    /// apps' windows are in view after.
    func paneRecall(attempt n: Int) async -> Bool {
        // 200: WeChat's watch off — its Dock icon never clicked; not brought back (the owner is told as when it fails)
        if WatchSettings.wechatOff || !WatchSettings.weworkOn {  // 218: one app watched alone, the other's icon is never clicked
            DebugLog.write("watch: one app is watched alone; the apps not brought back by the Dock (\(n))")
            return false
        }
        func dock() async -> (wechat: CGPoint?, wework: CGPoint?) {
            await feed.settled(quiet: 0.3, least: 0.2, most: 2)
            guard let frame = feed.frame, let px = WatchOCR.Pixels(frame) else { return (nil, nil) }
            return XiaoLanRecall.dockIcons(px)
        }
        func log(_ s: String) { DebugLog.write("watch: bringing WeChat and WeCom back (\(n)): \(s)") }
        var icons = await dock()
        if icons.wechat == nil || icons.wework == nil {
            // 185: the button where it is seen now (the owner may move it); not seen, nothing is clicked.
            // 287 (12-31 12:14:35Z: looked for once, 0.3 s after the windows went, and given up): four looks in two seconds
            var button: CGPoint?
            for k in 0..<4 where button == nil {
                if k > 0 { try? await Task.sleep(nanoseconds: 600_000_000) }
                button = feed.frame.flatMap { WatchOCR.Pixels($0) }.flatMap { XiaoLanRecall.assistiveTouchButton($0) }
            }
            guard let at = button else {
                log("辅助触控's button not seen on the screen; nothing clicked")
                return false
            }
            log(String(format: "辅助触控's button seen at (%.3f, %.3f)", at.x, at.y))
            guard await paneSeenTap(at, half: (0.035, 0.025), blindOK: true) else { log("its button not clicked"); return false }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            icons = await dock()
            // 287: a page over the screen (the notices) goes at that click and leaves the two windows as they were, no Dock
            if icons.wechat == nil {
                let there = Set(await paneLooks(after: now()).compactMap { XiaoLanPanes.toldApp($0.rows, crop: $0.crop) })
                if there.contains(.wechat), there.contains(.wework) { log("both in view once what covered them was gone"); return true }
            }
            // 221 (220 on the iPad, 12-03 16:31: 辅助触控 clicked over 腾讯视频, the Home Screen still sliding in a second on —
            // 「WeChat's icon not seen in the Dock」, the owner asked; the next try 20 s later found both at once): the Dock
            // looked at again for three seconds more before it is given up
            var waited = 0
            while icons.wechat == nil, waited < 6 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                waited += 1
                icons = await dock()
            }
        }
        // 191 (measured 11-27 15:15 首爾, Echo 190: from the Home Screen WeCom first came back alone on the right and the
        // Dock went down, so WeChat's click fell on the wallpaper; WeChat first left the Dock up and WeCom joined it on
        // the right): WeChat first, then WeCom, which only clicked where the Dock shows it now
        guard let wechat = icons.wechat else { log("WeChat's icon not seen in the Dock"); return false }
        log(String(format: "the Dock's WeChat at (%.3f, %.3f)", wechat.x, wechat.y))
        guard await paneSeenTap(wechat, half: (0.03, 0.025), blindOK: true) else { log("WeChat's icon not clicked"); return false }
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        guard let wework = await dock().wework else { log("WeCom's icon not seen in the Dock after WeChat's"); return false }
        log(String(format: "the Dock's WeCom at (%.3f, %.3f)", wework.x, wework.y))
        guard await paneSeenTap(wework, half: (0.03, 0.025), blindOK: true) else { log("WeCom's icon not clicked"); return false }
        // 189 (N14): the pointer off the Dock (no click), so it does not stay up over the windows' bottoms
        // 202 (user 11-28: 「你為什麼每一次點過企業微信過後，就立馬上去到那兩個框中間，就相當於屏幕中間的位置」): (0.5, 0.45)
        // is the gap between the two windows, their edges (where a window is dragged and sized): the pointer waits
        // inside WeCom's window instead, over its list, no click
        try? await pointer.point(0.75, 0.45, aim: false, rehome: false)
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let told = Set(await paneLooks(after: now()).compactMap { XiaoLanPanes.toldApp($0.rows, crop: $0.crop) })
        let back = told.contains(.wechat) && told.contains(.wework)
        log(back ? "both back" : "after: \(told.map { "\($0)" }.sorted().joined(separator: ", "))")
        return back
    }

    /// 183: an order is waiting (it goes before the rest of a pass).
    var ordersWaiting: Bool { chatTool.hasDue || weworkTool.hasDue }  // 199: a risky order waiting its turn (RiskPace) holds nothing up
    /// 187: a QA reply on its way to one of the apps.
    var repliesComing: Bool { chatTool.qaWaiting > 0 || weworkTool.qaWaiting > 0 }

    /// Every window on the screen now, read. 182 (user 11-26: "速度太慢了"): `side` reads that window only (each
    /// window's words cost a text recognition; a check after a tap needs only the window tapped).
    /// 183 (Echo 182 overnight, 11-26: each look read the whole window, ~1 s, two or three per line sent): `band`
    /// reads that part of it only (the title band tells a chat or the list).
    func paneLooks(after since: Double? = nil, side only: Int? = nil, band: (top: Double, bottom: Double)? = nil,
                   reuse: Bool = false) async -> [PaneLook] {
        // 184 (Echo 183, 11-26: every look after a tap waited for 0.5 s of a still screen): 0.25 s; a look taken while
        // the window still moves is looked at again by paneLook anyway.
        if since != nil { await feed.settled(quiet: 0.25, least: 0.15, most: 2.5) }
        guard let frame = feed.frame, let px = WatchOCR.Pixels(frame) else { return [] }
        var rects = XiaoLanPanes.windows(px)
        // 218 (user 12-02: 「可以單開企微或者單開個微」; measured that day, docs/fullscreen-layout-2026-12-02.md): WeCom
        // alone and full screen shows its list in a column at the left for good and the chat opened in a column at its
        // right, with a back arrow of its own that empties it. It is watched as the one window it is (side 2), and that
        // window is the chat's column while a chat's title is read at its top, the list's column otherwise: a row
        // clicked on the list brings the chat, the chat's back brings the list — as in half a screen.
        if rects.count == 1, let at = XiaoLanPanes.columns(px) {
            let chat = CGRect(x: at, y: 0, width: 1 - at, height: 1)
            var open = false
            if let strip = XiaoLanPanes.crop(frame, chat) {
                let titled = await CandidatePicker.rowsOffMain(in: strip, top: 0, bottom: 0.12)
                if case .chat = XiaoLanPanes.view(titled) { open = true }
            }
            rects = [open ? chat : CGRect(x: 0, y: 0, width: at, height: 1)]
        }
        // 241: the window under the other's shadow is read with the shadow taken off (XiaoLanPanes.shadowedWindow)
        let dark = XiaoLanPanes.shadowedWindow(px, rects)
        if dark != paneShadowSaid {
            paneShadowSaid = dark
            if let dark { DebugLog.write("watch: window \(dark) lies under the other's shadow; read with the shadow taken off") }
        }
        var looks: [PaneLook] = []
        for (i, r) in rects.enumerated() {
            if let only, only != (rects.count == 1 ? 2 : i) { continue }
            let clear = dark == i ? XiaoLanPanes.cropUnshadowed(px, r, innerLeft: i == 1) : nil
            guard let crop = clear ?? XiaoLanPanes.crop(frame, r) else { continue }
            let side = rects.count == 1 ? 2 : i
            // 188 (大藍's watch compares the screen before it reads it): the main loop's window that has not changed
            // since its last read (no point of a 48×96 grey grid moved by more than 10) is not read again, at most for 3 s
            let sig = WatchOCR.Pixels(crop).map { XiaoLanMediaFind.signature($0) } ?? []
            if reuse, band == nil, let kept = paneLookCache[side], kept.look.rect == r, now() - kept.at < 3,
               XiaoLanMediaFind.sameSignature(kept.sig, sig) {
                looks.append(kept.look)
                continue
            }
            var rows = await CandidatePicker.rowsOffMain(in: crop, top: band?.top ?? 0, bottom: band?.bottom ?? 1)
            var view = XiaoLanPanes.view(rows)
            // 265 (CandidatePicker.titleBand; a friend named 「3.」, 12-19): a chat's page — its grey down the window's
            // side — with no title read is read once more on its title's band alone, enlarged; what is read there
            // is its title as if read at first (the chat clicked is still checked against it, as any title is)
            if view == .unknown, band == nil, XiaoLanPanes.titleLine(rows).isEmpty, XiaoLanPanes.cancelButton(rows) == nil,
               let px = WatchOCR.Pixels(crop), XiaoLanPanes.chatBackground(px),
               let title = await CandidatePicker.titleBandOffMain(in: crop) {
                rows.insert([title], at: 0)
                view = XiaoLanPanes.view(rows)
                if paneTitleBandSaid != title.text {
                    paneTitleBandSaid = title.text
                    DebugLog.write("watch: window \(side): no title read at first; its title's band alone, enlarged, reads 「\(title.text)」")
                }
            }
            // 181: a list whose words were not read (title nor tab bar) is still told by its tab's colour, at any width.
            // 210 (Echo 208 and 209 11-29/30, WeChat: an article read to its end — 「海外网 +关注 356 1189」, 「阿伦AI工具库
            // +关注 96 470」 along its foot, the follow button green at the bottom left — taken for WeChat's list by that
            // green: its back 「on the list already」, nothing clicked, the article left open 211 s and more): words along the
            // foot that are no tab's say it is no list
            if view == .unknown, XiaoLanPanes.cancelButton(rows) == nil, !XiaoLanPanes.footWordsNoTabs(rows),
               let px = WatchOCR.Pixels(crop), XiaoLanPanes.tabApp(px) != nil {
                view = .list
            }
            let look = PaneLook(side: side, rect: r, crop: crop, rows: rows, view: view)
            if band == nil { paneLookCache[side] = (sig, look, now()) }
            looks.append(look)
        }
        return looks
    }

    /// The same window again after a gesture, up to `tries` looks 0.5 s apart until `done` says so.
    /// 182: only that window is read, and the waits are shorter (0.3 + 0.2 s were 0.15 + 0.1 s): the wait for a new
    /// frame after the action is already in `paneLooks(after:)`.
    func paneLook(_ side: Int, after since: Double, tries: Int = 4, band: (top: Double, bottom: Double)? = nil,
                          until done: (PaneLook) -> Bool) async -> PaneLook? {
        var last: PaneLook?
        var t = since
        for _ in 0..<tries {
            try? await Task.sleep(nanoseconds: 150_000_000)
            last = await paneLooks(after: t, side: side, band: band).first { $0.side == side }
            if let l = last, done(l) { return l }
            t = now()
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return last
    }

    /// `tall`: how far off the spot (screen fraction, up or down) still counts as on it.
    /// 183 (user's rule "視窗頂端看不到游標一律不點"; Echo 182 overnight, 11-26: a 取消 clicked unseen opened WeChat's ＋
    /// menu): by a window's top a click goes only where the pointer is seen on the spot; unseen, nothing is clicked.
    /// 188 (B44, Echo 187, 11-27: a red mark's row seen 0.021 below its name was corrected, though on the row): a
    /// list row is ~0.078 tall and the spot is its name, 0.027 below the row's top: within 0.025 is on the row.
    /// 238: how long a service account opened for its mark is left when its mark comes back.
    static let systemAgain = 6 * 3600.0
    static let rowTall = 0.025
    /// 188 (B46): how far over or under an input field's middle still counts as on it.
    static let fieldTall = 0.010
    /// 261 (Echo 260 on the owner's iPad, 12-17 13:16–13:21Z and 12-18 00:14–00:34Z: the album copy of a picture just
    /// sent is deleted through PhotoKit, iOS asks on a sheet over both windows — 「允许“Echo”删除这张照片？」 不允许 /
    /// 删除 — and the delete waits for its answer: the watch stood still, 5 and 14 minutes, till a hand clicked; the
    /// owner: 「這不能每次都我來點啊，要他自己點」): the delete runs beside the watch; the sheet is told by its own words
    /// and its blue button (PhotoDeleteSheet) and its 删除 is clicked as any button is, the pointer seen on it. The
    /// copy is the one this order made — only that one's id is ever asked for. 40 s unanswered: the watch goes on.
    func paneCleanAlbumCopy(_ state: inout PaneWatchState) async {
        guard XiaoLanMedia.temporaryPhotoWaiting else { return }  // nothing was saved for this order
        let removal = AlbumRemoval()
        Task { @MainActor in removal.done = await XiaoLanMedia.cleanTemporaryPhoto() }
        let began = now()
        var clicks = 0
        while removal.done == nil, now() - began < 40, clicks < 4, watching, !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard removal.done == nil, let frame = feed.frame, let px = WatchOCR.Pixels(frame) else { continue }
            let rows = await CandidatePicker.rowsOffMain(in: frame, top: 0.15, bottom: 0.9)
            guard removal.done == nil, let button = PhotoDeleteSheet.deleteButton(rows, px) else { continue }
            clicks += 1
            DebugLog.write(String(format: "watch: iOS asks whether the album copy just made may be deleted; its 删除 at (%.3f, %.3f) clicked", Double(button.x), Double(button.y)))
            if await paneSeenTap(button, half: (0.06, 0.015)) {
                // Echo's own page comes to the front as the sheet goes: Echo's doing, no hand's (218)
                state.wasActive = true
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
        switch removal.done {
        case .some(true): DebugLog.write("watch: the album copy made for this order is removed")
        case .some(false): DebugLog.write("watch: temporary album item could not be removed; check Photos permissions")
        case .none:
            DebugLog.write(String(format: "watch: the album copy's removal still unanswered after %.0f s (%ld click(s) on 删除); the watch goes on", now() - began, clicks))
        }
    }

    func paneTap(_ p: CGPoint, in r: CGRect, wide: Double = 0.3, tall: Double = 0.015) async -> Bool {
        let s = XiaoLanPanes.onScreen(p, in: r)
        // 199 (user 11-28: 「全程，不論干什么，都要用貝塞爾曲線」「不要改」): 198's B6 — a stop on the way by a window's top,
        // then a short hop — taken out; a button by the top is clicked as 197 did, one curve to it
        if Double(p.y) < XiaoLanPanes.topBand {
            // 202 (Echo 201 11-28: iPadOS's window buttons sit at a window's top left, just over its back arrow and an
            // album's ✕): a button there clicked a little lower and only within 0.005 up or down, never toward the dots
            if Double(p.x) < 0.15 {
                return await paneSeenTap(CGPoint(x: s.x, y: s.y + 0.004), half: (min(wide * Double(r.width), 0.012), min(tall, 0.005)))
            }
            return await paneSeenTap(s, half: (wide * Double(r.width), tall))
        }
        pointer.aimLoosely(wide * Double(r.width), tall)
        pointer.seenOnly = true  // 218: not seen after its move, not clicked (the Dock lies under both windows)
        do { try await pointer.tap(s.x, s.y, aim: false); return true } catch {
            DebugLog.write("watch: tap at (\(String(format: "%.3f, %.3f", s.x, s.y))) failed: \(error.localizedDescription)")
            // 230: not seen after its move and so not clicked — looked for as a window's top button is (219: drawn back
            // toward the screen's middle, seen, on from there), and clicked only where it is then seen
            guard error.localizedDescription == Pointer.unseenWithheld else { return false }
            let aimed = Pointer.padAim(s)
            let at = String(format: "%.3f, %.3f", aimed.x, aimed.y)
            guard await panePulledBackOnto(aimed, half: (wide * Double(r.width), tall), blindOK: false, at: at) else { return false }
            do { try await pointer.clickInPlace(); return true } catch {
                DebugLog.write("watch: tap at (\(at)) failed: \(error.localizedDescription)")
                return false
            }
        }
    }

    /// 183: a click only on a pointer seen on the spot (screen fractions).
    /// 184 (Echo 183, 11-26: the pointer seen 0.007 off the menu's bare spot, and 0.026 off in a search box 0.44 wide,
    /// counted as unseen; nothing was ever clicked): seen anywhere within `half` of the spot (the button's own size) is
    /// enough.
    /// 203: `blindOK` (the Dock's icons and 辅助触控's button only): not seen there — the Home Screen's red and pink wallpaper
    /// takes the red pointer in (Echo 202 11-29 00:52, every bringing back after Safari failed: 「its button not clicked」,
    /// 「WeChat's icon not clicked」) — it is clicked where it is reckoned when it was seen a short way before (its
    /// reckoned units since ≤ 3000): a big icon in a row of icons, nothing there undone by a click.
    /// 217: `beforeClick` runs with the pointer seen on the spot, right before the click (the back arrow's: a banner
    /// come down over it meanwhile is waited out).
    /// 219 (218 on the iPad, 12-03 08:40: 腾讯视频 just opened over the whole screen, the iPad busy — the move to 辅助触控
    /// landed (+0.047, +0.092) past it, seen and put right; the next, to WeChat in the Dock at (0.341, 0.943), went 17 in
    /// 100 too far across and down off the screen's foot: half a ring at the very edge, 「pointer not seen there; nothing
    /// clicked」 three times, WeChat and WeCom not brought back. Measured the same day, the iPad idle: five moves across
    /// the screen, straight and slanting, each within 0.02 — the same moves go 11 to 29 in 100 further when the iPad is
    /// busy. The owner, asked 「游標不見時，讓它往螢幕中間退回一小段再找，可以嗎」: 「游標這個可以的」): the pointer not found
    /// after a move is drawn back 0.15 of the screen toward the screen's middle — away from whatever edge took it, never
    /// along or into one — looked for where it then rests, and taken on to `s` by short moves, each looked at (three at
    /// the most). True: it rests on `s` (seen there; or, where `blindOK` lets a click go unseen — the Dock on a red
    /// wallpaper — seen one short move before). Only here: no other move is made differently.
    /// 221 (220 on the iPad, 12-03 16:24: WeCom's back arrow clicked, 腾讯视频 HD opened over the whole screen — a notice of
    /// its own over the arrow the moment it was clicked, most likely — 「a window is gone after the back arrow; watch
    /// stopped」, and 86 orders after it failed): one window left after a back arrow is brought back as at any time
    /// (辅助触控, the Dock: paneRecall) before the watch is given up; brought back, the watch goes on.
    func paneWindowGoneAfterBack() async {
        DebugLog.write("watch: a window is gone after the back arrow; bringing WeChat and WeCom back")
        if await paneRecall(attempt: 1), await paneWindowCount() == 2 {
            DebugLog.write("watch: both windows back after the back arrow; the watch goes on")
            return
        }
        // 287 (285 on the iPad 12-31 12:14:35Z: one look 0.3 s after, then stopped for good, and the server took it
        // for a stop by hand): the watch stays on. Its loop looks for the
        // windows again and again (paneNoAppsCheck) and clicks nothing on what it does not know.
        paneWindowsGoneAt = now()
        DebugLog.write("watch: a window is gone after the back arrow and not brought back yet; the watch stays on and tries again")
    }

    func panePulledBackOnto(_ s: CGPoint, half: (x: Double, y: Double), blindOK: Bool, at: String) async -> Bool {
        let back = XiaoLanPanes.pullBack(from: s)
        if let pace = Pointer.lastPace, now() - pace.at < 10 {
            DebugLog.write(String(format: "watch: tap at (%@): the move before took %.2f of its pace", at, pace.ratio))
        }
        let before = feed.frame  // 241: the screen before the draw back — what the draw back moves is the pointer
        do { try await pointer.moveBy(Double(back.x), Double(back.y)) } catch { return false }
        var drawn = await pointer.seenStill(Double(s.x + back.x), Double(s.y + back.y), window: 0.35)
        // 241 (Vision.movedPointerAnywhere; 12-09 22:49: the move before had left the pointer six tenths of the screen
        // short, and it was looked for only around where it was reckoned): not seen there — the one red pointer anywhere
        // on the screen that the draw back moved, at rest; on from there as from any place it is seen. No move is added:
        // the hops after are the same ones, from where it is.
        if drawn == nil, let before, let after = feed.frame, let far = Vision.movedPointerAnywhere(before, after),
           let rest = await pointer.seenStill(Double(far.x), Double(far.y), window: 0.05) {
            DebugLog.write(String(format: "watch: tap at (%@): pointer not seen where it was reckoned; the draw back moved one at (%.3f, %.3f), far from there", at, rest.x, rest.y))
            drawn = rest
        }
        guard var from = drawn else {
            DebugLog.write("watch: tap at (\(at)): pointer not seen; drawn back toward the screen's middle, not seen there either")
            return false
        }
        Pointer.syncPad(from)
        DebugLog.write(String(format: "watch: tap at (%@): pointer not seen; drawn back toward the screen's middle and seen at (%.3f, %.3f); on from there", at, from.x, from.y))
        for _ in 0..<3 {
            do { try await pointer.moveBy(Double(s.x - from.x), Double(s.y - from.y)) } catch { return false }
            guard let p = await pointer.seenStill(Double(s.x), Double(s.y), window: 0.2) else {
                if blindOK {
                    DebugLog.write(String(format: "watch: tap at (%@): pointer not seen there (a red wallpaper?), seen at (%.3f, %.3f) one short move before; clicked where reckoned", at, from.x, from.y))
                    return true
                }
                return false
            }
            Pointer.syncPad(p)
            if abs(Double(p.x - s.x)) <= max(half.x, 0.008), abs(Double(p.y - s.y)) <= max(half.y, 0.008) {
                DebugLog.write(String(format: "watch: tap at (%@): after the draw back the pointer is seen at (%.3f, %.3f), on the button", at, p.x, p.y))
                return true
            }
            from = p
        }
        return false
    }

    func paneSeenTap(_ s: CGPoint, half: (x: Double, y: Double), blindOK: Bool = false,
                     beforeClick: (() async -> Void)? = nil) async -> Bool {
        // 209: the pointer placed where a click lands on `s` (Pointer.padClickOffset); seen there, clicked in place
        let s = Pointer.padAim(s)
        let at = String(format: "%.3f, %.3f", s.x, s.y)
        // 219 (12-03 08:55: the pointer rested on WeChat's own control, it opened, the click closed the window): never
        // onto a window's control, whatever was reckoned
        if let f = feed.frame, let px = WatchOCR.Pixels(f), XiaoLanPanes.onWindowControl(s, px) {
            DebugLog.write("watch: tap at (\(at)): that is a window's own control (its three dots); the pointer not taken there, nothing clicked")
            return false
        }
        pointer.aimHalf = half  // 188 (B44): a first stop on the button is clicked, not corrected toward its middle
        defer { pointer.aimHalf = nil }
        do { try await pointer.point(Double(s.x), Double(s.y), aim: true, rehome: false) } catch {
            DebugLog.write("watch: tap at (\(at)) by a window's top: \(error.localizedDescription); nothing clicked")
            return false
        }
        var seen = pointer.aimSaw
        if !seen, pointer.seenOff != nil { return false }  // 189 (N12): the caller hops from where it was seen
        if !seen, let p = try? await pointer.lookFor(Double(s.x), Double(s.y)),
           abs(Double(p.x - s.x)) <= max(half.x, 0.008), abs(Double(p.y - s.y)) <= max(half.y, 0.008) {
            DebugLog.write(String(format: "watch: tap at (%@) by a window's top: pointer seen at (%.3f, %.3f), on the button", at, p.x, p.y))
            seen = true
        }
        if !seen, blindOK, CommandChannel.padUnseenUnits <= 3000 {
            DebugLog.write("watch: tap at (\(at)): pointer not seen (a red wallpaper?), seen a short way before (\(CommandChannel.padUnseenUnits) units); clicked where reckoned")
            seen = true
        }
        // 219: not seen anywhere — drawn back toward the screen's middle, seen there, on from there (panePulledBackOnto)
        if !seen, await panePulledBackOnto(s, half: half, blindOK: blindOK, at: at) { seen = true }
        guard seen else {
            DebugLog.write("watch: tap at (\(at)) by a window's top: pointer not seen there; nothing clicked")
            return false
        }
        if let beforeClick { await beforeClick() }
        do { try await pointer.clickInPlace(); return true } catch {
            DebugLog.write("watch: tap at (\(at)) failed: \(error.localizedDescription)")
            return false
        }
    }

    /// 181 (Echo 180, 11-25: after the owner changed the windows' widths WeChat's window was nobody's: nothing was sent
    /// there, its red marks were left): each window's app by its tab bar or list title; of two windows, one told and
    /// the other showing a WeChat/WeCom chat, that one is the other app. A window still untold is logged (and its screen
    /// kept in diagnostics) once.
    func paneTell(_ looks: [PaneLook], _ state: inout PaneWatchState) {
        let told: [XiaoLanOrders.App?] = looks.map { l in
            if let a = XiaoLanPanes.app(l.rows) { return a }
            if XiaoLanPanes.weworkBar(l.rows, crop: l.crop) { return .wework }  // 182: a WeCom chat, by its quick bar (213: not on WeChat's grey)
            guard l.view == .list, let px = WatchOCR.Pixels(l.crop) else { return nil }
            return XiaoLanPanes.tabApp(px)  // 181: the chosen tab's colour, when no word was read
        }
        // 213: the rules themselves are `XiaoLanPanes.tell` (181's, and two more: a WeCom chat by its grey where its
        // quick bar is not read; a window with no sign of its app taken for the app its side held when both were last
        // told). Here the signs are read off the windows — a window's pixels only when its own signs tell nothing.
        let hint = state.hint ?? XiaoLanPanes.savedSides()
        if state.hint == nil { state.hint = hint }
        let signs: [XiaoLanPanes.SideSign] = looks.enumerated().map { i, l in
            var s = XiaoLanPanes.SideSign(side: l.side, told: told[i])
            guard told[i] == nil else { return s }
            if let px = WatchOCR.Pixels(l.crop) {
                s.chat = XiaoLanPanes.chatBackground(px)
                s.blue = s.chat && XiaoLanPanes.weworkGrey(px)
            }
            s.echo = XiaoLanPanes.echoWindow(l.rows)
            return s
        }
        let result = XiaoLanPanes.tell(signs, known: state.apps, hint: hint)
        state.apps = result.apps
        for side in result.by.keys.sorted() {
            if result.by[side] == "grey" {
                DebugLog.write("watch: side \(side): WeCom's chat by its grey (no bar of its own read)")
            } else {
                DebugLog.write("watch: side \(side): no sign of its app on it now; taken for \(result.apps[side]?.rawValue ?? "?")'s, as when both windows were last told")
            }
        }
        // 213: kept for the next watch: both windows told by their own signs at once, two different apps
        if looks.count == 2, let a = told[0], let b = told[1], a != b {
            let sides = [looks[0].side: a, looks[1].side: b]
            if state.hint != sides {
                state.hint = sides
                XiaoLanPanes.saveSides(sides)
            }
        }
        for l in looks {
            guard state.apps[l.side] == nil, state.untold.count < 20 else { continue }
            let note = String(format: "side %ld x %.3f-%.3f h %.3f", l.side, Double(l.rect.minX), Double(l.rect.maxX), Double(l.rect.height))
                + " title「\(XiaoLanPanes.titleLine(l.rows))」 bottom「\(XiaoLanPanes.bottomText(l.rows))」"
            if state.untold.insert(note).inserted {
                DebugLog.write("watch: a window's app not told: \(note)")
                if state.untold.count <= 3 { WatchChatOpen.keepFrame(feed.frame) }
            }
        }
    }

    /// 181: the window of `app` now, told as paneTell does.
    /// 183 (Echo 182 overnight, 11-26: an order's first look read both windows, ~1.5 s): the window known to hold `app`
    /// is read alone when it still shows that app (its tab bar or WeCom's quick bar; a WeChat chat has neither, so a
    /// chat without WeCom's bar); otherwise both, as before.
    func paneFind(_ app: XiaoLanOrders.App, _ state: inout PaneWatchState) async -> PaneLook? {
        // 188 night (Echo 188, 11-27: 1.5 s from an order to the pointer's first move, the window read again though it
        // had not changed since the watch read it a moment before): unchanged, the watch's own read is used
        if let side = state.apps.first(where: { $0.value == app })?.key,
           let l = await paneLooks(side: side, reuse: true).first(where: { $0.side == side }) {
            let told = XiaoLanPanes.toldApp(l.rows, crop: l.crop)
            if XiaoLanPanes.tooWide(l.rect, app: app) { return nil }  // 218
            if told == app || (told == nil && app == .wechat && l.view != .list && !XiaoLanPanes.weworkBar(l.rows)) { return l }
        }
        var looks = await paneLooks(reuse: true)
        // 213: WeCom's side drawer over its list as an order comes: closed first, the windows looked at again
        if app == .wework, let drawer = looks.first(where: { XiaoLanPanes.weworkDrawer($0.rows) }), await paneCloseDrawer(drawer) {
            looks = await paneLooks(after: now())
        }
        paneTell(looks, &state)
        // 218: a call coming in on the app's window: the order waits for it to end (nothing is clicked meanwhile)
        if let side = looks.first(where: { state.apps[$0.side] == app && XiaoLanPanes.incomingCall($0.rows) })?.side {
            guard await paneCallGone(side, app.rawValue) else { return nil }
            looks = await paneLooks(after: now())
            paneTell(looks, &state)
        }
        // 218: WeChat across the whole screen: no order is carried out there (its places are not half a screen's)
        return looks.first { state.apps[$0.side] == app && !XiaoLanPanes.tooWide($0.rect, app: app) }
    }

    /// 213: the window about to be typed into for `app` is a chat of the other app's (`XiaoLanPanes.otherAppsChat`), on
    /// this look and on one more (a chat sliding in or out reads otherwise for a frame).
    /// `low`: the first look's lower rows (a look of the title band alone has no bar in its own).
    func paneOtherAppsChat(_ look: PaneLook, _ low: [[CandidatePicker.Piece]], _ app: XiaoLanOrders.App) async -> Bool {
        func other(_ l: PaneLook, _ rows: [[CandidatePicker.Piece]]) -> Bool {
            guard let px = WatchOCR.Pixels(l.crop) else { return false }
            return XiaoLanPanes.otherAppsChat(app, grey: XiaoLanPanes.chatGrey(px), bar: XiaoLanPanes.weworkBar(rows))
        }
        guard other(look, low) else { return false }
        guard let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) else { return false }
        return other(again, again.rows)
    }

    /// 213: the keyboard said the text did not go in as it should, in a send that never clicked the chat's field (the
    /// keyboard came up with the chat and the field was taken as focused): what went in wherever the keyboard was is
    /// taken out, the field found and clicked, cleared, and the text typed with its return once more. Not when my
    /// newest line already shows the text (it went after all: the caller's own check says so) — unless the keyboard
    /// answered before any return (`noReturn`: nothing went, an older line that ends alike proves nothing) — nor when
    /// the window shows another chat. True: typed and sent this time.
    func paneRetypeAfterFieldTap(_ side: Int, _ text: String, _ chat: String, noReturn: Bool, deliveryId: String = "") async -> Bool {
        guard let l = await paneLook(side, after: now(), tries: 2, until: { _ in true }), case .chat(let t) = l.view,
              WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: chat) else { return false }
        let sig = XiaoLanSelf.sendSignature(text)
        if !noReturn, let r = WatchOCR.screen(l.crop, title: t, rows: l.rows, banner: false),
           r.lines.last(where: \.mine).map({ XiaoLanSelf.shows($0.text, signature: sig, of: text) }) == true { return false }
        try? await pointer.key("cmd+a")
        try? await pointer.key("backspace")
        guard let px = WatchOCR.Pixels(l.crop),
              let field = XiaoLanPanes.inputField(px, above: XiaoLanPanes.keyboardTop(l.rows).map({ $0 - 0.005 }) ?? 1),
              Double(field.y) > 0.5 else { return false }
        DebugLog.write("watch: \(chat): the text did not go into the field (the keyboard up was not its own); the field clicked, typed once more")
        guard await paneTap(field, in: l.rect, wide: 0.15, tall: Self.fieldTall) else { return false }
        try? await Task.sleep(nanoseconds: 400_000_000)
        try? await pointer.key("cmd+a")
        try? await pointer.key("backspace")
        try? await Task.sleep(nanoseconds: XiaoLanPanes.keysLand)  // 239: the keys land before the text (keysLand)
        guard await showLanAgentKeyboard() else { return false }
        guard !chatTool.isStopped(deliveryId) else { return false }
        // 239: not strict (238's strict sends taken back: see the send's own note)
        return await keyboardBridge.type(text, enter: true, within: 5, dismiss: true)
    }

    /// 213: a quote bar left under WeChat's field (`XiaoLanPanes.quoteBarClose`) closed by its ✕ before a message that
    /// quotes nothing is typed. Seen at one place on two looks (a chat sliding in shows its bar on the way, 11-30
    /// 16:34:09), then clicked; the window as it is after. Still there after the click, the message goes as 212's did.
    func paneDropQuoteBar(_ look: PaneLook, _ low: [[CandidatePicker.Piece]], _ chat: String) async -> (PaneLook, [[CandidatePicker.Piece]]) {
        guard let px = WatchOCR.Pixels(look.crop), let first = XiaoLanPanes.quoteBarClose(px) else { return (look, low) }
        guard let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }),
              let px2 = WatchOCR.Pixels(again.crop), let close = XiaoLanPanes.quoteBarClose(px2),
              abs(Double(close.x - first.x)) <= 0.01, abs(Double(close.y - first.y)) <= 0.01 else { return (look, low) }
        DebugLog.write("watch: wechat: a quote bar left under \(chat)'s field; its ✕ at (" + String(format: "%.3f, %.3f", Double(close.x), Double(close.y)) + ") of the window clicked")
        guard await paneTap(close, in: again.rect, wide: 0.014, tall: 0.005) else { return (again, again.rows) }
        await feed.settled(quiet: 0.3, least: 0.3, most: 1.5)
        guard let after = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) else { return (again, again.rows) }
        if let px3 = WatchOCR.Pixels(after.crop), XiaoLanPanes.quoteBarClose(px3) != nil {
            DebugLog.write("watch: wechat: the quote bar under \(chat)'s field still there after its ✕; the message goes with it")
        }
        return (after, after.rows)
    }

    /// 213: WeCom's side drawer (`XiaoLanPanes.weworkDrawer`) closed by a click on the strip of its list left showing
    /// beside it — the window's last tenth; the window measured only as far as the drawer's edge (11-30: 0.500–0.941
    /// of the screen), the strip is just past it. Its own rows are never clicked: they switch the enterprise. True:
    /// it was the drawer and the click went.
    func paneCloseDrawer(_ look: PaneLook) async -> Bool {
        guard XiaoLanPanes.weworkDrawer(look.rows) else { return false }
        // 221 (220 on the iPad, 12-03 17:42, the pointer 27 % off after its tracking speed changed: the drawer's close
        // clicked twice beside WeCom, and 备忘录 came up over the whole screen): both windows up first; the click past the
        // drawer only on the screen's right window; another app up after it — WeChat and WeCom brought back
        // 222: 221 asked for two windows here — WeCom watched alone (one window) never had its drawer closed, and one
        // window after the click would have been taken for 「a window is gone」: the windows are counted before and after
        let before = await paneWindowCount()
        guard before >= 1, Double(look.rect.minX) > 0.3 || Double(look.rect.width) >= 0.47 else {
            DebugLog.write("watch: WeCom's side drawer is open, but its window is not the screen's right one; not clicked beside it")
            return false
        }
        let r = look.rect
        // the window whole (half the screen, or what the gap leaves it): the strip inside its picture; cut at the drawer: past it
        let whole = Double(r.width) >= 0.47
        let x = whole ? Double(r.minX) + 0.955 * Double(r.width) : min(Double(r.maxX) + 0.03, 0.985)
        var spot = CGPoint(x: x, y: Double(r.minY) + 0.45 * Double(r.height))  // 218: a window may begin under the screen's top
        // 222 (12-03: the owner keeps 辅助触控's button by the screen's right edge, its foot 0.04 over this spot): kept off it
        if let frame = feed.frame, let px = WatchOCR.Pixels(frame) {
            spot = XiaoLanPanes.drawerClose(spot, clearOf: XiaoLanRecall.assistiveTouchButton(px), in: r)
        }
        DebugLog.write(String(format: "watch: WeCom's side drawer is open; closed by a click beside it at (%.3f, %.3f)", Double(spot.x), Double(spot.y)))
        let t = now()
        let clicked = await paneSeenTap(spot, half: (0.012, 0.03))
        if clicked, before == 2, await paneWindowCount(after: t) == 1 {  // 221; 222: only when there were two
            await paneWindowGoneAfterBack()
            return false
        }
        return clicked
    }

    /// 181: how many windows the screen shows (after `since`, and the animation of a window going away); -1 unknown.
    private func paneWindowCount(after since: Double? = nil) async -> Int {
        if let since {
            await feed.afterAction(since: since)
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        guard let frame = feed.frame, let px = WatchOCR.Pixels(frame) else { return -1 }
        return XiaoLanPanes.windows(px).count
    }

    /// 181 (Echo 180, 11-25: the left window's back arrow was clicked with the pointer unseen, then again in place, and
    /// the second click hit the window's close: WeChat was gone. User: "你為什么要把它點叉掉呢…記住你這個錯誤"): the
    /// pointer is first found on the chat below the arrow, then hops the short way up and clicks; not seen there, nothing
    /// is clicked by the window's top. A window gone after the click stops the watch: the owner brings it back by its
    /// Dock icon.
    /// 182 (Echo 181, 11-26: half the backs failed, "pointer not seen below the arrow", and a window stayed in a chat for
    /// minutes, its list and red marks unseen): not seen at either spot, the kept position is forgotten (the next move
    /// finds the arrow first, ~1.7 s) and the two spots are tried once more. Still nothing is clicked unseen.
    /// 187 (Echo 186, 11-27 00:32 首爾; user: "給啟微群發消息的時候…彈出來一個框，你點返回的時候，正好點到那個框，然後
    /// 他就進去了。這時候你就以為你現在還在這個各位的群里面"): WeChat in 测试群, the owner wrote to 企微测试群, its banner
    /// came down over the title bar just as the back arrow was clicked: the banner opened 企微测试群, whose lines were
    /// reported as 测试群's and answered into 企微测试群 three times. A banner over the window's top is waited out (5 s
    /// at most) before the back; after it, on a still screen, another chat open where the list should be is a click
    /// gone wrong: back once more, nothing there read.
    /// 217 (Echo 216, 12-02 14:36 and 14:37, WeChat: WeCom had just written to a group both accounts are in. No banner
    /// yet on the look the back began with; one came down over the title bar in the 2.8 s the pointer took to come to
    /// rest on the arrow, and the click opened 企微测试群 as a sheet over 测试群 — the order given up): the window's top
    /// is looked at once more with the pointer at rest by the arrow; a banner there is waited out where the pointer
    /// rests (5 s at the most, as paneBack's own wait), then the click.
    /// 218: Echo's own notice (and any other of the system's) lies across the screen's top, over both windows' title
    /// bars: waited out — 10 s from Echo's own posting, then while one is still read there (6 s more at the most) —
    /// before a window's top is read for its title or its back arrow is clicked.
    func paneNoticeGone(_ who: String) async {
        let left = Notifier.bannerLeft()
        if left > 0 {
            DebugLog.write(String(format: "watch: %@: Echo's own notice lies over the windows' tops; %.1f s waited before the top is read or clicked", who, left))
            try? await Task.sleep(nanoseconds: UInt64(left * 1_000_000_000))
        }
        var waited = 0.0
        while waited < 6, let frame = feed.frame {
            let top = await CandidatePicker.rowsOffMain(in: frame, top: 0, bottom: 0.1)
            guard WatchOCR.screenBanner(Array(top.joined())) else { return }
            if waited == 0 { DebugLog.write("watch: \(who): a notice lies across the screen's top; waited out before the top is read or clicked") }
            try? await Task.sleep(nanoseconds: 500_000_000)
            waited += 0.5
        }
    }

    private func paneBannerGone(_ side: Int, _ who: String) async {
        await paneNoticeGone(who)  // 218
        var waited = 0.0
        while waited < 5 {
            // the frame at hand (the pointer was just seen at rest in it): the top band alone is read
            guard let l = await paneLooks(side: side, band: (0, XiaoLanPanes.topBand)).first(where: { $0.side == side }),
                  WatchOCR.bannerShown(Array(l.rows.joined()), px: WatchOCR.Pixels(l.crop)) else { return }
            if waited == 0 {
                DebugLog.write("watch: \(who): back: a banner came down over the window's top as the pointer reached the arrow; clicked after it goes")
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            waited += 0.5
        }
    }

    /// 218 (user 12-02 21:00: 「來一堆消息的話，要能都收到…點進去的時候，哐哐哐又來消息了，尤其是群消息」, 22:00: 「你可以不回，
    /// 但是你要知道」; 测试群 21:08 and 企微测试群 21:46: 「1」…「10」 came in while an answer was typed, the last line read
    /// pushed off the window's top, none read): a chat read within the last two minutes whose window no longer goes on
    /// from that reading (XiaoLanBatch.needsBackfill) is dragged up — older lines down into view, the pointer seen on
    /// each drag's start — till the reading's end shows (four drags at the most); read there, then dragged back down a
    /// drag at a time, read at each (each look overlaps the one before by half a window), till the window stops moving.
    /// Twice a chat in two minutes at the most. Nil: nothing looked up; else the window back at the chat's foot.
    func paneBackfill(_ app: XiaoLanOrders.App, _ look: PaneLook, title: String, _ state: inout PaneWatchState) async -> PaneLook? {
        let titled = WatchOCR.titled(title)
        // 247 (owner 12-11: 「爬樓只爬群啊！」): never scroll-backfill 1-on-1 private DMs or blacklisted chats
        guard titled.group else { return nil }
        let name = titled.name
        guard !WatchSettings.isNeverReply(name) else { return nil }
        let key = "\(app.rawValue)|\(name)"
        guard let history = state.history[key], !state.loaded.contains(key),
              let readAt = state.readAt[key], now() - readAt < 120,
              let read = WatchOCR.screen(look.crop, title: title, rows: look.rows) else { return nil }
        let lines = read.lines.map { WatchReport.Line(sender: XiaoLanPanes.listName($0.sender), text: $0.text, mine: $0.mine, y: $0.y) }
        guard XiaoLanBatch.needsBackfill(lines, history: history) else { return nil }
        let t = now()
        let lately = (state.backfilledAt[key] ?? []).filter { t - $0 < 120 }
        guard lately.count < 2 else { return nil }
        state.backfilledAt[key] = lately + [t]
        DebugLog.write("watch: \(app.rawValue): \(name): the last lines read are off the window (more came in over them); the chat looked up for them")
        func drag(older: Bool, on l: PaneLook) async -> Bool {
            let (from, to) = older ? (CGPoint(x: 0.5, y: 0.32), CGPoint(x: 0.5, y: 0.72)) : (CGPoint(x: 0.5, y: 0.72), CGPoint(x: 0.5, y: 0.32))
            let e = XiaoLanPanes.dragEnds(from, to)
            let a = XiaoLanPanes.onScreen(e.a, in: l.rect), b = XiaoLanPanes.onScreen(e.b, in: l.rect)
            do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: true) } catch {
                DebugLog.write("watch: \(app.rawValue): \(name): the drag to look up the chat was not made: \(error.localizedDescription)")
                return false
            }
            await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
            return true
        }
        func chatHere(_ l: PaneLook) -> Bool {
            if case .chat(let t) = l.view { return WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: name) }
            return false
        }
        var current = look
        var found = false
        var ups = 0
        while ups < 4 {
            guard await drag(older: true, on: current) else { break }
            ups += 1
            guard let up = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }), chatHere(up) else { break }
            current = up
            guard let r = WatchOCR.screen(up.crop, title: title, rows: up.rows) else { continue }
            let l = r.lines.map { WatchReport.Line(sender: XiaoLanPanes.listName($0.sender), text: $0.text, mine: $0.mine, y: $0.y) }
            if XiaoLanBatch.readEnd(l, history: history) != nil || XiaoLanBatch.anchor(l, history: history)?.sure == true {
                found = true
                break
            }
        }
        if found {
            let n = paneRead(app, current, title: title, fromMark: false, &state)
            DebugLog.write("watch: \(app.rawValue): \(name): the reading's end found \(ups) drag(s) up; \(max(n, 0)) read there")
        } else {
            DebugLog.write("watch: \(app.rawValue): \(name): the reading's end not found \(ups) drag(s) up; what shows on the way down is read from where it goes on")
        }
        // back down, a drag at a time, each window read on from the one before, till the window no longer moves
        for _ in 0..<(ups + 2) {
            let before = WatchOCR.Pixels(current.crop).map(XiaoLanMediaFind.signature) ?? []
            guard await drag(older: false, on: current) else { break }
            guard let down = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }), chatHere(down) else { break }
            let moved = !XiaoLanMediaFind.sameSignature(before, WatchOCR.Pixels(down.crop).map(XiaoLanMediaFind.signature) ?? [])
            current = down
            if !moved { break }
            if found { _ = paneRead(app, down, title: title, fromMark: false, justRead: true, &state) }
        }
        // 247: when the old anchor was not found after 4 drags up, re-anchor history to the bottom window so a missed
        // back tap does not immediately trigger another futile 4-drag backfill loop on the very next pass.
        if !found, let endRead = WatchOCR.screen(current.crop, title: title, rows: current.rows) {
            let endLines = endRead.lines.map { WatchReport.Line(sender: XiaoLanPanes.listName($0.sender), text: $0.text, mine: $0.mine, y: $0.y) }
            if !endLines.isEmpty {
                state.history[key] = endLines
                state.readAt[key] = now()
            }
        }
        return current
    }

    /// 218 (user 12-02 22:10: 「在我操作微信的時候，或者操作企微的時候…先把守候給關了，然后當它頁面不動的時候，大概停個三十秒
    /// 不動…再自動把那個守候給打開」): a window's view (its list, a chat by name, another page; a keyboard up or not) or the
    /// windows themselves changed between two passes with no action of Echo's from three seconds before the first —
    /// a message coming in changes a list's rows or a chat's lines, never these — is a hand on the iPad. A call coming in,
    /// a banner over a title and a typing title are none. True: a hand was seen (the pass ends).
    func paneNoteHand(_ looks: [PaneLook], _ state: inout PaneWatchState) -> Bool {
        guard WatchSettings.handPause > 0 else { state.viewKeys = [:]; return false }
        var keys: [Int: String] = [:]
        for l in looks {
            if XiaoLanPanes.incomingCall(l.rows) || WatchOCR.bannerShown(Array(l.rows.joined()), px: WatchOCR.Pixels(l.crop)) { return false }
            let keyboard = CandidatePicker.ourKeyboardShown(rows: l.rows) || XiaoLanPanes.keyboardTop(l.rows) != nil
            let view: String
            switch l.view {
            case .list: view = "list"
            case .chat(let t): view = XiaoLanPanes.typingTitle(t) ? (state.viewKeys[l.side] ?? "chat") : "chat:" + WatchOCR.titled(t).name
            case .unknown: view = "other"
            }
            keys[l.side] = view + (keyboard ? "+keys" : "")
        }
        defer { (state.viewKeys, state.viewKeysAt) = (keys, now()) }
        guard !state.viewKeys.isEmpty, CommandChannel.lastActedAt < state.viewKeysAt - 3 else { return false }
        // 219 (12-03 07:24: WeChat opened by Echo's URL went from loading — 「other」 — to its list, taken for a hand): a
        // window coming from no known view (loading, a page closing by itself) is no hand's doing; from a list or a chat
        // to anything else, or windows come or gone, is
        let moved = keys.contains { side, v in
            guard let was = state.viewKeys[side] else { return false }
            return was != v && !was.hasPrefix("other")
        }
        guard moved || Set(keys.keys) != Set(state.viewKeys.keys) else { return false }
        let was = state.viewKeys.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        let now_ = keys.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        paneHandSeen("the windows went from [\(was)] to [\(now_)] with no click of Echo's", &state)
        return true
    }

    func paneHandSeen(_ why: String, _ state: inout PaneWatchState) {
        state.handSince = now()
        state.handStillSince = now()
        state.handSig = feed.frame.flatMap { WatchOCR.Pixels($0) }.map(XiaoLanMediaFind.signature) ?? []
        DebugLog.write("watch: a hand on the iPad (\(why)); the watch waits till the screen has been still for \(WatchSettings.handPause) s")
        watchStatus = "有人在手动操作，守候先暂停；画面停 \(WatchSettings.handPause) 秒没动就接着守"
    }

    /// 218: the screen still (its picture's signature the same) for the seconds set since a hand was seen.
    func paneHandStillLong(_ state: inout PaneWatchState) -> Bool {
        let sig = feed.frame.flatMap { WatchOCR.Pixels($0) }.map(XiaoLanMediaFind.signature) ?? []
        // 219 (218 on the iPad, 12-03 08:48–08:50: the owner's hand gone, the watch never went on — Echo's own wiggle of the
        // pointer, every 26 s, changed the picture, the 30 s begun again each time): a change within 2 s of an action of
        // Echo's own is Echo's, not a hand's; the picture taken as it is now, the time still kept
        // 230: and so is Echo's own page redrawn while it shows (its order lines' 「連線中…」/「連不上」 every few seconds)
        if !sig.isEmpty, !XiaoLanMediaFind.nearlySameSignature(sig, state.handSig),
           XiaoLanPanes.ownChange(now: now(), actedAt: CommandChannel.lastActedAt, pageChangedAt: EchoPage.changedAt,
                                  pageShown: UIApplication.shared.applicationState != .background) {
            state.handSig = sig
            return now() - state.handStillSince >= Double(WatchSettings.handPause)
        }
        // 221: a caret blinking, the status bar's mark: still enough (nearlySameSignature)
        if sig.isEmpty || !XiaoLanMediaFind.nearlySameSignature(sig, state.handSig) {
            state.handSig = sig
            state.handStillSince = now()
            return false
        }
        return now() - state.handStillSince >= Double(WatchSettings.handPause)
    }

    /// 218 (user 12-02 22:20: 「屏幕共享斷了，能不能讓它自動開？」; 22:40, of the one click it takes with no picture of the
    /// screen: 「同意，當例外」): the sharing the system stopped, shared again by Echo — with no frame, so its clicks go where
    /// the pointer is reckoned to be (the one place a click is made unseen). Echo in front first: its Dock icon, where it was
    /// last seen, clicked; then a stream on what was shared before (no prompt, if iOS allows); else the system's sheet
    /// opened and its 「共享整个屏幕」 clicked (measured 12-02 21:43: the middle of the screen, 0.569 down). True: shared.
    static let shareWholeScreen = CGPoint(x: 0.5, y: 0.569)
    func paneReshare(attempt n: Int, dockSeen: Bool) async -> Bool {
        DebugLog.write("watch: the system stopped the sharing; Echo shares again by itself (try \(n) of 3)")
        // 224 (Echo 223, 12-04: the watch's windows cover the screen and the Dock stays down — never seen, so Echo in the
        // background was never clicked to the front; user 12-04: 「同意，點橫幅」): Echo's own notice posted, its banner
        // clicked where it comes down; the Dock's icon only if that did not bring Echo to the front
        // 227 (226 on the iPad 12-04 04:49Z: the last try's sheet still up over Echo made it 「inactive」, the banner was
        // posted and its click fell on the sheet's shade, cancelling it): the sheet of a try before still up is let go
        // first (its click came to nothing); then Echo, under it, is in front again
        if feed.requestingSharing {
            DebugLog.write("watch: the last try's sheet is still up over Echo; let go before this try")
            feed.stopNativeSharing()
            for _ in 0..<10 where UIApplication.shared.applicationState != .active { try? await Task.sleep(nanoseconds: 200_000_000) }
        }
        // 228 (227 on the iPad 12-04 06:05Z: Echo 「active」 after the owner's control center, so no banner — its window
        // still under WeChat's and WeCom's, the hover told nothing, the click made where the pointer was reckoned): the
        // banner clicked every try, active or not — it brings Echo's window over the others (clicked with Echo in front
        // already, it changes nothing)
        if await paneBannerToFront() { DebugLog.write("watch: Echo in front by its banner") }
        if UIApplication.shared.applicationState != .active {
            guard dockSeen, let at = XiaoLanRecall.echoDockAt else {
                DebugLog.write("watch: Echo's Dock icon not seen in the ten minutes before the sharing went; nothing clicked unseen")
                return false
            }
            do { try await pointer.reckonedTap(Double(at.x), Double(at.y)) } catch {  // 221
                DebugLog.write("watch: Echo's Dock icon not clicked: \(error.localizedDescription)")
                return false
            }
            for _ in 0..<15 where UIApplication.shared.applicationState != .active { try? await Task.sleep(nanoseconds: 200_000_000) }
            guard UIApplication.shared.applicationState == .active else {
                DebugLog.write(String(format: "watch: Echo's Dock icon clicked at (%.3f, %.3f); Echo not in front", Double(at.x), Double(at.y)))
                return false
            }
        }
        func back(_ seconds: Double) async -> Bool {
            let end = now() + seconds
            while now() < end {
                if feed.watchable { return true }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            return feed.watchable
        }
        if feed.resumeSharing(), await back(4) {
            DebugLog.write("watch: shared again with no prompt; the watch goes on")
            return true
        }
        guard !feed.watchable else { return true }
        // 225 (user 12-02: 「在 Echo 自己的頁面上要用 App 收到的滑鼠位置來對準」; 224 on the iPad 12-04: the unseen move down
        // to the sheet's button went 9% too far, the click fell under the sheet and cancelled it): the pointer put on the
        // button's place first by Echo's own window (its hover; Echo is in front, the sheet not yet up), then the sheet,
        // then a click where the pointer rests. Not brought there: the reckoned click as before.
        let aligned = await pointer.hoverAlign(Double(Self.shareWholeScreen.x), Double(Self.shareWholeScreen.y))
        feed.startNativeSharing()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        do {
            if aligned { try await pointer.clickInPlace() } else {
                try await pointer.reckonedTap(Double(Self.shareWholeScreen.x), Double(Self.shareWholeScreen.y))  // 221
            }
        } catch {
            DebugLog.write("watch: 「共享整个屏幕」 not clicked: \(error.localizedDescription)")
            return false
        }
        let ok = await back(5)
        DebugLog.write("watch: the system's sheet opened and 「共享整个屏幕」 clicked \(aligned ? "where Echo's window put the pointer" : "where it was measured, the pointer reckoned"): \(ok ? "shared again" : "still not shared")")
        if ok {
            // 227 (226 on the iPad 12-04, twice: once the sharing began, the system's 「屏幕共享 / 停止共享」 panel stayed
            // over Echo, its 停止共享 right under the pointer; a click at Echo's empty top, right of its title, took it
            // away both times): that click, seen (no click unseen)
            try? await Task.sleep(nanoseconds: 800_000_000)
            pointer.seenOnly = true
            pointer.seenStrict = true
            do { try await pointer.tap(Double(Self.sharePanelAway.x), Double(Self.sharePanelAway.y), aim: true) } catch {
                DebugLog.write("watch: the sharing's panel not clicked away: \(error.localizedDescription)")
            }
        }
        return ok
    }

    /// 265 (264 on the iPad, 12-18 09:44Z to 12-19 04:35Z: iPadOS, out of memory, stopped Echo itself — its JetsamEvent
    /// report: XiaoLan 141 MB, vm-compressor-space-shortage, WeChat at 800 MB and WeCom's ten web pages beside it;
    /// relaunched in the background, the watch waited for a sharing only a hand could start, nineteen hours; the owner
    /// opened Echo at 18:31Z and it still waited, for he had to press the sharing too): the sharing started by Echo with
    /// no click made unseen — only with Echo in front; the pointer put on 「共享整个屏幕」's place by what Echo's own
    /// window tells of it (hoverAlign), then the system's sheet, then a click where the pointer rests. Echo not in
    /// front, or its window telling nothing of the pointer: no sheet is opened and nothing is clicked. True: shared.
    func paneShareSeen(_ why: String, attempt n: Int) async -> Bool {
        guard CommandChannel.onPad(), board.connected, !feed.watchable else { return feed.watchable }
        if feed.requestingSharing {  // 227's: the sheet of a try before, still up over Echo, is let go first
            feed.stopNativeSharing()
            for _ in 0..<10 where UIApplication.shared.applicationState != .active { try? await Task.sleep(nanoseconds: 200_000_000) }
        }
        guard UIApplication.shared.applicationState == .active else {
            if XiaoLanPanes.shareSeenSays(n) {
                DebugLog.write("watch: \(why): Echo is not in front; no sheet opened, nothing clicked unseen (try \(n))")
            }
            return false
        }
        func back(_ seconds: Double) async -> Bool {
            let end = now() + seconds
            while now() < end {
                if feed.watchable { return true }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            return feed.watchable
        }
        if feed.resumeSharing(), await back(4) {
            DebugLog.write("watch: \(why): shared again with no prompt (try \(n))")
            return true
        }
        guard !feed.watchable else { return true }
        guard await pointer.hoverAlign(Double(Self.shareWholeScreen.x), Double(Self.shareWholeScreen.y)) else {
            DebugLog.write("watch: \(why): Echo's window told nothing of the pointer; no sheet opened, nothing clicked unseen (try \(n))")
            return false
        }
        feed.startNativeSharing()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        do { try await pointer.clickInPlace() } catch {
            DebugLog.write("watch: \(why): 「共享整个屏幕」 not clicked: \(error.localizedDescription)")
            return false
        }
        let ok = await back(5)
        DebugLog.write("watch: \(why): the system's sheet opened and 「共享整个屏幕」 clicked where Echo's window put the pointer (try \(n)): \(ok ? "shared again" : "still not shared")")
        if ok {
            // 227's: the system's 「屏幕共享 / 停止共享」 panel left over Echo is clicked away, seen
            try? await Task.sleep(nanoseconds: 800_000_000)
            pointer.seenOnly = true
            pointer.seenStrict = true
            do { try await pointer.tap(Double(Self.sharePanelAway.x), Double(Self.sharePanelAway.y), aim: true) } catch {
                DebugLog.write("watch: the sharing's panel not clicked away: \(error.localizedDescription)")
            }
        }
        return ok
    }
    /// 228 (227 on the iPad 12-04 07:46Z: a file's ＋ panel turned to its page 2, 文件 not found, the order given up with
    /// the panel left open — the next message, 「微信的＋面板开着（输入框下面是面板的图标），没有点」, not sent either): after
    /// a file order that failed, the panel still open in that app's window is closed by its ＋ — on page 2 as well
    /// (measured 12-04 16:10 KST: page 2 is 个人名片 文件 音乐, told as the panel; its ＋ closed it, 小藍's keyboard came up).
    func paneClosePlusPanel(_ app: XiaoLanOrders.App, _ state: inout PaneWatchState) async {
        guard let look = await paneFind(app, &state), XiaoLanGroups.plusPanel(look.rows),
              let top = XiaoLanGroups.plusPanelTop(look.rows), let px = WatchOCR.Pixels(look.crop),
              let bar = XiaoLanGroups.barOverPanel(px, top: top) else { return }
        DebugLog.write("watch: \(app.rawValue): a file's order failed with the ＋ panel open; its ＋ clicked to close it")
        _ = await paneTap(CGPoint(x: app == .wework ? 0.935 : 0.925, y: bar.y), in: look.rect, wide: 0.012, tall: 0.008)
        await feed.settled(quiet: 0.3, least: 0.3, most: 1.5)
    }

    /// 227: where a click takes the system's sharing panel away: Echo's empty top, right of its title.
    static let sharePanelAway = CGPoint(x: 0.6, y: 0.10)

    /// 224: Echo's own notice posted afresh (the one before taken off first, so this one comes down as a banner) and the
    /// banner clicked where the iPad brings banners down (XiaoLanPanes.reshareBanner), with no picture: the pointer is
    /// where it was reckoned to be. No banner there (notices off, a focus on): the click falls on the left window's empty
    /// title bar. True: Echo came to the front.
    func paneBannerToFront() async -> Bool {
        notifier.clearLinkAsks()
        notifier.post(.mirroring, title: "小蓝的屏幕共享停了",
                      body: "小蓝正在自己重新共享；没有恢复的话，请回到 Echo 重新共享整个屏幕。", run: "xiaolan-watch")
        try? await Task.sleep(nanoseconds: 1_000_000_000)  // the banner coming down
        let at = XiaoLanPanes.reshareBanner
        do { try await pointer.reckonedTap(Double(at.x), Double(at.y)) } catch {
            DebugLog.write("watch: Echo's banner not clicked: \(error.localizedDescription)")
            return false
        }
        for _ in 0..<15 where UIApplication.shared.applicationState != .active { try? await Task.sleep(nanoseconds: 200_000_000) }
        let front = UIApplication.shared.applicationState == .active
        DebugLog.write(String(format: "watch: Echo's banner clicked at (%.3f, %.3f): %@", Double(at.x), Double(at.y),
                              front ? "Echo in front" : "Echo not in front (no banner there?)"))
        return front
    }

    /// 218: a call coming in on `side` is waited out (75 s at the most — a call rings for a minute); true: none shows.
    func paneCallGone(_ side: Int, _ who: String) async -> Bool {
        var waited = 0.0
        while waited < 75 {
            guard let l = await paneLooks(side: side).first(where: { $0.side == side }), XiaoLanPanes.incomingCall(l.rows) else { return true }
            if waited == 0 { DebugLog.write("watch: \(who): a call is coming in on its window; waited out, nothing clicked") }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            waited += 1
        }
        return false
    }

    private func paneBack(_ look: PaneLook, _ who: String, refound: Bool = false) async -> Bool {
        var look = look
        guard await paneCallGone(look.side, who) else {  // 218: never a click on a call's card or page
            DebugLog.write("watch: \(who): a call still shows after 75 s; the back not clicked")
            return false
        }
        await paneNoticeGone(who)  // 218
        var waited = 0.0
        while WatchOCR.bannerShown(Array(look.rows.joined()), px: WatchOCR.Pixels(look.crop)), waited < 5 {
            // 188 (B45): what was taken for the banner is said (187: ten of these on WeChat, none on WeCom, two with nothing coming in)
            if waited == 0 {
                let p = WatchOCR.bannerPiece(Array(look.rows.joined()), px: WatchOCR.Pixels(look.crop))
                DebugLog.write("watch: \(who): a banner over the window's top; back after it goes (「\(p?.text ?? "")」 at y \(String(format: "%.3f", Double(p?.box.midY ?? 0))))")
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            waited += 0.5
            guard let l = await paneLooks(side: look.side).first(where: { $0.side == look.side }) else { break }
            look = l
        }
        var left: String?
        if case .chat(let t) = look.view { left = WatchOCR.titled(t).name }
        guard await paneBackClick(look, who, refound: refound) else {
            if !refound {
                XiaoLanPanes.backFailStreak += 1
                if XiaoLanPanes.backFailStreak >= 2 {
                    // 274: the pace table is kept. 251 put it back to its start here, and what a few weeks of moves had
                    // taught was gone for a pointer misread twice (12-28 04:18); every move and hop puts it right by itself.
                    pointer.forgetPosition()
                    XiaoLanPanes.backFailStreak = 0
                    DebugLog.write("watch: \(who): back failed twice; the pointer looked for anew")
                }
            }
            return false
        }
        XiaoLanPanes.backFailStreak = 0
        guard let left, !refound else { return true }
        await feed.settled(quiet: 0.3, least: 0.3, most: 1.5)
        guard let after = await paneLooks(side: look.side).first(where: { $0.side == look.side }) else { return true }
        if after.view == .list { XiaoLanPanes.BackSpot.worked(look.rect, side: look.side) }  // 268: learnt: here it goes back
        guard case .chat(let t) = after.view else { return true }
        if WatchReport.sameName(WatchOCR.titled(t).name, left) {
            // 268 (12-28 05:35: the arrow clicked three times beside itself, each taken for done; the owner: 「小藍的自主學習呢？
            // 爲什麽這種情況不自己學習」): the chat is still there, so that was not the arrow. Where it last worked is clicked instead.
            guard let good = XiaoLanPanes.BackSpot.instead(of: look.rect, side: look.side) else { return true }
            DebugLog.write("watch: \(who): back: the chat is still open: no arrow at \(String(format: "%.3f", Double(look.rect.minX))) from the side; clicked where it last worked (\(String(format: "%.3f", Double(good.minX))))")
            var again = after
            again.rect = good
            return await paneBackClick(again, who)
        }
        DebugLog.write("watch: \(who): back opened \(t), not the list (a banner clicked?); back once more, nothing read there")
        return await paneBackClick(after, who)
    }

    func paneBackClick(_ look: PaneLook, _ who: String, refound: Bool = false) async -> Bool {
        // 238 (XiaoLanMediaFind.liveCard): a live room has no back arrow — the host's avatar is there, and its page's back
        // is the live room again; it is left by the ✕ at its top right, clicked only with the pointer seen on it
        let signs = XiaoLanMediaFind.liveRoomSigns(look.rows)
        if look.view != .list, signs.watched || signs.talk,
           XiaoLanMediaFind.liveRoom(look.rows, chatGrey: WatchOCR.Pixels(look.crop).map(XiaoLanPanes.chatBackground) ?? false) {
            let close = XiaoLanPanes.fitted(XiaoLanMediaFind.liveRoomClose, to: look.rect)
            let done = await paneTap(close, in: look.rect, wide: 0.03, tall: 0.008)
            DebugLog.write("watch: \(who): a live room on the window; left by the ✕ at its top right: \(done ? "clicked" : "not clicked")")
            return done
        }
        // 242 (XiaoLanPanes.miniClose): a mini-program over WeChat's chat — no title, no back arrow — is closed by the ⊙
        // at its top right, clicked only with the pointer seen on it. 243 (the owner, 12-10: 「一起修了」): WeCom's too —
        // its mini-programs not yet seen on the iPad; no ⊙ was found on 242's 656 old frames of both apps, so a page with
        // another close is left as before (the back arrow)
        if look.view == .unknown, let px = WatchOCR.Pixels(look.crop),
           let close = XiaoLanPanes.miniClose(px, frameWidth: Double(px.w) / max(Double(look.rect.width), 0.01)) {
            let done = await paneTap(close, in: look.rect, wide: 0.02, tall: 0.006)
            DebugLog.write("watch: \(who): a mini-program on the window; closed by its ⊙ at its top right (\(String(format: "%.3f, %.3f", close.x, close.y))): \(done ? "clicked" : "not clicked")")
            return done
        }
        // 288 (XiaoLanPanes.pictureOpen): a picture over the window has no arrow; closed by a click on it
        if look.view != .list, let px = WatchOCR.Pixels(look.crop), XiaoLanPanes.pictureOpen(px, look.rows) {
            let onIt = XiaoLanPanes.pictureTurn(last: XiaoLanPanes.pictureLast[look.side], now: now())
            XiaoLanPanes.pictureLast[look.side] = (onIt, now())
            if onIt {
                let at = XiaoLanPanes.pictureShut(wework: who == XiaoLanOrders.App.wework.rawValue, width: Double(look.rect.width))
                let done = await paneTap(at, in: look.rect, wide: 0.1, tall: 0.04)
                DebugLog.write("watch: \(who): a picture over the window, no arrow on it; clicked to close it: \(done ? "clicked" : "not clicked")")
                return done
            }
        }
        let arrow = XiaoLanPanes.onScreen(XiaoLanPanes.fitted(XiaoLanPanes.back, to: look.rect), in: look.rect)  // 218: its distance from the window's corner, whatever the window's size
        // 209: a hop to the arrow from where the pointer is seen goes to where a click lands on it (Pointer.padClickOffset)
        // 215: the hop's click is aimed where the straight tap's is (XiaoLanPanes.backClick), inside the box it is
        // judged by, not on that box's upper edge
        let arrowAim = Pointer.padAim(XiaoLanPanes.backClick(arrow))
        // 187 (user 11-26: "從A點到B點，停頓一下，然後再到C點…中間為什麼要停頓，而不是直接就點過去"; B33, Echo 186, 11-26:
        // the blind hop up from the stop below the arrow fell short with 辅助触控's speed-up and clicked the top message's
        // avatar, its 客户详情 opened twice): straight to the arrow, clicked only with the pointer seen on it (every click by
        // a window's top is); not seen there, the stop below it as before.
        if !refound {
            let windows = await paneWindowCount()
            let t = now()
            // 188 (B44): the arrow's own size; 187's first stops at 0.014 and 0.035 for 0.029 were on it (the user saw)
            // 189 (N12): a first stop seen near the arrow (within 0.1) is the short hop's start, as the stop below it is
            pointer.seenOff = nil
            pointer.hopFromSeen = 0.1
            // 202 (Echo 201 11-28 21:03: the arrow clicked at (0.015, 0.041) — within 187's ±0.02 / ±0.012 — and WeChat's
            // window came out narrower: iPadOS's window buttons, three dots at a window's top left (~0.02 down), are just
            // over the arrow): aimed a little lower and right, clicked only 0.050–0.060 down, never up toward the dots
            // 205 (measured 11-29 16:12 on WeChat's arrow, at (0.030, 0.051), to see whether this could be wider: clicks
            // seen at (0.019, 0.061) and (0.044, 0.061) went back; at (0.033, 0.066), (0.029, 0.072) and (0.062, 0.058)
            // nothing): the arrow takes a click to about 0.061 down and 0.05 across — what is taken here already
            let aimAt = XiaoLanPanes.backClick(arrow)
            let direct = await paneSeenTap(aimAt, half: (0.012, 0.005), beforeClick: { await self.paneBannerGone(look.side, who) })  // 217
            pointer.hopFromSeen = nil
            if direct {
                DebugLog.write("watch: \(who): back: " + String(format: "straight to the arrow (%.3f, %.3f), seen on it", Double(arrow.x), Double(arrow.y)))
                if windows == 2, await paneWindowCount(after: t) == 1 {
                    await paneWindowGoneAfterBack()  // 221
                    return false
                }
                return true
            }
            if let first = pointer.seenOff {
                pointer.seenOff = nil
                // 215 (Pointer.seenStill; 12-02: the first stop was read with the pointer under way, and the hop from
                // there went past the arrow): the first stop looked at again at rest. On the arrow already, clicked
                // where it rests, no hop; else the hop starts from where it rests; not seen at rest, nothing is
                // clicked this round.
                guard let s = await pointer.seenStill(Double(arrowAim.x), Double(arrowAim.y), window: 0.15) else {
                    DebugLog.write("watch: \(who): back: " + String(format: "the first stop, read at (%.3f, %.3f), is not seen at rest; nothing clicked this round",
                                                                    Double(first.x), Double(first.y)))
                    return false
                }
                if XiaoLanPanes.hopOnArrow(s, arrow: arrow) {
                    DebugLog.write("watch: \(who): back: " + String(format: "the first stop read at (%.3f, %.3f), at rest at (%.3f, %.3f), on the arrow (%.3f, %.3f), seen on it; clicked there",
                                                                    Double(first.x), Double(first.y), Double(s.x), Double(s.y), Double(arrow.x), Double(arrow.y)))
                    await paneBannerGone(look.side, who)  // 217
                    do { try await pointer.clickInPlace() } catch {
                        DebugLog.write("watch: \(who): back: the click failed: \(error.localizedDescription)")
                        return false
                    }
                } else {
                    guard await paneHopClick(from: s, to: arrowAim, arrow: arrow, side: look.side, who) else { return false }  // 214
                    DebugLog.write("watch: \(who): back: " + String(format: "the first stop seen at (%.3f, %.3f), then the short hop to the arrow (%.3f, %.3f), seen on it",
                                                                    Double(s.x), Double(s.y), Double(arrow.x), Double(arrow.y)))
                }
                if windows == 2, await paneWindowCount(after: t) == 1 {
                    await paneWindowGoneAfterBack()  // 221
                    return false
                }
                return true
            }
        }
        for stage in XiaoLanPanes.backStages {
            let s = XiaoLanPanes.onScreen(stage, in: look.rect)
            do { try await pointer.point(Double(s.x), Double(s.y), aim: true, rehome: false) } catch {
                DebugLog.write("watch: \(who): back: pointer not placed below the arrow: \(error.localizedDescription)")
                continue
            }
            guard pointer.aimSaw else { continue }
            let windows = await paneWindowCount()
            let t = now()
            guard await paneHopClick(from: s, to: arrowAim, arrow: arrow, side: look.side, who) else { return false }  // 214
            DebugLog.write("watch: \(who): back: pointer seen at "
                + String(format: "(%.3f, %.3f), then up to the arrow (%.3f, %.3f), seen on it", Double(s.x), Double(s.y), Double(arrow.x), Double(arrow.y)))
            if windows == 2, await paneWindowCount(after: t) == 1 {
                await paneWindowGoneAfterBack()  // 221
                return false
            }
            return true
        }
        if !refound {
            // 185 (B20, Echo 184, 11-26: the first back had gone through; the second's search for the pointer under the
            // arrow clicked a list row, 主人 opened and its new 你好 became history): on its list already, done.
            if let l = await paneLooks(side: look.side).first(where: { $0.side == look.side }), l.view == .list {
                DebugLog.write("watch: \(who): back: the window is on its list already; nothing more clicked")
                return true
            }
            DebugLog.write("watch: \(who): back: pointer not seen below the arrow; finding it first, then once more")
            pointer.forgetPosition()
            return await paneBackClick(look, who, refound: true)
        }
        DebugLog.write("watch: \(who): back: pointer not seen below the arrow; nothing clicked by the window's top")
        return false
    }

    /// 214 (Echo 213 12-01 00:30–02:10: thirty short hops clicked unseen, two missed — WeChat's top clicked, its chat
    /// scrolled to the top, an order lost; twenty-seven clicks seen on the arrow, none missed; user 12-01 「改」): the
    /// short hop from where the pointer was seen to the arrow — the same move, no stop on the way — then a look where it
    /// rests (the frame at rest, no nudge, ~0.2 s); clicked in place only when seen on the arrow
    /// (XiaoLanPanes.hopOnArrow: its box, and what the iPad showed of it). Not seen there, nothing is clicked by the window's top this round: the next round
    /// backs again (an order's back says 「返回键旁看不到鼠标，没有点」, as when it is not seen below the arrow).
    private func paneHopClick(from s: CGPoint, to aim: CGPoint, arrow: CGPoint, side: Int, _ who: String) async -> Bool {
        if let f = feed.frame, let px = WatchOCR.Pixels(f), XiaoLanPanes.onWindowControl(aim, px) {  // 219
            DebugLog.write("watch: \(who): back: the arrow's place is the window's own control (its three dots); nothing clicked")
            return false
        }
        let start = pointer.padPlace ?? s
        do { try await pointer.moveBy(Double(aim.x - s.x), Double(aim.y - s.y)) } catch {
            DebugLog.write("watch: \(who): back: the short hop failed: \(error.localizedDescription)")
            return false
        }
        let rest = await pointer.seenStill(Double(aim.x), Double(aim.y))  // 215: at rest by two frames, not by 0.2 s of quiet
        if let rest { pointer.hopTaught(from: start, to: rest) }  // 274
        guard let seen = rest, XiaoLanPanes.hopOnArrow(seen, arrow: arrow) else {
            let where_ = rest.map { String(format: "seen at (%.3f, %.3f)", Double($0.x), Double($0.y)) } ?? "not seen"
            DebugLog.write("watch: \(who): back: " + String(format: "after the short hop to (%.3f, %.3f) the pointer is %@; nothing clicked this round",
                                                            Double(aim.x), Double(aim.y), where_))
            return false
        }
        // kept for the record: where each hop rests, to see the box against after the build
        DebugLog.write("watch: \(who): back: " + String(format: "after the short hop to (%.3f, %.3f) the pointer seen at (%.3f, %.3f), on the arrow",
                                                        Double(aim.x), Double(aim.y), Double(seen.x), Double(seen.y)))
        await paneBannerGone(side, who)  // 217
        do { try await pointer.clickInPlace() } catch {
            DebugLog.write("watch: \(who): back: the click failed: \(error.localizedDescription)")
            return false
        }
        return true
    }

    /// 198 (user 11-28: 「斷鏈后重連…點一下讓他變成開始守候再點一下，兩個微信就可以跳出來了」; measured 05:41: the
    /// watch started with Echo in front opened wxwork:// then weixin://, both came back side by side — 05:37's way by
    /// 辅助触控 and the Dock had brought WeCom alone): the sharing back with Echo still up (in front, or under the share
    /// sheet), both apps are opened by their URLs at once, as a start of the watch does; the Dock's way stays the fallback.
    private func paneShareBackOpen(_ state: inout PaneWatchState) async {
        guard UIApplication.shared.applicationState != .background else { return }
        var opened: [String] = []
        for link in ["wxwork://", "weixin://"] where WatchSettings.opens(link) {  // 200, 218
            guard let url = URL(string: link) else { continue }
            CommandChannel.lastActedAt = Date().timeIntervalSince1970  // 219: Echo's own doing, no hand's

            let ok = await UIApplication.shared.open(url)
            opened.append("\(link) \(ok ? "yes" : "no")")
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        DebugLog.write("watch: screen sharing back with Echo up; opened by URL as a start of the watch does: \(opened.joined(separator: ", "))")
        (state.hopped, state.frontSince, state.lastHop) = (true, nil, now())
    }

    /// 198 (Echo 197 11-28 05:17–05:26: WeChat's list scrolled past its search bar, 测试群 on top with its mark unseen,
    /// 「微信 (1)」 on the title; user 「下次遇到這個場景要麽能進去，要麽拉下來」): the list pulled down by a short slow drag
    /// (0.08 of the window: its search bar's height, short of WeChat's pull-down panel), at most 3 times in 2 minutes and
    /// 15 s apart (an unread row further down is not brought up by it).
    private func panePullList(_ look: PaneLook, _ app: XiaoLanOrders.App, _ unread: Int, _ state: inout PaneWatchState) async {
        let t = now()
        let recent = (state.pulled[look.side] ?? []).filter { t - $0 < 120 }
        state.pulled[look.side] = recent
        guard recent.count < 3, t - (recent.last ?? -Double.infinity) > 15 else { return }
        state.pulled[look.side] = recent + [t]
        DebugLog.write("watch: \(app.rawValue): its title says \(unread) unread, no row marked in view; the list pulled down a little")
        let ends = XiaoLanPanes.dragEnds(CGPoint(x: 0.5, y: 0.35), CGPoint(x: 0.5, y: 0.43))  // 205: from another spot each time
        let a = XiaoLanPanes.onScreen(ends.a, in: look.rect)
        let b = XiaoLanPanes.onScreen(ends.b, in: look.rect)
        do { try await pointer.swipe(Double(a.x), Double(a.y), Double(b.x), Double(b.y), hold: true) } catch {
            DebugLog.write("watch: \(app.rawValue): the pull failed: \(error.localizedDescription)")
        }
    }

    /// 288: a side whose page the backs do not leave; the server is told (watchSaid's "covered") until its list or a chat shows.
    private func paneStuck(_ side: Int, _ stuck: Bool) {
        guard watchStuck.contains(side) != stuck else { return }
        if stuck { watchStuck.insert(side) } else { watchStuck.remove(side) }
        DebugLog.write("watch: side \(side): \(stuck ? "not got off this page; tried again every ten minutes, and the server told" : "back on its list or a chat")")
    }

    private func paneHandle(_ look: PaneLook, _ state: inout PaneWatchState) async {
        if let app = XiaoLanPanes.app(look.rows) { state.apps[look.side] = app }
        if look.view == .list {  // 204; 205: a list ends it
            (state.titleless[look.side], state.titlelessBacks[look.side]) = (nil, nil)
            paneStuck(look.side, false)  // 288
        }
        if XiaoLanPanes.plusMenu(look.rows) { await paneCloseMenu(look); return }  // 183
        // 213: a window left on another tab of its bar (通讯录, 工作台, 发现, 我): its first tab clicked, 5 s apart at most;
        // its rows there are no chats and are not looked at
        if look.view == .list, let px = WatchOCR.Pixels(look.crop), let first = XiaoLanPanes.otherTab(look.rows, px) {
            let t = now()
            if t - (state.tabBack[look.side] ?? -Double.infinity) >= 5 {
                state.tabBack[look.side] = t
                DebugLog.write("watch: side \(look.side) is on another tab of its bar (「\(XiaoLanPanes.titleLine(look.rows))」); its first tab clicked")
                _ = await paneTap(first, in: look.rect, wide: 0.04, tall: 0.012)
            }
            return
        }
        switch look.view {
        case .list:
            state.quietSince[look.side] = nil
            state.openChat[look.side] = nil  // 189 (N20)
            state.systemOpen.remove(look.side)  // 184
            guard let app = state.apps[look.side], let image = UIImage(data: look.crop)?.cgImage else { return }
            // 238: a service account's row (its name in WeChat's blue) is no chat: opened as a news account is, to
            // take its mark off, its pictures and cards not looked at, nothing reported (XiaoLanPanes.serviceName)
            let listPx = app == .wechat ? WatchOCR.Pixels(look.crop) : nil
            let service: (CGRect) -> Bool = { box in listPx.map { XiaoLanPanes.serviceName($0, box) } ?? false }
            let redCheck: (CGRect) -> Double = { Vision.redShare(image, in: $0) }
            let shapeCheck: (CGRect) -> Double = { Vision.markRedShare(image, in: $0) }
            let rawMarks = XiaoLanPanes.marked(look.rows, red: redCheck, service: service, shape: shapeCheck)  // 243
            // 240 (XiaoLanPanes.BareMark): a bare mark still on its row at the first look at the list after its chat
            // was opened is no unread mark (its picture's own red): the row is left with it while its line is the same
            let listAt = now()
            for (key, mark) in state.bareMarks where !mark.checked && key.hasPrefix("\(app.rawValue)|") {
                let name = String(key.dropFirst(app.rawValue.count + 1))
                state.bareMarks[key] = XiaoLanPanes.bareMarkLooked(mark, marked: rawMarks.contains { $0.name == name }, now: listAt)
            }
            var skippedBlacklisted = false
            for m in rawMarks where WatchSettings.isNeverReply(m.name) {
                // 247 (owner 12-11): blacklisted chats (never_reply) are never tapped or opened at all
                skippedBlacklisted = true
                let key = "\(app.rawValue)|\(m.name)"
                if state.bareMarkSaid.insert("bl|\(key)").inserted {
                    DebugLog.write("watch: \(app.rawValue): \(m.name) is on the blacklist (never_reply); left unopened")
                }
            }
            var leftBareNames: Set<String> = []
            for (key, mark) in state.bareMarks where key.hasPrefix("\(app.rawValue)|") {
                let name = String(key.dropFirst(app.rawValue.count + 1))
                if XiaoLanPanes.bareMarkLeft(mark, preview: XiaoLanPanes.previewText(look.rows, of: name), now: listAt) {
                    leftBareNames.insert(name)
                    if rawMarks.contains(where: { $0.name == name }), state.bareMarkSaid.insert(key).inserted {
                        DebugLog.write("watch: \(app.rawValue): \(name)'s mark stayed after its chat was opened, its line the same: no unread mark (its picture's own red?); left with it")
                    }
                }
            }
            var skippedThrottled = false
            let elsewhere = app == .wechat && WatchSettings.readElsewhere()
            if elsewhere { watchStatus = "台式机在读个人微信，小蓝只收发、点红点" }
            if app == .wechat {  // 266
                for m in rawMarks where !WatchSettings.isNeverReply(m.name) && !leftBareNames.contains(m.name) {
                    let preview = XiaoLanPanes.previewText(look.rows, of: m.name)
                    var what = WatchSettings.deskMark(m.name, preview: preview, markedFor: listAt - (state.markSeen["wechat|\(m.name)"] ?? listAt))
                    // taken off a moment ago and there again on the same line: its picture's own red, or not taken off
                    if what == .clear, let last = state.deskCleared[m.name], last.preview == preview, listAt - last.at < 600 { what = .wait }
                    switch what {
                    case .clear:
                        state.deskCleared[m.name] = (preview, listAt)
                        await paneClearMark(m, look, app, &state)
                        return
                    case .wait:
                        cloudSync.coveredWanted = true
                        leftBareNames.insert(m.name)
                        skippedThrottled = true
                    case .read: break
                    }
                }
            }
            var throttledQuietGroups: Set<String> = []
            let quietFor = XiaoLanPanes.quietCooldown(desktopReads: WatchSettings.readElsewhere(at: now()))  // 286
            for m in rawMarks where !WatchSettings.isNeverReply(m.name) && !leftBareNames.contains(m.name) {
                let key = "\(app.rawValue)|\(m.name)"
                let preview = XiaoLanPanes.previewText(look.rows, of: m.name)
                if XiaoLanPanes.shouldThrottleQuietGroup(
                    isGroup: state.knownGroups.contains(key),
                    isChimeIn: WatchSettings.isChimeInGroup(m.name),
                    preview: preview,
                    lastReadAt: state.readAt[key],
                    now: listAt,
                    cooldown: quietFor
                ) {
                    throttledQuietGroups.insert(m.name)
                    skippedThrottled = true
                    if state.quietGroupWaitSaid.insert(key).inserted {
                        let elapsed = Int(listAt - (state.readAt[key] ?? listAt))
                        DebugLog.write("watch: \(app.rawValue): \(m.name) (quiet group) read \(elapsed) s ago; waiting to batch-learn (\(Int(quietFor)) s cooldown)")
                    }
                } else {
                    state.quietGroupWaitSaid.remove(key)
                }
            }
            // 248/251: exclude blacklisted, bare-mark, and quiet-learning-throttled rows BEFORE deciding whether shaped
            // is empty so they never block 244's red-avatar fallback or another chat's unread count.
            let marks = XiaoLanPanes.marked(look.rows, red: redCheck, service: service, shape: shapeCheck,
                                            ignore: { WatchSettings.isNeverReply($0) || leftBareNames.contains($0) || throttledQuietGroups.contains($0) })
            let hits = app == .wechat ? paneLeaveToWeCom(marks, look.rows, &state) : marks  // 188
            var next = PaneTurns.first(hits, seen: { state.markSeen["\(app.rawValue)|\($0)"] ?? now() })
            // 188; 193 (N52): opened again for its list line, no mark: only what follows the last line read there is new
            var missed = false
            // 245: WeCom groups' marks waiting (up to 3 minutes now, not 8 s) keep nothing else waiting: a line come into
            // a chat while it was open is still looked for, and news accounts still opened
            if next == nil, !elsewhere, let m = paneMissedLine(look, app, &state) {
                next = m
                missed = true
            }
            guard let hit = next else {
                // 183 (user 11-25: "所有紅點都要消失"): no chat marked: a news or team account's mark is opened, read
                // into the notices (never reported), and the window goes back to its list.
                if let news = XiaoLanPanes.systemMarked(look.rows, red: { Vision.redShare(image, in: $0) }).first {
                    await paneOpenSystem(news, look, app, &state)
                    return
                }
                // 238 (K米 on 12-09: a new line from it at every visit, its mark back each time, opened nine times in two
                // hours): a service account is opened for its mark as a news account is; its mark back within six hours
                // of that, it is left with its mark, said once
                let t = now()
                let system = XiaoLanPanes.systemMarked(look.rows, red: { Vision.redShare(image, in: $0) }, service: service)
                if let account = system.first(where: { t - (state.systemOpenedAt["\(app.rawValue)|\($0.name)"] ?? -Double.infinity) >= Self.systemAgain }) {
                    state.systemOpenedAt["\(app.rawValue)|\(account.name)"] = t
                    await paneOpenSystem(account, look, app, &state)
                    return
                }
                for left in system where state.systemLeftSaid.insert("\(app.rawValue)|\(left.name)").inserted {
                    DebugLog.write("watch: \(app.rawValue): \(left.name)'s mark is back after it was opened (a service account); left with its mark")
                }
                // 198: the title says some are unread, no row in view is marked (the list scrolled past its top): pulled
                // down a little, read again on the next pass
                // 238: the unread of accounts left with their mark stay in the title's number: with such a row in view
                // the number is theirs, and the list is pulled only once the number is more than that
                if marks.isEmpty, let n = XiaoLanPanes.titleUnread(look.rows), n > 0 {
                    if !system.isEmpty || skippedBlacklisted || skippedThrottled {
                        state.systemLeftTitle[look.side] = n
                    } else if n > (state.systemLeftTitle[look.side] ?? 0) {
                        await panePullList(look, app, n, &state)
                    } else {
                        state.systemLeftTitle[look.side] = n
                    }
                }
                return
            }
            // 191 (user 11-27: 「一個未讀，兩個未讀…一二三四那種的」): the number on its mark, read before the row is opened
            var markCount: Int?
            if !missed {
                markCount = await paneMarkCount(look, name: hit.name)
                DebugLog.write("watch: \(app.rawValue): red mark on \(hit.name)\(markCount.map { " (\($0) unread)" } ?? " (its number not read)"); opening it")
            }
            // 245: the server told a chat is about to be read (its model readied meanwhile, ~4 s before the line comes)
            if !missed { (app == .wework ? weworkTool : chatTool).headsUp() }
            guard await paneTap(hit.at, in: look.rect, tall: Self.rowTall) else { return }
            // 193 (N58): a title that only says 「对方正在输入…」 is the chat clicked
            var opened = await paneLook(look.side, after: now()) { l in
                if case .chat(let t) = l.view {
                    return WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: hit.name) || XiaoLanPanes.typingTitle(t)
                            || (app == .wechat && GroupRoute.generic(WatchOCR.titled(t).name))
                }
                return false
            }
            // 210 (Echo 209 11-30 23:14, WeCom: a banner over the window's top as the chat opened — its words read as the
            // title, a chat 「去。请看一下这个聊天，需要话」 made up, read and reported): waited out, 5 s at most, looked at again
            if let o = opened, WatchOCR.bannerShown(Array(o.rows.joined()), px: WatchOCR.Pixels(o.crop)) {
                DebugLog.write("watch: \(app.rawValue): \(hit.name): a banner over the window's top as it opened; looked at again once it goes")
                var waited = 0.0
                while waited < 5 {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    waited += 0.5
                    guard let l = await paneLooks(side: look.side).first(where: { $0.side == look.side }) else { break }
                    opened = l
                    if !WatchOCR.bannerShown(Array(l.rows.joined()), px: WatchOCR.Pixels(l.crop)) { break }
                }
            }
            // 253 (owner 12-11, Echo 252 09:18Z: a second banner stayed past 5 s and its text 「STUDY_GROUP_EXAMPLE」 was
            // taken for Ai课程售后群's title, sending Ai课程售后群's reply into DEMO_COMMUNITY): NEVER read a chat's title while a
            // banner is still covering the top bar — defer to the next pass until the banner is completely gone.
            if let o = opened, WatchOCR.bannerShown(Array(o.rows.joined()), px: WatchOCR.Pixels(o.crop)) {
                DebugLog.write("watch: \(app.rawValue): \(hit.name): banner still over the top after 5 s; deferring read until it clears")
                if !missed { state.markTapped[look.side] = now() }
                return
            }
            guard let chat = opened, case .chat(let shownTitle) = chat.view else {
                DebugLog.write("watch: \(app.rawValue): \(hit.name) did not open (title not seen)")
                // 198 (B8, Echo 197 11-28 15:40: 测试群's row clicked, nothing opened, the same spot clicked again opened it):
                // what showed, kept to see why (Documents/diagnostics, the last ten)
                var shown = opened
                if shown == nil { shown = await paneLooks(side: look.side).first(where: { $0.side == look.side }) }
                if let shown { WatchChatOpen.keepFrame(shown.crop) }
                if !missed { state.markTapped[look.side] = now() }  // 184 (C13): a chat seen there next counts as opened by its mark
                return
            }
            var title = shownTitle
            if XiaoLanPanes.typingTitle(title) {
                DebugLog.write("watch: \(app.rawValue): \(hit.name) opened, its title reads 「\(title)」 (typing); read as \(hit.name) (N58)")
                title = hit.name
            }
            let same = WatchChatOpen.sameChat(WatchOCR.titled(title).name, listName: hit.name)
            if !same {
                // 184 (C13; Echo 183, 11-26: WeCom's list moved as a private line came in; 企微测试群's row opened 主人's
                // chat, "did not open", and on the next pass its line was "history starts here", never reported): the
                // chat that did open is read as opened by a mark (its last lines), if it is a chat of the app at all.
                guard let px = WatchOCR.Pixels(chat.crop), XiaoLanPanes.chatBackground(px) || XiaoLanPanes.weworkBar(chat.rows) else {
                    DebugLog.write("watch: \(app.rawValue): \(hit.name) did not open (\(title) shows, no chat)")
                    return
                }
                DebugLog.write("watch: \(app.rawValue): \(hit.name)'s row opened \(title) (the list moved); read as opened by its mark")
            }
            let markSender = same ? XiaoLanPanes.previewSender(look.rows, of: hit.name) : nil
            let markPreview = same ? XiaoLanPanes.previewText(look.rows, of: hit.name) : nil
            if same && markPreview == nil { DebugLog.write("watch: \(app.rawValue): \(hit.name): its preview was not read on the list") }
            // 240 (XiaoLanPanes.BareMark): opened by a bare mark, its chat seen open: the next look at the list says
            // whether the mark went; a mark with its number read is an unread chat's
            if same, !missed {
                let key = "\(app.rawValue)|\(hit.name)"
                if markCount == nil {
                    state.bareMarks[key] = XiaoLanPanes.bareMarkOpened(state.bareMarks[key], preview: markPreview, now: now())
                } else {
                    state.bareMarks[key] = nil
                }
                state.bareMarkSaid.remove(key)
            }
            // 188 (B45): a window not read (a banner over its top) is looked at again, a second apart, for up to 6 s (a
            // banner stays ~5 s); the other window waits meanwhile, so the line that came first is answered first. The
            // last try takes the mark's preview if the window still cannot be read.
            // A tapped row is a hint only. Verify the source bubble again at send time.
            let rowHint: String? = app == .wechat && GroupRoute.generic(WatchOCR.titled(title).name)
                && XiaoLanPanes.entries(look.rows).filter({ $0.name == hit.name }).count == 1 ? hit.name : nil
            var current = (look: chat, title: title)
            for attempt in 0..<7 {
                let done = paneRead(app, current.look, title: current.title, fromMark: !missed, markSender: markSender,
                                    markPreview: markPreview, markCount: markCount, lastTry: attempt == 6, missed: missed, listHint: rowHint, &state)
                if done >= 0 { break }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                let name = WatchOCR.titled(title).name
                guard let again = await paneLook(look.side, after: now(), until: { l in
                    if case .chat(let t) = l.view { return WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: name) || XiaoLanPanes.typingTitle(t) }
                    return false
                }), case .chat(let t) = again.view,
                      WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: name) || XiaoLanPanes.typingTitle(t) else {
                    DebugLog.write("watch: \(app.rawValue): \(name) is no longer in its window; its preview's line taken")
                    _ = paneRead(app, current.look, title: current.title, fromMark: !missed, markSender: markSender,
                                 markPreview: markPreview, markCount: markCount, lastTry: true, missed: missed, &state)
                    break
                }
                current = (again, XiaoLanPanes.typingTitle(t) ? title : t)
            }
            // 196 (N88, 测试群 on the iPad 11-28 01:20: 「2」 came onto the window a second after the read, as 小藍's keyboard
            // rose and pushed the chat up, sat over my answers when read again after the sends, and was never reported;
            // user: 「回覆前再讀一次」): once the window has settled, read once more before any answer, going on from the
            // read just made (its last lines are still there)
            if !missed {
                try? await Task.sleep(nanoseconds: 500_000_000)
                let name = WatchOCR.titled(current.title).name
                // speed: a window unchanged since that read is not read by OCR again (the look kept for it, reuse)
                if let again = await paneLooks(after: now(), side: look.side, reuse: true).first(where: { $0.side == look.side }),
                   case .chat(let t) = again.view,
                   WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: name) || XiaoLanPanes.typingTitle(t) {
                    let more = paneRead(app, again, title: current.title, fromMark: false, justRead: true, &state)
                    if more > 0 { DebugLog.write("watch: \(app.rawValue): \(name): \(more) more came in right after the read (N88)") }
                    if more >= 0 { current.look = again }
                }
            }
            paneNoteReplyField(current.look, &state)  // 189 (speed)
            await paneMediaRun(&state)  // 188; 193 (N63): what came in meanwhile is read after it
            state.quietSince[look.side] = now()
        case .chat(let title):
            // 187 (user 11-27: a sheet over the chat — "點那個叉…都可以把這個聊天框給它關掉"): another chat open over this one
            // as a sheet (a banner clicked) is closed by its ✕ first; nothing under it or in it is read.
            // 202 (Echo 201 11-28 22:13): a long-press menu left up is closed first — a click under it lands on its 删除 —
            // and a sheet asking to delete or recall is cancelled by its 取消, never clicked at a 「✕」 spot
            if XiaoLanMediaFind.menuBand(look.rows) != nil {
                DebugLog.write("watch: \(title): a long-press menu up; closed first, nothing read")
                _ = await paneClosePressMenu(look)
                return
            }
            if let px = WatchOCR.Pixels(look.crop), XiaoLanPanes.sheetClose(px) != nil, let cancel = XiaoLanPanes.actionSheetCancel(look.rows) {
                DebugLog.write("watch: \(title): a sheet asking to delete or recall over it; its 取消 clicked, nothing read")
                _ = await paneTap(cancel, in: look.rect, wide: 0.1, tall: 0.012)
                return
            }
            if let px = WatchOCR.Pixels(look.crop), let close = XiaoLanPanes.sheetClose(px) {
                // 236 (user 12-08: 「該回回嘛，半屏就半屏的回」): the sheet's chat is not closed unread — its opening took
                // its red mark away, so its lines were lost; it is made the window's page and read as a chat its mark opened
                if await paneSheetOpen(look, close: close, under: title, &state) { return }
                DebugLog.write("watch: \(title): another chat open over it as a sheet (a banner clicked?); closed by its ✕, nothing read")
                if let app = state.apps[look.side] { paneSheetNoteLeft(look, close: close, app: app, &state) }
                _ = await paneSeenTap(XiaoLanPanes.onScreen(close, in: look.rect), half: (0.015, 0.012))
                return
            }
            // 180 (Echo 178, 11-25): a chat of WeChat or WeCom has their grey background; the Settings app's 键盘 page
            // was taken for a chat and its back arrow tapped. Any other window is left alone.
            // 182: WeCom's quick bar tells its chats too (11-26: WeCom in 企微测试群 was left alone for minutes).
            // 198 (B12): 小藍's own keyboard over a window of theirs (its app known from its list) hides the chat's grey and
            // WeCom's quick bar: put down first, the window read on the next pass
            if CandidatePicker.ourKeyboardShown(rows: look.rows), state.apps[look.side] != nil,
               now() - (state.ourKeyboardDown[look.side] ?? 0) > 5 {
                state.ourKeyboardDown[look.side] = now()
                DebugLog.write("watch: \(title): 小藍's keyboard up over it; put down first (B12)")
                _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
                _ = await smallKeyboard(up: false, within: 1.0)
                return
            }
            // 213 (Echo 212 11-30 15:41, the owner away: WeCom's side drawer open — its ≡ sits at the list's top left, where
            // a chat's back arrow is; a back clicked on the list opens it — 「a window shows 主人＞, no chat of WeChat or
            // WeCom; left alone」 for good, WeCom unwatched, an order 「屏幕上没有企业微信的窗口」; an arrow's click there
            // opens the owner's profile): closed by a click on the strip of the list beside it, never inside it
            if await paneCloseDrawer(look) { return }
            guard let px = WatchOCR.Pixels(look.crop), XiaoLanPanes.chatBackground(px) || XiaoLanPanes.weworkBar(look.rows) else {
                if state.notChat[look.side] != title {
                    state.notChat[look.side] = title
                    DebugLog.write("watch: a window shows \(title), no chat of WeChat or WeCom; left alone")
                }
                // 205 (Echo 204 11-29 15:22: WeChat's window on an article scrolled down — its words at the top read as
                // a title — was left alone for good, WeChat unwatched): one of the two windows whose app was told from
                // its list, on such a page for 30 s, is taken back by its arrow, a minute apart, three times at most
                // (another app's window — Settings, 180 — has no app told and is still left alone)
                if look.side != 2, let shown = state.apps[look.side], !WatchSettings.leftAlone(shown) {
                    let t = now()
                    let since = state.titleless[look.side] ?? t
                    state.titleless[look.side] = since
                    let backs = state.titlelessBacks[look.side] ?? (n: 0, at: -Double.infinity)
                    // 209 (Echo 208 11-29 21:00: an article scrolled to its end, its bar hidden — the first back only took it
                    // to its top; the next came 3 minutes on, WeCom's jobs between): again 10 s after a back, not a minute
                    // 211 (Echo 210 11-30 01:41: a 朋友圈 picture left open — its three backs took it to the album, the profile,
                    // then 聊天详情, one short of the chat, and WeChat was left there unwatched): six at most, a page further
                    // back each time
                    if t - since >= 30, XiaoLanPanes.pageBackDue(tries: backs.n, sinceLast: t - backs.at) {  // 288: no last try
                        state.titlelessBacks[look.side] = (backs.n + 1, t)
                        paneStuck(look.side, XiaoLanPanes.pageStuck(tries: backs.n + 1))
                        DebugLog.write("watch: side \(look.side) on a page that is no chat for \(Int(t - since)) s; back by its arrow (try \(backs.n + 1))")
                        _ = await paneBack(look, state.apps[look.side]?.rawValue ?? "window")
                    }
                }
                return
            }
            (state.titleless[look.side], state.titlelessBacks[look.side]) = (nil, nil)  // 205: a chat of theirs ends it too
            paneStuck(look.side, false)  // 288
            // 266: the desktop reads WeChat: a chat left open by an order is not read here; back to the list after 6 s
            if state.apps[look.side] == .wechat, WatchSettings.readElsewhere() {
                let since = state.deskOpen[look.side] ?? now()
                state.deskOpen[look.side] = since
                if now() - since >= 6, !ordersWaiting {
                    state.deskOpen[look.side] = nil
                    DebugLog.write("watch: wechat: \(title): the desktop reads it; back to the list")
                    _ = await paneBack(look, "wechat")
                }
                return
            }
            state.deskOpen[look.side] = nil
            // 253: if a banner covers the top bar and we have not yet read the real chat underneath, never trust the
            // banner's text as the chat's title (prevents sending one group's reply into the banner's group).
            if WatchOCR.bannerShown(Array(look.rows.joined()), px: px), state.openChat[look.side] == nil {
                DebugLog.write("watch: side \(look.side): banner over chat's top before its real title is known; waiting for banner to clear")
                return
            }
            // 183 (Echo 182, 11-26: 简体拼音's keys over 测试群 were reported as its messages, "9 W e", "#"): a system
            // keyboard over the chat: it is not read until the keyboard goes.
            if XiaoLanPanes.keyboardTop(look.rows) != nil, !CandidatePicker.ourKeyboardShown(rows: look.rows) {
                if state.notChat[look.side] != "keyboard" {
                    state.notChat[look.side] = "keyboard"
                    DebugLog.write("watch: \(title) has a system keyboard over it; not read")
                }
                // 186 (Echo 185, 11-26: 测试群 and OWNER_WECHAT_REMARK, opened from their marks under the 简体拼音 the owner had
                // left, were not read, and their back was clicked twice, the first only putting the keyboard down): the
                // keyboard is switched to 小藍, which puts itself down (once in 20 s a side); the chat is read next pass.
                if !ordersWaiting, now() - (state.keyboardDown[look.side] ?? -Double.infinity) > 20 {
                    state.keyboardDown[look.side] = now()
                    if await showLanAgentKeyboard(), await keyboardBridge.type("", enter: false, within: 2, dismiss: true),
                       await smallKeyboard(up: false, within: 1.5) {
                        DebugLog.write("watch: \(title): the system keyboard switched to 小藍 and put down; read on the next pass")
                        state.notChat[look.side] = nil
                        return
                    }
                    DebugLog.write("watch: \(title): the system keyboard was not put down")
                }
                // 184 (Echo 183, 11-26: 测试群 under 简体拼音 was left there, its keyboard up over WeCom too): not read,
                // but back to the list after 5 s all the same (the back puts the keyboard down).
                if state.quietSince[look.side] == nil { state.quietSince[look.side] = now() }
                if let quiet = state.quietSince[look.side], now() - quiet > 5, !ordersWaiting {
                    let who = (state.apps[look.side] ?? XiaoLanPanes.chatApp(look.rows, crop: look.crop)).rawValue
                    DebugLog.write("watch: \(who): \(title) under a system keyboard; back to the list")
                    _ = await paneBack(look, who)
                    state.quietSince[look.side] = nil
                }
                return
            }
            state.notChat[look.side] = nil
            // 180: the app told by the chat itself (WeCom's quick bar), not by going back to its list (the back arrow of
            // the left window sits by the screen's top-left corner).
            if state.apps[look.side] == nil { state.apps[look.side] = XiaoLanPanes.chatApp(look.rows, crop: look.crop) }  // 213: by its grey too
            guard let app = state.apps[look.side] else { return }
            // 184 (C13): a mark's row clicked on this side within 10 s, the chat not seen open then: opened by its mark.
            let fromMark = state.markTapped.removeValue(forKey: look.side).map { now() - $0 < 10 } ?? false
            // 189 (N20, Echo 189, 11-27 12:55 首爾: WeChat in 测试群, a banner of 企微测试群 came down over its title; the
            // banner's chat name was read as the window's title, 测试群's 「您在干嘛」 went to the server as a private line of
            // 「企微测试群」): under a banner the chat is the one last read on this side without one
            var chatTitle = title
            if XiaoLanPanes.typingTitle(title) {
                // 193 (N58): 「对方正在输入…」 is no chat's name: the chat last read on this side; none known, read next pass
                guard let known = state.openChat[look.side] else { return }
                chatTitle = known
            } else if WatchOCR.bannerShown(Array(look.rows.joined()), px: WatchOCR.Pixels(look.crop)) {
                if let known = state.openChat[look.side], !WatchReport.sameName(WatchOCR.titled(title).name, WatchOCR.titled(known).name) {
                    DebugLog.write("watch: \(app.rawValue): 「\(title)」 read at the window's top under a banner; still \(known) under it")
                    chatTitle = known
                } else if let known = state.openChat[look.side], WatchOCR.titled(known).group, !WatchOCR.titled(title).group {
                    // 218 (Echo 217, 12-02 22:17, 测试群, two people writing by turns: a banner of the group's own line came
                    // down over its title, 「测试群（6）」 read 「测试群」 — its head count under the banner — and four lines,
                    // C1 C2 D1 D2, went to the server as a private chat's, their sender 「测试群」): the same chat, its title
                    // as read before the banner (a group's head count with it)
                    chatTitle = known
                }
            } else {
                state.openChat[look.side] = title
            }
            // 249 (owner 12-11: 「我讓他爬哪個群的樓他再爬，或者我給他指令讓他每天什麽時間去爬哪個群的樓再爬，平時不爬」):
            // automatic backfill scrolling during normal 24H watching is disabled; group climbing runs only on explicit
            // or scheduled order 515 (paneClimbOrder).
            let readLook = look
            let reported = paneRead(app, readLook, title: chatTitle, fromMark: fromMark, &state)
            if reported > 0 || state.quietSince[look.side] == nil {
                state.quietSince[look.side] = now()
            }
            if reported > 0 { paneNoteReplyField(readLook, &state) }  // 189 (speed)
            if !state.media.isEmpty {  // 188
                await paneMediaRun(&state)
                state.quietSince[look.side] = now()
            }
            // The engines watch the whole list: a chat that stays quiet is left for the list (its red marks). 182 (user
            // 11-26: "速度太慢了"): 5 s, was 8 s (other chats' messages waited that long first).
            // 183: not while an order waits (it may be for this chat, and it goes first).
            // 189 (speed; user 11-27 「還有辦法壓縮時間嗎」): another chat of this app marked on its list when it was last seen
            // waits for this one: 1 s, then back to it.
            let othersMarked = state.markSeen.keys.contains { k in
                k.hasPrefix("\(app.rawValue)|") && !WatchChatOpen.sameChat(WatchOCR.titled(chatTitle).name, listName: String(k.dropFirst(app.rawValue.count + 1)))
            }
            // 253 (Plan C speedup): tighten quiet dwell before returning to list (5 s -> 2.8 s; 1 s -> 0.8 s when others marked).
            // 282: the server has said there is nothing to send since: 1.5 s (what is written after opens the chat again by
            // its mark, as ever).
            let link = app == .wework ? weworkTool : chatTool
            let told = link.nothingAt[WatchOCR.titled(chatTitle).name].map { $0 >= (state.quietSince[look.side] ?? .infinity) } ?? false
            if let quiet = state.quietSince[look.side], now() - quiet > (othersMarked ? 0.8 : told ? 1.5 : 2.8), !ordersWaiting {
                DebugLog.write("watch: \(app.rawValue): \(chatTitle) quiet; back to the list")
                _ = await paneBack(look, app.rawValue)
                state.quietSince[look.side] = nil
                state.openChat[look.side] = nil
                state.leftAt["\(app.rawValue)|\(WatchOCR.titled(chatTitle).name)"] = now()  // 188 (missedLine)
            }
        case .unknown:
            // 188 night: WeChat's 「如需浏览」 page left open (a link's trip to Safari cut short) is closed by its ✕; WeChat
            // cannot be told by it, so its orders would find no window
            if XiaoLanMediaFind.linkBlocked(look.rows),
               let at = XiaoLanSpots.point(.pageClose, app: .wechat, width: Double(look.rect.width)) {
                DebugLog.write("watch: a window is on WeChat's 「如需浏览」 page; closed by its ✕")
                _ = await paneTap(at, in: look.rect, wide: 0.03, tall: 0.012)
                return
            }
            // 184: a news or team account's page left open (its back missed): back again.
            if XiaoLanPanes.cancelButton(look.rows) == nil, state.systemOpen.contains(look.side) {
                DebugLog.write("watch: a window is still on a news or team account's page; back to its list")
                if await paneBack(look, state.apps[look.side]?.rawValue ?? "window") { state.systemOpen.remove(look.side) }
                return
            }
            // 204 (Echo 203 11-29 02:20: a link opened in WeChat's window, the article took ~1 GB and iOS ended Echo for
            // the memory; reopened at 12:27, WeChat's window still showed the article — no title, its app never told, never
            // watched): a page with no title left 20 s is taken back by its arrow (where every page of the two apps has
            // it), a minute apart, three times at most; still there, it is left as it is.
            if XiaoLanPanes.cancelButton(look.rows) == nil {
                guard !WatchSettings.wechatOff else { return }  // 200: it may be WeChat's, left alone while paused
                // 204 (Echo 204 11-29 16:05: the owner on the Home Screen — one window, side 2, no title — and its top
                // left clicked for a back arrow; the Dock brought the apps back 10 s later): a page of the two apps' is
                // one of two windows; the whole screen is left to the recall (paneNoAppsCheck)
                guard look.side != 2 else { return }
                let t = now()
                let since = state.titleless[look.side] ?? t
                state.titleless[look.side] = since
                let backs = state.titlelessBacks[look.side] ?? (n: 0, at: -Double.infinity)
                // 209: 10 s after a back; 211: six; 288: then every ten minutes
                guard t - since >= 20, XiaoLanPanes.pageBackDue(tries: backs.n, sinceLast: t - backs.at) else { return }
                state.titlelessBacks[look.side] = (backs.n + 1, t)
                paneStuck(look.side, XiaoLanPanes.pageStuck(tries: backs.n + 1))
                DebugLog.write("watch: side \(look.side) on a page with no title for \(Int(t - since)) s (a link's page left open?); back by its arrow (try \(backs.n + 1))")
                _ = await paneBack(look, state.apps[look.side]?.rawValue ?? "window")
                return
            }
            // A search left open (a chat found by search, then back): 取消, back to the list.
            // 183 (Echo 182 overnight, 11-26: this look was taken while the search page was closing after its own 取消;
            // the second 取消, clicked unseen, hit the ＋ on the list): looked at again at rest first.
            guard XiaoLanPanes.cancelButton(look.rows) != nil else { return }
            await feed.settled(quiet: 0.3, least: 0.3, most: 1.5)
            guard let again = await paneLooks(side: look.side).first(where: { $0.side == look.side }),
                  again.view == .unknown, let cancel = XiaoLanPanes.cancelButton(again.rows) else { return }
            // 185 (B17, Echo 184, 11-26: WeCom's 取消 clicked in vain every 3–6 s for 50 s, the pointer turned into
            // the button's frame by 指针动画): three in a row and it is left for 60 s.
            let t = now()
            if let until = state.cancelPause[look.side], t < until { return }
            DebugLog.write("watch: a window is on a search page; 取消 back to its list")
            if await paneTap(cancel, in: again.rect, wide: 0.03) {
                state.cancelFails[look.side] = 0
            } else {
                let n = (state.cancelFails[look.side] ?? 0) + 1
                state.cancelFails[look.side] = n
                if n >= 3 {
                    (state.cancelFails[look.side], state.cancelPause[look.side]) = (0, t + 60)
                    DebugLog.write("watch: 取消 not clicked three times in a row; the search page left for 60 s")
                }
            }
        }
    }

    /// 188 (user 11-27: 「假如第一條是企微，第二條來的是個微的，第三條來的又是企微的，那麽回復順序就是先企微，然後接第二個
    /// 個微，最後再回去做第三條企微的…都要按收到的順序依次回復」): the next order in turn, both apps together (a QA reply
    /// keeps the turn its message was read in); none while a message read earlier still waits for its reply.
    private func paneNextOrder() -> ChatToolLink.Command? {
        let tools = [chatTool, weworkTool]
        guard let next = PaneTurns.next(firsts: tools.map { $0.firstTurn }, asking: tools.map { $0.askingTurn }) else {
            if tools.allSatisfy({ $0.firstTurn == nil }) { return chatTool.nextCommand() ?? weworkTool.nextCommand() }
            if let held = tools.compactMap({ $0.firstTurn }).min(), held != paneHeldTurn {
                paneHeldTurn = held
                DebugLog.write("watch: a reply (turn \(held)) waits: a message read before it still waits for its own reply")
            }
            return nil
        }
        return tools[next.index].take(turn: next.turn)
    }

    /// 188 (大藍's missedLine; 126 on the phone 11-12: a message that comes in while its chat is open has no red mark):
    /// in the two minutes after a chat was left for the list, its list line showing something other than the last line
    /// read there opens it again, once per such line, as a red mark would.
    private func paneMissedLine(_ look: PaneLook, _ app: XiaoLanOrders.App, _ state: inout PaneWatchState) -> (name: String, at: CGPoint)? {
        let t = now()
        state.leftAt = state.leftAt.filter { t - $0.value < 120 }
        for (key, _) in state.leftAt.sorted(by: { $0.value < $1.value }) where key.hasPrefix("\(app.rawValue)|") {
            let name = String(key.dropFirst(app.rawValue.count + 1))
            // 247 (owner 12-11): blacklisted chats are never reopened
            if WatchSettings.isNeverReply(name) { continue }
            // 245/250: only a shared WeCom group (also present on WeCom's pane) is left to WeCom; a WeChat-only external
            // WeCom group is handled normally on WeChat.
            if app == .wechat, WatchSettings.weworkOn, XiaoLanPanes.weComGroupRow(look.rows, name: name), state.isSharedWeComGroup(name) { continue }
            guard let preview = XiaoLanPanes.previewText(look.rows, of: name), let last = state.history[key]?.last else { continue }
            // 251 (owner 12-11): non-chime-in groups do not immediately reopen on preview changes after leaving
            // unless someone @-mentioned us; let them batch-learn calmly on the 3-minute cooldown instead.
            if state.knownGroups.contains(key), !WatchSettings.isChimeInGroup(name), !XiaoLanPanes.previewMentionsMe(preview) { continue }
            let body = WatchReport.previewBody(preview)
            // 247 (owner 12-11: 「视频通话］」 / 「[语音]3"」 after a call or owner's own voice): never reopen without a red mark
            if WatchOCR.isCallPreview(body) { continue }
            // 189 (N16, Echo 188, 11-27 11:36: 「OWNER_WECHAT_REMARK：你們好嗎」, read and asked of the server moments before, was not
            // known by its words with the group's 「sender：」 before them: 测试群 opened again and the line asked twice): the
            // words after the sender count too
            let said = body.firstIndex(where: { $0 == ":" || $0 == "：" }).flatMap { i -> String? in
                body.distance(from: body.startIndex, to: i) <= 20 ? String(body[body.index(after: i)...]) : nil
            }
            if let said, said.count >= 2, XiaoLanSelf.readBefore(said, known: state.seen[key] ?? []) { continue }
            // 193 (N52, Echo 192 18:04: 「［语音］3"」 stays the list line after the note's words came under it; the chat was
            // opened again for it): a preview that is only a kind's tag, such a message among the last lines read there
            // 218: unless a line of mine follows it there (XiaoLanBatch.tagAlreadyRead)
            if let kind = XiaoLanMediaFind.tag(body), XiaoLanBatch.tagAlreadyRead(kind, history: state.history[key] ?? []) { continue }
            // 188 night (Echo 188, 11-27 05:06/05:11/05:13: 企微测试群 and 测试群 opened again three times for a list line
            // that was the owner's own send, its line not read back after the send): what was sent there is no news
            let mine = state.sent.contains { $0.app == app && WatchChatOpen.sameChat($0.chat, listName: name)
                && XiaoLanSelf.previewShowsSent(preview, $0.text) }
            // 212: 「once per such line」 by its words as read — the same line read a character otherwise is that line still
            // 215 (Echo 214, 12-02 09:00: WeCom's 「[EchoTest218.pdf]」 read 「IEcholest218.paf」」, 「［ECholest218.paf」」 and
            // 「LEcholest218.paf」」 in turn, each unlike the one before it by 212's measure: 主人 opened again every
            // 13–26 s, 8 times in 150 s with nothing new, each leaving starting the two minutes anew): every reading
            // opened for since something new was read there counts, and three openings at most
            if XiaoLanSelf.openedFor(body, among: state.missedOpened[key] ?? []) { continue }
            guard body.count >= 2, !mine, !WatchReport.previewShows(body, last),
                  !XiaoLanSelf.readBefore(body, known: state.seen[key] ?? []),
                  let row = XiaoLanPanes.entries(look.rows).first(where: { $0.name == name }) else { continue }
            state.missedOpened[key, default: []].append(body)
            DebugLog.write("watch: \(app.rawValue): \(name)'s list line 「\(body.prefix(20))」 is not the last line read there (no red mark): opened again")
            return (name: name, at: CGPoint(x: 0.5, y: row.box.midY))
        }
        return nil
    }

    /// 236 (user 12-08; Echo 235 12-08 09:09Z, see XiaoLanPanes.sheetTitle): a chat open as a sheet over the window (a
    /// banner clicked) is made the window's whole page by its ⤢ and left to the next pass, which reads it as a chat its
    /// red mark opened (the number unknown: what came after the last line read there, or its newest line) and answers
    /// by the rules. Only WeChat's sheet has been seen (echo216-sheet-wechat-1/2), and only one whose header names a
    /// chat is clicked at its right. true: the ⤢ was gone for, the window is looked at afresh; false: not this way —
    /// closed by its ✕ as before.
    private func paneSheetOpen(_ look: PaneLook, close: CGPoint, under: String, _ state: inout PaneWatchState) async -> Bool {
        guard state.apps[look.side] == .wechat, now() - (state.sheetOpened[look.side] ?? -Double.infinity) > 20,
              let name = XiaoLanPanes.sheetTitle(look.rows, close: close),
              let px = WatchOCR.Pixels(look.crop), let expand = XiaoLanPanes.sheetExpand(px, close: close) else { return false }
        let chat = WatchOCR.titled(name).name
        guard !chat.isEmpty, !XiaoLanPanes.notChats.contains(XiaoLanPanes.listName(chat)) else { return false }
        state.sheetOpened[look.side] = now()
        DebugLog.write("watch: \(under): 「\(name)」 open over it as a sheet (a banner clicked); its ⤢ clicked, to be read as a chat its mark opened")
        guard await paneSeenTap(XiaoLanPanes.onScreen(expand, in: look.rect), half: (0.015, 0.012)) else {
            DebugLog.write("watch: \(under): the sheet's ⤢ was not clicked (the pointer not seen on it); looked at again")
            return true
        }
        let page = await paneLook(look.side, after: now(), tries: 6, until: { l in
            WatchOCR.Pixels(l.crop).flatMap({ XiaoLanPanes.sheetClose($0) }) == nil
        })
        if let page, case .chat(let shown) = page.view, WatchOCR.Pixels(page.crop).flatMap({ XiaoLanPanes.sheetClose($0) }) == nil,
           WatchChatOpen.sameChat(WatchOCR.titled(shown).name, listName: chat) {
            state.markTapped[look.side] = now()  // 184 (C13): read on the next pass as a chat its mark opened
            state.quietSince[look.side] = nil
            DebugLog.write("watch: 「\(shown)」 is the window's page now")
        } else {
            DebugLog.write("watch: \(under): the sheet's ⤢ did not make 「\(name)」 the window's page; looked at again")
        }
        return true
    }

    /// 236: a sheet closed by its ✕ unread took its chat's red mark with it: the chat is noted as just left, so its list
    /// line that is not the last line read there opens it again (paneMissedLine) and its lines are read then.
    private func paneSheetNoteLeft(_ look: PaneLook, close: CGPoint, app: XiaoLanOrders.App, _ state: inout PaneWatchState) {
        guard let name = XiaoLanPanes.sheetTitle(look.rows, close: close) else { return }
        let chat = WatchOCR.titled(name).name
        guard !chat.isEmpty else { return }
        state.leftAt["\(app.rawValue)|\(chat)"] = now()
        DebugLog.write("watch: \(app.rawValue): the sheet closed was 「\(name)」's; its list line is looked at for what was not read")
    }

    /// 189 (speed): the input field of a chat whose line now waits for its QA reply (screen fractions), for the pointer
    /// meanwhile; only the bar's field (at the window's bottom, or over a keyboard), never a bubble.
    private func paneNoteReplyField(_ look: PaneLook, _ state: inout PaneWatchState) {
        guard repliesComing, let px = WatchOCR.Pixels(look.crop) else { return }
        let keys = XiaoLanPanes.keyboardTop(look.rows)
        guard XiaoLanGroups.plusPanelTop(look.rows) == nil,  // 202: a ＋ panel's tiles are no field
              let field = XiaoLanPanes.inputField(px, above: keys.map { $0 - 0.005 } ?? 1),
              keys != nil || Double(field.y) >= 0.8 else { return }
        state.replyField = (side: look.side, at: XiaoLanPanes.onScreen(field, in: look.rect))
        // 245: a private chat (its reply never quotes, 12-02) is made ready while the reply comes (panePrepareField)
        state.replyPrivate = nil
        if case .chat(let t) = look.view, let app = state.apps[look.side] {
            let titled = WatchOCR.titled(t)
            if !titled.group, !titled.name.isEmpty, !XiaoLanPanes.listTitles.contains(titled.name) {
                state.replyPrivate = (app: app, chat: titled.name)
            }
        }
    }

    /// 245 (12-10 03:29–10:10 on the iPad: from the reply's coming to its typing 7.7 s (p50) — the field looked for, the
    /// pointer moved and corrected, the click, a keyboard waited for — while the server took 3.8 s (p50; the owner's own
    /// model up to 7) and the watch only waited): a private chat whose reply is coming has its field clicked and 小藍's
    /// keyboard brought up meanwhile, with all the checks of a send's own click (paneSend): the chat itself on a new look,
    /// no keyboard of any kind up, no ＋ panel, menu, sheet, banner or 按住 说话, the bar at the window's bottom under any
    /// quick bar, and still on a second look. Anything else: nothing done, the send does it all as before. A reply that
    /// does not come leaves the keyboard put down (paneWatchLoop); one for another chat first finds it not its own.
    private func panePrepareField(_ app: XiaoLanOrders.App, _ chat: String, side: Int, _ state: inout PaneWatchState) async -> Bool {
        func shows(_ l: PaneLook) -> Bool {
            if case .chat(let t) = l.view { return WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: chat) }
            return false
        }
        guard !keyboardBridge.onScreen(),
              let look = await paneLooks(after: now(), side: side).first(where: { $0.side == side }), shows(look),
              XiaoLanPanes.keyboardTop(look.rows) == nil, !CandidatePicker.ourKeyboardShown(rows: look.rows),
              XiaoLanPanes.voiceToggle(look.rows) == nil, XiaoLanGroups.plusPanelTop(look.rows) == nil,
              !XiaoLanPanes.plusMenu(look.rows),
              let px = WatchOCR.Pixels(look.crop), XiaoLanPanes.sheetClose(px) == nil,
              !WatchOCR.bannerShown(Array(look.rows.joined()), px: px),
              let field = XiaoLanPanes.inputField(px, above: 1), Double(field.y) >= 0.8,
              XiaoLanPanes.quickBarBottom(look.rows).map({ Double(field.y) > $0 + 0.004 }) ?? true,
              let frame = feed.frame, !(await CandidatePicker.keyboardUpOffMain(in: frame)),
              let again = await paneLook(side, after: now(), tries: 2, band: (0.45, 1), until: { _ in true }),
              let px2 = WatchOCR.Pixels(again.crop), let f2 = XiaoLanPanes.inputField(px2, above: 1),
              abs(Double(f2.y - field.y)) <= 0.01, XiaoLanPanes.keyboardTop(again.rows) == nil
        else { return false }
        guard await paneTap(field, in: look.rect, wide: 0.15, tall: Self.fieldTall) else { return false }
        if !(await smallKeyboard(up: true, within: 1.5)) {
            // a system keyboard came (WeCom's 简体拼音): switched to 小藍 now, not when the reply comes
            guard await showLanAgentKeyboard(), keyboardBridge.onScreen() else {
                DebugLog.write("watch: \(app.rawValue): \(chat): its field clicked while the reply comes, 小藍's keyboard not up; left to the send")
                return true
            }
        }
        state.prepared = (app: app, chat: chat, side: side, at: now())
        DebugLog.write("watch: \(app.rawValue): \(chat): a reply coming; its field clicked and 小藍's keyboard up meanwhile")
        return true
    }

    /// 188: each chat's red mark noted when first seen; marks gone are forgotten (WeCom's groups on WeChat's side are
    /// WeCom's: not counted there).
    private func paneNoteMarks(_ looks: [PaneLook], _ state: inout PaneWatchState) {
        let t = now()
        for look in looks where look.view == .list {
            guard let app = state.apps[look.side], let image = UIImage(data: look.crop)?.cgImage else { continue }
            var marks = XiaoLanPanes.marked(look.rows, red: { Vision.redShare(image, in: $0) },
                                            shape: { Vision.markRedShare(image, in: $0) }).map { $0.name }  // 243
            if app == .wechat, WatchSettings.weworkOn, state.apps.values.contains(.wework) {
                marks = marks.filter { !(XiaoLanPanes.weComGroupRow(look.rows, name: $0) && state.isSharedWeComGroup($0)) }
            }
            let keys = Set(marks.map { "\(app.rawValue)|\($0)" })
            for k in keys where state.markSeen[k] == nil { state.markSeen[k] = t }
            state.markSeen = state.markSeen.filter { !$0.key.hasPrefix("\(app.rawValue)|") || keys.contains($0.key) }
        }
    }

    /// 188: the windows in the order their oldest mark came (a window with no mark, or in a chat, after them).
    private func paneByTurn(_ looks: [PaneLook], _ state: PaneWatchState) -> [PaneLook] {
        func oldest(_ l: PaneLook) -> Double {
            guard l.view == .list, let app = state.apps[l.side] else { return .infinity }
            let mine = state.markSeen.filter { $0.key.hasPrefix("\(app.rawValue)|") }.map { $0.value }
            return mine.min() ?? .infinity
        }
        return looks.enumerated().sorted { a, b in
            let (oa, ob) = (oldest(a.element), oldest(b.element))
            return oa != ob ? oa < ob : a.offset < b.offset
        }.map { $0.element }
    }

    /// 188: what WeCom's window shows this pass, for WeChat to leave WeCom's groups to it (paneLeaveToWeCom).
    private func paneNoteWeCom(_ looks: [PaneLook], _ state: inout PaneWatchState) {
        state.weworkMarked = []
        state.weworkOpen = nil
        guard let look = looks.first(where: { state.apps[$0.side] == .wework }) else { return }
        switch look.view {
        case .list:
            for e in XiaoLanPanes.entries(look.rows) where !XiaoLanPanes.notChats.contains(e.name) {
                state.weworkSeenChats.insert(e.name)
                state.weworkNotOnRight = state.weworkNotOnRight.filter { !WatchChatOpen.sameChat($0, listName: e.name) }
            }
            guard let image = UIImage(data: look.crop)?.cgImage else { return }
            state.weworkMarked = Set(XiaoLanPanes.marked(look.rows, red: { Vision.redShare(image, in: $0) },
                                                         shape: { Vision.markRedShare(image, in: $0) }).map { $0.name })  // 243
        case .chat(let t):
            let openName = WatchOCR.titled(t).name
            state.weworkOpen = openName
            state.weworkSeenChats.insert(openName)
            state.weworkNotOnRight = state.weworkNotOnRight.filter { !WatchChatOpen.sameChat($0, listName: openName) }
        case .unknown:
            break
        }
    }

    /// 188 (user 11-27: 「發送給企微的消息，應該優先從企微這邊打開，爲什麽每次都從個微這邊先打開…企微這邊的消息由企微
    /// 優先回答，反之也是一樣」): each pass went left to right, so WeChat, on the left, opened a WeCom group's mark first
    /// (186 opens it only to clear the mark; its lines are WeCom's). Now a WeCom group's mark on WeChat's list (its logo
    /// after the name) waits while WeCom's window shows it marked or open, and for 8 s after WeChat first saw it
    /// (WeCom's own mark may come a moment later); WeChat's own chats go on as before, then WeChat clears the group's
    /// mark once WeCom is done. WeChat's groups never show in WeCom, and two private chats of one name are two people's
    /// talks: each side answers its own.
    /// 250 (owner 12-11): only defer when the group also exists on the right-side WeCom pane; external WeCom groups
    /// that only exist on personal WeChat (e.g. DEMO_COMMUNITY, 示例Abc) are handled and reported normally by WeChat.
    private func paneLeaveToWeCom(_ marks: [(name: String, at: CGPoint)], _ rows: [[CandidatePicker.Piece]],
                                  _ state: inout PaneWatchState) -> [(name: String, at: CGPoint)] {
        guard WatchSettings.weworkOn, state.apps.values.contains(.wework) else { return marks }
        let t = now()
        let weComRows = Set(marks.map { $0.name }.filter { XiaoLanPanes.weComGroupRow(rows, name: $0) })
        let sharedGroups = Set(weComRows.filter { state.isSharedWeComGroup($0) })
        state.leftToWeCom = state.leftToWeCom.filter { sharedGroups.contains($0.key) }
        state.weworkProbeSince = state.weworkProbeSince.filter { weComRows.contains($0.key) && !sharedGroups.contains($0.key) }
        var kept: [(name: String, at: CGPoint)] = []
        let others = marks.contains { !sharedGroups.contains($0.name) }
        var clearing = false
        for m in marks {
            guard weComRows.contains(m.name) else { kept.append(m); continue }
            if !sharedGroups.contains(m.name) {
                if !state.weworkNotOnRight.contains(where: { WatchChatOpen.sameChat($0, listName: m.name) }) {
                    let since = state.weworkProbeSince[m.name] ?? t
                    state.weworkProbeSince[m.name] = since
                    if t - since < 3 { continue }
                    state.weworkNotOnRight.insert(m.name)
                    DebugLog.write("watch: wechat: \(m.name) has a WeCom icon but is not on WeCom's pane; handled normally on WeChat")
                }
                kept.append(m)
                continue
            }
            let since = state.leftToWeCom[m.name] ?? t
            state.leftToWeCom[m.name] = since
            let open = state.weworkOpen.map { WatchChatOpen.sameChat($0, listName: m.name) } ?? false
            if state.weworkMarked.contains(m.name) || open || t - since < 8 {
                if since == t { DebugLog.write("watch: wechat: \(m.name) is a WeCom group: its mark left to WeCom first") }
                continue
            }
            // 245 (12-10, 03:29–10:10 on the iPad: 152 of WeChat's 222 opens were WeCom groups opened only to clear their
            // marks — 32 minutes of 6.7 hours, a friend's chat waiting behind them): a group's mark is cleared when no
            // chat of WeChat's own is marked, one group a pass, and a group cleared less than 3 minutes ago waits —
            // its marks gather and go in one open (user 11-25: 「所有紅點都要消失」 — they still do)
            guard !clearing, XiaoLanPanes.weComClearDue(othersMarked: others, lastCleared: state.weComClearedAt[m.name], now: t) else { continue }
            clearing = true
            state.weComClearedAt[m.name] = t
            if state.weComClearedAt.count > 60 { state.weComClearedAt = state.weComClearedAt.filter { t - $0.value < 600 } }
            DebugLog.write("watch: wechat: \(m.name) is a WeCom group, WeCom done with it: opened to clear its mark")
            kept.append(m)
        }
        return kept
    }

    /// 183: WeChat's ＋ menu open (发起群聊, 添加朋友, 扫一扫, 收付款): closed by a click on the title bar's bare left part,
    /// on a pointer seen there; none of its rows is ever clicked.
    /// 184 (Echo 183, 11-26: the title bar's bare spot was never clicked, the pointer unseen there, and the menu stayed
    /// open, tried every 2 s): the list's bare part under its rows (wide, low, an ordinary click), the title bar only
    /// when the list is full.
    func paneCloseMenu(_ look: PaneLook) async {
        DebugLog.write("watch: a window shows the ＋ menu; closing it (none of its rows clicked)")
        let below = (XiaoLanPanes.entries(look.rows).map { Double($0.box.maxY) }.max() ?? 0.2) + 0.08
        if below < 0.8 {
            _ = await paneTap(CGPoint(x: 0.2, y: below), in: look.rect, wide: 0.1)
        } else {
            // 213: the title bar's bare part never closed it (50 clicks of 50 on the iPad, 11-30); the search box's
            // left end does, the menu's cover taking the click
            _ = await paneTap(XiaoLanPanes.menuCloseAt(look.rows), in: look.rect, wide: 0.05, tall: 0.008)
        }
    }

    /// 183 (user 11-25: "只要有東西發過來，就去看一看，有用的都學下來，沒用的就棄掉"; "所有紅點都要消失"): a news or
    /// team account's red mark: opened, its lines kept in the notices (Documents/notices), never reported or answered,
    /// and back to the list.
    private func paneOpenSystem(_ hit: (name: String, at: CGPoint), _ look: PaneLook, _ app: XiaoLanOrders.App,
                                _ state: inout PaneWatchState) async {
        DebugLog.write("watch: \(app.rawValue): red mark on \(hit.name) (no one's chat); opening it to read")
        guard await paneTap(hit.at, in: look.rect, tall: Self.rowTall) else { return }
        // 184 (Echo 183, 11-26: 行业资讯 opened a news page with a picture for a title; waiting for a chat's title, the
        // watch said "did not open" and left WeCom there, unwatched): opened once the window no longer shows its list;
        // its lines kept when there is a title to read them by; back to the list every time.
        guard let opened = await paneLook(look.side, after: now(), until: { $0.view != .list }), opened.view != .list else {
            DebugLog.write("watch: \(app.rawValue): \(hit.name) did not open")
            return
        }
        if case .chat(let title) = opened.view, let read = WatchOCR.screen(opened.crop, title: title, rows: opened.rows) {
            let lines = read.lines.filter { !$0.mine }.suffix(8)
            ReadLog.append(lines.map { ReadMessage(chat: hit.name, group: false, sender: $0.sender.isEmpty ? hit.name : $0.sender,
                                                   text: $0.text, atMe: false) }, in: ReadLog.noticeFolder)
            DebugLog.write("watch: \(app.rawValue): \(hit.name): \(lines.count) line(s) kept in the notices, not reported")
        } else {
            DebugLog.write("watch: \(app.rawValue): \(hit.name) opened (no title to read it by); back to the list")
        }
        if await paneBack(opened, app.rawValue) { state.systemOpen.remove(look.side) } else { state.systemOpen.insert(look.side) }
        state.quietSince[look.side] = nil
    }

    /// 266: a chat the desktop has read: opened so its mark goes, nothing read, and back to the list.
    private func paneClearMark(_ hit: (name: String, at: CGPoint), _ look: PaneLook, _ app: XiaoLanOrders.App, _ state: inout PaneWatchState) async {
        guard await paneTap(hit.at, in: look.rect, tall: Self.rowTall) else { return }
        guard let opened = await paneLook(look.side, after: now(), until: { $0.view != .list }), opened.view != .list else {
            DebugLog.write("watch: \(app.rawValue): \(hit.name) did not open; its mark stays")
            return
        }
        DebugLog.write("watch: \(app.rawValue): \(hit.name): read by the desktop already; its mark taken off, nothing read here")
        _ = await paneBack(opened, app.rawValue)
        state.quietSince[look.side] = nil
    }

    /// 173 (user 11-25: "這不是兩邊都有嗎"): a chat not in view on the list: its search box, the name typed with 小藍's
    /// keyboard, the result row with that name. Nil (and the search closed) when it is not found.
    /// 184 (Echo 183, 11-26: the box was never clicked and the answer said "搜不到"): `why`, when no search ran.
    func paneSearch(_ chat: String, _ look: PaneLook) async -> (row: CGPoint?, why: String?) {
        let box = XiaoLanPanes.searchBox(look.rows) ?? CGPoint(x: 0.5, y: 0.11)
        DebugLog.write("watch: \(chat) is not in view on the list; searching for it")
        guard await paneTap(box, in: look.rect) else { return (nil, "没点到搜索框") }
        try? await Task.sleep(nanoseconds: 700_000_000)
        guard await typeWithLanAgentKeyboard(chat, enter: false) else {
            DebugLog.write("watch: search: 小藍's keyboard did not type the name")
            await paneCloseSearch(look.side)
            return (nil, "搜索框里小蓝输入法没有打出字")
        }
        let found = await paneLook(look.side, after: now(), tries: 5) { XiaoLanPanes.searchResult(chat, $0.rows) != nil }
        if let f = found, let row = XiaoLanPanes.searchResult(chat, f.rows) { return (row, nil) }
        DebugLog.write("watch: search: \(chat) is not among the results")
        await paneCloseSearch(look.side)
        return (nil, nil)
    }

    private func picker(_ l: PaneLook, typed: String? = nil) -> (title: Double, search: CGPoint)? {
        XiaoLanPanes.mentionSheet(l.rows, pixels: WatchOCR.Pixels(l.crop), typed: typed)
    }

    private func backInGroup(_ l: PaneLook, chat: String) -> Bool {
        guard case .chat(let title) = l.view, WatchChatOpen.sameChat(WatchOCR.titled(title).name, listName: chat),
              let px = WatchOCR.Pixels(l.crop), XiaoLanPanes.sheetClose(px) == nil else { return false }
        return XiaoLanPanes.mentionSheet(l.rows, pixels: px) == nil
    }

    /// 277: `names` mentioned in the open group's field, one after another, from WeChat's 「选择提醒的人」 (the steps walked by
    /// hand on 12-30: 「@」, the sheet, its search box, the name, its row; the field then holds 「@昵称 」 with the keyboard
    /// up). nil: all of them in; otherwise why not, the sheet closed, and nothing is to be sent.
    private func paneMention(_ names: [String], _ look: PaneLook, chat: String) async -> String? {
        for name in names.prefix(5) {
            guard await typeWithLanAgentKeyboard("@", enter: false) else { return "没有打出「@」，没有发" }
            guard let sheet = await paneLook(look.side, after: now(), tries: 5, until: { picker($0) != nil }),
                  let spot = picker(sheet) else {
                DebugLog.write("watch: \(chat): picker not recognized after @; no member searched")
                return "已输入「@」，未能识别选人界面，还没搜索群成员，没有发"
            }
            guard sheet.rect == look.rect else { return "选人时窗口位置变了，没有发" }
            // 281: always searched for. A name seen once on the list as it opens may have a namesake further down it,
            // and one mentioned lately stands on it twice (「最常提醒」, then under its letter): only the search shows all.
            var row: CGPoint?
            var up = false
            for x in [spot.search.x, 0.80] where !up {
                guard await paneTap(CGPoint(x: x, y: spot.search.y), in: look.rect, wide: 0.05) else { continue }
                up = await smallKeyboard(up: true, within: 1.5)
            }
            guard up, await typeWithLanAgentKeyboard(name, enter: false) else {
                await paneCloseMention(look, typed: name)
                return "选人名单里没打出「\(name)」，没有发"
            }
            if let found = await paneLook(look.side, after: now(), tries: 4, until: { l in
                picker(l, typed: name).map { XiaoLanPanes.mentionRow(name, l.rows, under: $0.title) != nil } ?? false
            }), found.rect == look.rect, let there = picker(found, typed: name) {
                row = XiaoLanPanes.mentionRow(name, found.rows, under: there.title)
            }
            guard let row, await paneTap(row, in: look.rect, tall: 0.02) else {
                DebugLog.write("watch: \(chat): 「\(name)」 is not on the list of members, or there are two; nobody mentioned")
                await paneCloseMention(look, typed: name)
                return "「\(chat)」里没找到「\(name)」（或有两个同名的），没有艾特，也没有发"
            }
            guard let back = await paneLook(look.side, after: now(), tries: 4, until: { backInGroup($0, chat: chat) }),
                  back.rect == look.rect, backInGroup(back, chat: chat) else {
                await paneCloseMention(look, typed: name)
                return "选了「\(name)」，未能确认已回到原群，没有发"
            }
            DebugLog.write("watch: \(chat): 「\(name)」 picked from the list of members")
        }
        return nil
    }

    /// 277: that sheet closed by the ⌄ at its top left.
    private func paneCloseMention(_ look: PaneLook, typed: String) async {
        guard let l = await paneLook(look.side, after: now(), tries: 2, until: { picker($0, typed: typed) != nil }),
              l.rect == look.rect, let sheet = picker(l, typed: typed) else { return }
        _ = await paneTap(CGPoint(x: 0.073, y: sheet.title), in: look.rect, wide: 0.02)
        await feed.settled(quiet: 0.3, least: 0.3, most: 1.5)
    }

    /// 246: WeChat's caret seen in `rect` on one of the frames of the next 1.2 s (it blinks, ~0.5 s on and off).
    func paneCaretSeen(_ rect: CGRect) async -> Bool {
        let until = now() + 1.2
        var last: Data?
        while true {
            if let f = feed.frame, f != last {
                last = f
                if let px = WatchOCR.Pixels(f), Vision.wechatCaret(px, in: rect) != nil { return true }
            }
            if now() >= until { return false }
            try? await Task.sleep(nanoseconds: 150_000_000)
        }
    }

    /// 238 (Echo 237, 12-09 03:25Z: 「测试群 is not among the results」, 取消 clicked once and never looked at; the
    /// search page stayed, was read as a chat titled 测试群 by the next order — 文件传输助手's — whose backs found no
    /// list, 「微信没有回到会话列表」): looked at again after the click, and 取消 clicked once more when it still shows.
    func paneCloseSearch(_ side: Int) async {
        for round in 0..<2 {
            let looks: [PaneLook]
            if round == 0 { looks = await paneLooks() } else { looks = await paneLooks(after: now(), side: side) }
            guard let l = looks.first(where: { $0.side == side }), let cancel = XiaoLanPanes.cancelButton(l.rows) else { return }
            if round > 0 { DebugLog.write("watch: the search page still shows after its 取消; clicked once more") }
            _ = await paneTap(cancel, in: l.rect, wide: 0.03)
            await feed.settled(quiet: 0.3, least: 0.3, most: 1.5)
        }
    }

    /// The new messages of the chat in a window, reported to that app's server. Returns how many were new.
    @discardableResult
    /// 184 (C12): `markSender`, who the list's preview said wrote the line its red mark was for.
    /// 187: `markPreview`, that preview as read (what the mark was for, when nothing new is read).
    /// Returns how many messages were reported; -1 when the window could not be read (188: the caller looks again).
    /// `lastTry` (188, B45): a window opened by its red mark that still cannot be read reports its preview's line.
    private func paneRead(_ app: XiaoLanOrders.App, _ look: PaneLook, title: String, fromMark: Bool, markSender: String? = nil,
                          markPreview: String? = nil, markCount: Int? = nil, lastTry: Bool = true, missed: Bool = false,
                          justRead: Bool = false, afterSend: Bool = false, afterMedia: Bool = false, listHint: String? = nil,
                          _ state: inout PaneWatchState) -> Int {
        // 187: under a sheet of another chat the title is this chat's, the lines are the other's: not read.
        if let px = WatchOCR.Pixels(look.crop), XiaoLanPanes.sheetClose(px) != nil {
            DebugLog.write("watch: \(app.rawValue): \(title): another chat open over it as a sheet; not read")
            return 0
        }
        // 188 (B45, Echo 187, 11-27: 测试群's mark opened, the owner's 「11」 and then 「1」 at the bottom in plain view, a
        // banner of 企微测试群 coming in over the top; nothing read, nothing logged, the mark gone, the line lost, and
        // WeCom's later 「12」 answered first): a window not read is said, kept, and looked at again; opened by its mark
        // and still not read on the last try, the mark's preview is its line.
        let screenRead = WatchOCR.screen(look.crop, title: title, rows: look.rows)  // 182: read once
        if screenRead != nil, let bp = WatchOCR.bannerPiece(Array(look.rows.joined()), px: WatchOCR.Pixels(look.crop)) {
            DebugLog.write("watch: \(app.rawValue): \(title): a banner over its top (「\(bp.text)」); read under its band")
        }
        if screenRead == nil {
            WatchChatOpen.keepFrame(look.crop)
            let bp = WatchOCR.bannerPiece(Array(look.rows.joined()), px: WatchOCR.Pixels(look.crop))
            let why = bp.map { "a banner over its top: 「\($0.text)」 at y \(String(format: "%.3f", Double($0.box.midY)))" } ?? "no picture"
            guard fromMark, lastTry, markPreview != nil else {
                DebugLog.write("watch: \(app.rawValue): \(title): the window could not be read (\(why))\(fromMark && !lastTry ? "; looking again" : "")")
                return -1
            }
            DebugLog.write("watch: \(app.rawValue): \(title): the window still could not be read; its red mark's preview is taken")
        }
        let read = screenRead ?? WatchReport.Screen(title: WatchOCR.titled(title).name, group: markSender != nil, lines: [])
        let name = read.title
        // 183: a news or team account's chat (left open) is no one's: never reported.
        if XiaoLanPanes.notChats.contains(XiaoLanPanes.listName(name)) { return 0 }
        var lines = read.lines.map { WatchReport.Line(sender: XiaoLanPanes.listName($0.sender), text: $0.text, mine: $0.mine, y: $0.y) }
        let generic = app == .wechat && GroupRoute.generic(name)
        let groupRoute = generic ? GroupRoute.make(title: title, list: listHint, lines: read.lines, previous: state.groupRoutes) : nil
        if let route = groupRoute {
            state.groupRoutes.removeAll { $0.conversationKey == route.conversationKey }
            state.groupRoutes.append(route)
            state.groupRoutes = Array(state.groupRoutes.suffix(64))
        }
        // Never read or update a shared history under a generic chat title.
        if generic && groupRoute == nil { return fromMark && !lastTry ? -1 : 0 }
        let key = "\(app.rawValue)|\(groupRoute?.conversationKey ?? name)"
        let before = state.history[key]
        // 242 (Echo 241 on the iPad, 12-10 06:10:46: its own notice 「小蓝输入法没有发送成功…」, posted 2 s before, lay over
        // WeChat's title bar; the notice's words were read for the title — a chat 「字，或发送键变成换行），已氵」 with no
        // history — the friend's line reported again under it, answered, and the answer looked for by search four times,
        // WeChat left on its search page): while Echo's own notice is up, a chat never read before is not read (its
        // title may be the notice's); the next pass reads it. Not one opened from its red mark: that read is the mark's
        // only one (its own retries wait out a banner), and a new friend's first line would be lost.
        if before == nil, !fromMark, Notifier.bannerLeft() > 0 {
            DebugLog.write("watch: \(app.rawValue): 「\(name)」, never read before, read while Echo's own notice is up: not read now (its title may be the notice's)")
            return 0
        }
        // 193 (N46/N52/N60/N61/N63; user 11-27: 「紅點上的數字是幾就只處理最新那幾條，舊的一律不回、不點開」): which lines are
        // this time's new ones is said in one place only (XiaoLanBatch); reports, media and quotes all come from them.
        // 183/191: the first look since a restart, no red mark: what an open chat shows then is read.
        let loadedNow = state.loaded.remove(key) != nil
        // 198 (B2, Echo 197 11-28 05:22: WeChat alone beside the wallpaper read as one whole-screen window, its back missed
        // and its lines' sides read wrong; the chat read so, 05:54's picture was taken for new, looked at and answered
        // again): the window not the width it had at its last read here, no red mark: what it shows is kept as read
        let width = Double(look.rect.width)
        let resized = state.readWidth[key].map { abs($0 - width) > 0.08 } ?? false
        state.readWidth[key] = width
        if resized, before != nil, !fromMark {
            DebugLog.write("watch: \(app.rawValue): \(name): its window is another width than at its last read; what shows is kept as read (B2)")
        }
        let firstSinceLaunch = before != nil && (loadedNow || resized)
        let opened: XiaoLanBatch.Opened = missed ? .missed : (fromMark ? .mark(markCount) : .live)
        let echoList = state.echoes[key] ?? []
        // 193 (Echo 193 on the iPad 11-27 21:14: WeCom's mark said 2, 「1」 was not read at all — OCR gives a lone 「1」 no
        // words — and the newest two lines were the old Xiaohongshu link and 「2」; WeChat's mark read 2 while 「3」 came in
        // before the chat opened, and 「1」 was left out): a mark's messages counted by their avatars, from the line its
        // preview showed down
        var avatarTops: [Double]?
        var previewY: Double?
        if let px = WatchOCR.Pixels(look.crop) {
            let bottom = min(px.inputTop(from: 0.3) ?? 0.93, XiaoLanMediaFind.quickBarTop(look.rows) ?? 1) - 0.005
            let tops = XiaoLanMediaFind.avatarTops(px, bottom: bottom)
            // 195 (N76): an avatar with no line read beside it, its bubble read as digits (a lone 「1」). N80 (195's review:
            // only a red mark's read did it, so a lone 「1」 that came in with the chat open, or under a mark whose number
            // was not read, was still lost): every read of a window read does it. N85 (195's review: a digit hidden under
            // the pointer or a keyboard in one read and given by its pixels in the next, with no line of mine under it,
            // was found only not surely, and as never read it was taken for new): with no mark's count to go by, only
            // digits under where the history goes on and under every line of mine are put in (a new one comes in at the
            // bottom)
            if screenRead != nil {
                var found = XiaoLanMediaFind.unreadDigits(px, tops: tops, lines: lines, bottom: bottom)
                // 196 (N88): read again right after a read, every digit is put in; XiaoLanBatch goes on from that read
                let counted: Bool = { if case .mark(let n?) = opened, n > 0 { return true }; return justRead }()
                if !counted { found = XiaoLanMediaFind.belowRead(found, lines: lines, history: before ?? []) }
                lines = XiaoLanMediaFind.withDigits(lines, found, sender: XiaoLanPanes.listName(name), group: read.group, rows: look.rows)
                for d in found {
                    DebugLog.write("watch: \(app.rawValue): \(name): 「\(d.text)」 read off its bubble's pixels at y \(String(format: "%.3f", d.y)), OCR gave it no words (N76)")
                }
            }
            // 198 (B13, Echo 197 11-28 15:44: a shared card — its cover's words, its title, its digest — read as three lines
            // under one avatar, the mark's 1 counted as 3, each answered): every message of theirs has its own avatar, so
            // the lines under one are one message
            let merged = XiaoLanMediaFind.oneLinePerAvatar(lines, tops: tops)
            if merged.count < lines.count {
                DebugLog.write("watch: \(app.rawValue): \(name): \(lines.count - merged.count) line(s) joined to the message of their avatar (B13)")
                lines = merged
            }
            if fromMark, !missed, case .mark(let n?) = opened, n > 0 {
                avatarTops = tops
                if let preview = markPreview {
                    let body = WatchReport.previewBody(preview)
                    if !body.isEmpty { previewY = lines.last(where: { !$0.mine && WatchReport.previewShows(body, $0) })?.y }
                }
            }
        }
        // 195 (N83, 测试群 11-28 00:12: 「2」 reported as 「主人监海乐」's, its name row read with 蓝 as 监): in a group, a name
        // read once that is one character off a name read more often here or before is that name
        // N89: the chats' names read off the lists (the history's keys, either app) and the mark's preview's writer
        if read.group {
            var listed = Set(state.history.keys.compactMap { k -> String? in
                k.split(separator: "|", maxSplits: 1).last.map { XiaoLanPanes.listName(String($0)) }
            })
            // 198 (Echo 197 11-28 05:26 and 05:37: the preview's small grey writer read 「监海乐」 too, and once among the
            // names it was never put right): a preview's writer one OCR slip off a name the history holds is that name
            if let s = markSender, !s.isEmpty {
                let n = XiaoLanPanes.listName(s)
                if !listed.contains(where: { XiaoLanMediaFind.ocrSlip($0, n) }) { listed.insert(n) }
            }
            lines = XiaoLanMediaFind.steadySenders(lines, known: (before ?? []).map(\.sender), names: listed)
        }
        // 211: the window's lowest time label (centred grey 「昨天 22:13」, 「1:56」) two hours or more back — the chat
        // scrolled up to older lines (XiaoLanBatch.pick's `stale`)
        // 212: only a centred label on the chat's grey (a video's 「0:05」 over its thumbnail was taken for 00:05)
        let lowestLabel = XiaoLanGroups.lowestTimeLabel(look.rows, WatchOCR.Pixels(look.crop))
        let stale = lowestLabel.map { Date().timeIntervalSince($0) >= 2 * 3600 } ?? false
        if stale, let l = lowestLabel {
            DebugLog.write("watch: \(app.rawValue): \(name): its lowest time label is \(Int(Date().timeIntervalSince(l) / 60)) min back (scrolled up?)")
        }
        let pick = XiaoLanBatch.pick(lines, history: before, opened: opened, firstSinceLaunch: firstSinceLaunch,
                                     seen: state.seen[key] ?? [], isEcho: { XiaoLanMediaFind.isEcho($0.text, of: echoList) },
                                     avatarTops: avatarTops, previewY: previewY, justRead: justRead, stale: stale,
                                     // 218: a message was sent to this chat by this watch in the last 20 s
                                     justSent: state.sent.contains { $0.app == app && now() - $0.at < 20 && WatchChatOpen.sameChat($0.chat, listName: name) },
                                     // 241: the read made right after a send, from the history before it
                                     afterSend: afterSend,
                                     // 277: a group not joined in on
                                     listenOnly: read.group && !WatchSettings.isChimeInGroup(name))
        var fresh = pick.lines
        // 245 (12-10 09:54, OWNER_WECHAT_REMARK: one picture answered three times, each read after its look taking it for new): read
        // right after the chat's media were looked at, only media lines new and as many of theirs under my newest line as
        // when the media were found — nothing came in; they are the ones looked at, read another way
        if afterMedia, let found = state.mediaFound[key], now() - found.at < 120,
           XiaoLanBatch.sameAsLooked(lines, fresh: fresh, looked: found.theirs) {
            DebugLog.write("watch: \(app.rawValue): \(name): \(fresh.count) media line(s) after its media were looked at, as many of theirs under my newest line as before: the ones looked at, read another way; none new")
            fresh = []
        }
        // 195 (N86, WeCom 11-28 01:09 and 01:16: its mark said 2, only 「2」 came, its lone 「1」 neither read nor read off its
        // bubble, though both were on the window — the cause not found off the iPad): fewer new than its mark, what was
        // read is logged (each line's words and place, the avatars) and the window kept in diagnostics
        if case .mark(let n?) = opened, n > 0, fresh.filter({ !$0.mine }).count < n {
            let shown = lines.suffix(8).map { "\($0.mine ? "me" : "")「\($0.text.prefix(12))」@" + String(format: "%.3f", $0.y ?? -1) }
            let tops = (avatarTops ?? []).map { String(format: "%.3f", $0) }
            DebugLog.write("watch: \(app.rawValue): \(name): fewer new than its mark said (N86): lines \(shown.joined(separator: " ")); avatars \(tops.joined(separator: ","))")
            WatchChatOpen.keepFrame(look.crop)
        }
        if fromMark || missed || !pick.anchored || firstSinceLaunch {
            DebugLog.write("watch: \(app.rawValue): \(name): \(fresh.count) new (\(pick.why))")
        }
        if !fresh.isEmpty { state.missedOpened[key] = nil }  // 215: news read; its list line may be opened for again
        var known = state.seen[key] ?? []
        known.formUnion(lines.map { XiaoLanSelf.plain($0.text) })
        state.seen[key] = known.count > 600 ? Set(lines.map { XiaoLanSelf.plain($0.text) }) : known
        // 187: a red mark with nothing of anyone's new read: the line its preview shows (WatchReport.markedLine); what
        // was read is logged and the window kept in diagnostics, so the cause can be seen.
        if fromMark, !missed, let marked = WatchReport.markedLine(lines, fresh: fresh, preview: markPreview, sender: markSender) {
            let tail = lines.suffix(3).map { "\($0.mine ? "mine" : $0.sender)「\($0.text)」" }.joined(separator: " ")
            DebugLog.write("watch: \(app.rawValue): \(name): nothing of anyone's new under its red mark (\(fresh.count) new, \(before == nil ? "no" : "a") history, last read \(tail)); the preview's line taken: \(marked.text)")
            WatchChatOpen.keepFrame(look.crop)
            fresh.append(marked)
        }
        if screenRead != nil {  // 188: a window not read leaves the history as it was
            // 193: the history becomes what this window shows, so the next look goes on from it (as 184's rebase did)
            state.history[key] = Array(lines.suffix(20))
            state.readAt[key] = now()  // 218
            if read.group { state.knownGroups.insert(key) }  // 251: batch quiet learning in non-chime-in groups
            if state.history[key] != before { PaneHistory.save(state.history) }  // 183
        }
        let names = WatchSettings.myNames
        // 181 (user 11-25: "兩個號在一個群里…就相當于是同一個人，就不用回復了"; "應該點開把那個紅點給點掉，而不是應該回復"):
        // the owner's own lines here are what this side's other account can see; a line on this side that is one of the
        // owner's on the other (sent by 小藍 or read there as mine) is from the owner's other account: opened, never
        // reported, and its sender learned.
        let t = now()
        state.sent.removeAll { t - $0.at > XiaoLanSelf.sentWindow }
        for line in fresh where line.mine { state.sent.append(XiaoLanSelf.Sent(app: app, chat: name, text: line.text, at: t)) }
        if state.sent.count > 200 { state.sent.removeFirst(state.sent.count - 200) }  // 183: was 60
        // 184 (C12; Echo 183, 11-26: a group line from a third account dropped, "no sender read", as iPad WeChat showed
        // no name over it): a group line whose sender reads as the group's name is not dropped: the newest such line is
        // the preview's writer when its mark opened the chat, the others go without a name. Lines of the quick bar's
        // buttons are still no one's (and C14 drops the bar itself).
        var nameless = 0
        if read.group {
            let unnamed = fresh.indices.filter { !fresh[$0].mine && XiaoLanSelf.noSender(fresh[$0].sender, chat: name) && !XiaoLanSelf.isButton(fresh[$0].sender) }
            for i in unnamed { fresh[i].sender = (i == unnamed.last ? markSender : nil) ?? "" }
            nameless = unnamed.filter { fresh[$0].sender.isEmpty }.count
            if !unnamed.isEmpty, let s = markSender {
                DebugLog.write("watch: \(app.rawValue): \(name): sender not read over the line; the list's preview says \(s)")
            }
        }
        var own: [String] = [], unread: [String] = []
        // 192 (O1, Echo 185 11-26: in 企微测试群 a member with the owner's name was taken for the owner and never
        // reported): 「a group both accounts are in」, as the rule says — the other app has been in this group too
        let shared = read.group && XiaoLanSelf.sharedGroup(name, app: app, chats: Array(state.history.keys))
        let echoes = state.echoes[key] ?? []
        var echoed = 0
        let others = fresh.filter { line in
            guard !line.mine else { return false }
            if XiaoLanMediaFind.isEcho(line.text, of: echoes) { echoed += 1; return false }  // 188
            let owners = names + XiaoLanSelf.learned
            // 189 (N22, Echo 189, 11-27 12:56 首爾; user: 「我正常發完過后，他直接就沒回我呀，沒反應了」): the tester's
            // 「我在等你我回我」 in 企微测试群, answered from WeCom 「【模拟服务器】收到：我在等你我回我」, was taken on WeChat's
            // side for the owner's own words (a part of what was sent there), OWNER_WECHAT_REMARK learned as the owner's other account
            // and every line of theirs left unanswered after. A line reported as someone else's is no echo of the owner;
            // a name is learned only from the owner's whole words, six characters or more.
            if XiaoLanSelf.sentByOther(line.text, chat: name, app: app, sent: state.sent, now: t),
               state.reportedLines[XiaoLanSelf.plain(line.text)] == nil {
                if !line.sender.isEmpty && !XiaoLanSelf.isOwner(line.sender, names: owners)
                    && !XiaoLanSelf.noSender(line.sender, chat: name)
                    && XiaoLanSelf.sentByOther(line.text, chat: name, app: app, sent: state.sent, now: t, whole: true) {
                    XiaoLanSelf.learn(XiaoLanPanes.listName(line.sender))
                    DebugLog.write("watch: \(app.rawValue): \(name): \(line.sender) said what the owner said on the other app: the owner's other account, learned")
                }
                own.append(line.sender)
                return false
            }
            // 183 (Echo 182 overnight, 11-26: 24 lines "企业名片: 发起收款 •推荐客服" and "企微测试群: …" reported): in a
            // group, a line whose sender reads as the group's own name or as a button of the app was not read right.
            if read.group && XiaoLanSelf.noSender(line.sender, chat: name) { unread.append(line.text); return false }
            if XiaoLanSelf.isOwner(line.sender, names: owners) {
                // 183 (11-26: a tester called 主人 wrote privately to WeCom and was never answered, the owner's name):
                // in a group both accounts are in, the name is enough; in a private chat only what the owner said on
                // the other side is the owner's.
                if shared { own.append(line.sender); return false }
                DebugLog.write("watch: \(app.rawValue): \(name): \(line.sender) has the owner's name \(read.group ? "in a group the other account was not seen in (O1)" : "in a private chat"), not a line the owner sent: reported")
            }
            return true
        }
        if !unread.isEmpty {
            DebugLog.write("watch: \(app.rawValue): \(name): \(unread.count) line(s) of the app's buttons: not reported")
        }
        if echoed > 0 { DebugLog.write("watch: \(app.rawValue): \(name): \(echoed) line(s) of a voice note's words, reported with it: not again") }
        if nameless > 0 { DebugLog.write("watch: \(app.rawValue): \(name): \(nameless) line(s) with no sender read: reported without a name") }
        if !own.isEmpty {
            DebugLog.write("watch: \(app.rawValue): \(name): \(own.count) line(s) from the owner's other account (\(Set(own).sorted().joined(separator: "、"))): opened, not reported")
        }
        var messages = others.map { line in
            ReadMessage(chat: name, group: read.group, sender: line.sender, text: line.text,
                        atMe: XiaoLanMediaFind.atMe(line.text, names: names))  // 188 (B29): 「＠」 as OCR reads it on WeChat
        }
        // 242 (XiaoLanSelf.handTyped): a new line of mine 小藍 did not type is the owner's, by hand: reported first, as
        // the owner's (the kernel leaves the chat to the owner a while and learns the words, with the lines of others
        // over it), and the others' lines read with it as the owner's to answer. Only where this read goes on from one
        // made before (lines of mine from before the watch are no one's news), and never in a WeCom group on WeChat's
        // side (WeCom's to report).
        var byHand = 0
        if before != nil, pick.anchored, !firstSinceLaunch, !stale,
           !(app == .wechat && WatchSettings.weworkOn && read.group && XiaoLanPanes.weComGroupTitle(title) && state.isSharedWeComGroup(name)) {
            let theirs = lines.filter { !$0.mine }.map(\.text)
            let hand = fresh.filter {
                $0.mine && XiaoLanSelf.handTyped($0.text, chat: name, app: app, typed: state.typedTexts,
                                                 otherOrders: state.otherOrders, theirs: theirs, now: t)
            }
            if !hand.isEmpty {
                byHand = hand.count
                for i in messages.indices { messages[i].ownerHere = true }
                let owner = hand.map { line -> ReadMessage in
                    let upTo = lines.lastIndex(of: line) ?? lines.count
                    var m = ReadMessage(chat: name, group: read.group, sender: "me", text: line.text)
                    m.ownerManual = true
                    m.preceding = lines[..<upTo].filter { !$0.mine }.suffix(3).map { "\($0.sender.isEmpty ? name : $0.sender): \($0.text.prefix(200))" }
                    return m
                }
                messages = owner + messages
                DebugLog.write("watch: \(app.rawValue): \(name): \(hand.count) line(s) of mine 小藍 did not type — the owner's, by hand: reported as the owner's\(others.isEmpty ? "" : "; \(others.count) of others' read with it left to the owner")")
            }
        }
        if before == nil && !fromMark { DebugLog.write("watch: \(app.rawValue): \(name): history starts here (\(lines.count) line(s))") }
        // 186/250: a shared WeCom group (exists on BOTH WeChat and right-side WeCom) is WeCom's to report and answer;
        // a WeChat-only external WeCom group (absent from WeCom's pane) is reported & learned normally by WeChat.
        if app == .wechat, WatchSettings.weworkOn, read.group, XiaoLanPanes.weComGroupTitle(title), state.isSharedWeComGroup(name), !messages.isEmpty {
            DebugLog.write("watch: wechat: \(name) is a WeCom group: \(messages.count) line(s) left to WeCom; opened, not reported")
            return 0
        }
        // 188 (user 11-27: links, pictures, videos, files and voice notes opened and looked at): a line that is one of
        // them (its kind on) is reported after it is looked at (paneMediaRun, right after this read); one shown only by
        // the red mark's preview (「[语音] 7"」: a voice note or a video has no words of its own to read) too.
        var jobs: [MediaJob] = []
        let kinds = messages.map { XiaoLanMediaFind.kind(of: $0.text) }
        var plain: [ReadMessage] = []
        // 192 (N45): a line of others quoting a link, a file, a picture or a video (its grey quote under it) is a question
        // about that message: opened, looked at, and the line reported with what was seen
        let quotePx = WatchOCR.Pixels(look.crop)
        for (i, m) in messages.enumerated() {
            if m.ownerManual || m.ownerHere { plain.append(m); continue }  // 242: the owner's, or left to the owner
            var quoted: (text: String, at: CGPoint)?
            var question = m.text
            if kinds[i] == nil, let px = quotePx {
                quoted = XiaoLanMediaFind.quoteUnder(look.rows, line: m.text,
                                                     rank: messages[(i + 1)...].filter { $0.text == m.text }.count,
                                                     pictureHead: app == .wework,  // 211: WeCom's quote of a picture
                                                     isBox: { XiaoLanMediaFind.onQuote($0, px) })  // 193: WeCom's box too
                // 209 (Echo 208 11-29 21:02, WeCom: the quote's 「主人：」 joined to the question): the question without it
                if quoted == nil, let bare = XiaoLanMediaFind.questionAfterHead(m.text),
                   let q = XiaoLanMediaFind.quoteUnder(look.rows, line: bare, rank: messages[(i + 1)...].filter { $0.text == m.text }.count,
                                                       pictureHead: app == .wework, isBox: { XiaoLanMediaFind.onQuote($0, px) }) {
                    DebugLog.write("watch: \(app.rawValue): \(name): 「\(m.text.prefix(24))」 read with its quote's writer at its front; the question 「\(bare.prefix(20))」")
                    (quoted, question) = (q, bare)
                }
            }
            // 198 (B15, Echo 197 11-28 15:41, the owner: 「引用的對」: 「这里面是什么」 quoting a line of words went to the
            // server bare, and the answer guessed): a quote of words goes with the line, after it (as a media quote's
            // account does: the line's own words stay its first line, for its quote and its dedupe)
            if let q = quoted, XiaoLanMediaFind.quotedKind(q.text) == nil {
                var withQuote = m
                withQuote.text += "\n（引用：\(q.text.prefix(120))）"
                DebugLog.write("watch: \(app.rawValue): \(name): 「\(m.text.prefix(20))」 quotes words: 「\(q.text.prefix(30))」 (B15)")
                plain.append(withQuote)
                continue
            }
            if let q = quoted, let qk = XiaoLanMediaFind.quotedKind(q.text), MediaSettings.on(qk) {
                guard WatchSettings.shouldAutoOpenMedia(group: read.group, chat: name, atMe: m.atMe) else {
                    plain.append(m)
                    continue
                }
                DebugLog.write("watch: \(app.rawValue): \(name): 「\(m.text.prefix(20))」 quotes a \(qk.rawValue): 「\(q.text.prefix(40))」")
                var job = MediaJob(app: app, side: look.side, chat: name, group: read.group, sender: m.sender, kind: qk,
                                   text: q.text, atMe: m.atMe)
                job.question = question  // 209: without a quote's writer joined to it
                job.questionRank = messages[(i + 1)...].filter { $0.text == m.text }.count
                jobs.append(job)
                continue
            }
            guard let kind = kinds[i], MediaSettings.on(kind) else { plain.append(m); continue }
            // 249 (owner 12-11, Echo 247: opened spam ad card in 365-person group and scrolled 26 screens / 140 s):
            // in ordinary non-chime-in groups without @owner, never auto-open links, cards, images, voice or files.
            guard WatchSettings.shouldAutoOpenMedia(group: read.group, chat: name, atMe: m.atMe) else {
                DebugLog.write("watch: \(app.rawValue): \(name): skipped opening \(kind.rawValue) in non-chime-in group")
                plain.append(m)
                continue
            }
            // 189 (N32, Echo 189, 11-27 12:58–12:59 首爾: https://www.baidu.com, opened and read, came again as
            // 「…baiau.com」 then 「…bardu.com」 — read differently each time — and was opened again and answered twice): a
            // link of this chat read in the last 30 minutes, give or take two letters, is not opened again
            // 202 (Echo 201 11-28 21:15: a 公众号 card read again 13 minutes on, reported twice): a card by its title too
            if kind == .link, let key = XiaoLanMediaFind.linkKey(m.text)
                ?? XiaoLanMediaFind.cardTitle(m.text).map({ "card" + XiaoLanGroups.bare($0) })
                ?? XiaoLanMediaFind.foldKey(m.text) {  // 208
                let chatKey = "\(app.rawValue)|\(name)"
                let recent = (state.linksSeen[chatKey] ?? []).filter { t - $0.at < 1800 }
                if recent.contains(where: { XiaoLanMediaFind.sameLink($0.key, key) }) {
                    DebugLog.write("watch: \(app.rawValue): \(name): the link 「\(m.text.prefix(40))」 was read before (read a little differently); not again")
                    continue
                }
                state.linksSeen[chatKey] = recent + [(key: key, at: t)]
            }
            let rank = kinds[(i + 1)...].filter { $0 == kind }.count  // the newest of its kind is 0
            jobs.append(MediaJob(app: app, side: look.side, chat: name, group: read.group, sender: m.sender, kind: kind,
                                 text: m.text, atMe: m.atMe, rank: rank))
        }
        messages = plain
        let weComGroup = app == .wechat && WatchSettings.weworkOn && read.group && XiaoLanPanes.weComGroupTitle(title) && state.isSharedWeComGroup(name)
        // 193 (N61): only a message with no words of its own (a voice note, a video, a picture) is taken from the preview;
        // a link or a file has words, so it is among this time's lines or it is not new
        // 242 (Echo 241, 12-10 06:03:03, a private chat: the preview's 「[语音] 5"」 was the owner's own voice note, sent by
        // hand — the window's newest line, mine — opened, written out and answered as the friend's): the window's newest
        // line mine, the preview (the chat's newest) is mine too
        let newestMine = lines.last?.mine == true
        let previewAllowsMedia = WatchSettings.shouldAutoOpenMedia(group: read.group, chat: name, atMe: false)
        if previewAllowsMedia, fromMark, !missed, own.isEmpty, byHand == 0, !newestMine, !weComGroup, let preview = markPreview, let kind = XiaoLanMediaFind.tag(preview), MediaSettings.on(kind),
           [.voice, .video, .image].contains(kind), !jobs.contains(where: { $0.kind == kind }),
           !(read.group && (markSender.map { XiaoLanSelf.isOwner($0, names: names + XiaoLanSelf.learned) } ?? false)) {
            if let i = XiaoLanMediaFind.previewsVideo(kind, newest: lines.last.flatMap { XiaoLanMediaFind.tag($0.text) }, jobs: jobs.map(\.kind),
                                                      marked: markCount, read: jobs.count + messages.count) {
                DebugLog.write("watch: \(app.rawValue): \(name): the picture read is the video its preview says")
                jobs[i].kind = kind
                jobs[i].text = "[视频]"
            } else {
                jobs.append(MediaJob(app: app, side: look.side, chat: name, group: read.group, sender: markSender ?? "", kind: kind,
                                     text: preview, atMe: false))
            }
        }
        if !jobs.isEmpty {
            let newest = XiaoLanMediaFind.newestWords(lines.map(\.text))  // 193 (N54)
            for i in jobs.indices { jobs[i].newest = newest }
            state.media += jobs
            state.mediaFound[key] = (theirs: XiaoLanBatch.theirsAfterMine(lines), at: now())  // 245
            if state.mediaFound.count > 40 { state.mediaFound = state.mediaFound.filter { now() - $0.value.at < 120 } }
            DebugLog.write("watch: \(app.rawValue): \(name): \(jobs.map { $0.kind.rawValue }.joined(separator: ", ")) to open and look at")
        }
        guard !messages.isEmpty else {
            // 188 (B45): a red mark that gave nothing to report, and no line said why above, is said and kept
            if fromMark && own.isEmpty && unread.isEmpty && jobs.isEmpty {
                let tail = lines.suffix(3).map { "\($0.mine ? "mine" : $0.sender)「\($0.text)」" }.joined(separator: " ")
                DebugLog.write("watch: \(app.rawValue): \(name): opened by its red mark, nothing to report (preview \(markPreview.map { "「\($0)」" } ?? "not read"), last read \(tail))")
                WatchChatOpen.keepFrame(look.crop)
            }
            return jobs.count
        }
        if let route = groupRoute {
            for i in messages.indices { messages[i].groupRoute = route }
        }
        // 277 (小藍 276, 12-29 12:41 Taipei: a card, a picture and 「這是個啥」 read in one go; the words went first and were
        // answered 「我也没看懂」, the picture told 50 s later and passed over, a reply having just gone out)
        let held = XiaoLanMediaFind.wordsWait(group: read.group, jobs: jobs.count, byHand: messages.contains { $0.ownerManual || $0.ownerHere })
        if held {
            state.heldWords.append((app: app, chat: name, messages: messages))
        } else {
            ReadLog.append(messages)
            watchRead += messages.count
            (app == .wework ? weworkTool : chatTool).report(messages)
        }
        // 189 (N22): what someone else said, reported, is never the owner's words seen on the other app (a reply quoting it)
        for m in messages where !m.ownerManual { state.reportedLines[XiaoLanSelf.plain(m.text)] = t }  // 242: the owner's no one else's
        state.reportedLines = state.reportedLines.filter { t - $0.value < XiaoLanSelf.sentWindow }
        DebugLog.write("watch: \(app.rawValue): \(name): \(messages.count) new message(s) "
            + (held ? "told with the \(jobs.map { $0.kind.rawValue }.joined(separator: ", ")) that came with them, once looked at" : "reported"))
        return messages.count + jobs.count
    }

    /// 199: an app's window on its QR code page (logged out): noted once and the owner told; its window read as a chat
    /// or a list again, it is back.
    func paneNoteLoggedOut(_ looks: [PaneLook], _ state: inout PaneWatchState) {
        for l in looks {
            guard let app = state.apps[l.side] else { continue }
            let k = app.rawValue, name = app == .wework ? "企业微信" : "微信"
            if XiaoLanPanes.loggedOut(l.rows) {
                guard state.loggedOut[k] == nil else { continue }
                state.loggedOut[k] = now()
                DebugLog.write("watch: \(k): logged out (its QR code page); nothing done there until it is back")
                notifier.post(.failed, title: "\(name)在 iPad 上被登出了",
                              body: "请用手机扫码重新登录\(name)。登录前小蓝不会在\(name)里做任何事，它的指令会直接回报未执行。", run: "xiaolan-watch")
            } else if state.loggedOut[k] != nil, l.view != .unknown {
                state.loggedOut[k] = nil
                DebugLog.write("watch: \(k): logged in again; its orders go on")
            }
        }
    }

    /// A server order. Sending a message is done in its app's window; anything else goes the usual way (runOrder).
    private func paneOrder(_ order: ChatToolLink.Command, _ state: inout PaneWatchState) async {
        let link = order.app == .wework ? weworkTool : chatTool
        if link.isStopped(order.deliveryId) { link.finishStopped(order); return }
        // 246: the window kept from a send is for the next send to that chat only; any other order in between drops it
        if let s = state.lastShown, s.app != order.app || s.chat != order.chat { state.lastShown = nil }
        // 199 (Echo 198 11-28 18:36: WeChat logged out on the iPad — its QR code page — and the orders after it kept failing
        // on that page): an app logged out does none of its orders until it is back; the owner was told
        // 200: WeChat's watch off: its orders answered at once, nothing done in its window
        if order.app == .wechat, WatchSettings.wechatOff {
            link.finish(order, ok: false, reason: "小蓝暂停了守候个人微信（设定里关掉「暂停守候个人微信」才会执行），没有执行")
            return
        }
        if state.loggedOut[order.app.rawValue] != nil {
            link.finish(order, ok: false, reason: "\(order.app == .wework ? "企业微信" : "微信")在 iPad 上已登出（扫码登录页），没有执行：请先重新登录")
            return
        }
        await paneDismissNotice(order.app, &state)  // 202
        if order.type != ChatToolLink.sendMessage && order.type != ChatToolLink.replyMessage {  // 242
            state.otherOrders.removeAll { now() - $0.at > 600 }
            state.otherOrders.append(XiaoLanSelf.Sent(app: order.app, chat: order.chat, text: "", at: now()))
        }
        if order.type == ChatToolLink.deleteChat {  // 174
            watchStatus = "删除会话 \(order.chat)…"
            let done = await paneDelete(order.chat, app: order.app, &state)
            link.finish(order, ok: done.ok, reason: done.why)
            return
        }
        // 197 (user 11-28: 「寫成固定步驟」; N90): create, change and dissolve a group by fixed steps, not by the model
        if [206, 207, 219].contains(order.type) {
            let done = await paneGroupOrder(order, &state)
            link.finish(order, ok: done.ok, reason: done.why)
            return
        }
        // 197 (user 11-28: 「跟圈也做成固定程序吧，還有爬樓」; Echo 197's model run for 260 went for the Home Screen, swiped
        // WeCom's list and never started): reading a friend's 朋友圈 and reading up a chat by fixed steps
        if order.type == 260, order.app == .wechat {
            let done = await paneFollowOrder(order, &state)
            link.finish(order, ok: done.ok, reason: done.why)
            return
        }
        if order.type == 515 {
            let done = await paneClimbOrder(order, &state)
            link.finish(order, ok: done.ok, reason: done.why)
            return
        }
        // 198 (user 11-28: 「撤回轉發發文件…引用回覆…大概步驟要做成固定程序」): 204 goes as 203 with its original line
        // quoted (paneSend's own quote, as the watch's replies); 226 by fixed steps
        // 198: a file by fixed steps (a picture or a video still the model's way: nil)
        if order.type == 218 {
            guard !GroupRoute.generic(WatchOCR.titled(order.chat).name) else {
                link.finish(order, ok: false, reason: "附件无法核实未命名群，未发送")
                return
            }
            switch RelayLedger.shared.begin(order.deliveryId) {
            case .confirmed: link.finish(order, ok: true, reason: "已确认发过此附件"); return
            case .unknown: link.finish(order, ok: false, reason: OrderOutcome.unknownMark + "不重复发文件"); return
            case .send: break
            }
            let fields = XiaoLanOrders.Fields(order.raw)
            var done = await paneSendFileOrder(order, &state) ?? (ok: false, why: "未识别附件类型")
            RelayLedger.shared.finish(order.deliveryId, sent: done.ok, typed: done.why.hasPrefix(OrderOutcome.unknownMark))
            let note = fields.s("extraText")
            if done.ok, !note.isEmpty {
                let sent = await paneSend(note, to: order.chat, app: order.app, &state)
                if !sent.ok { done.why = "文件已发，附言没发出：\(sent.why)" }
            }
            if !done.ok { await paneClosePlusPanel(order.app, &state) }  // 228
            link.finish(order, ok: done.ok, reason: done.why)
            if XiaoLanOrders.mediaKind(fileType: fields.s("fileType"), url: fields.s("fileUrl")) == .photos {
                await paneCleanAlbumCopy(&state)  // 261
            }
            return
        }
        if order.type == 205 {
            let done = await paneForwardOrder(order, &state)
            link.finish(order, ok: done.ok, reason: done.why)
            return
        }
        if order.type == 226 {
            let done = await paneRecallOrder(order, &state)
            link.finish(order, ok: done.ok, reason: done.why)
            return
        }
        guard order.type == ChatToolLink.sendMessage || order.type == ChatToolLink.replyMessage else { await runOrder(order); return }
        if let why = PrivacyGuard.check(order.text, words: WatchSettings.privateWords, numbers: WatchSettings.blockNumbers) {
            DebugLog.write("watch: order withheld: \(why)")
            link.finish(order, ok: false, reason: ChatToolLink.reasonPrivacy)
            return
        }
        watchStatus = "发送到 \(order.chat)…"
        switch RelayLedger.shared.begin(order.deliveryId) {
        case .confirmed:
            link.finish(order, ok: true, reason: "同一条消息已确认发送")
            return
        case .unknown:
            link.finish(order, ok: false, reason: OrderOutcome.unknownMark + "上次发送未确认，不重复输入")
            return
        case .send: break
        }
        let typedBefore = state.typed
        state.mentioned = false  // 277
        // 197 (N78): answers to the same kind of line (two 「[图片]」) still waiting for this chat after this one: this one
        // quotes that many up from the newest (answers go oldest first)
        let sameKind = order.quote.isEmpty ? 0
            : link.pending.filter { $0 != order && $0.app == order.app && $0.chat == order.chat && $0.quote == order.quote }.count
        let moreForChat = link.pending.contains { $0 != order && $0.app == order.app && $0.chat == order.chat }
        var sent = await paneSend(order.text, to: order.chat, app: order.app, quote: order.quote, quoteFromEnd: 1 + sameKind, hasMorePending: moreForChat, route: order.groupRoute,
                                  asked: ChatToolLink.isQA(order.messageId) ? order.asked : "", at: order.at, deliveryId: order.deliveryId, &state)
        RelayLedger.shared.finish(order.deliveryId, sent: sent.ok, typed: state.typed != typedBefore)
        if !sent.ok, link.isStopped(order.deliveryId) {
            state.retried[order.key] = nil
            link.finishStopped(order)
            return
        }
        // 264: the owner answered the line this reply was for by hand — his to give: not tried again, nobody told
        if !sent.ok, sent.why == XiaoLanSelf.ownerAnswered {
            state.retried[order.key] = nil
            link.finish(order, ok: false, reason: sent.why)
            return
        }
        if !sent.ok && state.typed != typedBefore && !order.deliveryId.isEmpty {
            sent.why = OrderOutcome.unknownMark + sent.why
        }
        sent.why = ChatToolLink.notSentSaid(sent.why, wework: order.app == .wework)  // 193 (N64)
        if !sent.ok {
            DebugLog.write("watch: \(order.app.rawValue): the message to \(order.chat) not sent: \(sent.why)")  // 189 (N16)
            // 189 (N16, Echo 188, 11-27 11:36: 测试群's QA reply failed before a word was typed and was dropped; the line was
            // asked again 14 s later): a QA reply not sent with nothing typed goes once more, first (nothing can go twice)
            // 189 (N33, Echo 189, 11-27 12:59 首爾: four replies to 主人 failed twice each and were dropped, the customer
            // never answered and the owner never told): three more tries, 1, 3 and 6 s apart; then the owner is told
            let tries = state.retried[order.key, default: 0]
            if ChatToolLink.isQA(order.messageId), state.typed == typedBefore, tries < 3 {
                state.retried[order.key] = tries + 1
                DebugLog.write("watch: nothing was typed for it; the reply to \(order.chat) goes again, first (try \(tries + 2) of 4)")
                try? await Task.sleep(nanoseconds: UInt64([1, 3, 6][tries]) * 1_000_000_000)
                link.retry(order)
                return
            }
            // 277 (小藍 276, 12-30 14:10: 「發消息」 given up at the search box after one try; the same order four minutes later
            // went at once): an order of the server's too, once more, when nothing was typed and what failed was the
            // search box or the keyboard — not a chat that is not there
            if !ChatToolLink.isQA(order.messageId), state.typed == typedBefore, tries < 1, ChatToolLink.worthAnotherTry(sent.why) {
                state.retried[order.key] = tries + 1
                DebugLog.write("watch: nothing was typed for it; the order for \(order.chat) goes again, first (try 2 of 2)")
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                link.retry(order)
                return
            }
            if ChatToolLink.isQA(order.messageId) {
                DebugLog.write("watch: \(order.app.rawValue): the reply to \(order.chat) not sent after \(tries + 1) tries; the owner is told")
                notifier.post(.failed, title: "小蓝有一条回复没发出去",
                              body: "「\(order.chat)」：\(sent.why)。请看一下这个聊天，需要的话手动回复。", run: "xiaolan-watch")
            }
        }
        state.retried[order.key] = nil
        var said = sent.ok ? (order.at.isEmpty || state.mentioned ? "" : ChatToolLink.reasonNoAt) : sent.why
        if sent.ok, order.type == ChatToolLink.replyMessage, !state.lastQuoted, !state.lastQuoteSkipped {  // 198, 253
            said = "聊天里没找到原消息「\(order.quote.prefix(20))」，没有引用，已直接发送"
        }
        link.finish(order, ok: sent.ok, reason: said)
        // 189 (speed; user 11-27: the second of two replies to 企微测试群 began 4 s after the first was sent): the next order
        // for the same chat starts from the window as it showed this line sent, no new look of both windows
        if sent.ok, let shown = sent.shown, link.pending.contains(where: { $0.app == order.app && $0.chat == order.chat }) {
            state.lastShown = (app: order.app, chat: order.chat, look: shown, at: now())
        }
        // 183 (Echo 182 overnight, 11-26: the answer waited 1.5–2.5 s for the keyboard to go down): answered first.
        // 196 (speed; Echo 195 11-28: 2–4 s between a send and the next reply's first move, part of it a whole-screen
        // read for a keyboard the send's own 「down」 had put away): another reply waiting for this chat, the keyboard is
        // left for it (its quote raises it again; a system keyboard is put down by the send anyway)
        let more = sent.ok && link.pending.contains(where: { $0.app == order.app && $0.chat == order.chat })
        if let shown = sent.shown, !more { await paneDismissKeyboard(shown) }
    }

    /// Open `chat` in its app's window (already open, or a row on its list), type `text` and send it. `shown`: the
    /// window showing the line sent (its keyboard is put down after the answer).
    private func paneSend(_ text: String, to chat: String, app: XiaoLanOrders.App, quote: String = "", quoteFromEnd: Int = 1,
                          hasMorePending: Bool = false, route: GroupRoute? = nil, asked: String = "", at: [String] = [], deliveryId: String = "", _ state: inout PaneWatchState) async -> (ok: Bool, why: String, shown: PaneLook?) {
        let deliveryLink = app == .wework ? weworkTool : chatTool
        if deliveryLink.isStopped(deliveryId) { return (false, ChatToolLink.stopReason, nil) }
        // 277: those to mention are picked from WeChat's own list; the 「@名字」 written in the words is not typed then
        let mention = !at.isEmpty && app == .wechat && quote.isEmpty && route == nil
        if mention && at.count > 5 { return (false, "一次最多艾特五人，没有发", nil) }
        let body = mention ? XiaoLanPanes.withoutMentions(text, at) : text
        // Keep a nonempty signature for receipt checks even for a mention with no message after it.
        let text = mention && body.isEmpty ? at.map { "@" + $0 }.joined(separator: " ") : body
        if (app == .wechat && GroupRoute.generic(WatchOCR.titled(chat).name)) != (route != nil) {
            return (false, "无法确认原群，已停止发送", nil)
        }
        let destination = route?.listDisplayName ?? chat
        let appName = app == .wework ? "企业微信" : "微信"
        let prepared = state.prepared  // 245: its field made ready while the reply came (panePrepareField)
        state.prepared = nil
        // 189 (speed): the window just seen showing my line in this chat, the order before being for it too (the field
        // is still found and checked on a new look below)
        var found: PaneLook?
        // 246 (Echo 245 on the iPad, 12-11 03:10–03:12 台北, three orders to 企微测试群 at once, twice: 3.1–3.6 s from one
        // sent to the next field click on a still screen — the line shown, 小藍's keyboard down — part of it a text
        // read of the whole screen's lower part for a system keyboard, then cmd+a, backspace and 0.6 s for an empty field):
        // the next send to the chat my last line just went to, within 4 s, nothing else done in between (paneOrder drops
        // the window for any other order): no system keyboard can have come up and the field was seen emptied by that
        // send's return — neither is looked for or done again.
        var followOn = false
        if route == nil, let s = state.lastShown, s.app == app, s.chat == chat, now() - s.at < 4 {
            found = s.look
            followOn = true
            DebugLog.write("watch: \(app.rawValue): \(chat): the next line right after my last one there; no keyboard check, no clearing")
        } else {
            found = await paneFind(app, &state)
        }
        state.lastShown = nil
        // 12-05 (night run round 5, 06:00 Taipei: an order came as the watch had just called WeChat up, its window not
        // drawn yet, and was given up at once, 「屏幕上没有微信的窗口」): its window looked for again, 15 s at the most.
        var waited = 0
        while found == nil, waited < 10, watching, !Task.isCancelled {
            waited += 1
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            found = await paneFind(app, &state)
        }
        if found != nil, waited > 0 { DebugLog.write("watch: \(app.rawValue): its window found for \(chat)'s order after \(waited) more look(s)") }
        guard var look = found else {
            return (false, "屏幕上没有\(appName)的窗口（请把微信和企业微信左右分屏）", nil)
        }
        // 183: WeChat's ＋ menu over the list: closed first (none of its rows clicked).
        if XiaoLanPanes.plusMenu(look.rows) {
            await paneCloseMenu(look)
            guard let closed = await paneLook(look.side, after: now(), until: { !XiaoLanPanes.plusMenu($0.rows) }),
                  !XiaoLanPanes.plusMenu(closed.rows) else { return (false, "\(appName)的＋菜单没有关掉", nil) }
            look = closed
        }
        // 180: a list's title is no chat to send to (178 replied "into 微信", the WeChat list read as a chat).
        guard !XiaoLanPanes.listTitles.contains(WatchOCR.titled(chat).name) else { return (false, "「\(chat)」不是会话", nil) }
        // 217 (Echo 216, 12-02 15:00 and 15:11, WeChat in 测试群 with a banner over its title as a quote for 主人 came:
        // the chat under the banner was taken for 主人, the one last read there (N20) — the line to quote looked for
        // up three screens of 测试群, then 「窗口是「测试群（6）」不是「主人」，没有发」): a banner over the window's top as
        // an order comes is waited out first (5 s at the most), and the chat is told by its own title
        var bannerWaited = 0.0
        while bannerWaited < 5, WatchOCR.bannerShown(Array(look.rows.joined()), px: WatchOCR.Pixels(look.crop)) {
            if bannerWaited == 0 {
                DebugLog.write("watch: \(app.rawValue): a banner over the window's top as an order comes; waited out before its chat is told")
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            bannerWaited += 0.5
            guard let l = await paneLooks(side: look.side).first(where: { $0.side == look.side }) else { break }
            look = l
        }
        let openHere = state.openChat  // 189 (N20)
        func isChat(_ l: PaneLook) -> Bool {
            guard case .chat(let t) = l.view else { return false }
            if let route {
                guard let view = WatchOCR.screen(l.crop, title: t, banner: false) else { return false }
                return route.matches(title: t, lines: view.lines)
            }
            if WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: chat) { return true }
            // 189 (N20): a banner over the window's top: the chat under it is the one last read there without one
            if let known = openHere[l.side], WatchChatOpen.sameChat(WatchOCR.titled(known).name, listName: chat),
               WatchOCR.bannerShown(Array(l.rows.joined()), px: WatchOCR.Pixels(l.crop)) { return true }
            return false
        }
        var openedHere = false, banded = false
        // 186 (B24): whether the list's preview of this chat already showed the text before it was sent (an older line
        // alike), nil when the chat was not opened from its list here.
        var shownBefore: Bool?
        // 183 (Echo 182 overnight, 11-26, n=95: WeCom already in 企微测试群 was sent back to its list, 20 s, and the
        // order failed): another title read is looked at once more, on a fresh frame (a chat scrolling as a line comes
        // in reads wrong), before the window leaves its chat; what was read is logged.
        // 218 (Echo 217, 12-02 16:13, WeChat: 测试群（6） read by its title, then a banner came down — WeCom writing
        // to a group both are in — and on the look made again the chat under the banner was taken for 主人, the one
        // last read there (N20): 「主人 is open after all」, its line to quote looked for up three screens of 测试群,
        // nothing sent): on the look made again the chat is told by its own title only.
        func titledSo(_ l: PaneLook) -> Bool {
            if route != nil { return isChat(l) }
            guard case .chat(let t) = l.view else { return false }
            return WatchChatOpen.sameChat(WatchOCR.titled(t).name, listName: chat)
        }
        if !isChat(look), case .chat(let seen) = look.view {
            await paneNoticeGone(app.rawValue)  // 218: a notice over the title bar is read as the title (「现在」, its time)
            if let again = await paneLook(look.side, after: now(), tries: 2, band: (0, XiaoLanPanes.topBand), until: titledSo),
               titledSo(again) {
                DebugLog.write("watch: \(app.rawValue): \(chat) is open after all (read as \(seen) first)")
                (look, banded) = (again, true)
            } else {
                DebugLog.write("watch: \(app.rawValue): \(chat) wanted, \(seen) open; back to the list")
                // 198 (B7, Echo 197 11-28 15:40: in 测试群 right after a reply, 「主人」 read for its title — no banner then —
                // and the window sent back to its list, 17 s lost): what was read as the title, kept to see which line it was
                WatchChatOpen.keepFrame(look.crop)
            }
        }
        if !isChat(look) {
            // 217 (Echo 216, 12-02 14:36–14:49, WeChat with WeCom writing to a group both are in: the back's click fell
            // on a banner — 企微测试群 open as a sheet over 测试群, or as a chat over the chat before it — and after its
            // one back the order was given up, 「没有回到会话列表」, six times): back to the list by as many steps as it
            // takes, three at the most — a sheet over the chat closed by its ✕ (as the watch closes one), another chat
            // left by its back arrow.
            var steps = 0, backMissed = 0
            // 12-05 (night run round 5, 06:00 Taipei: the watch had just begun and WeChat's window still showed its
            // start-up picture; three orders came at once and were given up within 6 s, 「微信没有回到会话列表」): a window
            // that is neither a chat nor its list is waited for first, 15 s at the most.
            if look.view == .unknown, let ready = await paneLook(look.side, after: now(), tries: 30, until: { $0.view != .unknown }) {
                if ready.view != .unknown { DebugLog.write("watch: \(app.rawValue): its window was not ready for \(chat)'s order; now it is") }
                look = ready
            }
            while look.view != .list, steps < 3 {
                steps += 1
                // 238 (Echo 237, 12-09 03:26Z: a search page left open — 「测试群」 in its box read as a chat's title —
                // was "closed by its ✕" twice as a sheet, then its back arrow clicked, and the order given up): a page
                // with 取消 at its top is left by its 取消
                if let cancel = XiaoLanPanes.cancelButton(look.rows) {
                    DebugLog.write("watch: \(app.rawValue): a search page on the way back to the list; its 取消 clicked")
                    _ = await paneTap(cancel, in: look.rect, wide: 0.03)
                } else if let spx = WatchOCR.Pixels(look.crop), let close = XiaoLanPanes.sheetClose(spx) {
                    if let cancel = XiaoLanPanes.actionSheetCancel(look.rows) {  // 202: one asking to delete or recall: its 取消, never a ✕ spot
                        DebugLog.write("watch: \(app.rawValue): a sheet asking to delete or recall on the way back to the list; its 取消 clicked")
                        _ = await paneTap(cancel, in: look.rect, wide: 0.1, tall: 0.012)
                    } else {
                        DebugLog.write("watch: \(app.rawValue): a sheet over the window on the way back to the list (a banner clicked?); closed by its ✕")
                        paneSheetNoteLeft(look, close: close, app: app, &state)  // 236: an order goes first; its chat is read after
                        _ = await paneSeenTap(XiaoLanPanes.onScreen(close, in: look.rect), half: (0.015, 0.012))
                    }
                } else if case .chat = look.view {  // another chat: back to the list first
                    // 228 (227 on the iPad 12-04 07:35Z and 07:40Z, twenty orders a round: the short hop rested 0.015 and
                    // 0.023 under the arrow, nothing clicked — as it should be — and a quote's order was given up at once;
                    // that day's hops: 33 of 35 on the arrow, the middle error ~0): as 227's groupList, a round that
                    // clicked nothing is the next round's to do, looked at afresh; two such rounds, given up
                    if !(await paneBack(look, app.rawValue)) {
                        backMissed += 1
                        guard backMissed < 2, let again = await paneLook(look.side, after: now(), tries: 3, until: { _ in true }) else {
                            return (false, "\(appName)没有回到会话列表（返回键旁看不到鼠标，没有点）", nil)
                        }
                        DebugLog.write("watch: \(app.rawValue): back clicked nothing this round; once more")
                        look = again
                        continue
                    }
                } else {
                    break
                }
                guard let next = await paneLook(look.side, after: now(), tries: 6, until: { l in
                    l.view == .list || WatchOCR.Pixels(l.crop).flatMap({ XiaoLanPanes.sheetClose($0) }) != nil
                }) else {
                    return (false, "\(appName)没有回到会话列表", nil)
                }
                look = next
            }
            guard look.view == .list else { return (false, "\(appName)没有回到会话列表", nil) }
            // 213 (212, 11-30 16:31: WeCom on 通讯录 as an order came — 「主人 is not in view on the list; searching for
            // it」, the contacts' own search, four 主人 in its results): on another tab of its bar, the first tab first
            if let px = WatchOCR.Pixels(look.crop), let first = XiaoLanPanes.otherTab(look.rows, px) {
                DebugLog.write("watch: \(app.rawValue): on another tab of its bar (「\(XiaoLanPanes.titleLine(look.rows))」) as a message comes; its first tab clicked")
                _ = await paneTap(first, in: look.rect, wide: 0.04, tall: 0.012)
                guard let list = await paneLook(look.side, after: now(), tries: 6, until: { l in
                    l.view == .list && (WatchOCR.Pixels(l.crop).map { XiaoLanPanes.otherTab(l.rows, $0) == nil } ?? false)
                }), list.view == .list, let lpx = WatchOCR.Pixels(list.crop), XiaoLanPanes.otherTab(list.rows, lpx) == nil else {
                    return (false, "\(appName)停在别的分页（通讯录／工作台…），没有切回会话列表", nil)
                }
                look = list
            }
            shownBefore = XiaoLanPanes.previewText(look.rows, of: destination).map { XiaoLanSelf.previewShowsSent($0, text) }
            let entries = XiaoLanPanes.entries(look.rows)
            if let route, entries.contains(where: { $0.name == destination }), !route.unique(in: entries.map(\.name)) {
                return (false, "列表中有多个同名群，已停止发送", nil)
            }
            var target = entries.first { route != nil ? destination == $0.name : WatchChatOpen.sameChat(chat, listName: $0.name) }
                .map { CGPoint(x: 0.5, y: $0.box.midY) }
            var searchWhy: String?
            let inList = target != nil
            if target == nil {
                let query = route == nil ? chat : destination.trimmingCharacters(in: CharacterSet(charactersIn: "…."))
                guard query.count >= 2 || route == nil else { return (false, "群名信息不足，已停止发送", nil) }
                (target, searchWhy) = await paneSearch(query, look)
            }  // not in view: the list's search box
            if target == nil, let why = searchWhy { return (false, "\(appName)\(why)，没有搜「\(chat)」", nil) }
            guard var row = target else { return (false, "\(appName)里搜不到「\(chat)」", nil) }
            let keyboardBefore = keyboardBridge.onScreen()
            // 183 (Echo 182 overnight, 11-26: each look whole, ~1 s): the chat told by its title band alone.
            // 183 (11-26: a click right after the pointer arrived did nothing, twice; 182's 5j: the list moved between
            // the look and the click, and another chat opened): not open, the row once more: still the list, the same
            // spot; another chat, back to the list and its row again.
            var opened: PaneLook?
            for attempt in 0..<2 {
                guard await paneTap(row, in: look.rect, tall: Self.rowTall) else { return (false, ChatToolLink.reasonNotSent, nil) }
                opened = await paneLook(look.side, after: now(), band: (0, XiaoLanPanes.topBand), until: isChat)
                if let o = opened, isChat(o) { break }
                guard attempt == 0, route == nil else { break }
                if let o = opened, case .chat(let other) = o.view {
                    DebugLog.write("watch: \(app.rawValue): \(other) opened, not \(chat) (the list moved); back and once more")
                    guard await paneBack(o, app.rawValue),
                          let list = await paneLook(look.side, after: now(), tries: 6, until: { $0.view == .list }),
                          let again = XiaoLanPanes.entries(list.rows).first(where: { WatchChatOpen.sameChat(chat, listName: $0.name) })
                    else { break }
                    (look, row) = (list, CGPoint(x: 0.5, y: again.box.midY))
                } else {
                    DebugLog.write("watch: \(app.rawValue): \(chat) did not open; its row clicked once more")
                }
            }
            guard let open = opened, isChat(open) else {
                // 187 (Echo 186, 11-27: WeCom's search for 不存在的群187 was left open, 小藍 up over both windows, and
                // the watch stood still for minutes): a row found by the search that did not open closes the search.
                if !inList { await paneCloseSearch(look.side) }
                return (false, "\(appName)里没有打开「\(chat)」", nil)
            }
            look = open
            (openedHere, banded) = (!keyboardBefore, true)
        }
        // 277: the title bar as it is now, with the chat's title just read on it; looked at again before every step that
        // could touch another page (`movedAway`).
        var mark = WatchOCR.Pixels(look.crop).map { XiaoLanPanes.titleMark($0) }
        /// nil: still this chat. Otherwise why nothing may be clicked or typed. The picture as it is now is compared with
        /// `mark` (no wait, nothing read); only when it differs is the title read, and a title that cannot be read — not a
        /// list, not another chat's — holds nothing up, as before.
        func movedAway(_ step: String) async -> String? {
            if let mark, let frame = feed.frame, let crop = XiaoLanPanes.crop(frame, look.rect), let px = WatchOCR.Pixels(crop),
               XiaoLanPanes.sameTitleMark(mark, XiaoLanPanes.titleMark(px)) { return nil }
            var seen = await paneLook(look.side, after: now(), tries: 2, band: (0, XiaoLanPanes.topBand), until: isChat)
            if let s = seen, !isChat(s) { seen = await paneLook(look.side, after: now(), tries: 1, until: isChat) }
            guard let s = seen else { return "\(appName)的窗口不见了，没有打字" }
            if isChat(s) {
                mark = WatchOCR.Pixels(s.crop).map { XiaoLanPanes.titleMark($0) }
                return nil
            }
            switch s.view {
            case .chat(let t) where XiaoLanPanes.typingTitle(t): return nil
            case .chat(let t):
                DebugLog.write("watch: \(app.rawValue): \(step): the window shows 「\(t)」 now, not \(chat); nothing typed")
                return "\(appName)的窗口换成了「\(t)」，不是「\(chat)」，没有打字"
            case .list:
                DebugLog.write("watch: \(app.rawValue): \(step): \(chat) was closed, the window is on its list; nothing typed")
                return "「\(chat)」中途被关回了列表（可能有人在动），没有打字"
            case .unknown: return nil
            }
        }
        // 183: the lower part read once when only the title band was (the voice bar, a system keyboard).
        var low = look.rows
        if banded { low = await CandidatePicker.rowsOffMain(in: look.crop, top: 0.45, bottom: 1) }
        // 182 (Echo 181, 11-26): a chat left on its 按住 说话 bar is switched back to typing first; the switch puts the
        // field of this window in focus with the keyboard up, so it needs no second tap.
        var focused = false
        var fieldTapped = false  // 213: the field clicked here (not taken as focused by a keyboard that came up)
        if let toggle = XiaoLanPanes.voiceToggle(low) {
            DebugLog.write("watch: \(app.rawValue): \(chat) shows 按住 说话; switching to typing")
            // 183 (11-26: the first click on the toggle, right after the pointer arrived, did nothing; a second in place
            // switched it): still the voice bar, clicked once more.
            var typing: PaneLook?
            for attempt in 0..<2 {
                guard await paneTap(toggle, in: look.rect, wide: 0.03) else { break }
                typing = await paneLook(look.side, after: now(), band: (0.45, 1), until: { XiaoLanPanes.voiceToggle($0.rows) == nil })
                if let t = typing, XiaoLanPanes.voiceToggle(t.rows) == nil { break }
                if attempt == 0 { DebugLog.write("watch: \(app.rawValue): still 按住 说话; the toggle clicked once more") }
            }
            guard let t = typing, XiaoLanPanes.voiceToggle(t.rows) == nil else {
                return (false, "\(appName)的「\(chat)」停在「按住 说话」，没切回打字", nil)
            }
            (look, low, focused) = (t, t.rows, true)
        }
        // 187 (Echo 186, 11-27 00:33 首爾: three replies for 测试群 typed into 企微测试群's sheet over it, sent from WeChat):
        // a sheet of another chat over this one: its field is the other chat's. Closed by its ✕; nothing typed.
        if let spx = WatchOCR.Pixels(look.crop), XiaoLanPanes.sheetClose(spx) != nil, let cancel = XiaoLanPanes.actionSheetCancel(low) {
            DebugLog.write("watch: \(app.rawValue): a sheet asking to delete or recall over \(chat); its 取消 clicked, not sent")
            _ = await paneTap(cancel, in: look.rect, wide: 0.1, tall: 0.012)
            return (false, "\(appName)的「\(chat)」上有删除／撤回的确认框（已点取消），这次没有发", nil)
        }
        if let spx = WatchOCR.Pixels(look.crop), let close = XiaoLanPanes.sheetClose(spx) {
            DebugLog.write("watch: \(app.rawValue): another chat open over \(chat) as a sheet; closed by its ✕")
            paneSheetNoteLeft(look, close: close, app: app, &state)  // 236: this send goes first; the sheet's chat is read after
            _ = await paneSeenTap(XiaoLanPanes.onScreen(close, in: look.rect), half: (0.015, 0.012))
            // 12-05 list #10 (12-04 rounds over the TwinBlue server: three sends lost this way, each answered 「已关掉，这次没有
            // 发」): the chat under the sheet is this one (its title stays); looked at again, it alone and no sheet left,
            // the send goes on. Still a sheet, or another chat: not sent, as before.
            guard let again = await paneLook(look.side, after: now(), until: isChat), isChat(again),
                  let apx = WatchOCR.Pixels(again.crop), XiaoLanPanes.sheetClose(apx) == nil else {
                return (false, "\(appName)里另一个聊天浮在「\(chat)」上面（点到了横幅），已关掉，这次没有发", nil)
            }
            DebugLog.write("watch: \(app.rawValue): the sheet gone, \(chat) under it; sending on")
            (look, low, focused) = (again, again.rows, false)
        }
        // 264 (阿纯's chat, 12-18 06:47Z; user: 「他為什么回答的還是上文，不接下文」): a private chat's reply is written
        // for one line. The owner's own line by hand under that line, by the time its chat is open, is his answer to
        // it: the reply is not typed (and not tried again, nobody told: paneOrder). The window is read once for it.
        if !asked.isEmpty, route == nil {
            let rows = await CandidatePicker.rowsOffMain(in: look.crop, top: 0.08, bottom: 1)
            if let read = WatchOCR.screen(look.crop, title: chat, rows: rows) {
                let hand = XiaoLanSelf.ownerAnsweredAfter(asked: asked, lines: read.lines, chat: chat, app: app, typed: state.typedTexts,
                                                          otherOrders: state.otherOrders, now: now())
                if !hand.isEmpty {
                    DebugLog.write("watch: \(app.rawValue): \(chat): \(hand.count) line(s) of the owner's by hand under the line this reply is for; not typed")
                    return (false, XiaoLanSelf.ownerAnswered, nil)
                }
            }
        }
        // 183 (Echo 182 overnight, 11-26: 小藍's keyboard came up with the chat, and its field was tapped anyway, ~2.3 s,
        // often at an estimate): the keyboard down before the row's tap and up after it opened its chat here belongs to
        // this window's field (180's case, the keyboard up from the other window, is still tapped).
        // 188 night (Echo 187–188, 11-26/27 logs: WeCom raised no keyboard on opening a chat in 83 sends of 83, WeChat in 15
        // of 17): WeCom's field is tapped at once, no 0.6 s wait for a keyboard that does not come.
        if !focused, openedHere, app == .wechat, await smallKeyboard(up: true, within: 0.6) {
            DebugLog.write("watch: \(app.rawValue): the keyboard came up with \(chat); its field not tapped")
            focused = true
        }
        // 213 (the kernel's 「发送前核对 · 渠道与目标」, the channel): the window held to be this app's shows a chat of the
        // other app's grey, on two looks — the sides held wrongly (212, 11-30 15:32: WeCom's chat taken for WeChat's and
        // the two swapped; a message for WeCom's 主人 would have gone into WeChat's 主人). Nothing typed, nothing
        // sent; both windows are told anew on the next look.
        if await paneOtherAppsChat(look, low, app) {
            DebugLog.write("watch: \(app.rawValue): about to send to \(chat), but the window shows a chat of the other app's grey; not sent, the windows told anew")
            state.apps = [:]
            state.hint = [:]
            XiaoLanPanes.saveSides([:])
            return (false, "发送前核对：要发到\(appName)，可这个窗口是\(app == .wechat ? "企业微信" : "微信")的聊天，没有发", nil)
        }
        // 188 (user 11-27: 「給別人回消息要引用那條消息回復」): the line answered (the order's originalContent) quoted first;
        // 引用 puts the caret in the field (WeChat: 小藍's keyboard up; WeCom: 简体拼音, switched to 小藍 below). Not
        // quoted (the line not on the window, no 引用 in its menu): the reply goes plain, as before.
        var quoted = false
        state.lastQuoted = false  // 198
        state.lastQuoteSkipped = false  // 253
        if !quote.isEmpty, MediaSettings.quoteOn {
            let bottomMost = quoteFromEnd == 1 && !hasMorePending
                && XiaoLanMediaFind.isBottomMostMessage(low, quote: quote, px: WatchOCR.Pixels(look.crop), keyboardTop: XiaoLanPanes.keyboardTop(low))
            if bottomMost {
                state.lastQuoteSkipped = true
                DebugLog.write("watch: \(app.rawValue): \(chat): target line is already the bottom-most message; replying directly without long-press quote (253)")
            } else {
                quoted = await paneQuote(quote, look, app.rawValue, fromEnd: quoteFromEnd)
            }
            state.lastQuoted = quoted  // 198
            if quoted {
                focused = true
                if let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                    (look, low) = (again, again.rows)
                }
                // 203 (Echo 202 11-29 01:05, WeCom: a voice note quoted, no keyboard came — WeCom raises one after quoting a
                // card, not a voice note — and 「小蓝输入法没有打出字」 three times): no keyboard of any kind a moment after,
                // the field tapped as with no quote (its quote bar stays)
                func noKeys() -> Bool {
                    !keyboardBridge.onScreen() && !CandidatePicker.ourKeyboardShown(rows: low) && XiaoLanPanes.keyboardTop(low) == nil
                }
                if noKeys() {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    if let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                        (look, low) = (again, again.rows)
                    }
                    if noKeys() {
                        DebugLog.write("watch: \(app.rawValue): quoted in \(chat), no keyboard came; its field tapped")
                        focused = false
                    }
                }
            } else if !bottomMost {
                // 193 (N72's own: the quote's search put 小藍's keyboard down, the line still not found): the field is
                // tapped again as with no keyboard, on the window as it is now
                if focused, !keyboardBridge.onScreen() { focused = false }
                // 195 (N70b: a place by its neighbours clicked may have raised a keyboard with no quote bar read; a menu
                // closed, a page backed out of): the window looked at again, never the field of the look before the quote
                if let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                    (look, low) = (again, again.rows)
                }
            }
        }
        // 213 (Echo 212, 11-30 15:46, the owner away: a quote bar left under WeChat's field from before — WeChat keeps
        // it with the chat's draft — and the plain message sent next went out quoting that old line): no quote made
        // here, a bar under the field has its ✕ clicked first. WeCom drops its own when the field is cleared (15:42).
        if !quoted, app == .wechat { (look, low) = await paneDropQuoteBar(look, low, chat) }
        // 245: the field clicked and 小藍's keyboard brought up for this reply while it came, nothing clicked since, the
        // chat itself on the window, 小藍's keyboard still up and no system one: not clicked again
        if !focused, !quoted, let p = prepared, p.app == app, p.side == look.side, now() - p.at < 30,
           WatchChatOpen.sameChat(p.chat, listName: chat), keyboardBridge.onScreen(), XiaoLanPanes.keyboardTop(low) == nil,
           case .chat(let shown) = look.view, WatchChatOpen.sameChat(WatchOCR.titled(shown).name, listName: chat) {
            DebugLog.write("watch: \(app.rawValue): \(chat)'s field made ready while the reply came, 小藍's keyboard up on it; not clicked again")
            focused = true
        }
        // 246 (Echo 245 on the iPad, 12-11 02:54 台北: WeChat had put its caret in the field as the chat opened, and the
        // reply put 小藍's keyboard down, found the field and clicked it again, ~5 s each): WeChat's green caret seen in
        // this window's field (Vision.wechatCaret, looked for up to 1.2 s), no system keyboard, the chat itself on the
        // window — the keyboard up is this field's (180's case, the keyboard from WeCom's field, shows no caret here: on
        // the iPad 12-11 02:58, eight frames over 3 s): not put down, not clicked. No caret: put down and clicked as ever.
        if !focused, !quoted, app == .wechat, keyboardBridge.onScreen(), XiaoLanPanes.keyboardTop(low) == nil,
           case .chat(let shown) = look.view, WatchChatOpen.sameChat(WatchOCR.titled(shown).name, listName: chat),
           await paneCaretSeen(look.rect) {
            DebugLog.write("watch: wechat: \(chat): WeChat's caret in its field, 小藍's keyboard up on it; not put down or clicked again")
            focused = true
        }
        // The input field: the white box at the bottom of the window (WeCom's row of buttons above it is left alone).
        // 180 (Echo 178, 11-25): always tapped, keyboard up or not. The keyboard is the whole screen's: up from a send in
        // WeCom, a reply meant for WeChat was typed into WeCom's field and went out there, as the WeCom account.
        if !focused {
            // 183 (Echo 182, 11-26: 简体拼音 over the chat, a white key taken for the field and a letter typed): with a
            // system keyboard up the field is looked for above it.
            var keys = XiaoLanPanes.keyboardTop(low)
            // 185 (B22, Echo 184, 11-26: on the iPad the system keyboard covers the windows' bottoms, the input bar under
            // it; "the field above the keyboard" was a message bubble, clicked twice; a voice note, a picture or a link
            // there would have played or opened): a system keyboard over this window is put down first (switched to
            // 小藍, which puts itself down), then the field at the bottom is clicked as ever. Not down: nothing clicked.
            // 202 (Echo 201 11-28 21:12: iOS's 拼音 keyboard — candidates over QWERTY — not told by keyboardTop: 「no keyboard」, a
            // white bubble mid-chat taken for the field, nothing sent): a keyboard on the whole screen, not 小藍's, is
            // taken for a system one here and put down as one
            var systemUp = keys != nil
            if !systemUp, !followOn, !CandidatePicker.ourKeyboardShown(rows: low), !keyboardBridge.onScreen(),
               let frame = feed.frame, await CandidatePicker.keyboardUpOffMain(in: frame) {
                DebugLog.write("watch: \(app.rawValue): a keyboard on the screen not told on \(chat)'s window; taken for a system one")
                systemUp = true
            }
            if systemUp, !CandidatePicker.ourKeyboardShown(rows: low) {
                DebugLog.write("watch: \(app.rawValue): a system keyboard over \(chat); switched to 小藍 and put down first")
                if await showLanAgentKeyboard(), await keyboardBridge.type("", enter: false, within: 2, dismiss: true),
                   await smallKeyboard(up: false, within: 1.5),
                   let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                    (look, low) = (again, again.rows)
                    keys = XiaoLanPanes.keyboardTop(low)
                }
                guard keys == nil else { return (false, "\(appName)的系统键盘盖住了输入框，没能收起来（没有点）", nil) }
            }
            // 189 (N31, Echo 189, 11-27 12:42 首爾: 小藍's keyboard left up over WeChat's 主人, its field under it not found,
            // 「微信里没找到输入框」 for four replies in a row, none sent): 小藍's own keyboard up here is put down first (it may
            // be the other window's field's), then the field is found at the bottom as ever
            if keys == nil, keyboardBridge.onScreen() || CandidatePicker.ourKeyboardShown(rows: low) {
                DebugLog.write("watch: \(app.rawValue): 小藍's keyboard up over \(chat) before the field's tap; put down first")
                if await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true), await smallKeyboard(up: false, within: 1.0),
                   let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                    (look, low) = (again, again.rows)
                    keys = XiaoLanPanes.keyboardTop(low)
                }
            }
            // 198 (Echo 198 11-28 18:19: the ＋ panel left open over 主人's keyboard place — by a 218 that failed, or by
            // hand — the field's taps brought no keyboard and every message after failed): the panel closed first by its
            // ＋ clicked again (tried 11-28 18:33: the panel went, 小藍's keyboard came back; a bare spot of the chat may be
            // the panel's own tile, an avatar or a picture), the window looked at again
            // 202 (Echo 201 11-28 21:27: the panel's lower row of white tiles taken for the bar — 收藏, then 礼物, then
            // 永恒玫瑰 in the gift list pressed, a 微信小店 page opened): the bar looked for above the panel only; not
            // found, or the panel still there after its ＋, nothing more is clicked
            if let top = XiaoLanGroups.plusPanelTop(low) {
                guard let bar = WatchOCR.Pixels(look.crop).flatMap({ XiaoLanGroups.barOverPanel($0, top: top) }) else {
                    DebugLog.write("watch: \(app.rawValue): the ＋ panel open over \(chat), no bar found over it; nothing clicked")
                    return (false, "\(appName)的＋面板开着，没找到它上面的输入栏（没有点）", nil)
                }
                DebugLog.write("watch: \(app.rawValue): the ＋ panel open over \(chat); its ＋ (bar at \(String(format: "%.3f", Double(bar.y)))) clicked again to close it")
                _ = await paneTap(CGPoint(x: app == .wework ? 0.935 : 0.925, y: bar.y), in: look.rect, wide: 0.012, tall: 0.008)
                await feed.settled(quiet: 0.3, least: 0.3, most: 1.5)
                // 213 (Echo 212 11-30 15:46 and 15:50, WeChat, a message come with the ＋ panel left open: its ＋ clicked,
                // the panel gone for 小藍's keyboard some 2 s on — recorded — but the one look after the click still
                // read its tiles: 「微信的＋面板没关上」, the message not sent, twice of two): looked at until the panel
                // is gone, five times at most
                if let again = await paneLook(look.side, after: now(), tries: 5, until: { !XiaoLanGroups.plusPanel($0.rows) }) {
                    (look, low) = (again, again.rows)
                    keys = XiaoLanPanes.keyboardTop(low)
                }
                if XiaoLanGroups.plusPanel(low) {
                    DebugLog.write("watch: \(app.rawValue): the ＋ panel still open over \(chat) after its ＋; nothing more clicked")
                    return (false, "\(appName)的＋面板没关上，没有点输入框", nil)
                }
            }
            // 213 (Echo 212 11-30 15:48, WeChat: 小藍's keyboard put down, the window looked at 1.6 s on — the bar still on
            // its way down — no field found, 「微信里没找到输入框」, the message not sent): not found, the window looked at
            // once more when it is still
            if WatchOCR.Pixels(look.crop).flatMap({ XiaoLanPanes.inputField($0, above: keys.map { $0 - 0.005 } ?? 1) }) == nil {
                await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
                if let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) {
                    (look, low) = (again, again.rows)
                    keys = XiaoLanPanes.keyboardTop(low)
                }
            }
            guard let px = WatchOCR.Pixels(look.crop), var field = XiaoLanPanes.inputField(px, above: keys.map { $0 - 0.005 } ?? 1) else {
                return (false, "\(appName)里没找到输入框", nil)
            }
            // 278 (Echo 277, 12-30 09:35Z, 示例甲's group: the look before told no keyboard; 简体拼音 then rose by itself as the
            // chat opened, the input bar under it. The looks below read the window's own letters only, half a keyboard's,
            // and did not tell it: a white key, then a bubble taken for the field, 「输入框没找准」, nothing sent): a keyboard
            // come up since is looked for on the whole screen as the one before was, put down the same way, and the
            // field found again at the window's bottom. Once a send.
            var lowered = false, stuck = false, moved = false
            func lowerLateKeyboard() async -> CGPoint? {
                guard !lowered, !followOn, !CandidatePicker.ourKeyboardShown(rows: low), !keyboardBridge.onScreen(),
                      let frame = feed.frame, await CandidatePicker.keyboardUpOffMain(in: frame) else { return nil }
                (lowered, stuck) = (true, true)  // until the field is found again at the bottom, nothing is clicked
                DebugLog.write("watch: \(app.rawValue): a system keyboard came up over \(chat) after it was looked at; switched to 小藍 and put down, the field found again")
                guard await showLanAgentKeyboard(), await keyboardBridge.type("", enter: false, within: 2, dismiss: true),
                      await smallKeyboard(up: false, within: 1.5) else { return nil }
                await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
                guard let again = await paneLook(look.side, after: now(), tries: 2, until: { _ in true }),
                      XiaoLanPanes.keyboardTop(again.rows) == nil, let px = WatchOCR.Pixels(again.crop),
                      let f = XiaoLanPanes.inputField(px, above: 1), Double(f.y) >= 0.8 else { return nil }
                (look, low, keys, stuck) = (again, again.rows, nil, false)
                return f
            }
            // 186 (B23, Echo 185, 11-26: the field was found on a look taken while a keyboard was still going down —
            // after 小藍 put the system keyboard down, and right after a send — and clicked where it had been: a message
            // bubble twice, then a voice note and a .docx above the bar, which opened): found again on a new look before
            // the click, at the same height; moved, the new place is checked once more; never still, nothing is clicked.
            var still = false
            for _ in 0..<4 {
                // 188 night: only the window's lower half is read (the field, the quick bar and any keyboard are there;
                // its picture is whole): the check stays, at about half the reading (0 moves found in 83 WeCom sends)
                guard let again = await paneLook(look.side, after: now(), tries: 2, band: (0.45, 1), until: { _ in true }),
                      let px2 = WatchOCR.Pixels(again.crop) else { break }
                let keys2 = XiaoLanPanes.keyboardTop(again.rows)
                if keys2 != nil, !CandidatePicker.ourKeyboardShown(rows: again.rows) {
                    if let f = await lowerLateKeyboard() { field = f; continue }
                    DebugLog.write("watch: \(app.rawValue): a system keyboard over \(chat) again before the field's click; not clicked")
                    return (false, "\(appName)的系统键盘又盖住了输入框，没有点", nil)
                }
                // 202: a ＋ panel come up meanwhile: its tiles are no field
                if XiaoLanGroups.plusPanel(again.rows) {
                    DebugLog.write("watch: \(app.rawValue): the ＋ panel over \(chat) before the field's click; not clicked")
                    return (false, "\(appName)的＋面板开着（输入框下面是面板的图标），没有点", nil)
                }
                guard let f2 = XiaoLanPanes.inputField(px2, above: keys2.map { $0 - 0.005 } ?? 1) else { break }
                if abs(Double(f2.y - field.y)) <= 0.01 { still = true; break }
                DebugLog.write("watch: \(app.rawValue): the field moved (\(String(format: "%.3f", Double(field.y))) → \(String(format: "%.3f", Double(f2.y)))); looked at again")
                (field, look, low, keys, moved) = (f2, again, again.rows, keys2, true)
                if Double(f2.y) < 0.8, let f = await lowerLateKeyboard() { field = f }
                if stuck { break }
            }
            if keys == nil, moved || Double(field.y) < 0.8, let f = await lowerLateKeyboard() { (field, still) = (f, true) }
            if stuck { return (false, "\(appName)的系统键盘盖住了输入框，没能收起来（没有点）", nil) }
            guard still else { return (false, "\(appName)的输入框位置还在变（键盘在收起或弹出），没有点", nil) }
            // 187 (B23, Echo 186, 11-26: with no keyboard up, a "field" half way up the chat — a white bubble — was
            // clicked twice): with no keyboard of any kind seen, the field is at the window's bottom; higher up, not clicked.
            // 216 (Echo 215, 12-02 12:49, WeCom: the ＋ panel left open by a file was closed by its ＋, a keyboard on
            // its way up — the bar already at 0.772, no key on the screen yet — and the message was not sent,
            // 「输入框没找准」; 214 that morning came to the same place a second later, by a correction of its click, and
            // typed): a keyboard may still be on its way — looked at once more a second on; a keyboard of 小藍's there
            // then, or the bar back at the window's bottom, and it goes on from that look.
            if keys == nil, !CandidatePicker.ourKeyboardShown(rows: low), !keyboardBridge.onScreen(), Double(field.y) < 0.8 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if let again = await paneLook(look.side, after: now(), tries: 2, band: (0.45, 1), until: { _ in true }),
                   let px2 = WatchOCR.Pixels(again.crop) {
                    let keys2 = XiaoLanPanes.keyboardTop(again.rows)
                    let ours = CandidatePicker.ourKeyboardShown(rows: again.rows) || keyboardBridge.onScreen()
                    if let f2 = XiaoLanPanes.inputField(px2, above: keys2.map { $0 - 0.005 } ?? 1), ours || (keys2 == nil && Double(f2.y) >= 0.8) {
                        DebugLog.write("watch: \(app.rawValue): the field looked at a second on: at \(String(format: "%.3f", Double(f2.y))), \(ours ? "小藍's keyboard up" : "at the bottom"); goes on")
                        (field, look, low, keys) = (f2, again, again.rows, keys2)
                    }
                }
            }
            if keys == nil, !CandidatePicker.ourKeyboardShown(rows: low), !keyboardBridge.onScreen(), Double(field.y) < 0.8 {
                // 218: the bar held up the window by a keyboard that has gone (XiaoLanPanes.barHeldUp) is the bar: clicked
                // there, the keyboard comes to it
                if let hpx = WatchOCR.Pixels(look.crop), XiaoLanPanes.barHeldUp(low, hpx, field: field) {
                    DebugLog.write("watch: \(app.rawValue): the input bar is held up the window at \(String(format: "%.3f", Double(field.y))), nothing but its blank panel under it, no keyboard up; it is the bar, clicked there")
                } else {
                    DebugLog.write("watch: \(app.rawValue): a \"field\" at \(String(format: "%.3f", Double(field.y))) with no keyboard up is not the bar's; not clicked")
                    return (false, "\(appName)的输入框没找准（找到的在聊天中间），没有点", nil)
                }
            }
            // 186 (B25, Echo 185, 11-26: WeCom's quick bar was taken for the field and 发起收款 clicked, its 对外收款 page
            // opened; the second click landed just under 申请开通对外收款): the field is under the quick bar; a "field" on
            // the bar or over it is not clicked.
            if let bar = XiaoLanPanes.quickBarBottom(low), Double(field.y) <= bar + 0.004 {
                DebugLog.write("watch: \(app.rawValue): the field found at \(String(format: "%.3f", Double(field.y))) is on or over the quick bar (bottom \(String(format: "%.3f", bar))); not clicked")
                return (false, "\(appName)的输入框没找准（找到的是快捷栏），没有点", nil)
            }
            // 183 (Echo 182 overnight, 11-26: WeCom's field is ~0.03 tall; the pointer 0.015 low counted as on it, the
            // click missed and the keyboard was waited for 5 s): within 0.007; no keyboard after it, once more.
            // 188 (B46, Echo 187, 11-27: twice the first stop 0.008 over the field's middle was corrected, the pointer, an
            // I-beam over the field, never moved up or down, "does not move", found again and clicked there: the keyboard
            // came and the reply went): within 0.010 (the field ~0.03 tall; 183's miss was 0.015 low).
            // 224: the field's middle measured again on the whole screen (XiaoLanPanes.fieldMiddle), at the columns
            // inputField reads (past the placeholder's words). The frames kept that run showed why it was high: WeCom's
            // bar still sliding down after a keyboard went (0.850, 0.855, then 0.865), two looks 0.01 apart taken for
            // still. Found elsewhere, a new picture 0.3 s on is measured too and the newer middle aimed at.
            if look.rect.height > 0 {
                let r = look.rect
                let sy = Double(r.minY) + Double(field.y) * Double(r.height)
                let cols = [0.50, 0.66].map { Double(r.minX) + $0 * Double(r.width) }
                func measured() -> Double? {
                    feed.frame.flatMap { WatchOCR.Pixels($0) }.flatMap { XiaoLanPanes.fieldMiddle($0, xs: cols, y: sy) }
                }
                if var mid = measured(), abs(mid - sy) > 0.003 {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    if let again = measured() { mid = again }
                    DebugLog.write(String(format: "watch: %@: the field's middle on the whole screen at %.3f, not %.3f; aimed there", app.rawValue, mid, sy))
                    field.y = CGFloat((mid - Double(r.minY)) / Double(r.height))
                }
            }
            // 277: the looks above read the window's lower half only
            if let why = await movedAway("before the field's click") { return (false, why, nil) }
            guard await paneTap(field, in: look.rect, wide: 0.15, tall: Self.fieldTall) else { return (false, ChatToolLink.reasonNotSent, nil) }
            fieldTapped = true
            // 187 (B34, Echo 186, 11-26: WeCom's 简体拼音 came up after 0.8 s, unseen by the check, and the second click
            // landed on its keys): 1.5 s for 小藍; then a new look, and a keyboard of any kind on it (the iPad's pinyin
            // keys read "1 q") means up: no second click.
            if keys == nil, !(await smallKeyboard(up: true, within: 1.5)),
               let frame = feed.frame, !(await CandidatePicker.keyboardUpOffMain(in: frame)) {
                if let again = await paneLook(look.side, after: now(), tries: 1, until: { _ in true }),
                   XiaoLanPanes.keyboardTop(again.rows) != nil || CandidatePicker.ourKeyboardShown(rows: again.rows) {
                    DebugLog.write("watch: \(app.rawValue): a keyboard came up late after the field's tap; not clicked again")
                } else {
                    DebugLog.write("watch: \(app.rawValue): no keyboard after the field's tap; once more")
                    _ = await paneTap(field, in: look.rect, wide: 0.15, tall: Self.fieldTall)
                }
            }
        }
        try? await Task.sleep(nanoseconds: 250_000_000)  // 182: was 0.4 s
        // 277: nor is a draft in another chat to be emptied
        if let why = await movedAway("before the field is emptied") {
            _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
            return (false, why, nil)
        }
        // 188: quoted on WeChat the field is empty, and a backspace in an empty field takes the quote off (WeCom's 「@名字」
        // is cleared as any text: its quote stays until a second backspace, measured 11-27).
        // 193 (N74, Echo 193 11-27 21:36, the owner: 「企微裡面他會引用這個消息，然後再粘貼他說的話發出去，但是發出去之後，他
        // 引用的消息沒有了」): in WeCom's private chat 引用 leaves the field empty too (no 「@名字」; that was a group's), and
        // the backspace took the quote off: quoted, the field is cleared only when an 「@…」 shows in it
        let atInField = quoted && low.joined().contains { p in
            let t = p.text.trimmingCharacters(in: .whitespaces)
            return Double(p.box.midY) > 0.6 && (t.hasPrefix("@") || t.hasPrefix("＠"))
        }
        // 198 (B10, Echo 197 11-28 15:42: 企微测试群's 「@主人 」 not read off the screen, left in the field, and the reply
        // refused by 小藍's check): a WeCom group's quote always brings its 「@name」, so the field is cleared there
        // without looking for it (a private chat's has none, and its backspace would take the quote off: N74)
        let weComGroup: Bool = { if case .chat(let t) = look.view { return WatchOCR.titled(t).group }; return false }()
        if XiaoLanPanes.clearsField(quoted: quoted, followOn: followOn, wework: app == .wework, atInField: atInField, weComGroup: weComGroup) {
            do {
                try await pointer.key("cmd+a")
                try await pointer.key("backspace")
                // 239 (Echo 238 on the iPad, 12-09 07:30Z and 07:50Z: 「…各回各的」 went out as 「…各回各」, 「…收到请忽略」 as
                // 「…收到请忽」 — in the field so from the first picture after it was typed; 237's 「sent line read
                // without its last letter」 was this, not a misreading): the board answers a key before the iPad has
                // acted on it, and 小藍's keyboard typed in between — the text took the selection's place, then the
                // backspace took its last letter. Measured that day in WeChat's field holding a draft
                // (tools/ipad/measure/key_race.py --draft): typed as the backspace was answered, 18 of 30 short of
                // their last letter; ~0.1 s after, 9 of 16; ~0.25 s, 1 of 16; ~0.45 s, 0 of 16; ~0.6 s, 0 of 36.
                try? await Task.sleep(nanoseconds: XiaoLanPanes.keysLand)
            } catch {
                DebugLog.write("watch: clearing the input field failed: \(error.localizedDescription)")
            }
        }
        // 184 (Echo 183, 11-26: the text, a 0.6 s wait, 0.2 s more, then the return as a job of its own, ~1 s): the
        // text and its return in one job of 小藍's keyboard, which puts them into the field in order (the wait was for
        // the board's Return key, a separate path, 11-08).
        guard await showLanAgentKeyboard() else {
            return (false, "小蓝输入法没有打出字（请在\(appName)里把键盘切成小蓝）", nil)
        }
        // 185 (B7/B8/B11): true only when the field held exactly this text and emptied after the return (小藍's own
        // check); then 小藍 puts itself down (B10). Not sent: the field is emptied here, no draft is left (B21).
        // 199 (the kernel's 「发送前核对 · 渠道与目标」): the window's latest look titled another chat — nothing sent; no new
        // look taken for it (a reply's speed), and a title not read holds nothing up
        if case .chat(let shown) = look.view, !WatchChatOpen.sameChat(WatchOCR.titled(shown).name, listName: chat) {
            DebugLog.write("watch: \(app.rawValue): about to send to \(chat), but the window shows 「\(shown)」; not sent")
            return (false, "发送前核对：窗口是「\(shown)」不是「\(chat)」，没有发", nil)
        }
        if route != nil {
            guard let verified = await paneLook(look.side, after: now(), tries: 2, until: isChat), isChat(verified) else {
                return (false, "发送前无法核对原群和原消息，已停止发送", nil)
            }
        }
        // 277: those to mention first; one who is not on the list, and nothing goes
        if mention {
            if let why = await paneMention(at, look, chat: chat) {
                // The picker may still be visible. Never select all or delete in an unidentified field.
                if let back = await paneLook(look.side, after: now(), tries: 2, until: { backInGroup($0, chat: chat) }),
                   back.rect == look.rect, backInGroup(back, chat: chat), await smallKeyboard(up: true, within: 0.5) {
                    try? await pointer.key("cmd+a")
                    try? await pointer.key("backspace")
                    _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
                }
                return (false, why, nil)
            }
        }
        // 277: the last look before the words go in
        if let why = await movedAway("before typing") {
            _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
            return (false, why, nil)
        }
        // The keyboard submits text and Return as one operation. After this boundary only a receipt counts.
        if deliveryLink.isStopped(deliveryId) { return (false, ChatToolLink.stopReason, nil) }
        state.mentioned = mention
        state.typed += 1  // 189 (N16): from here a failed order may have typed something; it is not sent again
        state.typedTexts.removeAll { now() - $0.at > XiaoLanSelf.typedWindow }
        state.typedTexts.append(XiaoLanSelf.Sent(app: app, chat: chat, text: text, at: now()))  // 242
        let typeBegan = now()
        // 239: 238's strict sends (the text must show in the keyboard's field before its return) taken back. On the
        // iPad, 12-09 07:21–07:53Z, 43 sends through the kernel: the keyboard said "nowhere" 12 times, and every time
        // looked at in the pictures kept meanwhile (07:48:26, 07:49:59, 07:50:04, 07:53:30) the text was in the
        // field — 小藍's keyboard often cannot read WeChat's field back (no words around the caret, hasText false)
        // though what it types goes in. The text was taken out and typed again for nothing (4–6 s), and twice the
        // second try read nothing either and the message was not sent. A field that shows nothing is sent as before.
        var returned = await keyboardBridge.type(body, enter: true, within: 5, dismiss: true,
                                                 mentionCount: mention ? at.count : nil)
        if mention && !returned {
            // A plain-text retry would lose the selected members. An older identical line is not a receipt.
            if keyboardBridge.lastBlank { return (false, "没有核对到已选的群成员，没有发", nil) }
            return (false, "无法确认艾特消息是否发出，请核对原群，不要自动重发", nil)
        }
        // 238 (Echo 237, 12-09 03:41Z and 04:14Z: two messages 「sent」 by a keyboard whose field showed nothing, seen
        // nowhere after): the keyboard says its text went nowhere — no return was pressed, nothing can have gone —
        // so the field is clicked and the text typed once more, whether or not the field was clicked before
        let blank = !returned && keyboardBridge.lastBlank
        // 213 (11-30 16:51: 「顶行6：…顶出画面去」 not typed — the keyboard said so in 1 s — yet reported sent: my newest
        // line, 「顶行5：…顶出画面去」 from the order before, ends the same): the keyboard presses its return 0.8 s after
        // the text and says "not sent" 1.85 s or more after that; an answer sooner than 2 s came before any return —
        // the field did not hold the text, nothing can have gone, and no line on the window says otherwise.
        let noReturn = !returned && (blank || now() - typeBegan < 2.0)
        // 213 (Echo 212 on the iPad, 11-30 16:44–16:51, the owner away: seven messages for WeChat's 主人 not sent,
        // 「小蓝输入法没有发送成功（输入框里有别的字…）」 — the keyboard had come up with the chat and its field was taken as
        // focused, not clicked; what was typed then showed nowhere on the screen (tried by hand 16:58: typed with no
        // click, nothing in the field; after a click on the field, the words went in): the field never clicked in
        // this send and nothing quoted, it is clicked and the text typed once more.
        if !returned, !deliveryLink.isStopped(deliveryId), !fieldTapped || blank, !quoted, await paneRetypeAfterFieldTap(look.side, text, chat, noReturn: noReturn, deliveryId: deliveryId) { returned = true }
        guard returned else {
            // 238: said nowhere twice (or quoted, where the field is not cleared for another try): nothing was typed,
            // nothing is in the field to empty, and the reason says so
            if keyboardBridge.lastBlank {
                DebugLog.write("watch: \(app.rawValue): \(chat): not sent (小藍's keyboard is not on this field: its text showed nowhere)")
                _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
                _ = await smallKeyboard(up: false, within: 1.0)
                return (false, "小蓝输入法的字没有进\(appName)的输入框，没有发", nil)
            }
            // 188 (B41, Echo 187, 11-27: a WeCom private reply went out — its list preview showed it — but was reported
            // not sent): my newest line showing the text counts as sent before anything is cleared.
            let sig = XiaoLanSelf.sendSignature(text)
            if !noReturn, let l = await paneLook(look.side, after: now(), tries: 2, until: { _ in true }), case .chat(let t) = l.view,
               let r = WatchOCR.screen(l.crop, title: t, rows: l.rows, banner: false),
               r.lines.last(where: \.mine).map({ XiaoLanSelf.shows($0.text, signature: sig, of: text) }) == true {
                DebugLog.write("watch: \(app.rawValue): \(chat): 小藍 said not sent, but my newest line shows it: sent")
                state.sent.append(XiaoLanSelf.Sent(app: app, chat: chat, text: text, at: now()))
                return (true, "", l)
            }
            DebugLog.write("watch: \(app.rawValue): \(chat): not sent (the field held other words, or the return made a new line); emptying the field")
            try? await pointer.key("cmd+a")
            try? await pointer.key("backspace")
            // 198 (B12, Echo 197 11-28 15:42: 小藍's keyboard left up over WeCom's 企微测试群 after this, its quick bar
            // under the keys; the window was told no chat and the group's next line never read): put down too
            _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
            _ = await smallKeyboard(up: false, within: 1.0)
            return (false, "小蓝输入法没有发送成功（输入框里有别的字，或发送键变成换行），已清空输入框", nil)
        }
        DebugLog.write("watch: \(app.rawValue): typed into \(chat); sent (the field emptied after the return)")
        // Sent when my newest line now shows the text (182: read from the words already read for the check).
        // 185 (B8, Echo 184, 11-26: the first 6 characters, 「【小蓝测试】」, matched 183's lines and nothing sent was
        // "sent" three times; a customer's replies often begin alike): the text's end, not its beginning.
        let tail = XiaoLanSelf.sendSignature(text)
        // 185 (B13, Echo 184, 11-26: a screen read with the keyboard over its bottom became the chat's history, and the
        // line under the keyboard was "new" later): the keyboard (put down by 小藍 after the send) gone first.
        _ = await smallKeyboard(up: false, within: 1.0)
        func sentShown(_ l: PaneLook) -> WatchReport.Screen? {
            guard case .chat(let t) = l.view, let r = WatchOCR.screen(l.crop, title: t, rows: l.rows, banner: false),
                  r.lines.last(where: \.mine).map({ XiaoLanSelf.shows($0.text, signature: tail, of: text) }) == true else { return nil }
            return r
        }
        let after = await paneLook(look.side, after: now(), tries: 4) { sentShown($0) != nil }
        if after.flatMap(sentShown) == nil {
            // 186 (B24, Echo 185, 11-26: six of nine sends went out — on the screen and in the list's preview — but were
            // reported failed, every one a one-line text; the only one read was a long one): what was read is logged, and
            // back on the list the chat's preview showing the text counts as seen on the screen (an older line alike,
            // shown there before the send, does not).
            let readLast: String = {
                guard let a = after else { return "no look" }
                guard case .chat(let t) = a.view, let r = WatchOCR.screen(a.crop, title: t, rows: a.rows, banner: false) else { return "\(a.view)" }
                return r.lines.suffix(2).map { "\($0.mine ? "mine" : "not mine")「\($0.text)」" }.joined(separator: ", ")
            }()
            DebugLog.write("watch: \(app.rawValue): \(chat): sent per the keyboard; the new line not read on the screen (wanted …\(tail); read \(readLast))")
            // 187 (Echo 186, 11-26: the newest line was never read, though a still frame taken later showed it over the
            // bar): the window as it was read is kept in Documents/diagnostics, to be looked at.
            WatchChatOpen.keepFrame(after?.crop)
            // 188 (Echo 187, 11-27: a send that went out was reported failed with nothing logged after the back arrow):
            // which step did not show it is logged.
            var previewRead = "not looked at (shown before, or too short)"
            if shownBefore != true, shownBefore == false || text.filter({ !$0.isWhitespace }).count >= 6 {
                if await paneBack(after ?? look, app.rawValue) {
                    if let list = await paneLook(look.side, after: now(), tries: 6, until: { $0.view == .list }), list.view == .list {
                        let preview = XiaoLanPanes.previewText(list.rows, of: chat)
                        if let preview, XiaoLanSelf.previewShowsSent(preview, text) {
                            DebugLog.write("watch: \(app.rawValue): \(chat): sent; the list's preview shows it (\(preview))")
                            state.sent.append(XiaoLanSelf.Sent(app: app, chat: chat, text: text, at: now()))  // 181
                            return (true, "", nil)
                        }
                        previewRead = preview.map { "read 「\($0)」" } ?? "has no row of it"
                    } else { previewRead = "not seen (no list after the back arrow)" }
                } else { previewRead = "not seen (the back arrow failed)" }
            }
            DebugLog.write("watch: \(app.rawValue): \(chat): not counted as sent: the list's preview \(previewRead)")
        }
        if let a = after, let r = sentShown(a) {
            let key = "\(app.rawValue)|\(r.title)"
            state.sent.append(XiaoLanSelf.Sent(app: app, chat: chat, text: text, at: now()))  // 181
            // 189 (N23, Echo 189, 11-27 12:29 首爾: 主人 wrote 「在吗」 then 「多少钱」 while 小藍 typed the answer to the first,
            // 「再见」 after 「你好」 the same way, 「谢谢」 on WeCom too: this screen became the chat's history as it was, and
            // those lines — above or under my line, never read — were never answered): the screen is read as a pass reads
            // it, from the history before the send, so what came in meanwhile is reported now (my line is mine).
            if case .chat(let t) = a.view, state.history[key] != nil, !state.loaded.contains(key),
               paneRead(app, a, title: t, fromMark: false, afterSend: true, &state) >= 0 {
                PaneHistory.save(state.history)
                return (true, "", a)
            }
            state.history[key] = WatchReport.remember([], screen: r.lines, history: nil)
            state.loaded.remove(key)
            PaneHistory.save(state.history)  // 183
            return (true, "", a)
        }
        return (false, ChatToolLink.reasonNotSent, after)
    }

    /// 183: 小藍's keyboard up (or down, `up` false) within `seconds`.
    func smallKeyboard(up: Bool, within seconds: Double) async -> Bool {  // 191: also XiaoLanMediaRead's
        let end = now() + seconds
        while now() < end {
            if keyboardBridge.onScreen() == up { return true }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return keyboardBridge.onScreen() == up
    }

    /// 182: the keyboard down by a tap on the chat's bare background above the input bar (nothing there to open or play).
    /// 180 (Echo 178, 11-25): the keyboard left up covered the windows' tab bars and the list was read as a chat.
    /// 183 (Echo 182 overnight, 11-26: after 4 lines of 12 the keyboard was still up, the tap on a time line): the
    /// keyboard is seen to go; still up, another bare spot higher up, once.
    private func paneDismissKeyboard(_ l: PaneLook) async {
        // 185 (B10, Echo 184, 11-26: two taps on WeChat's chat background, the keyboard still up, "no bare chat
        // background to tap"): 小藍's own keyboard puts itself down first; the taps only for another keyboard.
        if keyboardBridge.onScreen() {
            if await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true), await smallKeyboard(up: false, within: 1.0) {
                return
            }
            DebugLog.write("watch: 小藍's keyboard did not put itself down; a tap on the chat instead")
        }
        // 186 (O2, Echo 185, 11-26: after each WeCom send, 小藍's keyboard already down, a "bare" spot by the bubbles was
        // clicked all the same; a picture or a video there would open): with no keyboard seen, nothing is tapped.
        if XiaoLanPanes.keyboardTop(l.rows) == nil, !CandidatePicker.ourKeyboardShown(rows: l.rows),
           let frame = feed.frame, !(await CandidatePicker.keyboardUpOffMain(in: frame)) { return }
        guard case .chat = l.view, let px = WatchOCR.Pixels(l.crop) else { return }
        var above = px.inputTop(from: 0.3) ?? 0.85
        for attempt in 1...2 {
            guard let spot = XiaoLanPanes.blankSpot(px, above: above) else {
                DebugLog.write("watch: no bare chat background to tap; the keyboard left up")
                return
            }
            _ = await paneTap(spot, in: l.rect, wide: 0.1)
            if await smallKeyboard(up: false, within: 0.8) { return }
            DebugLog.write(String(format: "watch: the keyboard still up after a tap at %.3f (try %ld)", Double(spot.y), attempt))
            above = Double(spot.y) - 0.05
        }
    }

    /// 174 (user 11-25): delete `chat` from its app's chat list in its window: the row's buttons brought out (WeChat by a
    /// drag, WeCom by a sideways scroll), the red 删除, a confirmation's 删除 when one comes, then the row is gone.
    func paneDelete(_ chat: String, app: XiaoLanOrders.App, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {  // 198: the group's 219 too
        let appName = app == .wework ? "企业微信" : "微信"
        guard var look = await paneFind(app, &state) else { return (false, "屏幕上没有\(appName)的窗口（请把微信和企业微信左右分屏）") }
        if case .chat = look.view {  // in a chat: back to the list first
            guard await paneBack(look, app.rawValue) else { return (false, "\(appName)没有回到会话列表（返回键旁看不到鼠标，没有点）") }
            guard let back = await paneLook(look.side, after: now(), until: { $0.view == .list }) else {
                return (false, "\(appName)没有回到会话列表")
            }
            look = back
        }
        guard look.view == .list else { return (false, "\(appName)没有回到会话列表") }
        guard let title = XiaoLanPanes.entries(look.rows).first(where: { WatchChatOpen.sameChat(chat, listName: $0.name) })?.box else {
            return (false, "\(appName)的会话列表上看不到「\(chat)」")
        }
        let start = XiaoLanPanes.onScreen(CGPoint(x: 0.75, y: title.midY), in: look.rect)
        // 182: the pointer is seen on the row before the drag; not seen, it is found first and tried once more.
        for attempt in 0..<2 {
            do {
                // 202 (Echo 201 11-28 22:18 and 22:33: WeCom's row did not slide for 14 sideways scrolls either way, nor for
                // ones three times as big; tried by hand 22:45, the press and its quick arc left at once — WeChat's way
                // since 186 — brought out 标为未读 / 不显示 / 删除): both apps by the drag
                try await pointer.revealRowActions(Double(start.x), Double(start.y), room: Double(start.x - look.rect.minX) - 0.03,
                                                   scroll: false)
                break
            } catch {
                if attempt == 0 {
                    DebugLog.write("watch: \(app.rawValue): delete \(chat): \(error.localizedDescription); finding the pointer, once more")
                    pointer.forgetPosition()
                    continue
                }
                return (false, "\(appName)里滑不出「\(chat)」的按钮：\(error.localizedDescription)")
            }
        }
        func button(_ l: PaneLook) -> CGPoint? {
            guard let image = UIImage(data: l.crop)?.cgImage else { return nil }
            return XiaoLanPanes.deleteButton(l.rows, row: title, red: { Vision.redShare(image, in: $0) })
        }
        // 186 (B31, Echo 185, 11-26: the drag opened 腾讯新闻 and a red picture on its page was taken for 删除): the red
        // button counts only on the list.
        guard let shown = await paneLook(look.side, after: now(), until: { $0.view == .list && button($0) != nil }),
              shown.view == .list, let red = button(shown) else {
            await paneRetract(look.side)  // 183
            return (false, "「\(chat)」那一行没有滑出红色的删除（系统账号、公众号可能没有，或滑到别的行；已收回）")
        }
        DebugLog.write("watch: \(app.rawValue): deleting \(chat)")
        guard await paneTap(red, in: look.rect, wide: 0.04) else { return (false, "没点到「\(chat)」的删除") }
        // 187 (B36, Echo 186, 11-26: 删除并清空记录 was up, the slid row's name cut to 「文件传输助」, and "deleted" was said
        // without it): the confirmation is looked for first, whatever the row shows.
        var after = await paneLook(look.side, after: now(), tries: 3) {
            XiaoLanPanes.confirmDelete($0.rows) != nil || XiaoLanPanes.gone(chat, $0.rows)
        }
        // 210 (Echo 210 11-30 00:46, WeCom: 删除 clicked, the row read gone under the dimming before the alert showed —
        // 「deleted」 said, and 「此聊天记录将会从所有设备中删除 取消 / 删除」 left up over the list): the alert looked for once
        // more on a still screen before the row is taken as gone
        if let a = after, XiaoLanPanes.confirmDelete(a.rows) == nil {
            await feed.settled(quiet: 0.4, least: 0.6, most: 2.0)
            if let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }),
               XiaoLanPanes.confirmDelete(again.rows) != nil {
                after = again
            }
        }
        if let a = after, let confirm = XiaoLanPanes.confirmDelete(a.rows) {
            DebugLog.write("watch: \(app.rawValue): the confirmation (\(app == .wework ? "the alert's 删除" : "清空记录同时不显示聊天"))")
            _ = await paneTap(confirm, in: look.rect, wide: 0.04)
            after = await paneLook(look.side, after: now(), tries: 3) { XiaoLanPanes.gone(chat, $0.rows) }
        }
        // 186 (B31: "deleted" was said with 腾讯新闻's own page open, its name nowhere on a list): gone from the list, the
        // list itself on the screen.
        guard let end = after, end.view == .list, XiaoLanPanes.gone(chat, end.rows) else {
            if let end = after, end.view != .list {
                DebugLog.write("watch: \(app.rawValue): delete \(chat): no list on the screen after it; not taken as deleted")
                return (false, "删「\(chat)」后\(appName)不在会话列表上，没当作删掉")
            }
            await paneRetract(look.side)  // 183
            return (false, "「\(chat)」还在\(appName)的会话列表上")
        }
        DebugLog.write("watch: \(app.rawValue): \(chat) deleted")
        return (true, "")
    }

    /// 183 (Echo 181, 11-26: a swipe brought out the next row's 标为未读 / 不显示 / 删除 and left them out; the user put
    /// them back by hand): row buttons left out go back with a click on the list's bare part under its rows.
    private func paneRetract(_ side: Int) async {
        guard let l = await paneLooks(side: side).first(where: { $0.side == side }) else { return }
        let rowButtons = ["标为未读", "標為未讀", "标记未读", "不显示", "不顯示", "删除", "刪除", "置顶", "置頂"]
        guard let shown = l.rows.joined().first(where: { p in p.box.midX > 0.5 && rowButtons.contains { p.text.contains($0) } }) else { return }
        let below = (XiaoLanPanes.entries(l.rows).map { Double($0.box.maxY) }.max() ?? 0.2) + 0.08
        guard below < 0.82 else {
            // 202 (Echo 201 11-28 22:46, WeCom's list full to its foot: no bare list to click): the slid row's own left
            // part clicked — with its buttons out a click on the row only puts them back (tried by hand, the chat not opened)
            DebugLog.write("watch: row buttons left out; the slid row's left part clicked to put them back")
            _ = await paneTap(CGPoint(x: 0.2, y: shown.box.midY), in: l.rect, wide: 0.05)
            return
        }
        DebugLog.write("watch: row buttons left out; a click under the rows puts them back")
        _ = await paneTap(CGPoint(x: 0.5, y: below), in: l.rect)
    }
}
#endif
