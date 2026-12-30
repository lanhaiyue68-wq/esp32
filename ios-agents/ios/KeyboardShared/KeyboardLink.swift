import Foundation

/// The line protocol between Lan Agent and its keyboard (LanAgentKeyboard) over 127.0.0.1. No App Group: the app is
/// installed through 全能簽, whose re-signing does not carry one. One short TCP exchange per request:
///   keyboard → app  `HELLO 1` (full access on) · `NEXT` (anything to type?) · `DONE <id> 1` (typed it)
///   app → keyboard  one line of JSON `{"id":…,"text":…,"enter":…}` for NEXT, else `OK` / `NONE`
enum KeyboardLink {
    static let port: UInt16 = 47_820

    /// Text the keyboard should put into the focused field; `enter` adds a return after it (WeChat sends on return).
    struct Job: Codable, Equatable {
        var id: String
        var text: String
        var enter: Bool
        /// 185 (B10, Echo 184, 11-26: on the iPad a tap on WeChat's chat background never put 小藍 down): the keyboard
        /// puts itself down after the job (dismissKeyboard). Absent in older apps' jobs.
        var dismiss: Bool? = nil
        /// 232 (user 12-05, round 10 23:36: WeChat's search box held 「测试群」, a tap put the caret in its middle and
        /// 「主人」 went in there): the field's old words go before the text, when they are a short single line (a
        /// search box's; never a note's). Absent in older apps' jobs.
        var clear: Bool? = nil
        /// 238 (Echo 237 on the iPad, 12-09 03:41Z and 04:14Z, WeChat and WeCom in turn: 「typed … sent (the field
        /// emptied after the return)」 for two messages that showed nowhere — a keyboard whose field gave no words
        /// around its caret after the text went in "held" the text by `fieldMatches`, pressed its return, saw nothing
        /// left and said sent; by `Turns.done` it was then the keyboard on a live field): the text must show in the
        /// field before the return goes. A field that shows nothing gets no return, and Lan Agent is told the text
        /// went nowhere (`doneBlank`). 小藍's sends to WeChat and WeCom, whose fields do show their words (185, 188
        /// B41, 198 B10). Absent in older apps' jobs and in 大藍's typing: as before.
        var strict: Bool? = nil
        /// Picked mentions required in the focused field before a WeChat send.
        var mentionCount: Int? = nil
    }

    /// 238: a field that shows no words around its caret (`Job.strict`).
    static func fieldBlank(before: String?, after: String?) -> Bool {
        (before ?? "").isEmpty && (after ?? "").isEmpty
    }

    /// 238: the keyboard's answer to a strict job whose text showed nowhere: not done, and nothing was typed.
    static func doneBlank(_ id: String) -> String { "DONE \(id) 0 blank\n" }

    /// 238: a DONE line that says the text went nowhere.
    static func blank(_ line: String) -> Bool {
        let parts = line.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").map(String.init)
        return parts.count == 4 && parts[0] == "DONE" && parts[3] == "blank"
    }

    /// 232: the most a cleared field may hold (a search box's words); more, or more than one line, is left alone.
    static let clearMax = 60

    /// 232: how to empty a field from where its caret is: the caret moved to its end by `right`, then `delete`
    /// characters taken back; nil when it is empty, longer than `clearMax` or more than one line.
    /// 233 (Gemini review 12-06): words the field selected (`selected`) go first, by one delete (`selection`).
    static func clearing(before: String?, after: String?, selected: String? = nil) -> (selection: Bool, right: Int, delete: Int)? {
        let b = before ?? "", a = after ?? "", s = selected ?? ""
        let all = b + s + a
        guard !all.isEmpty, all.count <= clearMax, !all.contains("\n") else { return nil }
        return (!s.isEmpty, a.utf16.count, (b + a).count)
    }

    enum Request: Equatable {
        case hello(fullAccess: Bool)
        case next
        case done(id: String, ok: Bool)
    }

    static func line(_ request: Request) -> String {
        switch request {
        case .hello(let full): return "HELLO \(full ? 1 : 0)\n"
        case .next: return "NEXT\n"
        case .done(let id, let ok): return "DONE \(id) \(ok ? 1 : 0)\n"
        }
    }

