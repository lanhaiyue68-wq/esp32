import CoreGraphics
import Foundation

/// 231 (user 12-05, after the hell round: 「學習了過後要走固定路綫」): a fixed route is a finished run's whole way —
/// opening the app, the taps, the typing and the send — followed on the next task of the same shape step by step,
/// without asking the model. Routes (RouteBook) stopped at the first typing, never began with opening an app and replayed
/// only from the screen they were learned on; recipes were advice the model read at every step: in round 8 not one of 8
/// runs took a learned step without the model. A task's shape is its wording with the chats and names it quotes taken
/// out (「测试群」 → 「⟦1⟧」) and the words to send too (原文照发：… → ⟦T⟧), so the way a reply went into 测试群 is the
/// way the next one goes into 主人. Each step is checked on the screen it meets (AgentLoop.followStep): its label must
/// be there — a chat the goal names exactly — else its screen must look as it did; the words are typed and sent only in
/// the chat the goal names; the first step that does not fit hands the run to the model, and the run's whole way is
/// learned again when it finishes. A route ends at the run's first note: what a run reads and tells is the model's.
extension RouteBook {
    struct FixedStep: Codable, Equatable {
        var action: String          // open, tap, swipe, back, home, type, key
        var values: [Int] = []      // tap x, y / swipe x1, y1, x2, y2, 0-1000
        var scene: [UInt8] = []     // the screen it was taken on (taps, swipes, back, home)
        var anchor: String?         // the label under a tap; a name the goal quotes as ⟦1⟧
        var offsetX: Int?, offsetY: Int?
        var text: String?           // open: the app; type: what was typed (⟦n⟧, ⟦T⟧ in it); key: the combo
    }

    struct Fixed: Codable, Equatable {
        var id: String
        var shape: String
        var task: String
        var aspect: Double
        var steps: [FixedStep]
        var successes: Int
        var misses: Int
        var updated: Date
    }

    static let fixedMaxSteps = 30
    static let wordsSlot = "⟦T⟧"
    nonisolated static func slot(_ n: Int) -> String { "⟦\(n)⟧" }

