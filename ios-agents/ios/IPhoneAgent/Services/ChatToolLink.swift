import CryptoKit
import Foundation

/// Lan Agent as a ChatTool robot (C:\Projects\my-first-peoject\chattool-apk-recovery, local-backend/server.py): one
/// WebSocket to ws://<computer>:8881/webserver/wechat/<robotId>. What watch reads goes up in the robot's own message
/// format (stored, shown in ChatTool's dashboard, used for its digests and group commands); ChatTool's "send
/// message" packets (type 203) come down and watch types them, through the same privacy check as its own replies.
///
/// 小藍 iPad 版 (161) speaks the rest of the personal robot's socket protocol (the 智微兔 engine Android 小藍 carries,
/// worktool-lan-watch/work/legacy-personal: WeworkMessageListBean / ExecCallbackBean), so the same link also works with
/// our relay (…/relay/zwt) and the mock on the computer (127.0.0.1:18971/zwt):
/// - socketType 2 from the server = a list of orders under one messageId; answered at once with socketType 1 (receipt).
/// - socketType 0 = heartbeat, sent every 30 s (the server answers type 11).
/// - socketType 3 = an order's result: rawMsg (the order as received), errorCode (0 done), errorReason, runTime (start,
///   ms), timeCost (s), successList / failList (chats). `type` is added so the mock can match it.
/// The link itself answers 201 stop and 304 clear (both empty the queue), 303 test and 305 remove; 202 (the server's
/// receive pump) is ignored, watch reads on its own schedule. Every other order Android 小藍's engines take is queued for
/// watch (XiaoLanOrders turns it into a task); reads send their data back as socketType 2 beans (`sendData`).
/// The WeCom engine (智企微行) is the same protocol on …/webserver/wework/<code>: a second link with `app: .wework`.
@MainActor final class ChatToolLink: ObservableObject {
    enum State: Equatable { case off, connecting, connected, waiting(String) }
    /// One chat to type into. An order naming several chats becomes several commands sharing `key`.
    struct Command: Equatable {
        var chat: String
        var text: String
        var type = ChatToolLink.sendMessage
        var messageId = ""
        var key = ""
        var at: [String] = []
        var quote = ""
        var raw = ""
        var app = XiaoLanOrders.App.wechat
        var groupRoute: GroupRoute?
        var deliveryId = ""
        /// 264: the line a private chat's QA reply is for, as it was reported (askedFor); "" for a group's reply, an
        /// order, a note.
        var asked = ""
    }
    enum Order: Equatable {
        case send(Command), stop(String), clearQueue(String), remove([String], String), test(String)
        case settings(String)  // 246: this iPad's own settings, from the owner's words (XiaoLanDeviceSettings)
        case invalid(Int, String, String), unsupported(Int, String)
    }
    struct Incoming: Equatable { var socketType: Int?; var messageId: String; var orders: [Order] }

    static let stopAndGoHome = 201, receivePump = 202, sendMessage = 203, replyMessage = 204, queueClear = 304, heartBeat = 11
    static let controllerTest = 303, queueRemove = 305
    /// 174: 小藍's own order (not in either engine): delete a chat from the app's chat list.
    static let deleteChat = 290
    /// Packets that are not orders: heartbeat answers, received-message lists, toasts, logs, the engine's own pump.
    static let notOrders: Set<Int> = [0, 11, 101, 102, 202, 283, 301, 302]
    static let internalGroup = 3, privateChat = 0, plainText = 1
    static let heartbeatSocket = 0, receiptSocket = 1, listSocket = 2, resultSocket = 3
    /// ExecCallbackBean's codes: SUCCESS, ERROR_ILLEGAL_DATA, ERROR_SEND_MESSAGE, ERROR_OTHER.
    static let done = 0, badData = 101011, sendFailed = 201102, otherError = 501000
    /// Reasons go to the customer's server, worded like Android 小藍's.
    static let reasonPrivacy = "隐私检查拦下，未发送", reasonNotSent = "微信里没有发出去", reasonCleared = "指令已被清除",
               reasonBadData = "缺少聊天名称或内容",
               reasonNoAt = "已发送，但没有 @ 成员（小蓝还没有 @ 的固定步骤）",
               reasonNoSteps = "小蓝还没有这个指令的固定步骤（不用大模型执行）"
    static func reasonUnsupported(_ type: Int) -> String { "小蓝 iPad 版还不支持指令 \(type)" }

    let app: XiaoLanOrders.App
    @Published private(set) var state = State.off { didSet { if state != oldValue { EchoPage.changed() } } }  // 230
    /// 282: by chat, when the server last answered a reported message with nothing to send.
    private(set) var nothingAt: [String: Double] = [:]
    @Published private(set) var pending: [Command] = [] { didSet { if pending.count != oldValue.count { EchoPage.changed() } } }
    @Published private(set) var reported = 0
    private var task: URLSessionWebSocketTask?
    private var url: URL?
    private var job: Task<Void, Never>?
    private struct Tally { var left: Int; var ok: [String] = []; var failed: [String] = []; var reasons: [String] = []
                           var messageId: String; var type: Int; var raw: String; var started: Date }
    private var tallies: [String: Tally] = [:]
    /// 199 (the kernel's 「同一动作号 防重复提交」): the result sent for each order (messageId), sent again if it is heard again.
    private var resultsSent: [String: String] = [:]

    init(app: XiaoLanOrders.App = .wechat) { self.app = app }

    /// 237 (the kernel 12-08: 小藍's message bridge says who it is, like everything else that reaches the gateway):
    /// the device's own key and the server it is paired with (CloudBridge's). The key goes with the robot settings,
    /// the QA callback and the command line only when they are on the paired server's host; a ChatTool address
    /// anywhere else never sees it.
    var identity: () -> (key: String, server: String) = { ("", "") }

    /// The Authorization value for a request to `url`, nil when it is not the paired server's host or there is no key.
    nonisolated static func bearer(for url: URL, key: String, pairedServer: String) -> String? {
        var paired = pairedServer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !paired.isEmpty, !paired.contains("://") { paired = "https://" + paired }
        guard !key.isEmpty, let host = url.host?.lowercased(), !host.isEmpty,
              let theirs = URLComponents(string: paired)?.host?.lowercased(), theirs == host else { return nil }
        return "Bearer " + key
    }

    private func signed(_ request: URLRequest) -> URLRequest {
        let me = identity()
        guard let url = request.url, let value = Self.bearer(for: url, key: me.key, pairedServer: me.server) else { return request }
        var out = request
        out.setValue(value, forHTTPHeaderField: "Authorization")
        return out
    }

    /// The server's host, for checking where an order's own callback (跟圈) may post.
    var host: String? { url?.host }

