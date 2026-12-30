import Foundation

/// One learned item as the sync sees it: the name it is known by and when it last changed.
protocol Learned: Codable {
    var learnedKey: String { get }
    var updated: Date { get }
}
extension LessonBook.Lesson: Learned { var learnedKey: String { id } }
extension RouteBook.Route: Learned { var learnedKey: String { id } }
extension RouteBook.Recipe: Learned { var learnedKey: String { task } }
extension RouteBook.Fixed: Learned { var learnedKey: String { id } }
extension ControlBook.Control: Learned { var learnedKey: String { id } }
extension ExperienceStore.Entry: Learned { var learnedKey: String { id } }

/// 237 (owner 12-08: 「就沒有往服務器里面回傳的嗎？比如說我們每天學習的資料什么的」): once a day what this device learned
/// (its six stores), its log and the pictures of what failed go to the kernel it is paired with. Only what the
/// kernel's own heartbeat answer asks for (`collect`) is sent: a server that does not ask gets nothing.
/// What the family's other devices learned, or this device before it was reinstalled, comes back as a pack. It waits
/// in an inbox beside the stores and is merged into them at the next launch, before they are read (`applyInbox`).
/// The stores travel as the text on disk and are merged with their own item types, so no number in them passes
/// through a general JSON reader (64-bit hashes would not survive one).
@MainActor enum CloudSync {
    struct Merged { let data: Data; let added: Int; let replaced: Int }

    /// The stores that travel (tools/learnpack/learnpack.py and the kernel's intake.py list the same six).
    static let files = ["lessons-v1.json", "recipes-v2.json", "routes-v1.json", "fixed-routes-v1.json",
                        "controls-v1.json", "experience-v1.json"]
    static let inbox = "learning-inbox"
    static let atKey = "cloud.sync.at", noteKey = "cloud.sync.note", registryKey = "cloud.registry.version"
    static let sentFramesKey = "cloud.sync.frames"
    static let logBytes = 800_000
    static let retryAfter = 3600.0
    #if XIAOLAN
    static let family = "echo"
    #else
    static let family = "pilot"
    #endif

    /// This install's own name: a file beside the stores, so it is new exactly when they are (a reinstall).
    static func installID(support: URL) -> String {
        let file = support.appendingPathComponent("install-id")
        if let kept = try? String(contentsOf: file, encoding: .utf8), !kept.isEmpty { return kept }
        let made = UUID().uuidString
        try? made.write(to: file, atomically: true, encoding: .utf8)
        return made
    }

    /// `theirs` merged into `mine` by each item's key; the one updated last wins; newest first (as learnpack.py).
    /// nil when nothing would change, or when either side is not a list of `T` (what cannot be read is not replaced).
    static func merged<T: Learned>(_ type: T.Type, mine: Data?, theirs: Data) -> Merged? {
        guard let incoming = try? JSONDecoder().decode([T].self, from: theirs) else { return nil }
        var have: [T] = []
        if let mine {
            guard let read = try? JSONDecoder().decode([T].self, from: mine) else { return nil }
            have = read
        }
        var place: [String: Int] = [:]
        for (i, item) in have.enumerated() { place[item.learnedKey] = i }
        var added = 0, replaced = 0
        for item in incoming {
            if let i = place[item.learnedKey] {
                if item.updated > have[i].updated {
                    have[i] = item
                    replaced += 1
                }
            } else {
                place[item.learnedKey] = have.count
                have.append(item)
                added += 1
            }
        }
        guard added + replaced > 0 else { return nil }
        have.sort { $0.updated > $1.updated }
        guard let data = try? JSONEncoder().encode(have) else { return nil }
        return Merged(data: data, added: added, replaced: replaced)
    }

