import Combine
import Foundation
import UIKit

/// The cloud's tasks go to the same agent as a task typed on the phone (customer spec 11-10, §6.2: reuse the entry the
/// app already has). What the phone can do is said item by item, never inferred from being online (§4.4).
/// 229 (user 12-04: 「照你的建議開始做…大藍小藍…多做幾個任務…壓力測試」; docs/collab-ipad-pilot-2026-12-03.md): 小藍 on
/// the iPad takes the cloud's tasks too, but only kinds that keep it in its two WeChats — its status, one watch setting,
/// a message sent in WeChat or WeCom through the watch's own order queue (as a tool-box order) — never the agent's
/// free runs, which would leave them. One at a time; its outcome kept for the bridge.
@MainActor final class XiaoLanCloudState {
    var busy = false
    var outcome: CloudBridge.Outcome?
    var waitingFor: String?   // the local order's messageId a wechat_send waits on
    static let kinds = ["device_status", "watch_settings", "wechat_send", "watch_start"]

    /// 287: what every heartbeat says of the watch: off, whether a hand put it off; on, whether the two apps are in view
    /// (12-31: 「守候停了」 with the screen still shared was taken for a hand's doing).
    static func watchSaid(on: Bool, itself: Bool, covered: Bool) -> [String: String] {
        on ? ["watching": "on", "windows": covered ? "covered" : "seen"] : ["watching": "off", "watch_off": itself ? "itself" : "hand"]
    }
}

extension AppModel {
    func connectCloud() {
        cloud.capabilities = { [weak self] in self?.cloudCapabilities() ?? [:] }
        // 237: the daily round (CloudSync) goes over the bridge's own connection, and 小藍's message bridge carries
        // the same device key to the same server (ChatToolLink.identity).
        if !MockMode.on {
            cloudSync.send = { [weak self] method, path, body in
                guard let self else { throw URLError(.cancelled) }
                return try await self.cloud.send(method, path, body)
            }
            cloudSync.device = { [weak self] in self?.cloud.device ?? "" }
            cloudSync.mask = { await ShotPrivacy.masked($0) }
            cloud.afterBeat = { [weak self] reply in self?.cloudSync.heard(reply) }
        }
        let me: () -> (key: String, server: String) = { [weak self] in (self?.cloud.token ?? "", self?.cloud.server ?? "") }
        chatTool.identity = me
        weworkTool.identity = me
        #if XIAOLAN
        connectXiaoLanCloud()
        Task { [weak self] in await self?.cloud.loop() }
        return
        #endif
        cloud.running = { [weak self] in (self?.agent.running ?? false) || (self?.startingAgent ?? false) }
        cloud.giveWay = { [weak self] in await self?.watchGivesWay() ?? false }  // 270
        cloud.start = { [weak self] task, approve in
            guard let self else { return }
            self.afterPhoneTask = true  // 270: the watch's next walk back starts from wherever this leaves the phone
            // User 11-15: an app the task needs and the phone lacks is asked about through the cloud (install_app).
            let install: (String) async -> Bool? = { [weak self] app in await self?.cloud.askInstall(app, for: task.id) }
            // D28: publishing too, always asked (whether or not the task's messages wait for approval).
            let publish: (String) async -> Bool? = { [weak self] q in await self?.cloud.askPublish(q, for: task.id) }
            // D59: a security check (滑块, 拼图) is the owner's to do by hand, asked the same way.
            let verify: (String) async -> Bool? = { [weak self] q in await self?.cloud.askVerify(q, for: task.id) }
            Task {
                await self.run(task.instruction, approveSend: task.approval ? approve : nil, askHelp: false, askInstall: install,
                               askPublish: publish, askVerify: verify)
            }
        }
        cloud.outcome = { [weak self] task in
            if let kept = self?.keptCloudRun, kept.id == task.id { return CloudBridge.outcome(of: kept.steps) }
            guard let self, self.agent.task == task.instruction else {
                return CloudBridge.Outcome(status: "failed", answer: CloudBridge.said(false, "任务没有开始"), error: "did_not_start", steps: 0)
            }
            return CloudBridge.outcome(of: self.agent.steps)
        }
        cloud.stop = { [weak self] in await self?.stopAgent() }
        cloud.destination = { [weak self] in self?.agent.approvalPlace }
        cloud.mask = { await ShotPrivacy.masked($0) }
        // The screen the run finished on, not the Home Screen it goes back to after (11-10: half of each picture was Home).
        cloud.lastScreen = { [weak self] in
            guard let self else { return nil }
            return self.agent.shots.keys.max().flatMap { self.agent.shots[$0] } ?? self.feed.frame
        }
        // Turned on later: the app must keep living in the background to hear the cloud.
        cloudSink = cloud.$enabled.sink { [weak self] on in
            guard on, let self else { return }
            self.keepAwake.hold = true
            self.keepAwake.start()
            // Build 121, 11-11: speech recognition was asked for only when a watch started, so a phone that only takes
            // cloud tasks never heard a video's words (listen gave subtitles alone). Asked here too, with the app in front.
            Task { @MainActor in ScreenListener.authorize() }
        }
        Task { [weak self] in await self?.cloud.loop() }
    }