    /// http(s)://host:port[/path] (or ws://) → ws(s)://host:port[/path]/webserver/wechat/<robot> (WeCom: …/wework/…);
    /// nil when unusable.
    static func socketURL(_ server: String, robot: String, app: XiaoLanOrders.App = .wechat) -> URL? {
        var s = server.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, !robot.isEmpty else { return nil }
        if !s.contains("://") { s = "http://" + s }
        guard var c = URLComponents(string: s), let host = c.host, !host.isEmpty else { return nil }
        c.scheme = c.scheme == "https" || c.scheme == "wss" ? "wss" : "ws"
        var base = c.path
        while base.hasSuffix("/") { base.removeLast() }
        c.path = base + (app == .wework ? "/webserver/wework/" : "/webserver/wechat/") + robot
        c.query = nil
        return c.url
    }

    func connect(server: String, robot: String) {
        disconnect()
        guard let url = Self.socketURL(server, robot: robot, app: app) else { return }
        self.url = url
        job = Task { [weak self] in await self?.keepConnected() }
        configJob = Task { [weak self] in await self?.loadConfig(server: server, robot: robot) }
    }

    func disconnect() {
        job?.cancel()
        job = nil
        configJob?.cancel()
        configJob = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        pending = []
        tallies = [:]
        config = nil
        state = .off
    }

    /// The next message the server asked for, or nil. Hand it back with `finish` when it is sent or given up.
    func nextCommand() -> Command? {
        // 199 (RiskPace): a risky order not due yet stays queued; the ones after it go on
        let t = Date().timeIntervalSince1970
        guard let i = pending.firstIndex(where: { RiskPace.due($0, at: t) }) else { return nil }
        let c = pending.remove(at: i)  // 189: its turn kept until it is finished (retry)
        RiskPace.start(c, at: t)
        return c
    }

    /// 189 (N16, Echo 188, 11-27 11:36 首爾: 测试群's QA reply failed before a word was typed — the failure kept only on
    /// 小藍's page — and was dropped; the line was opened and asked again 14 s later): an order handed back unsent, with
    /// nothing typed, goes first again, its turn and tally kept.
    func retry(_ c: Command) {
        if isStopped(c.deliveryId) {
            finish(c, ok: false, reason: Self.stopReason)
            return
        }
        pending.insert(c, at: 0)
    }

    /// 277: a send that failed before a word was typed, at the search box or for want of 小藍's keyboard.
    static func worthAnotherTry(_ why: String) -> Bool {
        !why.hasPrefix(OrderOutcome.unknownMark) && ["没有打出字", "没点到搜索框"].contains { why.contains($0) }
    }

    /// 189: an order the QA callback's reply made (its result stays on the iPad).
    static func isQA(_ messageId: String) -> Bool { messageId.hasPrefix(qaPrefix) }

    /// 188 (user 11-27: 「先收到的消息先回，後面來的在後面排著，前面的回完了再接著回第二個…不管是企微還是個微，都要按
    /// 收到的順序依次回復」): one count for WeChat's and WeCom's links together. A message asked of the QA callback takes
    /// its turn when it is read, and its reply keeps it; a server's own order takes one when it comes.
    private static var turnCount = 0
    static func takeTurn() -> Int {
        turnCount += 1
        return turnCount
    }
    private var turns: [String: Int] = [:]  // a waiting order's key → its turn
    private var askedLately: [(said: String, at: Date)] = []  // 189 (N19)
    private var asking: Set<Int> = []       // turns whose QA reply is still coming
    /// The earliest turn among the orders waiting here.
    /// 199: an order here that may go now (a risky one waiting its turn does not hold the watch's reading up).
    var hasDue: Bool {
        let t = Date().timeIntervalSince1970
        return pending.contains { RiskPace.due($0, at: t) }
    }
    /// 286 (285, 12-31 11:16Z: the owner's six-minute video left at 0:22 for the answer to its own thumbnail): an order
    /// given to 小藍 for another chat than `chat`, not the answer to something read; only that breaks off a long video.
    static func breaksOff(_ c: Command, watching chat: String) -> Bool {
        !c.messageId.hasPrefix(qaPrefix) && WatchOCR.titled(c.chat).name != WatchOCR.titled(chat).name
    }
    func hasDueOrder(besides chat: String) -> Bool {
        let t = Date().timeIntervalSince1970
        return pending.contains { Self.breaksOff($0, watching: chat) && RiskPace.due($0, at: t) }
    }
    var firstTurn: Int? {
        let t = Date().timeIntervalSince1970
        return pending.filter { RiskPace.due($0, at: t) }.compactMap { turns[$0.key] }.min()  // 199: a risky one waits its turn
    }
    /// The earliest turn whose QA reply is still coming (15 s at most).
    var askingTurn: Int? { asking.min() }
    /// The order of that turn, taken off the queue.
    func take(turn: Int) -> Command? {
        let t = Date().timeIntervalSince1970
        guard let i = pending.firstIndex(where: { turns[$0.key] == turn && RiskPace.due($0, at: t) }) else { return nil }
        let c = pending.remove(at: i)  // 189: its turn kept until it is finished (retry)
        RiskPace.start(c, at: t)  // 199
        return c
    }

    /// 198: a reported line's own words, without the note in brackets after it (「\n（引用的文件：…）」, 「\n（小蓝没能打开…）」);
    /// a picture's or a video's account stays (「[图片]\n图片内容：…」: two pictures are two lines).
    static func askedLine(_ text: String) -> String {
        guard let r = text.range(of: "\n（") ?? text.range(of: "\n(") else { return text }
        return String(text[..<r.lowerBound])
    }

    /// What was read: one packet per message over the socket (ChatTool's dedupe then drops a message read twice), and
    /// what the robot settings say goes to the QA callback, whose reply is queued to be sent (163, as the engines do).
    func report(_ messages: [ReadMessage]) {
        for var m in messages {
            if m.sourceMessageId == nil { m.sourceMessageId = UUID().uuidString }
            if let packet = Self.packet(m) {  // 187: kept when it cannot go out now
                if state == .connected {
                    send(packet, then: { [weak self] in self?.reported += 1 }, failed: { [weak self] in self?.keep(packet) })
                } else {
                    keep(packet)
                }
            }
            if Self.asksQA(m, config: config) {
                // 189 (N19, Echo 189, 11-27 12:51 首爾: 企微测试群's 「你好啊」「我敢」 reported at :28 and again at :45, when
                // the chat was opened again for the next line): the same line of the same sender in the same chat is
                // asked of the QA callback once in 90 s (two replies to it would go out)
                // 198 (Echo 197 11-28 05:15: WeCom's 「这里面是什么」 asked three times in 50 s — read plain once, then with
                // 「（引用的文件：…）」 and 「（小蓝没能打开…）」 after it — and answered three times): the line itself, its first
                // line, without what was added about its quote or media
                let said = "\(m.groupRoute?.conversationKey ?? m.chat)|\(m.sender)|\(XiaoLanSelf.plain(Self.askedLine(m.text)).replacingOccurrences(of: "＠", with: "@"))", t = Date()  // 219: ＠ and @ alike
                askedLately = askedLately.filter { t.timeIntervalSince($0.at) < 90 }
                if askedLately.contains(where: { $0.said == said }) {
                    DebugLog.write("chattool: 「\(m.text.prefix(20))」 in \(m.chat) was asked of the QA callback moments ago; not asked again")
                    continue
                }
                askedLately.append((said: said, at: t))
                qaWaiting += 1
                let turn = Self.takeTurn()  // 188: its turn is when it was read
                asking.insert(turn)
                Task { [weak self] in
                    await self?.askQA(m, turn: turn)
                    self?.asking.remove(turn)
                    self?.qaWaiting -= 1
                }
            }
        }
    }