    /// One store file's merge, with that store's own item type.
    static func merge(file: String, mine: Data?, theirs: Data) -> Merged? {
        switch file {
        case "lessons-v1.json":
            // LessonBook does not read a file over its limit: a merge that would pass it is not made.
            guard let m = merged(LessonBook.Lesson.self, mine: mine, theirs: theirs), m.data.count <= LessonBook.readLimit else { return nil }
            return m
        case "recipes-v2.json": return merged(RouteBook.Recipe.self, mine: mine, theirs: theirs)
        case "routes-v1.json": return merged(RouteBook.Route.self, mine: mine, theirs: theirs)
        case "fixed-routes-v1.json": return merged(RouteBook.Fixed.self, mine: mine, theirs: theirs)
        case "controls-v1.json": return merged(ControlBook.Control.self, mine: mine, theirs: theirs)
        case "experience-v1.json": return merged(ExperienceStore.Entry.self, mine: mine, theirs: theirs)
        default: return nil
        }
    }

    /// At launch, before the stores are read: what waits in the inbox goes into the store files. The file a merge
    /// replaces is kept in the inbox's `before-merge` folder; a pack that is not this store's kind is set aside as
    /// `.rejected` and the store is left as it is. Returns what was merged, by file.
    @discardableResult static func applyInbox(support: URL, log: (String) -> Void = { DebugLog.write($0) }) -> [String: Merged] {
        let fm = FileManager.default
        let box = support.appendingPathComponent(inbox, isDirectory: true)
        guard fm.fileExists(atPath: box.path) else { return [:] }
        var done: [String: Merged] = [:]
        for file in files {
            let waiting = box.appendingPathComponent(file)
            guard let theirs = try? Data(contentsOf: waiting) else { continue }
            let store = support.appendingPathComponent(file)
            let mine = try? Data(contentsOf: store)
            if let m = merge(file: file, mine: mine, theirs: theirs) {
                if let mine {
                    let keep = box.appendingPathComponent("before-merge", isDirectory: true)
                    try? fm.createDirectory(at: keep, withIntermediateDirectories: true)
                    try? mine.write(to: keep.appendingPathComponent(file), options: .atomic)
                }
                do {
                    try m.data.write(to: store, options: .atomic)
                    done[file] = m
                    log("sync: \(file) took \(m.added) new and \(m.replaced) newer from the kernel's pack")
                } catch {
                    log("sync: \(file) could not be written: \(error.localizedDescription)")
                }
                try? fm.removeItem(at: waiting)
            } else if merge(file: file, mine: nil, theirs: theirs) == nil {
                // not a list of this store's items (a pack from a build whose stores differ)
                let aside = box.appendingPathComponent(file + ".rejected")
                try? fm.removeItem(at: aside)
                try? fm.moveItem(at: waiting, to: aside)
                log("sync: the kernel's pack for \(file) is not this store's kind; set aside, the store is untouched")
            } else if let mine, merge(file: file, mine: nil, theirs: mine) == nil {
                // the store here cannot be read: it is not replaced, and the pack waits for a launch when it can be
                log("sync: \(file) here cannot be read; the kernel's pack keeps waiting")
            } else {
                try? fm.removeItem(at: waiting)  // nothing in the pack is new or newer here
            }
        }
        return done
    }

    /// What goes up: each store as the text on disk ("[]" for one that does not exist yet; one that cannot be read
    /// as text is left out, and the kernel keeps what it has of it).
    static func learningBody(support: URL, build: String) -> [String: Any] {
        var raw: [String: String] = [:]
        for file in files {
            let url = support.appendingPathComponent(file)
            if !FileManager.default.fileExists(atPath: url.path) {
                raw[file] = "[]"
            } else if let text = try? String(contentsOf: url, encoding: .utf8) {
                raw[file] = text
            }
        }
        return ["family": family, "install": installID(support: support), "app_build": build, "stores_raw": raw]
    }

    /// The pack's stores written into the inbox as they came; true when every one was written.
    static func stage(_ stores: [String: String], support: URL) -> Bool {
        let box = support.appendingPathComponent(inbox, isDirectory: true)
        do { try FileManager.default.createDirectory(at: box, withIntermediateDirectories: true) } catch { return false }
        var ok = true
        for (file, text) in stores where files.contains(file) {
            do { try Data(text.utf8).write(to: box.appendingPathComponent(file), options: .atomic) } catch { ok = false }
        }
        return ok
    }

    /// The end of the log, at most `limit` bytes.
    static func logTail(_ url: URL, limit: Int = logBytes) -> String? {
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        return String(decoding: data.suffix(limit), as: UTF8.self)
    }