    static func request(_ line: String) -> Request? {
        let parts = line.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").map(String.init)
        switch parts.first {
        // 213: a keyboard's own name may follow (`who`): the request is the same with or without it
        case "HELLO" where parts.count == 2 || parts.count == 3: return .hello(fullAccess: parts[1] == "1")
        case "NEXT" where parts.count == 1 || parts.count == 2: return .next
        case "DONE" where (parts.count == 3 || (parts.count == 4 && parts[3] == "blank")) && !parts[1].isEmpty:
            return .done(id: parts[1], ok: parts[2] == "1" && parts.count == 3)  // 238: 「blank」 after it is never done
        default: return nil
        }
    }

    /// 213 (Echo 212 on the iPad, 11-30 16:42–18:15, the owner away: of ten one-letter jobs typed for WeChat's field,
    /// its keyboard on the screen, one to four went in — the rest were taken by another of 小藍's keyboards, one not on
    /// the screen (the other app's, left up when the pointer went to this window: it is never told it has gone and
    /// asks for work every 0.35 s all the same). What that one typed showed nowhere, its field "held other words",
    /// and 「小蓝输入法没有发送成功」 came back for most messages to WeChat.) A keyboard says which one it is: a name of
    /// its own, made with its view, after HELLO's flag and after NEXT. Older keyboards send none.
    static func line(_ request: Request, who: String) -> String {
        switch request {
        case .hello(let full): return "HELLO \(full ? 1 : 0) \(who)\n"
        case .next: return "NEXT \(who)\n"
        case .done: return line(request)
        }
    }

    /// 213: the name on a HELLO or NEXT line; nil on an older keyboard's line, and on any other.
    static func who(_ line: String) -> String? {
        let parts = line.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ").map(String.init)
        switch parts.first {
        case "HELLO" where parts.count == 3: return parts[2]
        case "NEXT" where parts.count == 2: return parts[1]
        default: return nil
        }
    }

    /// 213: which keyboard a job goes to. `shown`: the keyboard that last said HELLO — it does when its view comes on
    /// the screen, and when the field it types into changes under it by another hand (a click into the field, the
    /// board's keys) — or the one whose typed-and-sent job last went through. A job is for that keyboard; another one
    /// asking gets it only when the job has waited `wait` (the one shown asks every 0.35 s: it did not ask twice), so
    /// that nothing is ever worse than before names were said. A keyboard with no name, or no keyboard shown yet: as
    /// before, whoever asks.
    /// 238: `blank`, the keyboards whose last strict job showed nowhere in their field. Such a keyboard is not the one
    /// shown, and is given a job only when it has waited `blankWait` (another keyboard, or this one once it says HELLO
    /// again — its view come, or its field clicked — takes it at once).
    struct Turns: Equatable {
        var shown: String?
        var blank: Set<String> = []
        static let wait = 0.7
        static let blankWait = 1.5

        mutating func hello(_ who: String?) {
            if let who {
                shown = who
                blank.remove(who)
            }
        }

        func mayTake(_ who: String?, waited: Double) -> Bool {
            guard let who else { return true }
            if blank.contains(who) { return waited >= Self.blankWait }
            guard let shown else { return true }
            return who == shown || waited >= Self.wait
        }

        /// 238: `who` put a strict job's text into a field that showed nothing.
        mutating func wentNowhere(_ who: String?) {
            guard let who else { return }
            blank.insert(who)
            if shown == who { shown = nil }
        }

        /// A job with text and its return that `who` typed and saw sent: only a keyboard on a live field can.
        mutating func done(by who: String?, sent: Bool) {
            if sent, let who { shown = who }
        }
    }

    static func line(_ job: Job?) -> String {
        guard let job, let data = try? JSONEncoder().encode(job), let json = String(data: data, encoding: .utf8)
        else { return "NONE\n" }
        return json + "\n"
    }

    static func job(_ line: String) -> Job? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{"), let data = trimmed.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Job.self, from: data)
    }

    /// 185: how long after the text its return goes (Echo 184, 11-26: at once, WeChat took it for a new line and sent
    /// nothing; 183's ~0.8 s sent), and how long after the return the field is looked at again.
    static let returnDelay = 0.8
    static let sentCheckDelay = 0.35
    /// 188 (B41): the field is looked at again this often, for this long after the return, before "not sent".
    static let sentCheckEvery = 0.15, sentCheckWindow = 1.5