    /// 187 (user 11-27: "各位先收到一個消息…正在要回呢，然後啟微又收到了一個消息…先把各位的回了，然後再去點啟微的"): the QA
    /// callbacks still out (each 15 s at most); the watch waits for their replies before it looks at the other window.
    @Published private(set) var qaWaiting = 0

    /// A read message as the engines report it: socketType 2, an item of type 101 (TYPE_RECEIVE_MESSAGE_LIST) with
    /// messageList [SubMessageBean: sender 0 others / 1 me, nameList, itemMessageList feature 2 = text]. ChatTool's
    /// callback keys (receivedName, rawSpoken, atMe…) stay on the item; ChatTool reads messageList when it is there.
    static func packet(_ m: ReadMessage) -> String? {
        let sub: [String: Any] = [
            "sender": m.sender == "me" ? 1 : 0, "textType": plainText, "nameList": [Self.who(m)],
            "itemMessageList": [["feature": 2, "text": m.text]],
        ]
        let item: [String: Any] = [
            "type": receiveMessageList, "titleList": [m.chat], "roomType": m.group ? internalGroup : privateChat,
            "messageList": [sub],
            "groupName": m.group ? m.chat : "", "receivedName": Self.who(m), "rawSpoken": m.text, "atMe": m.atMe ? "1" : "",
            "textType": plainText, "sender": m.sender == "me" ? 1 : 0,
        ]
        return json(["socketType": listSocket, "list": [item]])
    }

    // MARK: The engines' robot settings and QA callback (163)
    // Both engines (docs/xiaolan-engine-logic.md) fetch GET /robot/robotInfo/get?robotId= (callbackUrl → qaUrl,
    // openCallback, replyAll, robotType), POST each new message to the QA callback {spoken, rawSpoken, receivedName,
    // groupName, groupRemark, roomType, atMe, textType} and send its {"code":0,"data":{"info":{"text":…}}} back into that
    // chat as a 203. The reply is the server's (its rules, or its model for 接茬); the phone runs no model.

    struct RobotConfig: Equatable { var callbackUrl: String; var openCallback: Bool; var replyAll: Bool; var autoReply: Bool }
    @Published private(set) var config: RobotConfig?
    private var configJob: Task<Void, Never>?
    static let receiveMessageList = 101, qaPrefix = "qa#"

    /// The server's HTTP root for a robot address: ws(s) → http(s), the path kept (…/zwt).
    static func httpBase(_ server: String) -> String? {
        var s = server.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if !s.contains("://") { s = "http://" + s }
        guard var c = URLComponents(string: s), let host = c.host, !host.isEmpty else { return nil }
        c.scheme = c.scheme == "https" || c.scheme == "wss" ? "https" : "http"
        var path = c.path
        while path.hasSuffix("/") { path.removeLast() }
        c.path = path
        c.query = nil
        return c.url?.absoluteString
    }

    static func configURL(_ server: String, robot: String) -> URL? {
        guard !robot.isEmpty, let base = httpBase(server), var c = URLComponents(string: base + "/robot/robotInfo/get") else { return nil }
        c.queryItems = [URLQueryItem(name: "robotId", value: robot)]
        return c.url
    }