    #if XIAOLAN
    /// 229: the bridge's hooks for 小藍 — its three kinds, its own busy flag and outcome.
    func connectXiaoLanCloud() {
        cloud.kinds = { XiaoLanCloudState.kinds }
        cloud.stopDelivery = { [weak self] id in
            self?.chatTool.stopDelivery(id)
            self?.weworkTool.stopDelivery(id)
        }
        cloud.running = { [weak self] in self?.xiaolanCloud.busy ?? false }
        cloud.start = { [weak self] task, _ in self?.xiaolanCloudStart(task) }
        cloud.outcome = { [weak self] _ in
            self?.xiaolanCloud.outcome ?? CloudBridge.Outcome(status: "failed", answer: CloudBridge.said(false, "任务没有开始"), error: "did_not_start", steps: 0)
        }
        cloud.stop = { [weak self] in
            self?.xiaolanCloud.busy = false
            self?.xiaolanCloud.waitingFor = nil
        }
        cloud.lastScreen = { [weak self] in self?.feed.frame }
        let heard: (String, Bool, String) -> Void = { [weak self] id, ok, why in
            guard let self, self.xiaolanCloud.waitingFor == id else { return }
            self.xiaolanCloudDone(ok, ok ? "已发送" : why, error: ok ? nil : "not_sent")
        }
        chatTool.localFinished = heard
        weworkTool.localFinished = heard
        cloudSink = cloud.$enabled.sink { [weak self] on in
            guard on, let self else { return }
            self.keepAwake.hold = true
            self.keepAwake.start()
        }
    }

    func xiaolanCloudDone(_ ok: Bool, _ answer: String, error: String? = nil) {
        xiaolanCloud.outcome = CloudBridge.Outcome(status: ok ? "succeeded" : "failed", answer: CloudBridge.said(ok, answer), error: error, steps: 1)
        xiaolanCloud.busy = false
        xiaolanCloud.waitingFor = nil
    }

