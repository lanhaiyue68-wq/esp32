import Foundation

/// Tasks from the cloud. Customer spec of 11-10 (个人 AI 总调度与多设备助理系统, §6.2, §9, §4.4): the phone registers as
/// a device, says what it can do now, takes a task, runs it with the agent it already has, and reports back. The
/// protocol is in docs/cloud-bridge-protocol.md; tools/cloud-mock/mock_cloud.py serves it for testing. Off until the user
/// turns it on (§4.4 kill switch); the token lives in the Keychain, never in code (§9.4).
@MainActor final class CloudBridge: ObservableObject {
    struct CloudTask: Equatable {
        let id: String
        let instruction: String
        let approval: Bool     // a message waits for approval before it is sent (§0.6, §13.3)
        let screenshot: Bool   // the last screen goes with the result (§6.2: only when asked)
        /// 229 (user 12-04, 大藍＋小藍 together): what kind of task — 「phone_task」 the agent's (大藍's), or one of 小藍's fixed
        /// kinds (device_status, watch_settings, wechat_send) — and its input's plain fields
        var kind: String = "phone_task"  // CloudBridge.phoneTask (a literal: the struct's default is not on the main actor)
        var params: [String: String] = [:]
    }
    static let phoneTask = "phone_task"
    /// 229: the kinds that need no screen, board or pointer (小藍's status and settings)
    static let screenless: Set<String> = ["device_status", "watch_settings", "watch_start"]
    struct Outcome: Equatable {
        var status: String     // succeeded | failed | cancelled
        var answer: String
        var error: String?
        var steps: Int
    }

    @Published var enabled: Bool { didSet { defaults.set(enabled, forKey: "cloud.enabled"); state = enabled ? "正在连接…" : "已关闭" } }
    @Published var server: String { didSet { defaults.set(server.trimmingCharacters(in: .whitespaces), forKey: "cloud.server") } }
    @Published var device: String { didSet { defaults.set(device, forKey: "cloud.device") } }
    @Published var token: String { didSet { Keychain.set(token, for: "cloud-device-token"); DebugLog.redact([token]) } }
    @Published private(set) var state = "已关闭"
    @Published private(set) var current: CloudTask?

    /// The app: what the phone can do now, starting, watching and stopping a run, its last screen.
    var capabilities: () -> [String: String] = { [:] }
    /// 229: the kinds of task this device takes (in each heartbeat); the agent's by default
    var kinds: () -> [String] = { ["phone_task"] }
    var start: (CloudTask, @escaping (String) async -> Bool) -> Void = { _, _ in }
    var running: () -> Bool = { false }
    /// 270: what runs now is given up for a task of the server's, if it is something that may be; true when the phone is free.
    var giveWay: () async -> Bool = { false }
    var outcome: (CloudTask) -> Outcome = { _ in Outcome(status: "failed", answer: "", error: "no run", steps: 0) }
    var stop: () async -> Void = {}
    var stopDelivery: (String) -> Void = { _ in }
    var lastScreen: () -> Data? = { nil }
    /// The network; tests pass their own. (method, path, body) → (HTTP status, body)
    var send: (String, String, [String: Any]?) async throws -> (Int, Data)

