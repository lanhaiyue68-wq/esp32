import Foundation
import Network

/// Lan Agent's side of its keyboard (KeyboardLink): a listener on 127.0.0.1 that hands the keyboard text to type and
/// waits for it to confirm. Works while the app runs in the background (background audio keeps it alive during a
/// watch or a test). Phase A of the new design (specs/004): replaces the paste hop once the device test passes.
@MainActor final class KeyboardBridge: ObservableObject {
    @Published private(set) var listening = false
    @Published private(set) var lastSeen: Date?          // the keyboard's last request
    @Published private(set) var fullAccess: Bool?
    private var listener: NWListener?
    private var pending: [KeyboardLink.Job] = []
    private var waiting: [String: CheckedContinuation<Bool, Never>] = [:]
    private var timedOut: Set<String> = []  // 188: jobs ended by the wait, not by the keyboard's answer
    /// 213: which keyboard a job goes to (KeyboardLink.Turns), when each job was queued, who took it (and whether it
    /// was text with its return), and the jobs another keyboard than the one shown was refused (said once each).
    private var turns = KeyboardLink.Turns()
    private var queuedAt: [String: Date] = [:]
    private var takenBy: [String: (who: String?, sends: Bool)] = [:]
    private var refused: Set<String> = []
    /// 238 (KeyboardLink.Job.strict): the jobs a keyboard said went nowhere, and whether the last job typed was one.
    private var blankJobs: Set<String> = []
    private(set) var lastBlank = false
    private let port: UInt16

    /// `port`: the keyboard's (KeyboardLink.port); tests use their own, since the app they run in listens there.
    init(port: UInt16 = KeyboardLink.port) { self.port = port }

    /// Lan Agent's keyboard is on screen now: while shown it asks every 0.35 s.
    func onScreen(at time: Date = Date()) -> Bool {
        lastSeen.map { time.timeIntervalSince($0) < 0.9 } ?? false
    }