    /// 229: a task of one of 小藍's kinds.
    func xiaolanCloudStart(_ task: CloudBridge.CloudTask) {
        xiaolanCloud.outcome = nil
        xiaolanCloud.busy = true
        DebugLog.write("cloud: 小藍 takes \(task.kind) \(task.id) \(task.params)")
        switch task.kind {
        case "device_status":
            xiaolanCloudDone(true, xiaolanStatusLine())
        case "watch_settings":
            // only the one switch that leaves both windows where they are: WeChat's watch paused or on again
            guard let v = task.params["wechat_paused"].map({ ["1", "true", "yes", "on"].contains($0.lowercased()) }) else {
                xiaolanCloudDone(false, "只能改 wechat_paused（暂停守候个人微信）", error: "setting_unsupported")
                return
            }
            UserDefaults.standard.set(v, forKey: WatchSettings.wechatOffKey)
            xiaolanCloudDone(true, v ? "已暂停守候个人微信" : "已恢复守候个人微信")
        case "watch_start":
            Task { [weak self] in await self?.xiaolanCloudWatch() }
        case "wechat_send":
            let app: XiaoLanOrders.App = task.params["app"] == "wework" ? .wework : .wechat
            let chat = task.params["chat"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let text = task.params["text"] ?? ""
            guard !chat.isEmpty, !text.isEmpty else { xiaolanCloudDone(false, "缺少聊天名称或内容", error: "bad_input"); return }
            guard watching else { xiaolanCloudDone(false, "小蓝没在守候，消息没发", error: "not_watching"); return }
            let link = app == .wework ? weworkTool : chatTool
            let id = "cloud-" + task.id
            xiaolanCloud.waitingFor = ChatToolLink.localPrefix + id
            var item: [String: Any] = ["type": ChatToolLink.sendMessage, "titleList": [chat], "receivedContent": text]
            for field in ["groupRoute", "deliveryId"] {
                if let value = task.params[field] { item[field] = value }
            }
            if let why = link.enqueueLocal(item, id: id) {
                xiaolanCloudDone(false, why, error: "not_queued")
                return
            }
            // not done in 5 minutes (the watch stuck, a link down): told as failed, the order left in the queue
            let waited = ChatToolLink.localPrefix + id
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 300_000_000_000)
                guard let self, self.xiaolanCloud.waitingFor == waited else { return }
                self.xiaolanCloudDone(false, "5 分钟内没发完（守候还没轮到或卡住）", error: "timeout")
            }
        default:
            xiaolanCloudDone(false, "小蓝不做这种任务（\(task.kind)）", error: "kind_unsupported")
        }
    }

    /// 287 (12-31: the watch off, and nothing far away could start it): the watch started from the server.
    /// No screen shared: as after a relaunch — Echo's notice brings it to the front, it shares the screen itself — and it
    /// is said to be on only when it is.
    func xiaolanCloudWatch() async {
        if watching { xiaolanCloudDone(true, "小蓝本来就在守候"); return }
        var why = startWatch()
        if why != nil, board.commands.connected, !feed.watchable || calibrator.holdsWatch {  // 289: after the calibration
            UserDefaults.standard.set(true, forKey: Self.resumeWatchKey)
            resumeWatchAfterRelaunch(relaunched: false)
        }
        for _ in 0..<75 where !watching {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard xiaolanCloud.busy else { return }  // stopped meanwhile
        }
        if watching { why = nil }
        xiaolanCloudDone(why == nil, why.map { "守候没开成：" + $0 } ?? "守候已经开了", error: why == nil ? nil : "watch_not_started")
    }

    /// 229: 小藍 at a glance, for the cloud.
    func xiaolanStatusLine() -> String {
        func link(_ l: ChatToolLink) -> String {
            switch l.state { case .connected: return "已连接"; case .connecting: return "连接中"; case .off: return "关闭"; case .waiting: return "断线重连中" }
        }
        return [
            "守候" + (watching ? "开着" : "关着"),
            "屏幕共享" + (feed.watchable ? "正常" : "没有画面"),
            "开发板" + (board.commands.connected ? "连着" : "没连"),
            "个微指令线" + link(chatTool) + "（排队 \(chatTool.pending.count)）",
            "企微指令线" + link(weworkTool) + "（排队 \(weworkTool.pending.count)）",
            WatchSettings.wechatOff ? "个人微信暂停守候" : "个人微信守候中",
            "版本 " + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"),
        ].joined(separator: "；")
    }
    #endif

    /// available / unavailable / unknown, each on its own.
    func cloudCapabilities() -> [String: String] {
        func say(_ ok: Bool?) -> String { ok.map { $0 ? "available" : "unavailable" } ?? "unknown" }
        // 247: direct capture only emits on changed pixels, so idle static screens outlive 10s without dropping sharing;
        // use feed.watchable (3-min confirmation window) for native capture so cloud wechat_send is not falsely refused.
        let screenOK = feed.isNative ? feed.watchable : (feed.sharingActive && feed.updated > 0 && now() - feed.updated < 10)
        return [
            "screen_capture": say(screenOK),
            "hid_board": say(board.commands.connected),
            "pointer": say(pointer.calibrated),
            "model": say(settings.isConfigured),
            "app_foreground": say(UIApplication.shared.applicationState == .active),
            // 270: the watch's own look for unread chats gives way (watchGivesWay); called busy, the server kept its task back
            "agent": (agent.running || startingAgent) && !watchLooking ? "busy" : "idle",
            "thermal": ["nominal", "fair", "serious", "critical"][min(3, ProcessInfo.processInfo.thermalState.rawValue)],
        ].merging(xiaolanCapabilities()) { _, own in own }
    }

    /// 229: 小藍's: busy with its own cloud task (not the agent's), and whether it watches its two WeChats.
    func xiaolanCapabilities() -> [String: String] {
        #if XIAOLAN
        return XiaoLanCloudState.watchSaid(on: watching, itself: watchOffItself, covered: watchCovered || !watchStuck.isEmpty)
            .merging(["agent": xiaolanCloud.busy ? "busy" : "idle"]) { own, _ in own }
        #else
        return [:]
        #endif
    }
}