    /// The pictures of what failed that have not gone yet, newest first, at most `limit`.
    static func framesToSend(folder: URL, sent: Set<String>, limit: Int) -> [URL] {
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { $0.hasSuffix(".jpg") && !sent.contains($0) }
            .sorted(by: >)
        return names.prefix(max(0, limit)).map { folder.appendingPathComponent($0) }
    }
}

/// The daily round, driven by the heartbeat's answer (CloudBridge.afterBeat). One round at a time, never in the
/// heartbeat's way: it runs beside it.
@MainActor final class CloudSyncRunner {
    var send: (String, String, [String: Any]?) async throws -> (Int, Data) = { _, _, _ in throw URLError(.badURL) }
    var device: () -> String = { "" }
    var mask: (Data) async -> Data = { $0 }
    var now: () -> Double = { Date().timeIntervalSince1970 }
    var log: (String) -> Void = { DebugLog.write($0) }
    let support: URL
    let documents: URL
    let frames: URL
    let logFile: URL
    let build: String
    let defaults: UserDefaults
    private var busy = false
    private var triedAt = 0.0

    init(support: URL, documents: URL, frames: URL, logFile: URL, build: String, defaults: UserDefaults = .standard) {
        self.support = support
        self.documents = documents
        self.frames = frames
        self.logFile = logFile
        self.build = build
        self.defaults = defaults
    }

    private func path(_ rest: String) -> String { "/api/v1/devices/\(CloudBridge.escaped(device()))\(rest)" }
    private func json(_ data: Data) -> [String: Any] { (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:] }
    private func ok(_ code: Int) -> Bool { (200..<300).contains(code) }

    /// What the heartbeat's answer asks for, done if it is time. Returns at once; the round runs on its own.
    func heard(_ reply: [String: Any]) {
        // 247 (owner 12-11): keep the server's blacklist (never_reply) fresh on every heartbeat even while a sync runs
        if let blocked = reply["never_reply"] as? [String] {
            defaults.set(blocked, forKey: WatchSettings.neverReplyKey)
        }
        // 249 (owner 12-11): sync chime_in_groups & chime_in_enabled so unrelated groups never auto-open spam links/media
        if let groups = reply["chime_in_groups"] as? [String] {
            defaults.set(groups, forKey: WatchSettings.chimeInGroupsKey)
        }
        if let enabled = reply["chime_in_enabled"] as? Bool {
            defaults.set(enabled, forKey: WatchSettings.chimeInEnabledKey)
        }
        // 252 (owner 12-11): study_groups whitelist (只看学习群: never chimes in, but auto-opens images/links/files to learn)
        if let study = reply["study_groups"] as? [String] {
            defaults.set(study, forKey: WatchSettings.studyGroupsKey)
        }
        // 266: the desktop reads WeChat, or 小藍 does. How far the desktop has read is asked as 小藍 takes over, and while
        // the desktop reads only when a mark waits for it (coveredWanted), 15 s apart
        let over = WatchSettings.takeReadElsewhere((reply["wechat_read_elsewhere_s"] as? NSNumber)?.doubleValue, at: now(), in: defaults)
        if over { log("sync: the desktop no longer reads WeChat; 小藍 takes over") }
        if over || (coveredWanted && WatchSettings.readElsewhere(at: now(), in: defaults) && now() - coveredAt >= 15) {
            coveredWanted = false
            coveredAt = now()
            Task { [weak self] in await self?.takeCovered(over: over) }
        }
        guard !busy, !device().isEmpty else { return }
        let version = reply["registry_version"] as? String
        let newList = version != nil && version != defaults.string(forKey: CloudSync.registryKey)
        let collect = reply["collect"] as? [String: Any] ?? [:]
        let every = ((collect["every_h"] as? NSNumber)?.doubleValue ?? 24) * 3600
        let asked = ["learning", "logs", "frames"].contains { collect[$0] as? Bool == true }
        let due = asked && now() - defaults.double(forKey: CloudSync.atKey) >= every && now() - triedAt >= CloudSync.retryAfter
        guard newList || due else { return }
        busy = true
        Task { [weak self] in
            guard let self else { return }
            if newList, let version { await self.takeList(version) }
            if due { await self.round(collect) }
            self.busy = false
        }
    }