    /// 255 (owner 12-12): WeChat converts native emoji codes like 「[旺柴]」「[捂脸]」 into inline image attachments
    /// (`\u{FFFC}`) inside UITextView, changing documentContextBeforeInput. Strip both codes and `\u{FFFC}` as a
    /// secondary check only when `text` itself contains a bracket emoji code.
    static func stripWeChatEmojiCodes(_ s: String) -> String {
        let noCode = s.replacingOccurrences(of: #"\[[一-龥A-Za-z]{1,6}\]"#, with: "", options: .regularExpression)
        return noCode.replacingOccurrences(of: "\u{FFFC}", with: "")
    }

    static func hasWeChatEmojiCode(_ s: String) -> Bool {
        s.range(of: #"\[[一-龥A-Za-z]{1,6}\]"#, options: .regularExpression) != nil
    }

    /// 185: after the return, the field still holds `text` (a new line after it at most): it was not sent.
    static func stillHolds(_ text: String, before: String?) -> Bool {
        var b = before ?? ""
        while b.hasSuffix("\n") || b.hasSuffix(" ") { b.removeLast() }
        guard !b.isEmpty else { return false }
        if b.hasSuffix(text) { return true }
        if text.hasSuffix(b) && b.count >= min(text.count, 8) { return true }
        if hasWeChatEmojiCode(text) {
            let st = stripWeChatEmojiCodes(text)
            let sb = stripWeChatEmojiCodes(b)
            if st.isEmpty { return b.contains("\u{FFFC}") }
            if !sb.isEmpty && (sb.hasSuffix(st) || (st.hasSuffix(sb) && sb.count >= min(st.count, 8))) { return true }
        }
        return false
    }

    /// 185: the field holds exactly `text` (what it shows before and after the cursor). A field that shows nothing at
    /// all around the cursor (the app gives no context) counts as holding it: sent as before. Anything else there, words
    /// dictated into it (iOS 语音控制, 11-26) or left from before, and it is not sent.
    /// 277: nothing but mentions picked from WeChat's list (several, or a name with a space in it): each ends in WeChat's
    /// own thin space (U+2005), so words left behind after one are told from a name.
    static func mentionsOnly(_ s: String) -> Bool {
        guard s.contains("\u{2005}") else { return false }
        let parts = s.components(separatedBy: "\u{2005}").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return !parts.isEmpty && parts.count <= 5 && parts.allSatisfy { ($0.hasPrefix("@") || $0.hasPrefix("＠")) && (2...31).contains($0.count) }
    }

    static func hasPickedMentions(_ count: Int, before: String?, after: String?) -> Bool {
        guard let before, (1...5).contains(count), (after ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              mentionsOnly(before), before.hasSuffix("\u{2005}") else { return false }
        return before.split(separator: "\u{2005}").count == count
    }

    static func fieldMatches(_ text: String, before: String?, after: String?) -> Bool {
        let b = before ?? "", a = after ?? ""
        if b.isEmpty && a.isEmpty { return true }
        guard a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        // iOS may hand only the end of a long field (its last sentence): that end being this text's end is enough.
        if text.hasSuffix(b) { return b.count >= min(text.count, 8) }
        if b.hasSuffix(text) {
            let left = String(b.dropLast(text.count))
            let rest = left.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{2005}")))
            if rest.isEmpty { return true }
            if mentionsOnly(left) { return true }  // 277
            // 198 (B10, Echo 197 11-28 15:42: WeCom's group quote left 「@主人 」 before the reply, the field was not taken
            // for this text and nothing went): a lone mention of one name before it is the quote's own, sent with it
            return rest.range(of: #"^[@＠][^@＠\s]{1,30}$"#, options: .regularExpression) != nil
        }
        if hasWeChatEmojiCode(text) {
            let st = stripWeChatEmojiCodes(text)
            let sb = stripWeChatEmojiCodes(b)
            if st.isEmpty { return b.contains("\u{FFFC}") && sb.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            if !sb.isEmpty && st.hasSuffix(sb) { return sb.count >= min(st.count, 8) }
            if sb.hasSuffix(st) {
                let rest = sb.dropLast(st.count).trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{2005}")))
                if rest.isEmpty { return true }
                return rest.range(of: #"^[@＠][^@＠\s]{1,30}$"#, options: .regularExpression) != nil
            }
        }
        return false
    }
}