    func start() {
        guard listener == nil else { return }
        do {
            let params = NWParameters.tcp
            params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!)
            params.allowLocalEndpointReuse = true
            let l = try NWListener(using: params)
            l.newConnectionHandler = { [weak self] connection in
                MainActor.assumeIsolated { self?.serve(connection) }
            }
            l.stateUpdateHandler = { [weak self] state in
                MainActor.assumeIsolated {
                    switch state {
                    case .ready:
                        self?.listening = true
                        DebugLog.write("keyboard bridge: listening on 127.0.0.1:\(self?.port ?? 0)")
                    case .failed(let error):
                        self?.listening = false
                        self?.listener = nil
                        DebugLog.write("keyboard bridge: failed: \(error)")
                    default: break
                    }
                }
            }
            l.start(queue: .main)
            listener = l
        } catch {
            DebugLog.write("keyboard bridge: could not listen: \(error.localizedDescription)")
        }
    }

    /// Has the keyboard type `text` (and Return when `enter`) into the field in front; true once it says it did.
    /// The keyboard must be on screen: it asks every 0.35 s while shown.
    /// 185: `dismiss`, the keyboard puts itself down after a sent return (B10); no text, no return and `dismiss` only
    /// puts it down. With text and `enter`, true means the field emptied after the return (sent), not just typed.
    /// 238: `strict`, the text must show in the keyboard's field before its return goes (小藍's sends); a keyboard whose
    /// field showed nothing types no return and `lastBlank` says so: nothing went anywhere, and it may be typed again.
    func type(_ text: String, enter: Bool, within seconds: Double, dismiss: Bool = false, clear: Bool = false,
              strict: Bool = false, mentionCount: Int? = nil) async -> Bool {
        // 218: the keyboard's typing, its return and its going down are Echo's own doing, as the pointer's are (a
        // keyboard that goes down after a long reply is no hand's: AppModel.paneNoteHand); counted till it is done
        CommandChannel.lastActedAt = Date().timeIntervalSince1970
        defer { CommandChannel.lastActedAt = Date().timeIntervalSince1970 }
        start()
        let job = KeyboardLink.Job(id: UUID().uuidString.prefix(8).lowercased(), text: text, enter: enter,
                                   dismiss: dismiss ? true : nil, clear: clear ? true : nil,
                                   strict: strict && enter && !text.isEmpty ? true : nil, mentionCount: mentionCount)
        lastBlank = false
        pending.append(job)
        queuedAt[job.id] = Date()
        DebugLog.write("keyboard bridge: queued \(text.count) character(s)\(enter ? " + return" : "")\(dismiss ? " + down" : "")")
        let ok = await withCheckedContinuation { continuation in
            waiting[job.id] = continuation
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9))
                if self?.waiting[job.id] != nil { self?.timedOut.insert(job.id) }
                self?.finish(job.id, ok: false)
            }
        }
        // 188 (B41): 187 said "not picked up within 5 s" 1.4 s after queueing, when the keyboard had answered "not sent"
        let late = timedOut.remove(job.id) != nil
        lastBlank = blankJobs.remove(job.id) != nil && !ok
        if lastBlank {
            DebugLog.write("keyboard bridge: the keyboard says the text went nowhere (its field showed no words after it; no return pressed)")
            return false
        }
        DebugLog.write("keyboard bridge: \(ok ? "typed by the keyboard" : late ? "not picked up within \(Int(seconds)) s" : "the keyboard says not done (\(enter ? "the field still held the text after the return, or held other words" : "not typed"))")")
        return ok
    }

    private func finish(_ id: String, ok: Bool) {
        pending.removeAll { $0.id == id }
        queuedAt[id] = nil
        takenBy[id] = nil
        refused.remove(id)
        waiting.removeValue(forKey: id)?.resume(returning: ok)
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, _, _ in
            MainActor.assumeIsolated {
                guard let self, let data, let line = String(data: data, encoding: .utf8),
                      let request = KeyboardLink.request(line) else { return connection.cancel() }
                self.lastSeen = Date()
                let who = KeyboardLink.who(line)  // 213
                let reply: String
                switch request {
                case .hello(let full):
                    if self.fullAccess != full { DebugLog.write("keyboard bridge: keyboard on screen, full access \(full)") }
                    self.fullAccess = full
                    self.turns.hello(who)
                    reply = "OK\n"
                case .next:
                    self.fullAccess = true  // it reached us, so the connection is allowed
                    // Handed out once: a lost DONE must never make the keyboard type (and send) the text twice.
                    // 213: to the keyboard last shown; another one asking is told there is nothing, until the job has
                    // waited for the one shown (KeyboardLink.Turns)
                    var job: KeyboardLink.Job?
                    if let first = self.pending.first {
                        let waited = Date().timeIntervalSince(self.queuedAt[first.id] ?? .distantPast)
                        if self.turns.mayTake(who, waited: waited) {
                            job = self.pending.removeFirst()
                            self.takenBy[first.id] = (who: who, sends: first.enter && !first.text.isEmpty)
                            if let who, let shown = self.turns.shown, who != shown {
                                DebugLog.write("keyboard bridge: the job went to a keyboard that is not the one last shown (that one did not ask for it in \(KeyboardLink.Turns.wait) s)")
                            }
                        } else if self.refused.insert(first.id).inserted {
                            DebugLog.write("keyboard bridge: another keyboard than the one shown asked for work; the job is kept for the one shown")
                        }
                    }
                    reply = KeyboardLink.line(job)
                case .done(let id, let ok):
                    if KeyboardLink.blank(line), self.waiting[id] != nil {  // 238: that keyboard is on no live field
                        self.blankJobs.insert(id)
                        self.turns.wentNowhere(self.takenBy[id]?.who)
                    }
                    if let taken = self.takenBy[id] { self.turns.done(by: taken.who, sent: ok && taken.sends) }  // 213
                    self.finish(id, ok: ok)
                    reply = "OK\n"
                }
                connection.send(content: Data(reply.utf8), completion: .contentProcessed { _ in connection.cancel() })
            }
        }
    }
}