    /// 266: what the server has from the desktop ({"items": [{"chat_name": …, "lines": […], "at": …}]}).
    var coveredWanted = false
    private var coveredAt = 0.0
    func takeCovered(over: Bool) async {
        guard let (code, data) = try? await send("GET", "/api/v1/chats/covered", nil), ok(code),
              let items = json(data)["items"] as? [[String: Any]] else {
            if over { defaults.removeObject(forKey: WatchSettings.coveredKey) }  // not known: every marked chat is read
            log("sync: how far the desktop has read is not known")
            return
        }
        WatchSettings.keepCovered(items, at: now(), in: defaults)
        if over { log("sync: the desktop had read \(items.count) chats; read on from there") }
    }

    /// The command list everyone reads, kept in Documents (Files › the app), and which version this device has.
    func takeList(_ version: String) async {
        guard let (code, data) = try? await send("GET", "/api/v1/kernel/registry", nil), ok(code), !json(data).isEmpty else { return }
        try? data.write(to: documents.appendingPathComponent("command-registry.json"), options: .atomic)
        defaults.set(version, forKey: CloudSync.registryKey)
        log("sync: command list \(version)")
    }

    /// One round: the stores up (and the pack down), the log, the pictures of what failed.
    func round(_ collect: [String: Any]) async {
        triedAt = now()
        var said: [String] = []
        if collect["learning"] as? Bool == true {
            let install = CloudSync.installID(support: support)
            guard let (code, data) = try? await send("POST", path("/learning"), CloudSync.learningBody(support: support, build: build)), ok(code) else {
                log("sync: the stores did not go up; tried again in an hour")
                return
            }
            let reply = json(data)
            said.append("学习 \((reply["kept"] as? [String: Any])?.count ?? 0) 份")
            if (reply["offer"] as? NSNumber)?.intValue ?? 0 > 0,
               let (code, data) = try? await send("GET", path("/learning/pack?install=\(install)"), nil), ok(code) {
                let pack = json(data)
                let count = (pack["count"] as? NSNumber)?.intValue ?? 0
                if let stores = pack["stores_raw"] as? [String: String], let revision = pack["revision"] as? String,
                   !stores.isEmpty, CloudSync.stage(stores, support: support) {
                    _ = try? await send("POST", path("/learning/ack"), ["install": install, "revision": revision])
                    said.append("收到 \(count) 条别处学到的（下次打开生效）")
                    log("sync: a pack of \(count) items waits in the inbox for the next launch")
                }
            }
        }
        if collect["logs"] as? Bool == true, let tail = CloudSync.logTail(logFile),
           let (code, _) = try? await send("POST", path("/logs"), ["log": tail]), ok(code) {
            said.append("日志")
        }
        if collect["frames"] as? Bool == true {
            var sent = defaults.stringArray(forKey: CloudSync.sentFramesKey) ?? []
            let limit = (collect["frames_per_day"] as? NSNumber)?.intValue ?? 10
            var went = 0
            for url in CloudSync.framesToSend(folder: frames, sent: Set(sent), limit: limit) {
                guard let jpeg = try? Data(contentsOf: url) else { continue }
                let masked = await mask(jpeg)
                let body: [String: Any] = ["name": url.lastPathComponent, "jpeg_base64": masked.base64EncodedString()]
                guard let (code, _) = try? await send("POST", path("/frames"), body), ok(code) else { break }
                sent.append(url.lastPathComponent)
                went += 1
            }
            if went > 0 {
                defaults.set(Array(sent.suffix(600)), forKey: CloudSync.sentFramesKey)
                said.append("失败画面 \(went) 张")
            }
        }
        defaults.set(now(), forKey: CloudSync.atKey)
        let stamp = DateFormatter()
        stamp.dateFormat = "MM-dd HH:mm"
        defaults.set("\(stamp.string(from: Date(timeIntervalSince1970: now())))　\(said.joined(separator: "、"))", forKey: CloudSync.noteKey)
        log("sync: round done: \(said.joined(separator: ", "))")
    }
}