    /// robotInfo/get's answer as the engines keep it (MyConfigBean): replyAll -1 = only private chats and @ in groups;
    /// robotType 2 = no auto reply.
    static func robotConfig(_ data: Data) -> RobotConfig? {
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], (obj["code"] as? Int) == 200,
              let d = obj["data"] as? [String: Any] else { return nil }
        return RobotConfig(callbackUrl: (d["callbackUrl"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                           openCallback: (d["openCallback"] as? Int ?? 0) == 1,
                           replyAll: (d["replyAll"] as? Int ?? 1) != -1,
                           autoReply: (d["robotType"] as? Int ?? 1) != 2)
    }

    /// Whether a read message goes to the QA callback: not our own; with replyAll every one, else private chats and
    /// group messages that @ us.
    static func asksQA(_ m: ReadMessage, config: RobotConfig?) -> Bool {
        guard let c = config, c.openCallback, c.autoReply, !c.callbackUrl.isEmpty, m.sender != "me" || m.ownerManual else { return false }
        return m.ownerManual || c.replyAll || !m.group || m.atMe  // 242: the owner's line by hand, always told
    }

    /// 189 (N34, Echo 189, 11-27 13:12 首爾: a private chat's video, its line taken from the list's preview, went to the
    /// server with no sender, and was not answered): a private chat's line with no sender read is its chat's person's.
    static func who(_ m: ReadMessage) -> String { m.sender.isEmpty && !m.group ? m.chat : m.sender }

    /// 242: the owner's line by hand goes as the owner's (isOwnerManual, with the lines of others it follows): in a
    /// private chat under the chat's own name — the kernel's chat with that person — in a group as 「我」; a line read
    /// with it as ownerHere.
    static func qaBody(_ m: ReadMessage) -> [String: Any] {
        var b: [String: Any] = [
            "spoken": m.text, "rawSpoken": m.text, "receivedName": m.ownerManual ? (m.group ? "我" : m.chat) : Self.who(m),
            "groupName": m.chat, "groupRemark": "", "roomType": m.group ? internalGroup : privateChat,
            "atMe": m.atMe ? "true" : "false", "textType": plainText,
        ]
        if m.ownerManual {
            b["isOwnerManual"] = "1"
            if !m.preceding.isEmpty { b["preceding"] = m.preceding }
        }
        if m.ownerHere { b["ownerHere"] = "1" }
        if let id = m.sourceMessageId { b["sourceMessageId"] = id }
        if let route = m.groupRoute { b["groupRoute"] = route.encoded }
        return b
    }

    /// The QA callback's reply text, or nil when it gives none to send (an empty text means: do not reply).
    /// 192 (N44): the words of a reported line to quote in its answer — its first line, a 「[链接]」-style tag left out
    /// (what the chat shows is the address itself).
    /// 195 (N78, Echo 194 11-28 00:40: the answer to a photo went without its quote; user: every reply quotes its line):
    /// a line with no words of its own (「[图片]」, 「[语音] 4"」, 「[视频]」) is quoted by its tag, and paneQuote finds it by
    /// its place on the window (XiaoLanMediaFind.mediaQuoteSpot).
    /// 218 (user 12-02 21:40, after an evening of replies quoting the wrong line or none, each quote ~9 s of a reply's
    /// ~21: 「私聊就不要引用了。然后我們在群里面的話，就回別人的話才引用…別人問你問題的時候，回話才引用；不問你問題的
    /// 時候，比如說接茬什么的，那就不用引用了」): the line an answer quotes — none in a private chat; in a group, the
    /// line answered when it is put to this account (it is @ed) or asks something (`asks`), else none. (An order from
    /// the server to quote a line, 204, is the server's own and is done as before.)
    static func quoteFor(_ m: ReadMessage) -> String {
        guard m.group, m.atMe || asks(m.text) else { return "" }
        return quoteLine(m.text)
    }

    /// 264 (user 12-18: 「他為什么回答的還是上文，不接下文」): the line a private chat's answer is for, kept with the
    /// answer — before it is typed, a line of the owner's by hand under that line leaves the answer unsent
    /// (XiaoLanSelf.ownerAnsweredAfter). A group's answer keeps none: the owner talking in a group does not hold 小藍
    /// back there (the kernel's rule, 12-12).
    static func askedFor(_ m: ReadMessage) -> String { m.group ? "" : m.text }

    /// 218: a line that asks something — a question mark, or one of the words a question is put with. A message with no
    /// words of its own (a picture, a video, a voice note's length, a file) asks nothing; a voice note's words do.
    static let askWords = ["吗", "嗎", "么", "麼", "呢", "谁", "誰", "哪", "几", "幾", "多少", "怎", "咋", "如何", "为什", "為什", "为啥", "為啥",
                           "是不是", "能不能", "可不可以", "行不行", "好不好", "有没有", "有沒有", "要不要", "对不对", "對不對", "是否", "能否", "可否",
                           "请问", "請問", "问一下", "問一下", "问下", "問下", "求助", "帮我", "幫我", "帮忙", "幫忙", "麻烦", "麻煩"]
    static func asks(_ text: String) -> Bool {
        let own = text.components(separatedBy: .newlines).filter { !$0.hasPrefix("（") }.joined(separator: " ")
        var words = own
        // a kind's tag and what Echo itself wrote of the message (「图片内容：…」, 「网页：…」) are not the sender's words
        if words.hasPrefix("["), let close = words.firstIndex(of: "]") { words = String(words[words.index(after: close)...]) }
        for mark in ["图片内容：", "画面：", "网页：", "文件内容：", "时长"] {
            if let r = words.range(of: mark) { words = String(words[..<r.lowerBound]) }
        }
        if let r = words.range(of: "语音转文字：") { words = String(words[r.upperBound...]) }
        if words.contains("?") || words.contains("？") { return true }
        return askWords.contains { words.contains($0) }
    }

    static func quoteLine(_ text: String) -> String {
        var first = text.components(separatedBy: .newlines).first ?? ""
        first = first.trimmingCharacters(in: .whitespaces)
        var tag = ""
        if first.hasPrefix("["), let close = first.firstIndex(of: "]"), first.distance(from: first.startIndex, to: close) <= 6 {
            tag = String(first[...close])
            first = String(first[first.index(after: close)...]).trimmingCharacters(in: .whitespaces)
        }
        // 193 (N59, Echo 192 11-27 18:24: 「1」「2」「3」 answered without their quotes; user: every reply quotes its line,
        // one character too): any letter or digit is words enough; a voice note's length alone (「4"」) is none
        if XiaoLanMediaFind.voiceSeconds(first) != nil { return tag }
        // 218 (Echo 217, 12-02 17:51, WeChat, and 18:03, WeCom: a video's answer went to find 「0:02」 — the length alone,
        // its 「[视频]」 dropped here because the length has digits — so the video was not looked for by its place at all,
        // only for those four characters among the chat's words: 「the line to quote (「0:02」) is not on the window」 after
        // three drags in WeChat): a video's length is no words of its own either; quoted by its tag, the length kept
        // beside it for the record
        if XiaoLanMediaFind.tag(tag) == .video, XiaoLanMediaFind.clockSeconds(first) != nil { return tag + " " + first }
        return first.contains(where: { $0.isLetter || $0.isNumber }) ? first : tag
    }

    /// 193 (N64, Echo 192 11-27 18:32: WeCom's failed send told as 「微信里没有发出去」): said for the app it failed in.
    static func notSentSaid(_ why: String, wework: Bool) -> String {
        wework && why == reasonNotSent ? "企业微信里没有发出去" : why
    }

    static func qaReply(_ data: Data) -> String? {
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], (obj["code"] as? Int ?? 0) == 0,
              let info = (obj["data"] as? [String: Any])?["info"] as? [String: Any],
              let text = (info["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    private func loadConfig(server: String, robot: String) async {
        guard let url = Self.configURL(server, robot: robot) else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request = signed(request)  // 237
        // 189 (N18, Echo 189, 11-27 12:51 首爾: 小藍 started with the network not up yet, 「似乎已断开与互联网的连接」; the
        // socket came back 7 s later but the robot settings were never asked again, so no line went to the QA callback
        // and nothing was answered until the watch was started again): not loaded, asked again 2, 4, 8 … 30 s later.
        var wait: UInt64 = 2
        while !Task.isCancelled {
            do {
                let (data, _) = try await URLSession.shared.data(for: request)
                guard !Task.isCancelled else { return }
                config = Self.robotConfig(data)
                if let c = config {
                    note("⚙ 機器人設定：回調\(c.openCallback && !c.callbackUrl.isEmpty ? "開" : "關")・\(c.replyAll ? "全部回覆" : "只回私聊與 @")\(c.autoReply ? "" : "・不自動回覆")")
                } else {
                    note("⚙ 伺服器沒有給機器人設定（不走 QA 回調）")
                }
                return
            } catch {
                DebugLog.write("chattool: robot settings not loaded: \(error.localizedDescription); asked again in \(wait) s")
                try? await Task.sleep(nanoseconds: wait * 1_000_000_000)
                wait = min(wait * 2, 30)
            }
        }
    }

    // Post only the opaque id and outcome to the original paired callback.
    private var flushingReceipts = false
    private var receiptKey: String {
        let scope = Data((config?.callbackUrl ?? "").utf8)
        return "echo.receipts.v258." + app.rawValue + "." + Data(SHA256.hash(data: scope)).base64EncodedString()
    }
    private func rememberReceipt(_ id: String, status: String) {
        guard config?.callbackUrl != nil else { return }
        var pending = UserDefaults.standard.dictionary(forKey: receiptKey) as? [String: String] ?? [:]
        pending[id] = status
        UserDefaults.standard.set(pending, forKey: receiptKey)
        flushReceipts()
    }
    private func flushReceipts() {
        guard !flushingReceipts, let callback = config?.callbackUrl, let url = URL(string: callback),
              let pending = UserDefaults.standard.dictionary(forKey: receiptKey) as? [String: String],
              !pending.isEmpty else { return }
        flushingReceipts = true
        Task { [weak self] in
            guard let self else { return }
            defer { self.flushingReceipts = false }
            for (id, value) in pending {
                guard self.config?.callbackUrl == callback else { break }
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.timeoutInterval = 10
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try? JSONSerialization.data(withJSONObject: ["deliveryReceipt": id, "status": value])
                guard let (_, response) = try? await URLSession.shared.data(for: self.signed(request)),
                      let code = (response as? HTTPURLResponse)?.statusCode, (200..<300).contains(code) else { break }
                var left = UserDefaults.standard.dictionary(forKey: self.receiptKey) as? [String: String] ?? [:]
                left.removeValue(forKey: id)
                UserDefaults.standard.set(left, forKey: self.receiptKey)
            }
        }
    }

    private func askQA(_ m: ReadMessage, turn: Int? = nil) async {
        flushReceipts()
        guard let c = config, let url = URL(string: c.callbackUrl),
              let body = try? JSONSerialization.data(withJSONObject: Self.qaBody(m)) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json;charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        request = signed(request)  // 237: only when the callback is on the paired server's host
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if Self.serverRestarting(code) {  // 243
                DebugLog.write("chattool: QA callback for \(m.chat): the server is restarting (HTTP \(code)); asked again when the link is back")
                keepAsk(m)
                return
            }
            guard (200..<300).contains(code), let text = Self.qaReply(data) else {
                if (200..<300).contains(code) { nothingAt[m.chat] = now() }
                DebugLog.write("chattool: QA callback for \(m.chat) gave nothing to send (HTTP \(code))")  // 189 (N16)
                return
            }
            // 242: the owner's own line, or one left to the owner: never answered from here, whatever came back
            if m.ownerManual || m.ownerHere {
                DebugLog.write("chattool: QA callback for \(m.chat) answered a line \(m.ownerManual ? "the owner wrote by hand" : "left to the owner"); not sent")
                return
            }
            let envelope = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let info = (envelope?["data"] as? [String: Any])?["info"] as? [String: Any]
            let receipt = info?["deliveryId"] as? String ?? ""
            let id = Self.qaPrefix + UUID().uuidString
            let raw = Self.json(["type": Self.sendMessage, "titleList": [m.chat], "receivedContent": text]) ?? ""
            // 192 (N44; user 188 「給別人回消息要引用那條消息回復」, 11-27 「你再引用我這句話回我」: the server's answers went
            // plain): the answer quotes the line it answers
            queue(Command(chat: m.chat, text: text, type: Self.sendMessage, messageId: id, key: id + "#0", quote: Self.quoteFor(m),
                          raw: raw, app: app, groupRoute: m.groupRoute, deliveryId: receipt, asked: Self.askedFor(m)), now: Date(), turn: turn)
            note("↩ 伺服器回覆 · \(m.chat)")
            DebugLog.write("chattool: QA reply for \(m.chat) queued (turn \(turn.map { String($0) } ?? "-"), \(text.count) characters)")  // 189 (N16)
        } catch {
            DebugLog.write("chattool: QA callback failed: \(error.localizedDescription); asked again when the link is back")
            keepAsk(m)  // 187
        }
    }

    /// 245 (12-10, the server's log: the owner's own model answered in 0.95 s within 2 minutes of its last answer, 2.6 s
    /// after 2–30 minutes idle, 4 s after more): a chat about to be read for its red mark is told to the server
    /// (POST <callback>/warm, nothing of the chat in it), which readies the model while the chat is opened and read
    /// (~4 s). Once in 60 s; its answer is not waited for, nothing kept when it fails.
    private var headsUpAt: Date?
    func headsUp() {
        let t = Date()
        guard let c = config, c.openCallback, var parts = URLComponents(string: c.callbackUrl),
              headsUpAt.map({ t.timeIntervalSince($0) >= 60 }) ?? true else { return }
        headsUpAt = t
        parts.path += "/warm"
        guard let url = parts.url else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 3
        request.setValue("application/json;charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("{}".utf8)
        let ready = signed(request)
        Task.detached { _ = try? await URLSession.shared.data(for: ready) }
    }

    /// 243 (Echo 241 on the iPad, 12-10 14:47: a friend's line asked while the server was restarting — HTTP 502 from its
    /// gateway for two minutes — was never answered; a link that failed outright was kept, this was not): a server
    /// restarting behind its gateway is a link down: the ask is kept and asked again when the link is back — if it is
    /// not older than keptAskMaxAge then (user 12-09: no burst of answers to old lines after a long time down).
    static let keptAskMaxAge: Double = 600
    static func serverRestarting(_ code: Int) -> Bool { [502, 503].contains(code) }  // not 504: it may have answered late
    static func freshAsks(_ asks: [(m: ReadMessage, at: Double)], now: Double) -> [ReadMessage] {
        asks.filter { now - $0.at <= keptAskMaxAge }.map(\.m)
    }

    private func keepAsk(_ m: ReadMessage) {
        unasked.append((m, Date().timeIntervalSince1970))
        if unasked.count > 50 { unasked.removeFirst(unasked.count - 50) }
    }

    /// Orders that answer into the record, not to a server: the tool box's and the QA callback's replies.
    static func isLocal(_ messageId: String) -> Bool { messageId.hasPrefix(localPrefix) || messageId.hasPrefix(qaPrefix) }

    /// The orders in a packet from the server (for the engine `app`). Heartbeat answers, receive pumps and other
    /// packets give none. An order naming several chats (XiaoLanOrders.perChat) becomes one command per chat.
    static func incoming(_ text: String, app: XiaoLanOrders.App = .wechat) -> Incoming {
        guard let data = text.data(using: .utf8), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return Incoming(socketType: nil, messageId: "", orders: [])
        }
        let id = obj["messageId"] as? String ?? "", socketType = obj["socketType"] as? Int
        let list = obj["list"] as? [[String: Any]] ?? []
        var orders: [Order] = []
        for (index, item) in list.enumerated() {
            // 213 (11-30 18:22, the owner away: an order with "type": "203" — a string — was dropped without a word,
            // its sender left waiting): a number written as a string is that number
            let type = item["type"] as? Int ?? (item["type"] as? String).flatMap { Int($0.trimmingCharacters(in: .whitespaces)) } ?? 0
            let raw = json(item) ?? ""
            let f = XiaoLanOrders.Fields(item)
            switch type {
            case _ where notOrders.contains(type): continue
            case stopAndGoHome: orders.append(.stop(raw))
            case queueClear: orders.append(.clearQueue(raw))
            case controllerTest: orders.append(.test(raw))
            case XiaoLanDeviceSettings.order: orders.append(.settings(raw))
            case queueRemove: orders.append(.remove(f.list("selectList") + f.list("duplicateMessageId") + f.list("titleList"), raw))
            case _ where XiaoLanOrders.label(type, app) == nil: orders.append(.unsupported(type, raw))
            default:
                if let why = XiaoLanOrders.problem(type, app, f) { orders.append(.invalid(type, raw, why)); continue }
                let chats = XiaoLanOrders.perChat.contains(type) ? f.list("titleList") : [XiaoLanOrders.target(type, f)]
                for chat in chats {
                    orders.append(.send(Command(chat: chat, text: f.s("receivedContent"), type: type, messageId: id, key: "\(id)#\(index)",
                                                at: f.list("atList") + f.list("at"), quote: f.s("originalContent"), raw: raw, app: app,
                        groupRoute: GroupRoute.decode(f.s("groupRoute")), deliveryId: f.s("deliveryId"))))
                }
            }
        }
        return Incoming(socketType: socketType, messageId: id, orders: orders)
    }

    /// The "send message" commands in a packet from the server.
    static func commands(_ text: String) -> [Command] {
        incoming(text).orders.compactMap { if case .send(let c) = $0 { return c } else { return nil } }
    }

    static func receiptPacket(_ messageId: String) -> String? { json(["socketType": receiptSocket, "messageId": messageId]) }
    static func heartbeatPacket() -> String? { json(["socketType": heartbeatSocket, "list": [["type": heartBeat]]]) }

    static func resultPacket(messageId: String, type: Int, raw: String, code: Int, reason: String, ok: [String], failed: [String],
                             started: Date, now: Date) -> String? {
        let item: [String: Any] = [
            "type": type, "rawMsg": raw, "errorCode": code, "errorReason": reason,
            "runTime": Int64((started.timeIntervalSince1970 * 1000).rounded()),
            "timeCost": (max(0, now.timeIntervalSince(started)) * 10).rounded() / 10,
            "successList": ok, "failList": failed,
        ]
        return json(["socketType": resultSocket, "messageId": messageId, "list": [item]])
    }

    /// Takes a packet from the server: queues what watch types and answers the rest. Returns what went back at once
    /// (the receipt first, then results of orders done on the spot).
    static let stopReason = "已按原单停止，未发送"
    private static let stoppedKey = "echo.stopped.v280"

    func isStopped(_ id: String) -> Bool {
        guard !id.isEmpty else { return false }
        return UserDefaults.standard.stringArray(forKey: Self.stoppedKey)?.contains(id) == true
    }

    /// Same delivery across the socket and heartbeat. Only the original command can report its result.
    func stopDelivery(_ id: String) {
        guard UUID(uuidString: id) != nil else { return }
        if !isStopped(id) {
            var ids = UserDefaults.standard.stringArray(forKey: Self.stoppedKey) ?? []
            ids.append(id)
            UserDefaults.standard.set(Array(ids.suffix(512)), forKey: Self.stoppedKey)
        }
        let removed = pending.filter { $0.deliveryId == id }
        pending.removeAll { $0.deliveryId == id }
        for c in removed { finishStopped(c) }
    }

    func finishStopped(_ c: Command) {
        switch RelayLedger.shared.prior(c.deliveryId) {
        case .confirmed: finish(c, ok: true)
        case .unknown: finish(c, ok: false, reason: OrderOutcome.unknownMark + "发送结果待核对")
        case .send: finish(c, ok: false, reason: Self.stopReason)
        }
    }

    @discardableResult func accept(_ text: String, now: Date = Date()) -> [String] {
        if text.contains("stopDelivery"), let control = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: String],
           control.count == 1, let id = control["stopDelivery"] {
            stopDelivery(id)
            return []
        }
        let got = Self.incoming(text, app: app)
        var out: [String] = []
        if got.socketType == Self.listSocket, !got.messageId.isEmpty, let r = Self.receiptPacket(got.messageId) { out.append(r) }
        func clear(_ type: Int, _ raw: String) {
            let dropped = pending
            pending = []
            for c in dropped { if let r = finish(c, ok: false, reason: Self.reasonCleared, now: now, sending: false) { out.append(r) } }
            if let r = Self.resultPacket(messageId: got.messageId, type: type, raw: raw, code: Self.done, reason: "",
                                         ok: dropped.map(\.chat), failed: [], started: now, now: now) { out.append(r) }
            DebugLog.write("chattool: \(type): cleared \(dropped.count) queued message(s)")
        }
        let going = Set(tallies.keys)  // 199: orders already queued or under way before this packet
        for order in got.orders {
            switch order {
            case .send(let c):
                // 199 (the kernel's 「同一动作号 防重复提交」): an order heard again — its result went already, or it is
                // still under way — is not done again; a finished one gets its result once more
                if let again = resultsSent[c.messageId] {
                    if !out.contains(again) { out.append(again) }
                    DebugLog.write("chattool: order \(c.messageId) heard again; its result sent again, nothing done twice")
                    break
                }
                if going.contains(c.key) {
                    DebugLog.write("chattool: order \(c.messageId) heard again while under way; not queued twice")
                    break
                }
                // 199: the same risky order (another number) done, half done or not known in the last 30 minutes:
                // answered at once, not done again blind (a second group, a second forward)
                if let before = OrderLedger.alike(c, now: now.timeIntervalSince1970) {
                    let label = XiaoLanOrders.label(c.type, app) ?? "\(c.type)"
                    let mins = max(1, Int((now.timeIntervalSince1970 - before.received) / 60))
                    let ok = before.outcome == .done
                    var how = "结果不明"
                    if before.outcome == nil { how = "还在做" } else if before.outcome == .partial { how = "只做了一部分" }
                    let notAgain = "同样的「\(label)」\(mins) 分钟前\(how)，为免重复没有再做：请先人工确认"
                    let why = ok ? "同样的「\(label)」\(mins) 分钟前已经做过，没有再做" : OrderOutcome.unknownMark + notAgain
                    queue(c, now: now)
                    pending.removeAll { $0.key == c.key && $0.chat == c.chat }
                    if let r = finish(c, ok: ok, reason: why, now: now, sending: false) { out.append(r) }
                    break
                }
                queue(c, now: now)
            case .stop(let raw): clear(Self.stopAndGoHome, raw)
            case .clearQueue(let raw): clear(Self.queueClear, raw)
            case .test(let raw):
                if let r = Self.resultPacket(messageId: got.messageId, type: Self.controllerTest, raw: raw, code: Self.done, reason: "",
                                             ok: [], failed: [], started: now, now: now) { out.append(r) }
            case .settings(let raw):
                // 246: written on the spot; what changed and what not go back as the result (the server tells the owner)
                let r = XiaoLanDeviceSettings.apply(raw: raw)
                DebugLog.write("chattool: the owner's settings: changed \(r.changed.joined(separator: "; ")); refused \(r.refused.joined(separator: "; "))")
                if let p = Self.resultPacket(messageId: got.messageId, type: XiaoLanDeviceSettings.order, raw: raw,
                                             code: r.changed.isEmpty ? Self.badData : Self.done, reason: r.refused.joined(separator: "；"),
                                             ok: r.changed, failed: r.refused, started: now, now: now) { out.append(p) }
            case .remove(let ids, let raw):
                let dropped = pending.filter { ids.contains($0.messageId) }
                pending.removeAll { ids.contains($0.messageId) }
                for c in dropped { if let r = finish(c, ok: false, reason: Self.reasonCleared, now: now, sending: false) { out.append(r) } }
                if let r = Self.resultPacket(messageId: got.messageId, type: Self.queueRemove, raw: raw, code: Self.done, reason: "",
                                             ok: dropped.map(\.chat), failed: [], started: now, now: now) { out.append(r) }
            case .invalid(let type, let raw, let why):
                if let r = Self.resultPacket(messageId: got.messageId, type: type, raw: raw, code: Self.badData, reason: why,
                                             ok: [], failed: [], started: now, now: now) { out.append(r) }
            case .unsupported(let type, let raw):
                if let r = Self.resultPacket(messageId: got.messageId, type: type, raw: raw, code: Self.otherError,
                                             reason: Self.reasonUnsupported(type), ok: [], failed: [], started: now, now: now) { out.append(r) }
                DebugLog.write("chattool: order \(type) not supported yet")
            }
        }
        let queued = got.orders.filter { if case .send = $0 { return true } else { return false } }.count
        if queued > 0 { DebugLog.write("chattool: \(queued) message(s) to send") }
        for packet in out { send(packet) }
        return out
    }