    private let defaults: UserDefaults
    private var finished: [String: [String: Any]] = [:]   // task id → its last event, so a task is never run twice
    private var lastProgress = 0.0
    private var startedAt = 0.0
    /// A run takes a moment to start: not over before this.
    var startGrace = 10.0
    static let heartbeat = 5.0
    static let approvalWait = 600.0
    static let keep = 100

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.bool(forKey: "cloud.enabled")
        server = defaults.string(forKey: "cloud.server") ?? ""
        device = defaults.string(forKey: "cloud.device") ?? "home_iphone_01"
        token = Keychain.get("cloud-device-token") ?? ""
        if let data = defaults.data(forKey: "cloud.finished"),
           let saved = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]] { finished = saved }
        if let pdata = defaults.data(forKey: "cloud.pending_reports"),
           let psaved = try? JSONSerialization.jsonObject(with: pdata) as? [String: [String: Any]] { pendingReports = psaved }
        send = { _, _, _ in throw URLError(.badURL) }
        state = enabled ? "正在连接…" : "已关闭"
        send = { [weak self] method, path, body in
            guard let self else { throw URLError(.cancelled) }
            return try await Self.http(base: self.server, token: self.token, method: method, path: path, body: body)
        }
    }

    var configured: Bool { !server.isEmpty && !device.isEmpty && !token.isEmpty }

    /// 12-05 list #12 (user 12-04: 「私信大藍『讓小藍…』，小藍做完私信回」): the owner's words from a private chat handed
    /// to the server, which gives them to 小藍; 小藍 says how it went in the same chat. True when the server took them.
    func handOff(_ text: String, chat: String, app: String = "wechat") async -> Bool {
        guard enabled, configured, !text.isEmpty, !chat.isEmpty else { return false }
        let body: [String: Any] = ["device_id": device, "text": text, "reply_to": ["app": app, "chat": chat]]
        guard let (code, _) = try? await send("POST", "/api/v1/devices/\(Self.escaped(device))/handoff", body) else { return false }
        return (200..<300).contains(code)
    }

    /// 268 (user 12-28: 「我給小藍大藍微信發指令muse也要知道…不論什麽任務還是讓muse來判斷怎麽做合適」): a task the owner gives
    /// this phone in a private chat is laid before Muse by the server; what to answer him now, or nil — no server, an older
    /// one, or Muse not there: the phone does it itself, as before.
    func toMuse(_ text: String, chat: String) async -> String? {
        guard enabled, configured, !text.isEmpty, !chat.isEmpty else { return nil }
        let body: [String: Any] = ["device_id": device, "text": text, "chat": chat]
        guard let (code, data) = try? await send("POST", "/api/v1/devices/\(Self.escaped(device))/owner-said", body), (200..<300).contains(code),
              let said = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["reply"] as? String, !said.isEmpty else { return nil }
        return said
    }

    /// For as long as the app lives.
    func loop() async {
        while !Task.isCancelled {
            await tick()
            try? await Task.sleep(nanoseconds: UInt64(Self.heartbeat * 1e9))
        }
    }

    /// One heartbeat: say what the phone can do, take a task or a cancel, report how the current one goes.
    func tick() async {
        guard enabled else {
            if current != nil { await stop(); await finish(cancelledBy: "turned off on the phone") }
            return
        }
        guard configured else { state = "请填写服务器、设备编号和密钥"; return }
        var beat: [String: Any] = ["device_id": device, "platform": "ios", "capabilities": capabilities(), "timestamp": Self.stamp(), "kinds": kinds(),
                                   "app_build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"]
        if let current { beat["running_task_id"] = current.id }
        // 237: which version of the kernel's command list this device has (CloudSync.takeList)
        if let list = defaults.string(forKey: CloudSync.registryKey) { beat["registry_version"] = list }
        let reply: [String: Any]
        do {
            let (code, data) = try await send("POST", "/api/v1/devices/\(Self.escaped(device))/heartbeat", beat)
            guard (200..<300).contains(code) else { state = "服务器回复 HTTP \(code)"; return }
            reply = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
            state = current == nil ? "已连接，等待任务" : "执行中：\(current!.instruction.prefix(30))"
        } catch {
            state = "连不上服务器：\(error.localizedDescription)"
            return
        }
        // A retry and a repeated offer in the same heartbeat share one terminal report.
        // The historical finished entry deliberately omits images and must not race the outbox.
        for id in (reply["stop_deliveries"] as? [String]) ?? [] { stopDelivery(id) }
        let offered = Self.task(from: reply["task"])
        let retryingOffer = offered.map { pendingReports[$0.id] != nil } ?? false
        await flushPendingReports()
        if let current, (reply["cancel"] as? [String])?.contains(current.id) == true {
            await stop()
            await finish(cancelledBy: "cancelled from the cloud")
            return
        }
        if current != nil {
            await follow()
        } else if let task = offered {
            if !retryingOffer { await take(task) }
        } else {
            afterBeat(reply)  // 237: nothing to do for the cloud: the daily round, if the kernel asks for one
        }
    }

    /// 237: the heartbeat's answer when no task is held or handed over (CloudSyncRunner.heard: the command list's
    /// version, what the kernel wants sent back). Returns at once.
    var afterBeat: ([String: Any]) -> Void = { _ in }

    /// Build 116 over the cloud 11-10: after about 34 minutes of tasks back to back, on the charger, the phone reached
    /// "critical": iOS held the app 14 times for 5-16 s, sharing broke once, and a 93-second task took 226. A task that
    /// comes then is put off (retry_pending, device_hot) until the phone is cooler, at most coolingLimit for each task.
    var hot: () -> Bool = { ProcessInfo.processInfo.thermalState == .critical }
    /// Device numbers blacked out of the picture before it leaves the phone (ShotPrivacy); as is in tests.
    var mask: (Data) async -> Data = { $0 }
    private var hotSince: [String: Double] = [:]
    static let coolingLimit = 300.0
    /// D61: tasks whose run could not start, and how often each was put off for it.
    private var startRetries: [String: Int] = [:]
    static let startRetryLimit = 3

    private func take(_ task: CloudTask) async {
        if let last = finished[task.id] {  // §9.4 idempotency: done before, say so again
            await report(task.id, last)
            return
        }
        if hot() {
            let first = hotSince[task.id] == nil
            let since = hotSince[task.id] ?? now()
            hotSince[task.id] = since
            if now() - since < Self.coolingLimit {
                if first { DebugLog.write("cloud: the phone is hot (critical); task \(task.id) waits to cool down") }
                await report(task.id, ["status": "retry_pending", "error_code": "device_hot", "detail": "the phone is too hot; it takes the task once it is cooler"])
                return
            }
            DebugLog.write("cloud: still hot after \(Int(Self.coolingLimit)) s; task \(task.id) runs all the same")
        }
        hotSince[task.id] = nil
        // 229: a kind this device does not take goes back to the cloud for another
        guard kinds().contains(task.kind) else {
            await report(task.id, ["status": "retry_pending", "error_code": "kind_unsupported", "detail": "this device does not take \(task.kind)"])
            return
        }
        let needed = Self.screenless.contains(task.kind) ? [] : ["screen_capture", "hid_board", "pointer"]
        let missing = capabilities().filter { needed.contains($0.key) && $0.value != "available" }
        if running(), missing.isEmpty { _ = await giveWay() }
        if running() || !missing.isEmpty {
            let why = running() ? "busy" : "unavailable: " + missing.keys.sorted().joined(separator: ", ")
            await report(task.id, ["status": "retry_pending", "error_code": running() ? "device_busy" : "capability_unavailable", "detail": why])
            return
        }
        await report(task.id, ["status": "accepted"])
        current = task
        startedAt = now()
        lastProgress = now()
        start(task, { [weak self] text in await self?.approve(text, for: task.id) ?? false })
        DebugLog.write("cloud: task \(task.id) started: \(task.instruction.prefix(80))")
        await report(task.id, ["status": "running"])
    }

    /// While it runs: progress now and then; when it is over, the outcome.
    private func follow() async {
        guard let task = current else { return }
        if running() || now() - startedAt < startGrace {
            if now() - lastProgress >= 15 {
                lastProgress = now()
                await report(task.id, ["status": "running", "progress": ["steps": outcome(task).steps]])
            }
            return
        }
        let result = outcome(task)
        // D61, s9 on 137: right after s8 left 抖音's camera on, iOS said "serious" and held the app for 6-18 s at a time; the
        // next task was taken, its run could not start (screen capture not ready), and it was reported failed ("任务没有
        // 开始"). A run that never began is put off like a busy phone, at most startRetryLimit times for each task.
        if result.error == "did_not_start", startRetries[task.id, default: 0] < Self.startRetryLimit {
            startRetries[task.id, default: 0] += 1
            current = nil
            DebugLog.write("cloud: task \(task.id) did not start; put off (\(startRetries[task.id, default: 0]) of \(Self.startRetryLimit))")
            await report(task.id, ["status": "retry_pending", "error_code": "capability_unavailable",
                                   "detail": "the run could not start (the screen was not ready); it is taken again"])
            return
        }
        var event: [String: Any] = ["status": result.status, "result": ["answer": result.answer, "steps": result.steps]]
        if let error = result.error { event["error_code"] = error }
        if task.screenshot, let jpeg = lastScreen() { event["screenshot_jpeg_base64"] = await mask(jpeg).base64EncodedString() }
        await finish(task, event)
    }

    private func finish(cancelledBy why: String) async {
        guard let task = current else { return }
        await finish(task, ["status": "cancelled", "error_code": why])
    }

    /// Persistent completion outbox + disk-backed screenshot cache so brief network loss at task end never loses a terminal report or its acceptance screenshot (BUG 07 + P1-1).
    private var pendingReports: [String: [String: Any]] = [:]

    private static var pendingShotsDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("pending_report_shots", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var local = dir
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? local.setResourceValues(values)
        return local
    }

    private func savePendingShot(_ taskId: String, _ b64: String?) -> Bool {
        let url = Self.pendingShotsDir.appendingPathComponent("\(Self.escaped(taskId)).b64")
        guard let b64, !b64.isEmpty else { return true }
        do {
            try b64.write(to: url, atomically: true, encoding: .utf8)
            return true
        } catch {
            DebugLog.write("cloud: cannot cache masked screenshot, keeping it with the pending report")
            return false
        }
    }

    private func loadPendingShot(_ taskId: String) -> String? {
        let url = Self.pendingShotsDir.appendingPathComponent("\(Self.escaped(taskId)).b64")
        return try? String(contentsOf: url, encoding: .utf8)
    }

    private func removePendingShot(_ taskId: String) {
        let url = Self.pendingShotsDir.appendingPathComponent("\(Self.escaped(taskId)).b64")
        try? FileManager.default.removeItem(at: url)
    }

    private func savePendingReports() {
        if let data = try? JSONSerialization.data(withJSONObject: pendingReports) {
            defaults.set(data, forKey: "cloud.pending_reports")
        }
    }

    private func flushPendingReports() async {
        guard !pendingReports.isEmpty else { return }
        for (pid, pev) in pendingReports {
            var fullEv = pev
            if fullEv["screenshot_jpeg_base64"] == nil, let shot = loadPendingShot(pid) {
                fullEv["screenshot_jpeg_base64"] = shot
            }
            if await report(pid, fullEv) {
                pendingReports.removeValue(forKey: pid)
                removePendingShot(pid)
                savePendingReports()
            }
        }
    }

    private func finish(_ task: CloudTask, _ event: [String: Any]) async {
        current = nil
        let shotB64 = event["screenshot_jpeg_base64"] as? String
        var kept = event
        kept.removeValue(forKey: "screenshot_jpeg_base64")
        kept["timestamp"] = Self.stamp()
        finished[task.id] = kept
        if finished.count > Self.keep, let oldest = finished.min(by: { ($0.value["timestamp"] as? String ?? "") < ($1.value["timestamp"] as? String ?? "") })?.key {
            finished.removeValue(forKey: oldest)
        }
        if let data = try? JSONSerialization.data(withJSONObject: finished) { defaults.set(data, forKey: "cloud.finished") }
        pendingReports[task.id] = kept
        if !savePendingShot(task.id, shotB64) {
            pendingReports[task.id]?["screenshot_jpeg_base64"] = shotB64
        }
        if pendingReports.count > Self.keep, let oldest = pendingReports.min(by: { ($0.value["timestamp"] as? String ?? "") < ($1.value["timestamp"] as? String ?? "") })?.key {
            pendingReports.removeValue(forKey: oldest)
            removePendingShot(oldest)
        }
        savePendingReports()
        DebugLog.write("cloud: task \(task.id) \(event["status"] ?? "?")")
        if await report(task.id, event) {
            pendingReports.removeValue(forKey: task.id)
            removePendingShot(task.id)
            savePendingReports()
        }
    }

    /// Before a message goes: say what would be sent, then wait for the cloud's answer (rejected after 10 minutes).
    /// Where the message would go (AgentLoop.approvalPlace), sent with the approval request.
    var destination: (() -> String?)?

    func approve(_ text: String, for id: String) async -> Bool {
        guard current?.approval ?? true else { return true }
        var request: [String: Any] = ["action": "send_message", "text": text]
        if let place = destination?(), !place.isEmpty { request["destination"] = place }  // the chat title on screen
        return await waitApproval(id, request)
    }

    /// User 11-15: an app the task needs is not on the phone: the owner is asked whether to install it, always (whether
    /// or not the task's messages wait for approval). No answer in 10 minutes is a no.
    func askInstall(_ app: String, for id: String) async -> Bool {
        await waitApproval(id, ["action": "install_app", "app": app, "text": "手机上没有“\(app)”，要下载安装吗？"])
    }

    /// D28, user 11-15: before 发布 in a video or post app the owner is asked, always. No answer in 10 minutes is a no.
    func askPublish(_ question: String, for id: String) async -> Bool {
        await waitApproval(id, ["action": "publish_post", "text": question])
    }

    /// D59, user 11-16: a security check (滑块, 拼图) is for the owner: "approved" means they did it by hand on the phone.
    /// No answer in 10 minutes is a no: the thing is left as not done.
    func askVerify(_ question: String, for id: String) async -> Bool {
        await waitApproval(id, ["action": "human_verify", "text": question])
    }

    private func waitApproval(_ id: String, _ request: [String: Any]) async -> Bool {
        await report(id, ["status": "waiting_approval", "approval_request": request])
        let until = now() + Self.approvalWait
        while now() < until, !Task.isCancelled {
            if let reply = try? await send("GET", "/api/v1/tasks/\(Self.escaped(id))", nil), (200..<300).contains(reply.0),
               let task = try? JSONSerialization.jsonObject(with: reply.1) as? [String: Any] {
                switch task["approval"] as? String {
                case "approved": await report(id, ["status": "running", "approval": "approved"]); return true
                case "rejected": return false
                default: if task["status"] as? String == "cancelled" { return false }
                }
            }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
        }
        return false
    }

    @discardableResult
    private func report(_ id: String, _ event: [String: Any]) async -> Bool {
        var body = event
        body["task_id"] = id
        body["device_id"] = device
        body["timestamp"] = Self.stamp()
        do {
            let (code, _) = try await send("POST", "/api/v1/tasks/\(Self.escaped(id))/events", body)
            if (200..<300).contains(code) || code == 404 { return true }
            DebugLog.write("cloud: event \(event["status"] ?? "?") for \(id): HTTP \(code)")
            return false
        } catch {
            DebugLog.write("cloud: event \(event["status"] ?? "?") for \(id) not sent: \(error.localizedDescription)")
            return false
        }
    }

    static func task(from value: Any?) -> CloudTask? {
        guard let t = value as? [String: Any], let id = t["task_id"] as? String, !id.isEmpty else { return nil }
        let input = t["input"] as? [String: Any] ?? [:]
        // 229: a typed kind (小藍's) needs no instruction: its input's fields say it all
        let kind = (t["type"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? phoneTask
        var params: [String: String] = [:]
        for (k, v) in input {
            if let s = v as? String { params[k] = s } else if let n = v as? NSNumber { params[k] = n.stringValue }
        }
        let said = (input["instruction"] as? String ?? t["instruction"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let text = said.isEmpty && kind != phoneTask ? kind : said
        guard !text.isEmpty else { return nil }
        return CloudTask(id: id, instruction: text,
                         approval: t["requires_approval_before_external_action"] as? Bool ?? true,
                         screenshot: input["want_screenshot"] as? Bool ?? false, kind: kind, params: params)
    }

    /// The run's end, for the cloud: the agent's last record.
    static func outcome(of steps: [JObject], rejected: Bool = false) -> Outcome {
        let moves = steps.filter { $0["action"]?.str != "plan" }.count
        guard let last = steps.last else { return Outcome(status: "failed", answer: said(false, "没有做任何一步"), error: "no_steps", steps: 0) }
        switch last["action"]?.str {
        case "done":
            let answer = last["answer"]?.str ?? ""
            if last["approval"]?.str == "rejected" {
                // D137, s1 on 144: 丰巢 wanted a phone number sign-in; the run found that, its message about it was not
                // approved, and the answer was only "没有发送：这条消息未获批准". What was found (or the message that held
                // it) goes back too.
                var text = answer.isEmpty ? "消息没有获批准，没有发送" : answer
                if text.hasSuffix("。") { text = String(text.dropLast()) }
                var draft = ""
                if let wait = steps.last(where: { $0["action"]?.str == "waiting approval" }), let r = wait["reason"]?.str {
                    draft = r.hasPrefix("about to send: ") ? String(r.dropFirst("about to send: ".count)) : r
                }
                let found = foundNotes(steps)
                if !found.isEmpty { text += "。已查到：" + found.joined(separator: "；") }
                else if !draft.isEmpty { text += "。没发出的内容是：“" + draft + "”" }
                return Outcome(status: "cancelled", answer: said(false, text), error: "not_approved", steps: moves)
            }
            return Outcome(status: "succeeded", answer: said(true, answer.isEmpty ? "已完成" : answer), error: nil, steps: moves)
        case "stopped": return Outcome(status: "cancelled", answer: said(false, "任务被停止了"), error: "stopped", steps: moves)
        default:
            let reason = last["reason"]?.str ?? last["action"]?.str ?? "unknown"
            // B7, 122 over the cloud 11-12: 9 of 11 parts were found and written down when the steps ran out, and the
            // answer was only "失败：步骤用完了还没做完". What was found goes back with the failure.
            let found = foundNotes(steps)
            if !found.isEmpty {
                return Outcome(status: "failed", answer: said(false, "部分失败：" + failureWords(reason) + "。已查到：" + found.joined(separator: "；")),
                               error: String(reason.prefix(300)), steps: moves)
            }
            return Outcome(status: "failed", answer: said(false, failureWords(reason)), error: String(reason.prefix(300)), steps: moves)
        }
    }

    /// User 11-11: "不論成功失敗都要反饋，告訴我成功還是失敗". A failed task came back with an empty answer and its reason
    /// in English in another field (121 over the cloud: "kept going back and forth between two screens").
    /// User 11-11: the customers are on the mainland: what goes back is Simplified (the phone's own screens and a goal
    /// written in Traditional made answers like "深圳明天（11/12 週四）最高溫 28°").
    /// User 11-12 (124 in 测试群): a success says no "成功", it is just the result; only a failure is labeled
    /// ("失败：…", "部分失败：…"). A "成功：" the model wrote itself is taken off too.
    nonisolated static func said(_ ok: Bool, _ text: String) -> String {
        var t = AppNames.hans(text.trimmingCharacters(in: .whitespacesAndNewlines))
        if t.hasPrefix("失败") || t.hasPrefix("部分失败") { return t }
        for label in ["成功（未经核实）：", "成功：", "成功:", "成功，"] where t.hasPrefix(label) {
            t = String(t.dropFirst(label.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            break
        }
        // 122 over the cloud: a goal of seven parts was "成功" with "电池电量百分比未能核实" in it. An answer that says a
        // part was not found or not checked is not a success.
        // "（未能核实）" in front only says the check could not confirm it: reported as such, not as a failure.
        let marker = "（未能核实）"
        let checked = !t.hasPrefix(marker)
        let body = checked ? t : String(t.dropFirst(marker.count))
        // 133 over the cloud 11-14 (x4, y1): "（未能核實）部分失败：…" went out as "部分失败：部分失败：…".
        if body.hasPrefix("失败") || body.hasPrefix("部分失败") { return body }
        // 123 over the cloud 11-12: "成功：口播语音转写无法获取：两次 listen 均未识别到…" was a success.
        let unsure = ["未能核实", "未能确认", "无法确认", "未能读到", "没能", "待确认", "未能查到", "查不到",
                      "无法获取", "未能获取", "获取不到", "无法识别", "未识别到", "没有识别出", "无法提取", "拿不到",
                      "未能完成", "没有完成", "打不开", "找不到"]
        if ok, unsure.contains(where: { body.contains($0) }) { return "部分失败：" + body }
        if !ok { return "失败：" + body }
        if body.isEmpty { return "已完成" }
        return checked ? body : "（未经核实）" + body
    }

    /// What a run wrote down with note, in order, each once.
    nonisolated static func foundNotes(_ steps: [JObject]) -> [String] {
        var found: [String] = []
        // D72, z2 on 137: Codex drove the run and gave most results with its "done" of each part (第6项 the 拼多多 price,
        // 第8项 the nearest station…); the run stopped at 第27项 (携程 not installed, not to be installed), and the answer
        // held only the separate notes: 12 of 26 items. A part's "done" carries what it found too.
        for s in steps where ["note", "part done"].contains(s["action"]?.str ?? "") {
            let text = ((s["action"]?.str == "note" ? s["text"] : s["found"])?.str ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty, !found.contains(text), ownerMayRead(text) { found.append(text) }
        }
        // D160: a note that a later one repeats from its start adds nothing ("第6项：…¥29.9" then "第6项：…¥29.9；单独购买价…").
        return found.filter { t in !found.contains { $0 != t && $0.hasPrefix(t) } }
    }

    /// D160, y1, y2 and y3 on 147 over the cloud 11-19: the run's note of what was said while scrolling (D83) is the
    /// model's own words, mostly English ("I'm on the weather city list. I need to scroll down to find Beijing…"), and
    /// all three answers sent them to the owner. Those words stay with the model; the owner gets them only in Chinese.
    /// D168, y1 on 148: two parts' "done" came back in the model's English ("The world clock shows only Beijing, so part
    /// 2 is done; I open 淘宝 for the flask product details.") and went to the owner as found. A note or "done" that
    /// is mostly English words and names no item (第N项) is the model talking to itself; one naming an item may hold an
    /// English title and stays. D168b, 149's CI: "AAPL 355.63" (a stock read off the screen) was dropped as talk; a
    /// sentence is four English words or more, so a short value with a name in Latin letters stays.
    nonisolated static func ownerMayRead(_ note: String) -> Bool {
        let mark = "（滚动页面时看到，原话）："  // AgentLoop.seenWhileScrollingMark
        guard let r = note.range(of: mark) else {
            return note.range(of: #"第\s*\d+\s*项"#, options: .regularExpression) != nil || mostlyChinese(note[...])
                || englishWords(note[...]) < 4
        }
        return mostlyChinese(note[r.upperBound...])
    }

    nonisolated static func englishWords(_ text: Substring) -> Int {
        text.split(whereSeparator: { !($0.isASCII && $0.isLetter) }).count
    }

    nonisolated static func mostlyChinese(_ text: Substring) -> Bool {
        let han = text.unicodeScalars.filter { (0x4E00...0x9FFF).contains($0.value) }.count
        let words = text.split(whereSeparator: { !($0.isASCII && $0.isLetter) }).count
        return han >= words
    }

    /// Why a run stopped, in words for the user: the loop's own reasons in Chinese, a model's Chinese reason as it is.
    nonisolated static func failureWords(_ reason: String?) -> String {
        let r = (reason ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let known: [(String, String)] = [
            ("back and forth", "在几个画面之间来回打转，没能做完"), ("leaving the same screen", "在几个画面之间来回打转，没能做完"),
            ("step limit", "步骤用完了还没做完"), ("errors in a row", "连续出错，停下了"),
            ("claimed done", "几次说做完了，其实没做到"), ("lost the phone screen", "看不到手机画面（屏幕共享断了）"),
            ("is not on this phone", "这台手机没有装这个 App"), ("not_approved", "消息没有获批准，没有发送"),
            ("stopped", "任务被停止了"), ("timed out", "超时了还没做完"),
            ("nothing got on", "卡住了，换了几种做法都没有进展"),
            ("spot that does nothing", "一直点一个没反应的地方，没能做完"),  // D41, y1 on 136
            // s3 on 136: "失败：about to send into the wrong place: the chat at the top is “新聊天”…" reached the owner in English.
            ("send into the wrong place", "要发消息的地方不是题目说的那个聊天，为了不发错停下了"),
            // 123 over the cloud 11-12: Doubao's account ran out ("LLM HTTP 403: AccountOverdueError").
            ("accountoverdue", "模型服务账户欠费，请先充值再试"),
            // D92, z3 on 138: "没能做完（the phone has had no network for 120 s）" reached the owner.
            ("no network", "手机一直连不上网络，停下了"),
        ]
        if let hit = known.first(where: { r.lowercased().contains($0.0) }) { return hit.1 }
        if r.unicodeScalars.contains(where: { (0x4E00...0x9FFF).contains($0.value) }) { return r.hasSuffix("。") ? String(r.dropLast()) : r }  // y6 on 135: "…再开始。。已查到"
        return r.isEmpty ? "没能做完" : "没能做完（\(r.prefix(80))）"
    }

    static func stamp() -> String { ISO8601DateFormatter().string(from: Date()) }
    static func escaped(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(["/"])) ?? s }

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    static func http(base: String, token: String, method: String, path: String, body: [String: Any]?) async throws -> (Int, Data) {
        let root = base.hasSuffix("/") ? String(base.dropLast()) : base
        guard let url = URL(string: root + path), url.scheme == "https" || url.scheme == "http" else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await session.data(for: request)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
    }
}