    /// A task's shape and what fills it: the words to send (原文照发：…) and each name in 「」 or “”, in order, once each.
    static func shape(_ task: String) -> (shape: String, slots: [String], words: String?) {
        let words = AgentLoop.verbatimText(task)
        let rest = words.map { task.replacingOccurrences(of: $0, with: wordsSlot) } ?? task
        guard let re = try? NSRegularExpression(pattern: #"[「“]([^「」“”]{1,40})[」”]"#) else { return (rest, [], words) }
        let out = NSMutableString(string: rest)
        let found = re.matches(in: rest, range: NSRange(location: 0, length: out.length))
        var names: [String] = []
        for m in found {
            let name = out.substring(with: m.range(at: 1))
            if !names.contains(name) { names.append(name) }
        }
        for m in found.reversed() {
            let name = out.substring(with: m.range(at: 1))
            out.replaceCharacters(in: m.range(at: 1), with: slot((names.firstIndex(of: name) ?? 0) + 1))
        }
        return (out as String, names, words)
    }

    /// A learned text with this task's names and words put in; nil when one of them is missing.
    nonisolated static func fill(_ template: String, slots: [String], words: String?) -> String? {
        var s = template
        for (k, name) in slots.enumerated() { s = s.replacingOccurrences(of: slot(k + 1), with: name) }
        if s.contains(wordsSlot) {
            guard let words else { return nil }
            s = s.replacingOccurrences(of: wordsSlot, with: words)
        }
        return s.contains("⟦") ? nil : s
    }

    /// What was typed, as the next task of the shape types it: the words to send, a quoted name, or text the task's own
    /// wording holds (the same in every task of the shape). Anything else (a search the model made up, words typed not
    /// quite as given) is no step to repeat: nil.
    nonisolated static func template(_ typed: String, slots: [String], words: String?, shape: String) -> String? {
        func bare(_ s: String) -> String { s.filter { !$0.isWhitespace } }
        guard !bare(typed).isEmpty else { return nil }
        if let words, bare(typed) == bare(words) { return wordsSlot }
        if let k = slots.firstIndex(where: { bare($0) == bare(typed) }) { return slot(k + 1) }
        return shape.contains(typed) ? typed : nil
    }

    /// A chat's or a label's name without its member count or spaces: 「测试群(5)」 is 测试群.
    nonisolated static func nameKey(_ s: String) -> String {
        s.replacingOccurrences(of: #"[（(][^)）]*(?:[)）]|$)"#, with: "", options: .regularExpression)
            .lowercased().filter { !$0.isWhitespace }
    }

    /// The fixed route of a finished run, up to its first note; nil when the run went round in circles or did nothing
    /// to repeat. `label`: the text label under a point of a frame (on-device text recognition).
    nonisolated static func fixedRoute(steps: [JObject], shots: [Int: Data], shape: String, slots: [String], words: String?,
                                       label: (Data, CGPoint) -> (text: String, centre: CGPoint)?) -> [FixedStep]? {
        guard steps.last?["action"]?.str == "done",
              !steps.contains(where: { stuckMarks.contains($0["action"]?.str ?? "") }) else { return nil }
        // 235 (R234 13:20 reply-86087da0: tapped Dock iMessage, searched 测试群, answered 找不到「测试群」, and learned
        // that broken run as a fixed route): never learn a route whose final answer reports not-found or failure.
        let answer = AppNames.hans(steps.last?["answer"]?.str ?? "")
        if ["找不到", "没有找到", "没找到", "搜索不到", "未能", "无法", "失败"].contains(where: { answer.contains($0) }) {
            return nil
        }
        let detours = detourSteps(steps, shots: shots)
        let unsafe = unsafeLabels.filter { !["发送", "send"].contains($0) }
        var out: [FixedStep] = []
        walk: for (i, s) in steps.enumerated() where !detours.contains(i) {
            let name = s["action"]?.str ?? ""
            if ["note", "path", "circle", "compose", "send missed"].contains(name) { break }
            guard ["open", "tap", "swipe", "back", "home", "type", "key"].contains(name), s["performed"] != .bool(false) else { continue }
            if ["tap", "swipe", "back"].contains(name), s["changed"] == .bool(false) { continue }
            var step = FixedStep(action: name)
            switch name {
            case "open":
                guard let app = s["app"]?.str, !app.isEmpty else { break walk }
                step.text = app
            case "type":
                guard let typed = s["text"]?.str, let t = template(typed, slots: slots, words: words, shape: shape) else { break walk }
                step.text = t
            case "key":
                guard let combo = s["combo"]?.str, !combo.isEmpty else { break walk }
                step.text = combo
            case "home":
                break
            default:
                guard let shot = shots[i], let scene = Vision.experienceScene(shot) else { break walk }
                step.scene = scene
                let keys = name == "tap" ? ["x", "y"] : name == "swipe" ? ["x1", "y1", "x2", "y2"] : []
                let values = keys.compactMap { s[$0]?.double }.map { Int($0.rounded()) }
                guard values.count == keys.count, values.allSatisfy({ (0...1000).contains($0) }) else { break walk }
                step.values = values
                if name == "tap", let found = label(shot, CGPoint(x: Double(values[0]) / 1000, y: Double(values[1]) / 1000)) {
                    let low = found.text.lowercased()
                    if unsafe.contains(where: { low.contains($0) }) { break walk }  // what cannot be undone or costs money
                    let bare = found.text.filter { !$0.isWhitespace }
                    // a time or a count changes by the next run; one character is a fragment of a message
                    let numeric = bare.allSatisfy { $0.isNumber || ":.-/+".contains($0) }
                    if bare.count >= 2, !numeric {
                        // 233 (Gemini review 12-06): a friend under a remark (主人 shown as OWNER_WECHAT_REMARK) is the goal's chat
                        // too, learned as its slot, not as the remark (231's chatPlaceLine way: AgentLoop.sameChatName)
                        if let k = slots.firstIndex(where: { AgentLoop.sameChatName(found.text, $0) }) {
                            step.anchor = slot(k + 1)
                        } else if !(words.map { bare.count >= 4 && $0.filter { !$0.isWhitespace }.contains(bare) } ?? false) {
                            step.anchor = found.text  // (a piece of the words to send is no label for the next task)
                        }
                        if step.anchor != nil {
                            step.offsetX = values[0] - Int((found.centre.x * 1000).rounded())
                            step.offsetY = values[1] - Int((found.centre.y * 1000).rounded())
                        }
                    }
                }
                // 235 (R234 13:20): never learn an unlabelled Dock tap (y >= 850, e.g. green iMessage icon under WeChat)
                // as the opening step of a WeChat fixed route.
                if out.isEmpty, name == "tap", step.anchor == nil, values[1] >= 850,
                   shape.contains("微信") || shape.lowercased().contains("wechat") {
                    return nil
                }
            }
            out.append(step)
            if out.count >= fixedMaxSteps { break }
        }
        return out.count >= 2 ? out : nil
    }

    /// The fixed route for this task, with what fills it now.
    func fixedRoute(for task: String, aspect: Double) -> (route: Fixed, slots: [String], words: String?)? {
        guard enabled else { return nil }
        let s = Self.shape(task)
        guard let route = fixed.first(where: { $0.shape == s.shape && abs($0.aspect - aspect) <= 0.03 }) else { return nil }
        return (route, s.slots, s.words)
    }

    /// A finished run: keep its whole way as the fixed route of its shape, and credit the route it followed to the end.
    func learnFixed(task: String, steps: [JObject], shots: [Int: Data], aspect: Double, followed: String?, whole: Bool) async {
        guard enabled, steps.last?["action"]?.str == "done" else { return }
        let s = Self.shape(task)
        if let followed, whole, let i = fixed.firstIndex(where: { $0.id == followed }) { fixed[i].successes += 1 }
        let found = await Task.detached(priority: .utility) {
            Self.fixedRoute(steps: steps, shots: shots, shape: s.shape, slots: s.slots, words: s.words, label: CandidatePicker.label)
        }.value
        guard enabled, let found else { save(); return }
        var route = Fixed(id: UUID().uuidString, shape: s.shape, task: String(task.prefix(512)), aspect: aspect, steps: found,
                          successes: 0, misses: 0, updated: clock())
        if let old = fixed.firstIndex(where: { $0.shape == s.shape && abs($0.aspect - aspect) <= 0.03 }) {
            if fixed[old].steps.map(\.action) == found.map(\.action), fixed[old].steps.map(\.anchor) == found.map(\.anchor) {
                route.id = fixed[old].id
                route.successes = fixed[old].successes
            }
            fixed.remove(at: old)
        }
        fixed.insert(route, at: 0)
        prune()
        save()
        DebugLog.write("route: fixed route learned for “\(s.shape.prefix(40))”: \(found.count) steps")
    }

    /// A fixed route left before its end: after repeated misses with no more successes, it is dropped.
    func fixedMissed(_ id: String) {
        guard let i = fixed.firstIndex(where: { $0.id == id }) else { return }
        fixed[i].misses += 1
        if fixed[i].misses >= 3 && fixed[i].misses > fixed[i].successes { fixed.remove(at: i) }
        save()
    }
}