    /// A command watch sent (or gave up on). Once every chat of its order is done, the order's result goes up and is
    /// returned; until then nil.
    @discardableResult func finish(_ c: Command, ok: Bool, reason: String = "", now: Date = Date(), sending: Bool = true) -> String? {
        turns[c.key] = nil  // 189: kept from take/nextCommand until here (retry)
        // 199: how this chat's part ended, in the order's line (a picture of the screen when it did not go)
        OrderLedger.finished(c, outcome: OrderOutcome.of(ok: ok, reason: reason), reason: reason, now: now.timeIntervalSince1970)
        guard var t = tallies[c.key] else { return nil }
        if ok { t.ok.append(c.chat) } else { t.failed.append(c.chat) }
        // 184 (Echo 183, 11-26: a line with @ went out and the answer said nothing of the @ left out; only a failure's
        // reason was kept): a reason given with a success goes back too ("已发送，但没有 @ 成员").
        if !reason.isEmpty, !t.reasons.contains(reason) { t.reasons.append(reason) }
        t.left -= 1
        guard t.left <= 0 else { tallies[c.key] = t; return nil }
        tallies[c.key] = nil
        let packet = Self.resultPacket(messageId: t.messageId, type: t.type, raw: t.raw, code: t.failed.isEmpty ? Self.done : Self.sendFailed,
                                       reason: t.reasons.joined(separator: "；"), ok: t.ok, failed: t.failed, started: t.started, now: now)
        let label = XiaoLanOrders.label(t.type, app) ?? "\(t.type)"
        note((t.failed.isEmpty ? "✓ " : "✗ ") + label + " · " + (t.ok + t.failed).joined(separator: "、")
             + (t.reasons.isEmpty ? "" : "：" + t.reasons.joined(separator: "；")), now: now)
        // 189 (N16): a failure is in the debug log too (a QA reply's was only on 小藍's page)
        if !t.failed.isEmpty { DebugLog.write("chattool: \(label) to \(t.failed.joined(separator: "、")) failed: \(t.reasons.joined(separator: "；"))") }
        // 229: a local order's end told to whoever queued it (a cloud task of 小藍's, CloudRuns)
        if Self.isQA(t.messageId), !c.deliveryId.isEmpty {
            let status = t.failed.isEmpty ? "delivered" : (reason.hasPrefix(OrderOutcome.unknownMark) ? "unknown" : "failed")
            rememberReceipt(c.deliveryId, status: status)
        }
        if Self.isLocal(t.messageId) { localFinished?(t.messageId, t.failed.isEmpty, t.reasons.joined(separator: "；")) }
        if Self.isLocal(t.messageId) { return nil }  // a tool-box order or a QA reply: its result stays on the iPad
        if let packet {  // 199: an order heard again gets this again
            resultsSent[t.messageId] = packet
            if resultsSent.count > 300 { resultsSent.removeAll() }
        }
        if sending, let packet {
            recentResults = Self.recent(recentResults + [(packet, now.timeIntervalSince1970)], now: now.timeIntervalSince1970)  // 228
            send(packet)
        }
        return packet
    }

