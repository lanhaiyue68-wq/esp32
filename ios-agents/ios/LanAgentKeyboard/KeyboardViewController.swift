import Network
import UIKit

/// Lan Agent's keyboard (phase A test version). While it is on screen it asks Lan Agent, over 127.0.0.1, for text to
/// type and puts it straight into the focused field: no app switch and no pasteboard (iOS lets only the app in front
/// fill the pasteboard, and that switch failed whenever other apps were used in between, logs 11-06 to 11-08).
/// Needs "Allow Full Access" for the local connection. A few manual keys stay for the user.
final class KeyboardViewController: UIInputViewController {
    /// 180 (Echo 178, 11-25: 小藍's keyboard said "Pilot"): the keyboard's own name, 小藍 or Pilot, from its bundle.
    static let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Pilot"
    private let status = UILabel()
    private var timer: Timer?
    private var busy = false
    /// 213: this keyboard's own name, said with every HELLO and NEXT: Lan Agent gives a job to the keyboard last shown,
    /// not to another one of 小藍's still asking from behind (KeyboardLink.Turns).
    private let who = String(UUID().uuidString.prefix(8)).lowercased()
    private var lastHello = Date.distantPast
    /// 213: a job is being typed: the field's changes are this keyboard's own doing, and say nothing about being shown.
    private var inHand = false
    private let queue = DispatchQueue(label: "lan-agent-keyboard")
    private lazy var returnButton = key("換行", #selector(returnKey))

    /// The key says what Return does in this field: a key that read 換行 in a chat, where it sends, had the agent looking
    /// for a send button all over the screen (over USB 11-09).
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        let title: String
        switch textDocumentProxy.returnKeyType {
        case .send: title = "發送"
        case .search, .google, .yahoo: title = "搜尋"
        case .go, .route, .join: title = "前往"
        case .done: title = "完成"
        case .next, .continue: title = "下一步"
        default: title = "換行"
        }
        returnButton.setTitle(title, for: .normal)
        sayShown()
    }

    /// 213: the caret moved or the field's words changed under this keyboard by another hand (a click into the field,
    /// the board's keys): this is the keyboard in use.
    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        sayShown()
    }

    /// 213: HELLO again, between the view's coming and going, not while a job is typed, at most every 0.3 s.
    private func sayShown() {
        guard timer != nil, hasFullAccess, !inHand, Date().timeIntervalSince(lastHello) > 0.3 else { return }
        lastHello = Date()
        exchange(KeyboardLink.line(.hello(fullAccess: true), who: who)) { _ in }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let height = view.heightAnchor.constraint(equalToConstant: 216)
        height.priority = UILayoutPriority(999)
        height.isActive = true

        status.text = "\(Self.name) 輸入法"
        status.font = .systemFont(ofSize: 15, weight: .medium)
        status.textAlignment = .center
        status.numberOfLines = 3

        let globe = key("🌐 下一個", nil)  // tap: next keyboard; hold: the list (Apple's handler)
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        let row = UIStackView(arrangedSubviews: [globe, key("空格", #selector(space)), key("⌫", #selector(backspace)), returnButton])
        row.distribution = .fillEqually
        row.spacing = 6

        let stack = UIStackView(arrangedSubviews: [status, row])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            row.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard hasFullAccess else {
            status.text = "請到 設定 › 一般 › 鍵盤 › 鍵盤 › \(Self.name)\n打開「允許完整取用」"
            return
        }
        status.text = "\(Self.name) 輸入法：等待要打的字…"
        textDidChange(nil)
        lastHello = Date()
        exchange(KeyboardLink.line(.hello(fullAccess: true), who: who)) { _ in }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self] _ in self?.poll() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }

    private func poll() {
        guard !busy else { return }
        busy = true
        exchange(KeyboardLink.line(.next, who: who)) { [weak self] reply in
            guard let self else { return }
            self.inHand = false  // 213: the job before is over (its answer went before this ask)
            // D84, y5 on 138: one unanswered ask (iOS held Lan Agent for a few seconds) left "連不上" up for good, and
            // Codex read it and gave the item up. The line says so only while asks go unanswered.
            guard let reply, let job = KeyboardLink.job(reply) else {
                if reply == nil {
                    self.status.text = "暫時連不上 \(Self.name)（沒打開請先打開）"
                } else if self.status.text?.hasPrefix("暫時連不上") == true {
                    self.status.text = "\(Self.name) 輸入法：等待要打的字…"
                }
                self.busy = false
                return
            }
            self.inHand = true  // 213
            // 185 (B10): a job to put the keyboard down (no text): done, then down.
            if job.dismiss == true && job.text.isEmpty && !job.enter {
                self.exchange(KeyboardLink.line(.done(id: job.id, ok: true))) { _ in
                    self.busy = false
                    self.dismissKeyboard()
                }
                return
            }
            if let count = job.mentionCount {
                guard job.enter, job.clear != true, KeyboardLink.hasPickedMentions(count,
                        before: self.textDocumentProxy.documentContextBeforeInput,
                        after: self.textDocumentProxy.documentContextAfterInput) else {
                    self.status.text = "\(Self.name)：未能核對已選的群成員，沒有發送"
                    self.exchange(KeyboardLink.doneBlank(job.id)) { _ in self.busy = false }
                    return
                }
            }
            // A return alone (the iPhone watch's own return, a search's return): as before, at once.
            // 234 (R11 19:37:27): clear the stale "已填入：..." label once Return sends so vision done-check never
            // mistakes the keyboard's old status bar for an unsent draft.
            if job.text.isEmpty && job.enter {
                self.textDocumentProxy.insertText("\n")
                self.status.text = "\(Self.name) 輸入法：已送出"
                self.exchange(KeyboardLink.line(.done(id: job.id, ok: true))) { _ in self.busy = false }
                return
            }
            if job.clear == true { self.clearField() }  // 232
            self.textDocumentProxy.insertText(job.text)
            self.status.text = "\(Self.name) 已填入：\(job.text.prefix(20))"
            guard job.enter else {
                self.exchange(KeyboardLink.line(.done(id: job.id, ok: true))) { _ in self.busy = false }
                return
            }
            // 185 (Echo 184, 11-26: the return right after the text sent nothing in WeChat, three times in three, and
            // Lan Agent said sent; with iOS's 语音控制 on, words spoken nearby went into the field after the text): the
            // return a moment later, and only when the field holds exactly this text (what the field shows around the
            // cursor; a field that shows nothing is sent as before). Otherwise nothing is sent and Lan Agent is told.
            // 185 (Echo 184, 11-26 18:19: the return went into WeChat's field as a new line, the cursor on a second
            // line): after the return the field is looked at again; still holding the text, it was not sent: the new
            // line is taken back and Lan Agent told.
            DispatchQueue.main.asyncAfter(deadline: .now() + KeyboardLink.returnDelay) {
                // 238 (KeyboardLink.Job.strict): the text shows nowhere in this keyboard's field (a keyboard not on
                // the field in front, or its field not clicked): no return, and Lan Agent is told nothing was typed
                // (and the field says it has no text at all: iOS may hand no words around the caret at a sentence's
                // end, in a field that does hold them — such a field is as before)
                if job.strict == true, !self.textDocumentProxy.hasText,
                   KeyboardLink.fieldBlank(before: self.textDocumentProxy.documentContextBeforeInput,
                                           after: self.textDocumentProxy.documentContextAfterInput) {
                    self.status.text = "\(Self.name)：字沒有進輸入框（請點一下輸入框）"
                    self.exchange(KeyboardLink.doneBlank(job.id)) { _ in self.busy = false }
                    return
                }
                let field = KeyboardLink.fieldMatches(job.text, before: self.textDocumentProxy.documentContextBeforeInput,
                                              after: self.textDocumentProxy.documentContextAfterInput)
                guard field else {
                    self.status.text = "\(Self.name)：輸入框裡還有別的字，沒有發送"
                    self.exchange(KeyboardLink.line(.done(id: job.id, ok: false))) { _ in self.busy = false }
                    return
                }
                self.textDocumentProxy.insertText("\n")
                // 188 (B41, Echo 187, 11-27: WeCom empties its field a moment after the return; 0.35 s after it the
                // text was still there, "not sent", though the reply had gone out): looked at again every 0.15 s, for
                // 1.5 s, before it counts as not sent.
                let began = Date()
                func check() {
                    let before = self.textDocumentProxy.documentContextBeforeInput
                    let sent = !KeyboardLink.stillHolds(job.text, before: before)
                    if !sent && Date().timeIntervalSince(began) < KeyboardLink.sentCheckWindow {
                        DispatchQueue.main.asyncAfter(deadline: .now() + KeyboardLink.sentCheckEvery) { check() }
                        return
                    }
                    if !sent {
                        if before?.hasSuffix("\n") == true { self.textDocumentProxy.deleteBackward() }
                        self.status.text = "\(Self.name)：發送鍵沒有送出（變成換行）"
                    } else {
                        self.status.text = "\(Self.name) 輸入法：已發送"
                    }
                    self.exchange(KeyboardLink.line(.done(id: job.id, ok: sent))) { _ in
                        self.busy = false
                        if sent && job.dismiss == true { self.dismissKeyboard() }
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + KeyboardLink.sentCheckDelay) { check() }
            }
        }
    }

    /// One request line to Lan Agent and its one reply line (nil when it cannot be reached), on the main thread.
    private func exchange(_ line: String, reply: @escaping (String?) -> Void) {
        let connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: KeyboardLink.port)!, using: .tcp)
        var finished = false
        func finish(_ text: String?) {
            guard !finished else { return }
            finished = true
            connection.cancel()
            DispatchQueue.main.async { reply(text) }
        }
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                connection.send(content: Data(line.utf8), completion: .contentProcessed { error in
                    if error != nil { return finish(nil) }
                    connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, _ in
                        finish(data.flatMap { String(data: $0, encoding: .utf8) })
                    }
                })
            case .failed, .waiting: finish(nil)
            default: break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 1.5) { finish(nil) }
    }

    private func key(_ title: String, _ action: Selector?) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 16)
        b.backgroundColor = UIColor.secondarySystemBackground
        b.layer.cornerRadius = 6
        if let action { b.addTarget(self, action: action, for: .touchUpInside) }
        return b
    }

    @objc private func space() { textDocumentProxy.insertText(" ") }
    @objc private func backspace() { textDocumentProxy.deleteBackward() }

    /// 232: a search box's old words taken out before the new ones go in (KeyboardLink.clearing).
    private func clearField() {
        guard let c = KeyboardLink.clearing(before: textDocumentProxy.documentContextBeforeInput,
                                            after: textDocumentProxy.documentContextAfterInput,
                                            selected: textDocumentProxy.selectedText) else { return }
        if c.selection { textDocumentProxy.deleteBackward() }  // 233: selected words first
        if c.right > 0 { textDocumentProxy.adjustTextPosition(byCharacterOffset: c.right) }
        for _ in 0..<c.delete { textDocumentProxy.deleteBackward() }
    }
    @objc private func returnKey() { textDocumentProxy.insertText("\n") }
}