    /// 228 (227 on the iPad 12-04 06:48Z, WeCom: the link dropped at 06:48:45 — the mock saw it closed, 1006 — Echo
    /// sent a PDF's result into it at 06:48:58 and only found it dead at 06:49:38; back at 06:49:42, the result was
    /// never sent again and the order waited out its 240 s): the results sent in the last 90 s, sent once more when the
    /// link is back (the same messageId: the server's answer to one it already has is none)
    private var recentResults: [(packet: String, at: Double)] = []
    static let resultResendWindow = 90.0
    static func recent(_ results: [(packet: String, at: Double)], now: Double) -> [(packet: String, at: Double)] {
        Array(results.filter { now - $0.at <= resultResendWindow }.suffix(50))
    }

    // MARK: 小藍's own orders and record (162)

    /// What was done, newest last (server orders and the tool box's), shown on 小藍's 守候 page.
    @Published private(set) var history: [String] = []
    static let localPrefix = "local#"
    /// 229: told when a local order is over: (its messageId, all done, the reasons)
    var localFinished: ((String, Bool, String) -> Void)?

    private func note(_ line: String, now: Date = Date()) {
        let stamp = DateFormatter.localizedString(from: now, dateStyle: .none, timeStyle: .short)
        history = Array((history + [stamp + "  " + line]).suffix(100))
    }

    private func queue(_ c: Command, now: Date, turn: Int? = nil) {
        if turns[c.key] == nil { turns[c.key] = turn ?? Self.takeTurn() }  // 188
        if tallies[c.key] == nil { tallies[c.key] = Tally(left: 0, messageId: c.messageId, type: c.type, raw: c.raw, started: now) }
        tallies[c.key]?.left += 1
        pending.append(c)
        if isStopped(c.deliveryId) {
            stopDelivery(c.deliveryId)
            return
        }
        OrderLedger.received(c, label: XiaoLanOrders.label(c.type, app) ?? "\(c.type)", now: now.timeIntervalSince1970)  // 199
    }

    /// An order typed in 小藍's tool box: checked and queued like a server's (watch does it), its result and any data
    /// kept in `history` instead of going to a server. Returns why it cannot run, or nil when queued.
    @discardableResult func enqueueLocal(_ item: [String: Any], id given: String? = nil, now: Date = Date()) -> String? {
        let id = Self.localPrefix + (given ?? UUID().uuidString)  // 229: a cloud task's own id, to hear when it is done
        guard let text = Self.json(["socketType": Self.listSocket, "messageId": id, "list": [item]]) else { return "指令内容无法读取" }
        let got = Self.incoming(text, app: app)
        var queued: [Command] = []
        for order in got.orders {
            switch order {
            case .send(let c): queued.append(c)
            case .invalid(_, _, let why): return why
            case .unsupported(let type, _): return Self.reasonUnsupported(type)
            default: return "这个指令不能从工具箱发"
            }
        }
        guard let first = queued.first else { return "这个指令不能从工具箱发" }
        for c in queued { queue(c, now: now) }
        note("⋯ " + (XiaoLanOrders.label(first.type, app) ?? "\(first.type)") + " · " + queued.map(\.chat).joined(separator: "、"), now: now)
        return nil
    }

    /// A read's data for an order: to the server, or (a tool-box order) into the record.
    func deliver(_ bean: [String: Any], for c: Command) {
        guard Self.isLocal(c.messageId) else { sendData(bean); return }
        var shown = bean
        shown["type"] = nil
        if let q = shown["qrcode"] as? String { shown["qrcode"] = "（图片 \(q.count / 1024) KB）" }
        let text = Self.json(shown).map { String($0.prefix(400)) } ?? ""
        note("ⓘ " + (XiaoLanOrders.label(c.type, app) ?? "\(c.type)") + "：" + text)
    }

    /// A read's data, as the engines send it: `{socketType:2, list:[{type:503, myInfo:{…}}]}`.
    @discardableResult func sendData(_ bean: [String: Any]) -> String? {
        let packet = Self.json(["socketType": Self.listSocket, "list": [bean]])
        if let packet { send(packet) }
        return packet
    }

    private static func json(_ value: Any) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: value) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func send(_ packet: String, then: (@MainActor () -> Void)? = nil, failed: (@MainActor () -> Void)? = nil) {
        guard let task else {
            DebugLog.write("chattool: not connected; dropped a packet")
            failed?()
            return
        }
        task.send(.string(packet)) { error in
            Task { @MainActor in
                if let error {
                    DebugLog.write("chattool: send failed: \(error.localizedDescription)")
                    failed?()
                } else { then?() }
            }
        }
    }

    // 187 (Echo 186, 11-27 00:58 首爾: the server down, 「187断线4」 was read, its red mark cleared and "reported", and
    // never reached the server after it came back): a read message that could not go out, and its QA ask, are kept
    // (the newest 200 and 50) and sent, in order, as soon as the link is up again.
    private var unsent: [String] = []
    private var unasked: [(m: ReadMessage, at: Double)] = []  // 243: with when each was kept
    private func keep(_ packet: String) {
        unsent.append(packet)
        if unsent.count > 200 { unsent.removeFirst(unsent.count - 200) }
        DebugLog.write("chattool: a read message kept to send when the link is back (\(unsent.count) kept)")
    }
    private func sendKept() {
        // 228: the results of the last 90 s again first (one sent into a link already dead is lost otherwise)
        let results = Self.recent(recentResults, now: Date().timeIntervalSince1970)
        if !results.isEmpty {
            DebugLog.write("chattool: link back; \(results.count) result(s) of the last \(Int(Self.resultResendWindow)) s sent again")
            for r in results { send(r.packet) }
        }
        let packets = unsent, asks = Self.freshAsks(unasked, now: Date().timeIntervalSince1970)
        if asks.count < unasked.count {
            DebugLog.write("chattool: link back; \(unasked.count - asks.count) QA ask(s) kept over \(Int(Self.keptAskMaxAge)) s ago: not asked")
        }
        (unsent, unasked) = ([], [])
        guard !packets.isEmpty || !asks.isEmpty else { return }
        DebugLog.write("chattool: link back; \(packets.count) read message(s) and \(asks.count) QA ask(s) kept while it was down sent now")
        for p in packets { send(p, then: { [weak self] in self?.reported += 1 }, failed: { [weak self] in self?.keep(p) }) }
        for m in asks {
            qaWaiting += 1
            Task { [weak self] in
                await self?.askQA(m)
                self?.qaWaiting -= 1
            }
        }
    }

    private func keepConnected() async {
        var wait: UInt64 = 2
        while !Task.isCancelled, let url = self.url {
            state = .connecting
            let t = URLSession.shared.webSocketTask(with: signed(URLRequest(url: url)))  // 237
            task = t
            t.resume()
            let beat = Task { [weak self] in
                while !Task.isCancelled {
                    if let packet = ChatToolLink.heartbeatPacket() { self?.send(packet) }
                    try? await Task.sleep(nanoseconds: 30_000_000_000)
                }
            }
            do {
                while !Task.isCancelled {
                    let message = try await t.receive()
                    if state != .connected {
                        state = .connected
                        wait = 2
                        DebugLog.write("chattool: connected to \(url.host ?? "")")
                        sendKept()  // 187: what was read while the link was down
                    flushReceipts()
                    }
                    if case .string(let text) = message { accept(text) }
                }
            } catch {
                beat.cancel()
                guard !Task.isCancelled else { break }
                state = .waiting(error.localizedDescription)
                DebugLog.write("chattool: disconnected (\(error.localizedDescription)); retrying in \(wait) s")
            }
            beat.cancel()
            task = nil
            try? await Task.sleep(nanoseconds: wait * 1_000_000_000)
            wait = min(wait * 2, 30)
        }
    }
}

/// Knowledge chosen from the computer: tools/lan-knowledge-server.py serves the .md/.txt files of one folder (by
/// default ChatTool's E:\桌面\小蓝知识库) to whoever has its token. Only the files switched on here are fetched.
enum ComputerKnowledge {
    struct File: Decodable, Hashable { var name: String; var chars: Int }

    static func url(_ server: String, _ path: String, _ query: [URLQueryItem]) -> URL? {
        var s = server.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if !s.contains("://") { s = "http://" + s }
        guard var c = URLComponents(string: s), c.host?.isEmpty == false else { return nil }
        c.path = path
        c.queryItems = query
        return c.url
    }

    static func files(server: String, token: String) async throws -> [File] {
        struct Box: Decodable { var files: [File] }
        return try await get(url(server, "/files", [URLQueryItem(name: "token", value: token)]), as: Box.self).files
    }

    static func content(server: String, token: String, names: [String]) async throws -> String {
        struct Box: Decodable { var text: String }
        let query = [URLQueryItem(name: "token", value: token), URLQueryItem(name: "names", value: names.joined(separator: "\n"))]
        return try await get(url(server, "/content", query), as: Box.self).text
    }

    private static func get<T: Decodable>(_ url: URL?, as: T.Type) async throws -> T {
        guard let url else { throw DeviceError(message: String(localized: "Enter the computer's knowledge address, like http://192.168.31.85:8882.")) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw DeviceError(message: code == 403 ? String(localized: "Wrong password for the computer's knowledge base.")
                                                   : String(localized: "The computer answered \(code)."))
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
