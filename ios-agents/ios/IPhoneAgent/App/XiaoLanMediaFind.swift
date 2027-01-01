import Foundation
import CoreGraphics

/// 188 (user 11-27: 「鏈接點開看…點不開就複製鏈接到瀏覽器打開看，圖片要會看内容，影片要看是什麽還要知道説了什麽，
/// 文件要打開看…語音也要轉文字看到，別人@你，給別人回消息要引用那條消息回復」): what a chat line is (a voice note, a
/// video, a picture, a file, a link), where it sits in its window, and the words around opening, reading and closing
/// it, as measured on the iPad (docs/plan-188-media.md). Pure: no taps here (XiaoLanMediaRead does those), so all of
/// it is tested on its own. Every point is a fraction of the window (the rows read off its crop).
enum XiaoLanMediaFind {
    typealias Piece = CandidatePicker.Piece

    enum Kind: String, CaseIterable { case voice, video, image, file, link }

    /// The words a report starts with, as the chat apps write them.
    static func label(_ k: Kind) -> String {
        switch k {
        case .voice: return "语音"
        case .video: return "视频"
        case .image: return "图片"
        case .file: return "文件"
        case .link: return "链接"
        }
    }

    // MARK: what a line is

    /// A list preview's or a chat line's leading tag, half- or full-width brackets ("[语音] 7\"", "［图片］").
    static func tag(_ text: String) -> Kind? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "［", with: "[").replacingOccurrences(of: "］", with: "]")
        // a group's preview: "张三: [图片]"
        let body: Substring = {
            if let colon = t.firstIndex(where: { $0 == ":" || $0 == "：" }), t.distance(from: t.startIndex, to: colon) <= 20,
               t[t.index(after: colon)...].trimmingCharacters(in: .whitespaces).hasPrefix("[") {
                return Substring(t[t.index(after: colon)...].trimmingCharacters(in: .whitespaces))
            }
            return Substring(t)
        }()
        guard body.hasPrefix("["), let close = body.firstIndex(of: "]") else { return nil }
        let name = body[body.index(after: body.startIndex)..<close]
        switch name {
        case "语音", "語音", "Voice": return .voice
        case "视频", "視頻", "影片", "Video": return .video
        case "图片", "圖片", "照片", "Photo", "Image": return .image
        case "视频号", "視頻號", "Channels": return .image  // 191 (N37): its card is a picture; clicked, its player
        case "文件", "檔案", "File": return .file
        case "链接", "鏈接", "連結", "Link": return .link
        default: return nil
        }
    }

    /// What a chat line or a preview is; nil: plain words (or a sticker, a red packet, …, which are not read).
    static func kind(of text: String) -> Kind? {
        if let k = tag(text) { return k }
        if url(in: text) != nil || shareText(text) { return .link }  // 191 (N37): a share with its address folded away
        if fileName(text) != nil { return .file }
        if voiceSeconds(text) != nil { return .voice }
        return nil
    }

    /// The first web address in the words: http(s)://…, or www.….
    static func url(in text: String) -> String? {
        var t = text.replacingOccurrences(of: "：", with: ":").replacingOccurrences(of: "／", with: "/")
        // 192 (N38, the iPad read Douyin's 「https://v.douyin.com/fv63」 as 「.nttps://v.aouyin.com/fv63」, 11-27 16:43):
        // a misread scheme is still one
        if t.range(of: #"https?://"#, options: [.regularExpression, .caseInsensitive]) == nil {
            t = t.replacingOccurrences(of: #"[A-Za-z]{0,2}t{1,2}ps?://"#, with: "https://", options: .regularExpression)
        }
        guard let r = t.range(of: #"(https?://|www\.)[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+"#, options: [.regularExpression, .caseInsensitive])
        else { return nil }
        let u = String(t[r]).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?)]'"))
        return u.count >= 10 ? u : nil
    }

    static let fileExtensions = ["docx", "doc", "xlsx", "xls", "pptx", "ppt", "pdf", "txt", "csv", "zip", "rar", "7z",
                                 "md", "rtf", "pages", "numbers", "key", "wps", "et", "dps", "apk", "ipa", "mp3", "wav", "m4a"]

    /// A file's name in the words ("6原生家庭创伤治愈.docx", "伤治愈.docx13K", "治愈.docx 12KB未下载").
    /// 193 (N60, WeCom on the iPad 11-27 18:25: 「账户交易明细（1）.xls」 read 「账户交易明细（1）.xIs」, not known for a
    /// file: its 「21K」 became a message of its own, took a place among the newest, and the file's job opened another
    /// card): an extension misread the usual ways (I, 1 or | for l; 0 for o) is still one.
    static func fileName(_ text: String) -> String? {
        let t = Array(text.trimmingCharacters(in: .whitespaces))
        func extChar(_ c: Character) -> Bool { (c.isASCII && (c.isLetter || c.isNumber)) || c == "|" }
        for i in t.indices where t[i] == "." && i > 0 {
            var run: [Character] = []
            var j = i + 1
            while j < t.count, run.count < 8, extChar(t[j]) { run.append(t[j]); j += 1 }
            // the longest start of the run that is an extension, no letter right after it (a size may follow: 「.docx13K」)
            var length: Int?
            for n in stride(from: min(run.count, 7), through: 2, by: -1) {
                let next: Character? = i + 1 + n < t.count ? t[i + 1 + n] : nil
                // 198 (Echo 197 11-28 05:52: WeChat's card read 「账户交易明细（1）.xIsO1VD土下キ」 — its icon and size as capitals
                // and marks glued on — and not known for a file): a capital right after is the card's noise, not a word
                if let next, next.isASCII, next.isLetter, !next.isUppercase { continue }
                if fileExtension(String(run[..<n])) != nil { length = n; break }
            }
            guard let n = length else { continue }
            var s = i
            while s > 0, i - s < 60, !" \t/\\:：".contains(t[s - 1]) { s -= 1 }
            guard s < i else { continue }
            return String(t[s..<(i + 1 + n)])
        }
        return nil
    }

    /// An extension as read, as it is meant ("xIs" → "xls"); nil when it is no file's.
    static func fileExtension(_ read: String) -> String? {
        let e = read.lowercased()
        if fileExtensions.contains(e) { return e }
        let mapped = String(e.map { c -> Character in
            switch c { case "i", "1", "|": return "l"; case "0": return "o"; default: return c }
        })
        if fileExtensions.contains(mapped) { return mapped }
        // 202 (Echo 201 11-28 22:53: WeCom's card 「中国经济今明两年深度 / 研判 .pdf」 read 「研判.paf」, not known for a file —
        // 「没找到文件卡片」, the PDF never opened): a pdf misread whole
        return ["paf", "pdt", "pof", "bdf", "pdl", "odf"].contains(mapped) ? "pdf" : nil
    }

    /// A file's name as compared: its extension as meant, no spaces, brackets or other signs, lowercased.
    static func fileKey(_ name: String) -> String {
        guard let dot = name.lastIndex(of: ".") else { return plain(name.lowercased()) }
        let ext = fileExtension(String(name[name.index(after: dot)...])) ?? String(name[name.index(after: dot)...]).lowercased()
        return plain(String(name[..<dot]).lowercased()) + "." + ext
    }

    /// A voice note's length as read off its bubble (「4"」, 「•））4"」, 「7″」); nil: not one. The icon reads as a few
    /// signs (「（小））」); words around it are not a voice note.
    static func voiceSeconds(_ text: String) -> Int? {
        let t = text.replacingOccurrences(of: "转文字", with: "").filter { !$0.isWhitespace }
        // 204 (Echo 203 11-29 12:41: WeChat's 「•)) 5"」 read 「1）5%」): its seconds' mark read as % after the speaker's ）
        guard (2...9).contains(t.count),
              let r = t.range(of: #"(\d{1,2})["″”“'’]"#, options: .regularExpression)
                ?? t.range(of: #"(?<=[)）])(\d{1,2})%"#, options: .regularExpression) else { return nil }
        let rest = t.replacingCharacters(in: r, with: "")
        guard rest.filter({ $0.isLetter && $0 != "小" }).count <= 1 else { return nil }
        return Int(t[r].filter(\.isNumber))
    }

    /// A video's length label on its thumbnail (「0:09」, 「1:02:03」), in seconds; time labels of the chat (「17:35」
    /// centred, or with a day) are the caller's to tell apart by place.
    static func clockSeconds(_ text: String) -> Int? {
        let t = text.filter { !$0.isWhitespace }
        guard t.range(of: #"^\d{1,2}:\d{2}(:\d{2})?$"#, options: .regularExpression) != nil else { return nil }
        return t.split(separator: ":").reduce(0) { $0 * 60 + (Int($1) ?? 0) }
    }

    // MARK: where it is

    static func pieces(_ rows: [[Piece]], top: Double = 0.09, bottom: Double = 0.93) -> [Piece] {
        rows.joined().filter { (top...bottom).contains(Double($0.box.midY)) }.sorted { $0.box.midY < $1.box.midY }
    }

    /// The newest (lowest) voice note's bubble.
    static func voiceBubble(_ rows: [[Piece]]) -> CGPoint? {
        pieces(rows).last { voiceSeconds($0.text) != nil }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// WeChat's 「转文字」 button beside a voice note not turned into words yet (OCR 「•转文字」), the lowest; never a
    /// 「取消转换」 (user's rule: it is never clicked).
    static func voiceButton(_ rows: [[Piece]]) -> CGPoint? {
        pieces(rows).last { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t.contains("转文字") && !t.contains("取消") && t.count <= 6
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// The newest video's length label, off the window's middle (a chat's own time labels sit centred).
    static func videoLabel(_ rows: [[Piece]]) -> Piece? {
        pieces(rows).last { p in
            guard let s = clockSeconds(p.text), s > 0 else { return false }
            return abs(Double(p.box.midX) - 0.5) > 0.06 && Double(p.box.height) < 0.016
        }
    }

    /// Where to click a video: its thumbnail, up and to the left of the label at its bottom right (measured: label at
    /// 0.30/0.49 of WeCom's window, the click that opened it 0.06 left and 0.06 up).
    static func videoSpot(_ label: Piece) -> CGPoint {
        CGPoint(x: max(0.05, Double(label.box.midX) - 0.07), y: max(0.1, Double(label.box.midY) - 0.06))
    }

    /// 192 (B30): who took a message back, from the chat's grey line (WeChat 「"OWNER_WECHAT_REMARK" 撤回了一条消息」, WeCom
    /// 「OWNER_WECHAT_REMARK撤回了一条消息」); nil for my own (「你撤回了一条消息 重新编辑」) and any other line.
    /// 193 (N62, iPad WeChat 11-27 18:27: 「「OWNER_NAME」已回收一則訊息」 — its own wording, traditional characters): that too.
    static let recallWords = ["撤回了一条消息", "撤回了一條消息", "撤回了一條訊息", "已回收一則訊息", "已回收一条消息", "已回收一條訊息",
                              "收回了一条消息", "收回了一則訊息", "已撤回一条消息", "已撤回一則訊息"]
    static func recaller(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard let r = recallWords.lazy.compactMap({ t.range(of: $0) }).first else { return nil }
        let who = t[..<r.lowerBound].trimmingCharacters(in: CharacterSet(charactersIn: " \"“”「」『』'‘’"))
        guard !who.isEmpty, who != "你", who != "我", who.count <= 30 else { return nil }
        return who
    }

    /// The line a recall is reported as.
    static func recallLine(_ who: String) -> String { "[撤回] \(who) 撤回了一条消息" }

    /// 209: the letters on a file card's icon, read as a word of their own (WeChat's 「W」 on a .doc's light blue).
    static func fileIconLetters(_ text: String) -> Bool {
        ["W", "X", "P", "PDF", "PPT", "XLS", "DOC", "ZIP", "TXT", "RAR"].contains(text.filter { !$0.isWhitespace }.uppercased())
    }

    /// 211 (Echo 210 11-30, WeChat 「…金（1）-paf202KB未下载」, WeCom 「…（1）-pdf222K」: a card's 「.」 read 「-」 — no file's
    /// name, the card a line of words, its file never opened): the dot put back between a 「(1)」 and its extension.
    static func dotMisread(_ text: String) -> String {
        text.replacingOccurrences(of: #"([）)])\s*[-·。，,]\s*((?i:pdf|paf|pdt|docx|doc|xlsx|xls|xis|pptx|ppt|txt|zip|rar|wps))"#,
                                  with: "$1.$2", options: .regularExpression)
    }

    /// 192 (B28): a file card's size line alone — 「12KB未下载」, 「486KB 未下载」, 「15K」, 「1.2MB 已下载」.
    static func fileSizeLine(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        return t.range(of: #"^\d+(\.\d+)?[KMG]B?(未下载|已下载|已过期|未下載|已下載)?$"#, options: [.regularExpression, .caseInsensitive]) != nil
            || misreadSize(t)
    }

    /// 208 (Echo 207 11-29 17:44, WeChat: a .doc card's 「173KB 未下载」 read 「172Vロ土下歩」 — no size, no state — reported
    /// as a message of its own, and read right four minutes later and reported again): a card's size line misread — short,
    /// its digits first, then a letter (K misread) and a few marks.
    static func misreadSize(_ t: String) -> Bool {
        guard t.count <= 12 else { return false }
        if t.range(of: #"^\d{2,}(\.\d+)?[A-Za-z][^\d\s]{0,6}$"#, options: .regularExpression) != nil { return true }
        // 208 review (198's 「….xIsO1VD土下キ」 and 208's 「172Vロ土下歩」: WeChat's small grey 「未下载」 read as 「土下キ」,
        // 「土下歩」): those tails are the card's state, however its size was read
        return ["土下", "下歩", "下キ"].contains { t.contains($0) }
    }

    /// A file card's own words: its name, and at most its size and 「未下载」 (「6原生家庭创伤治愈.docx」, 「伤治愈.docx13K」);
    /// a sentence that names a file (the server's 「【模拟服务器】收到：6原生家庭创伤治愈.docx13K」) is none.
    static func cardText(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        guard let name = fileName(t), let r = t.range(of: name) else { return false }
        var rest = t.replacingCharacters(in: r, with: "")
        rest = rest.replacingOccurrences(of: #"\d+(\.\d+)?[KMG]B?"#, with: "", options: [.regularExpression, .caseInsensitive])
        rest = rest.replacingOccurrences(of: "未下载", with: "").replacingOccurrences(of: "已下载", with: "")
        return rest.count <= 2
    }

    /// 204 (Echo 204 11-29 15:07: one PDF read 「神撩术（简单版）.pdfPDF2MB对方上传中」 as it came, then 「….pdf2MB未下载」 —
    /// taken for a new line and reported twice): a file card's line as its name and size only — its icon's letters and
    /// its state (上传中, 未下载…) left out — so a card reads the same however far it has come; nil for any other line (a
    /// line naming a file with no size or state on it, 「看看a.pdf」, is someone's words).
    static func fileCardLine(_ text: String) -> String? {
        let t = text.filter { !$0.isWhitespace }
        guard let name = fileName(t), let r = t.range(of: name) else { return nil }
        var rest = String(t[..<r.lowerBound]) + String(t[r.upperBound...])
        let states = ["对方上传中", "上传中", "未下载", "已下载", "下载中", "已过期", "发送中", "上傳中", "未下載", "已下載", "下載中", "已過期"]
        let hadState = states.contains { rest.contains($0) }
        for w in states { rest = rest.replacingOccurrences(of: w, with: "") }
        rest = rest.replacingOccurrences(of: #"(PDF|DOCX?|XLSX?|PPTX?|TXT|ZIP|RAR)"#, with: "", options: [.regularExpression, .caseInsensitive])
        let size = rest.range(of: #"\d+(\.\d+)?[KMG]B?"#, options: [.regularExpression, .caseInsensitive]).map { String(rest[$0]) }
        // 208: its size misread (「172Vロ土下歩」 for 「173KB未下载」) is the card's all the same
        guard size != nil || hadState || misreadSize(rest) else { return nil }
        if let size { rest = rest.replacingOccurrences(of: size, with: "") }
        guard rest.count <= 1 || misreadSize(rest) else { return nil }
        // 208: the name alone — a size read right once and wrong the next made two lines of one card
        return name
    }

    /// The newest file card's name; `hint` (the line or preview) picks the card when several show.
    /// 188 night (Echo 188, 11-27 05:49: WeCom's 「文件没有打开」 twice: the server's reply naming the file, lower down, was
    /// clicked, not the card): a card's own words only.
    /// 193 (N60, Echo 192 18:28: the xls's name not known, the newest card — an old 「太上老君…docx」 — was opened): with
    /// a name to look for, only a card of that name (read loosely); none such, nothing is clicked.
    /// 193 (measured 11-27 19:55, WeCom after its quote was clicked: the card read 「账户交易明细（7）.xIs」 for (1), and the
    /// quote's own line 「｜账户交易明细（1）.xIs」 lower down looked like a card too): `exclude` leaves out lines on a quote
    /// box (onQuote); a name of digits misread is still the name, when nothing matches closer.
    static func fileCard(_ rows: [[Piece]], hint: String, exclude: ((CGRect) -> Bool)? = nil) -> CGPoint? {
        let all = pieces(rows).filter { cardText($0.text) && !(exclude?($0.box) ?? false) }
        guard let wanted = fileName(hint) else { return all.last.map { CGPoint(x: $0.box.midX, y: $0.box.midY) } }
        let want = fileKey(wanted)
        func digitless(_ s: String) -> String { s.filter { !$0.isNumber } }
        // the extensions alike, then the names before them (CI 45996849595: 「感.docx」 was taken for 「6原生家庭创伤治愈.docx」,
        // its few pairs of letters mostly the extension's)
        func parts(_ key: String) -> (base: String, ext: String) {
            guard let dot = key.lastIndex(of: ".") else { return (key, "") }
            return (String(key[..<dot]), String(key[key.index(after: dot)...]))
        }
        let w = parts(want)
        func alike(_ key: String) -> Bool {
            let k = parts(key)
            guard k.ext == w.ext, !k.base.isEmpty, !w.base.isEmpty else { return false }
            return w.base.hasSuffix(k.base) || k.base.hasSuffix(w.base) || likeness(w.base, k.base) >= 0.8
        }
        let named = all.compactMap { p in fileName(p.text).map { (piece: p, key: fileKey($0)) } }
        let pick = named.last { alike($0.key) }
            ?? named.last { digitless($0.key) == digitless(want) && $0.key.count == want.count }
        return pick.map { CGPoint(x: $0.piece.box.midX, y: $0.piece.box.midY) }
    }

    /// The newest line with a web address, at the address's own line (the click one line lower missed, 11-27).
    static func linkSpot(_ rows: [[Piece]]) -> Piece? {
        pieces(rows).last { url(in: $0.text) != nil }
    }

    /// A word on the window as its own piece (a menu's 「引用」「转文字」, a page's 「关闭」「预览」), the lowest when several.
    /// 211 (Echo 210 11-30 02:40, the night's test: WeCom's preview of a PDF up, its 「关闭」 read joined to the file's name —
    /// 「关闭三个标准快速识别真假理财（1）.pdf」 — so no 「关闭」 was found, 「文件没有打开」 told and the preview closed by a back):
    /// the word alone, else at the start of a longer piece — its own place there (its share of the piece's width).
    static func leadButton(_ rows: [[Piece]], _ word: String, top: Double = 0.0, bottom: Double = 1.0) -> CGPoint? {
        if let b = button(rows, word, top: top, bottom: bottom) { return b }
        return rows.joined().compactMap { p -> CGPoint? in
            let t = p.text.filter { !$0.isWhitespace && $0 != "•" && $0 != "·" }
            guard (top...bottom).contains(Double(p.box.midY)), t.count > word.count, t.hasPrefix(word) else { return nil }
            let share = Double(word.count) / Double(t.count)
            return CGPoint(x: Double(p.box.minX) + Double(p.box.width) * share / 2, y: Double(p.box.midY))
        }.max { $0.y < $1.y }
    }

    static func button(_ rows: [[Piece]], _ word: String, top: Double = 0.0, bottom: Double = 1.0) -> CGPoint? {
        rows.joined().filter { p in
            (top...bottom).contains(Double(p.box.midY)) && p.text.filter({ !$0.isWhitespace && $0 != "•" && $0 != "·" }) == word
        }.max { $0.box.midY < $1.box.midY }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// The line to quote: the lowest piece showing the original's words (its first line, or a line of it), never the
    /// input bar's or a quote bar's own text.
    static func quoteSpot(_ rows: [[Piece]], quote: String, px: WatchOCR.Pixels? = nil) -> CGPoint? {
        let want = plain(quote)
        guard !want.isEmpty else { return nil }
        // 202 (Echo 201 11-28 20:48: the newest line, just over WeChat's input bar with no keyboard, at 0.88–0.92 of the
        // window, was left out by 0.86): down to 0.93 (a quote bar's 「name：…」 never reads as the line itself)
        let all = pieces(rows, top: 0.1, bottom: 0.93)
        let hit = all.last { p in
            // 202 (Echo 201 11-28 21:14: the line to forward found in the grey quote box under a later reply and pressed
            // there — 「定位到原文位置」, no menu): words on the chat's grey (a quote box, a time) are no message's
            if let px, WatchOCR.kind(p.box, px) == .grey { return false }
            let t = plain(p.text)
            // 193 (N59): 「1」 is quoted too — by a piece that is that one character alone
            guard t.count >= 2 || want.count == 1 else { return false }
            if t == want { return true }
            return min(t.count, want.count) >= 4 && (want.hasPrefix(t) || t.hasPrefix(want) || want.contains(t))
        }
        // 212 (Echo 211 11-30 09:56, WeCom: 「这里发的是什么」 reported as it was read then, 「这里发是什么」 — no line on the
        // window by those words when it is read whole): none found, a line one Chinese character apart (oneMisread)
        ?? all.last { p in
            if let px, WatchOCR.kind(p.box, px) == .grey { return false }
            return oneMisread(plain(p.text), want)
        }
        // 214 (Echo 213 on the iPad, 12-01 00:47, WeChat: 「Echo213回S1A4：引用用这句」, sent a moment before and the
        // newest line, read 「Echo213回S1A4:5用用这」 — its 引 a 5, as the list read it too — not found three screens up
        // either: 「replied without a quote」): none found so, a line that is the original, or its first line, with one
        // of its Chinese characters read as anything else
        ?? all.last { p in
            if let px, WatchOCR.kind(p.box, px) == .grey { return false }
            return oneHanMisread(plain(p.text), want)
        }
        return hit.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 253 (Plan B speedup): true when `quote` is a plain-text message AND is already the bottom-most message bubble
    /// in the chat window (no newer text bubble or media block below it), so replying directly without long-pressing
    /// to quote is unambiguous and saves 6-10 s per group reply.
    static func isBottomMostMessage(_ rows: [[Piece]], quote: String, px: WatchOCR.Pixels? = nil, keyboardTop: Double? = nil) -> Bool {
        guard tag(quote) == nil else { return false }
        let want = plain(quote)
        guard !want.isEmpty else { return false }
        let bottom = min(px?.inputTop(from: 0.3) ?? 0.93, keyboardTop ?? 1.0, quickBarTop(rows) ?? 1.0, 0.93)
        let all = pieces(rows, top: 0.1, bottom: bottom)
        func matchesQuote(_ p: Piece) -> Bool {
            if let px, WatchOCR.kind(p.box, px) == .grey { return false }
            let t = plain(p.text)
            guard t.count >= 2 || want.count == 1 else { return false }
            if t == want { return true }
            if min(t.count, want.count) >= 4 && (want.hasPrefix(t) || t.hasPrefix(want) || want.contains(t)) { return true }
            return oneMisread(t, want) || oneHanMisread(t, want)
        }
        guard let hit = all.last(where: matchesQuote) else { return false }
        let belowY = hit.box.maxY + 0.018
        let readReceipts = ["已读", "未读", "全部已读", "已讀", "未讀", "全部已讀"]
        for p in all where p.box.midY > belowY {
            if let px, WatchOCR.kind(p.box, px) == .grey { continue }
            let t = plain(p.text)
            if t.isEmpty { continue }
            if readReceipts.contains(where: { t == $0 || (t.hasSuffix($0) && t.count <= 6) }) { continue }
            if t == want || (t.count >= 2 && want.contains(t)) { continue }
            return false
        }
        if let px {
            let words = rows.joined().map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }
            if !photoBlocks(px, pieces: words, top: Double(belowY), bottom: bottom).isEmpty { return false }
        }
        if voiceSpots(rows).contains(where: { Double($0.y) > Double(belowY) && Double($0.y) < bottom }) { return false }
        if videoLabels(rows).contains(where: { Double($0.box.midY) > Double(belowY) && Double($0.box.midY) < bottom }) { return false }
        if linkSpots(rows).contains(where: { Double($0.box.midY) > Double(belowY) && Double($0.box.midY) < bottom }) { return false }
        return true
    }

    /// 214: `read`, eight characters or more, is `want` — or as much of its beginning (a bubble's first line) — with one
    /// Chinese character of the original's read as something else (「5」 for 「引」). The original's digits and letters
    /// must be read as they are (「A套餐」 is not 「B套餐」, 「3号」 not 「8号」).
    /// 214 (12-01, before the build: every 「…」 line in the test records, 1,892 of them, tried against every other — 14
    /// pairs taken as one line, 10 of them another, shorter message that begins as the original does and ends one
    /// character on: 「【模拟服务器】收到：嗨」 for 「【模拟服务器】收到：OWNER_WECHAT_REMARK：你好」, 「Echo建群测试2」 for a line
    /// beginning 「Echo建群测试 外部」): a line shorter than the original whose one difference is its own last character
    /// is not it; the four left were all the original read wrong (引 a 5, 的 a 约 or a 钓).
    static func oneHanMisread(_ read: String, _ want: String) -> Bool {
        let full = Array(want)
        let r = Array(read), w = Array(full.prefix(r.count))
        guard r.count >= 8, r.count == w.count else { return false }
        let d = zip(r, w).enumerated().filter { $0.element.0 != $0.element.1 }
        guard d.count == 1 else { return false }
        if r.count < full.count, d[0].offset == r.count - 1 { return false }
        return d[0].element.1.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) }
    }

    /// 212: two lines of five characters or more one Chinese character apart — one read as another (「约」 for 「的」) or
    /// one dropped (「这里发是什么」 for 「这里发的是什么」); never a digit or a letter (「A套餐」 is not 「B套餐」, 「3号」 not 「8号」).
    static func oneMisread(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        guard a != b, min(x.count, y.count) >= 5, abs(x.count - y.count) <= 1 else { return false }
        func han(_ c: Character) -> Bool { c.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) } }
        if x.count == y.count {
            let d = zip(x, y).filter { $0 != $1 }
            return d.count == 1 && han(d[0].0) && han(d[0].1)
        }
        let (long, short) = x.count > y.count ? (x, y) : (y, x)
        let i = zip(long, short).enumerated().first { $0.element.0 != $0.element.1 }?.offset ?? short.count
        return han(long[i]) && Array(long[(i + 1)...]) == Array(short[i...])
    }

    /// The quote bar shown after 「引用」: 「OWNER_WECHAT_REMARK：这是什么」 (WeChat, under the field) or 「OWNER_WECHAT_REMARK: 这不对」
    /// (WeCom, over it), in the window's bottom part.
    static func quoteBar(_ rows: [[Piece]], quote: String) -> CGPoint? {
        let want = plain(quote)
        guard !want.isEmpty else { return nil }  // 193 (N59): one character too
        let head = String(want.prefix(6))
        return Array(rows.joined()).last { p in
            guard Double(p.box.midY) > 0.5 else { return false }
            let t = p.text
            guard let colon = t.firstIndex(where: { $0 == ":" || $0 == "：" }) else { return false }
            let after = plain(String(t[t.index(after: colon)...]))
            return !after.isEmpty && (after.hasPrefix(head) || head.hasPrefix(after))
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 218 (Echo 217, 12-02 18:03, WeCom: a video's 「引用」 read loosely, clicked — and its bar, 「OWNER_NAME：」 and the video's
    /// thumbnail over the field, no words after the name, was not taken for a quote bar: 「no quote bar seen; replied
    /// without a quote」, the reply typed with the bar still up; the same menu and bar walked by hand 18:55): the bar of
    /// a quoted picture or video — a writer's name and a colon with nothing after it, or a kind's tag (「[视频]」), by the
    /// input field (within 0.07 of the window over or under its middle; a quote's head inside a bubble up the chat is
    /// farther off).
    static func mediaQuoteBar(_ rows: [[Piece]], fieldY: Double?) -> CGPoint? {
        guard let fieldY else { return nil }
        return Array(rows.joined()).last { p in
            guard Double(p.box.midY) > 0.5, Double(p.box.minX) < 0.4, abs(fieldY - Double(p.box.midY)) <= 0.07,
                  abs(fieldY - Double(p.box.midY)) >= 0.015 else { return false }
            let t = p.text.filter { !$0.isWhitespace }
            if let colon = t.firstIndex(where: { $0 == ":" || $0 == "：" }), colon != t.startIndex {
                let after = String(t[t.index(after: colon)...])
                return after.isEmpty || tag(after) != nil
            }
            // 218 (CI 12-02, the bar of 18:55 read 「OWNER_NAME」 with no colon): a name alone at the window's very left — a
            // bubble's words start past its avatar, 0.13 or more — is the bar's too; none of the quick bar's words
            return Double(p.box.minX) < 0.1 && (1...12).contains(t.count) && !WatchOCR.quickBarWords.contains(where: { t.contains($0) })
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// A bare spot to close a long-press menu: the chat's right edge (where the menu was closed on the iPad, 11-27),
    /// at a height with no words within 0.04 (so no bubble, avatar or menu row); nil: none.
    static func blankSpot(_ rows: [[Piece]], px: WatchOCR.Pixels? = nil) -> CGPoint? {
        let ys = rows.joined().map { Double($0.box.midY) }
        let free = stride(from: 0.25, through: 0.75, by: 0.025).map { y in (y, ys.map { abs($0 - y) }.min() ?? 1) }
        // 204 (Echo 204 11-29 14:37: the menu closed by a click at (0.9, 0.55) — no words there, but my avatar beside a
        // picture — and my own profile opened): with the window's pixels, only a spot of the chat's bare grey, away from
        // words, is clicked (the middle, then by my avatars, then the very edge); none, nothing
        if let px {
            for (y, gap) in free.sorted(by: { $0.1 > $1.1 }) where gap >= 0.02 {
                for x in [0.5, 0.9, 0.985] where bareGrey(px, x, y) { return CGPoint(x: x, y: y) }
            }
            return nil
        }
        guard let best = free.max(by: { $0.1 < $1.1 }) else { return nil }
        if best.1 >= 0.04 { return CGPoint(x: 0.9, y: best.0) }
        // 195 (N87, WeCom 11-28 01:09: a full chat, no height bare by 0.04, 「no bare spot」 and the menu left open): the
        // window's very edge, right of my avatars (WeChat's to 0.967, WeCom's to 0.976 of the window) and of any menu
        // (WeCom's to 0.86), at the height farthest from words
        return best.1 >= 0.01 ? CGPoint(x: 0.985, y: best.0) : nil
    }

    /// 204: the chat's own bare grey around (x, y) — even (8 or less apart) and 222–247 — not a bubble (white or coloured),
    /// a picture, an avatar or a dark menu.
    static func bareGrey(_ px: WatchOCR.Pixels, _ x: Double, _ y: Double) -> Bool {
        var lo = 255, hi = 0
        for dx in [-0.012, 0, 0.012] {
            for dy in [-0.008, 0, 0.008] {
                let (r, g, b) = px.rgb(min(0.998, max(0, x + dx)), y + dy)
                lo = min(lo, r, g, b)
                hi = max(hi, r, g, b)
            }
        }
        return hi - lo <= 8 && lo >= 222 && hi <= 247
    }

    /// The words of the apps' long-press menus (WeChat's chat menu, WeChat's web page menu, WeCom's menu).
    static let menuWords = ["拷贝", "复制", "搜一搜", "翻译", "查询", "打开链接", "转发", "收藏", "删除", "多选", "引用",
                            "听筒模式", "取消转换", "转文字", "置顶", "提醒", "共享"]

    /// A menu's item: its own piece, or its share of a piece OCR read the menu's row into (11-27: 「拷贝搜一搜翻译打开链接＞」
    /// as one piece): the word's middle by its place among the characters. Only a run of menu words counts, never a
    /// sentence that holds the word (「14天内可以预览和下载」).
    static func menuItem(_ rows: [[Piece]], _ word: String) -> CGPoint? {
        if let p = button(rows, word) { return p }
        for p in rows.joined() {
            let t = p.text.filter { !$0.isWhitespace }
            guard t.count <= 20, let r = t.range(of: word) else { continue }
            // 195 (N87, WeCom 11-28 01:09 and 01:16: 「引用」 never read in Echo's own reads of the window — its icon above it,
            // 「❝」 in a ring, read with it as one piece, likely 「66引用」 — and quoteSlot gave up as something was read in
            // its place): the word with a few marks that are no Chinese (an icon read as letters) is that item, its middle
            let rest = t.replacingOccurrences(of: word, with: "")
            if (1...3).contains(rest.count), !rest.unicodeScalars.contains(where: { (0x3400...0x9FFF).contains($0.value) }) {
                return CGPoint(x: p.box.midX, y: p.box.midY)
            }
            let others = menuWords.filter { $0 != word && t.contains($0) }
            guard !others.isEmpty else { continue }
            let start = t.distance(from: t.startIndex, to: r.lowerBound)
            let middle = (Double(start) + Double(word.count) / 2) / Double(t.count)
            return CGPoint(x: Double(p.box.minX) + Double(p.box.width) * middle, y: Double(p.box.midY))
        }
        return nil
    }

    /// 193 (N47, Echo 192 18:05: the long press landed on the voice note, but 「转文字」 was taken as the lowest piece of
    /// that word on the window — the small button beside the bubble — and clicked again, nothing came): a long-press
    /// menu is up when two of its other words show (引用, 删除, 收藏, 多选, 提醒, 背景播放, 连续朗读…); its band (heights).
    static let pressMenuWords = ["引用", "删除", "收藏", "多选", "提醒", "背景播放", "连续朗读", "转发", "复制", "拷贝", "听筒模式"]
    static func menuBand(_ rows: [[Piece]]) -> ClosedRange<Double>? {
        var hits: [(y: Double, words: [String])] = []
        for p in rows.joined() {
            let t = p.text.filter { !$0.isWhitespace }
            guard t.count <= 24 else { continue }
            let hit = pressMenuWords.filter { t.contains($0) }
            guard !hit.isEmpty else { continue }
            // 202 (Echo 201 11-28 20:52: the chat's own lines 「…转发和引用用这句」「…引用回复」 counted as the menu's words,
            // their spread over the window taken for no menu — the menu up over them, 撤回 in it, the recall given up): a
            // piece of the menu's words and little else (an icon read as a mark or two) only
            var rest = t
            for w in pressMenuWords + ["撤回", "翻译", "搜一搜", "转文字", "编辑", "添加至", "添加到表情"] { rest = rest.replacingOccurrences(of: w, with: "") }
            guard rest.count <= 3 else { continue }
            hits.append((y: Double(p.box.midY), words: hit))
        }
        // 204 (Echo 203 11-29 12:38: WeChat's voice menu up — 收藏 背景播放 转文字 删除 多选 over 引用 提醒 连续朗读 — while
        // a quote's second line 「引用用这句」 sat at the window's top: its 引用 counted too, the words spread 0.65 down, and
        // the menu was taken for none — the voice given up, the menu left up and read as a picture): the menu is the
        // tightest bunch of its words (within 0.2 down) with the most of them; a stray word elsewhere is no part of it
        var best: (n: Int, lo: Double, hi: Double)?
        for h in hits {
            let bunch = hits.filter { $0.y >= h.y && $0.y - h.y < 0.2 }
            let n = Set(bunch.flatMap(\.words)).count
            guard n >= 2, n > best?.n ?? 0 else { continue }
            best = (n, h.y, bunch.map(\.y).max() ?? h.y)
        }
        guard let best else { return nil }
        return (best.lo - 0.04)...(best.hi + 0.04)
    }

    /// A menu's item within its band, never where `avoid` was (a button of the same word read before the press).
    static func menuItem(_ rows: [[Piece]], _ word: String, in band: ClosedRange<Double>, avoid: CGPoint? = nil) -> CGPoint? {
        let inBand = rows.map { row in row.filter { band.contains(Double($0.box.midY)) } }
        guard let at = menuItem(inBand, word) else { return nil }
        if let avoid, abs(Double(at.x - avoid.x)) < 0.03, abs(Double(at.y - avoid.y)) < 0.015 {
            let rest = inBand.map { row in row.filter { abs(Double($0.box.midX - avoid.x)) >= 0.03 || abs(Double($0.box.midY - avoid.y)) >= 0.015 } }
            return menuItem(rest, word)
        }
        return at
    }

    /// 198 (205, Echo 198 11-28 18:05: WeChat's menu up — 复制 转发 收藏 删除 多选 over 引用 提醒 连续朗读 翻译 搜一搜 —
    /// and 「转发」 not read on its window: the forward given up twice): `word` as menuItem finds it; else a piece of its
    /// length with half its characters or more right and no other menu word (one character slipped); else, for 转发,
    /// the middle between 复制 and the item after 转发 on that row (收藏 on WeChat, 引用 on WeCom: 11-28 d-sheet g07 and
    /// N70b's measures).
    static func menuItemLoose(_ rows: [[Piece]], _ word: String, in band: ClosedRange<Double>) -> CGPoint? {
        if let at = menuItem(rows, word, in: band) { return at }
        func bare(_ p: Piece) -> String { p.text.filter { !$0.isWhitespace } }
        let items = rows.joined().filter { band.contains(Double($0.box.midY)) }
        let want = Array(word)
        if let p = items.first(where: { p in
            let t = Array(bare(p))
            guard t.count == want.count, !menuWords.contains(where: { $0 != word && bare(p).contains($0) }) else { return false }
            return zip(t, want).filter { $0 == $1 }.count * 2 >= want.count
        }) {
            return CGPoint(x: p.box.midX, y: p.box.midY)
        }
        guard word == "转发", let copy = items.first(where: { ["复制", "拷贝"].contains(bare($0)) }),
              let next = items.filter({ p in
                  abs(Double(p.box.midY - copy.box.midY)) < 0.01 && Double(p.box.midX - copy.box.midX) > 0.03
                      && ["收藏", "引用"].contains(bare(p))
              }).min(by: { $0.box.midX < $1.box.midX }) else { return nil }
        return CGPoint(x: (Double(copy.box.midX) + Double(next.box.midX)) / 2, y: Double(copy.box.midY))
    }

    /// 198: the short words read in a menu's band, for the log when an item is not found there.
    static func menuWordsRead(_ rows: [[Piece]], in band: ClosedRange<Double>) -> String {
        rows.joined().filter { band.contains(Double($0.box.midY)) && $0.text.count <= 8 }
            .sorted { abs(Double($0.box.midY - $1.box.midY)) < 0.01 ? $0.box.minX < $1.box.minX : $0.box.midY < $1.box.midY }
            .map { String(format: "%@@%.2f,%.2f", $0.text, Double($0.box.midX), Double($0.box.midY)) }.joined(separator: " ")
    }

    /// WeChat's page for a link it will not open: 「如需浏览，请长按网址复制后使用浏览器访问」 (measured 11-27, a Douyin link).
    /// 208 (Echo 207 11-29 17:52, WeCom: Douyin's share opened in WeCom's own browser, which showed 「不支持跳转外部应用 /
    /// 该网页请求跳转到外部应用，不支持此操作」 — 29 characters read and told for the page): WeCom refusing the page's jump.
    /// 210: an address of an app's share — its page jumps on to the app (WeCom refuses it: 「不支持跳转外部应用」).
    static func appShareLink(_ url: String) -> Bool {
        let u = url.lowercased()
        return ["douyin.com", "iesdouyin", "kuaishou", "chenzhongtech", "xhslink", "xiaohongshu", "weibo", "bilibili", "b23.tv"].contains { u.contains($0) }
    }

    static func jumpRefused(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t.contains("不支持跳转外部应用") || t.contains("请求跳转到外部应用")
        }
    }

    /// 208 (Echo 207 11-29, WeCom: an article looked at while it loaded — a spinner and 「在看」 told for its content): a page
    /// still loading — a loading word on it, or hardly any words. (pageLoading is Safari's: its address bar's own word.)
    static func pageStillLoading(_ rows: [[Piece]]) -> Bool {
        if rows.joined().contains(where: { p in ["加载中", "正在加载", "loading"].contains { p.text.lowercased().contains($0) } }) { return true }
        return pageText(rows, from: 0.04, most: 500).count < 60
    }

    static func linkBlocked(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t.contains("如需浏览") || t.contains("用浏览器访问") || t.contains("长按网址复制")
        }
    }

    /// The address on a page, read loosely (11-27 the same line read 「nttps://.douyin.com/…」 and 「https://v.aouyin.com/…」:
    /// it is pressed, never copied off the OCR).
    static func addressLine(_ rows: [[Piece]]) -> Piece? {
        rows.joined().filter { p in
            let t = p.text.lowercased()
            return t.contains("://") || t.range(of: #"[a-z0-9\-]+\.(com|cn|net|org|io|me|tv)(/|$)"#, options: .regularExpression) != nil
        }.max { $0.box.width < $1.box.width }
    }

    /// Safari over the whole screen: its name in the status bar, or an address bar's domain at the top.
    /// 190 (N29): with `link` (the address Echo opened), its domain in the address bar counts too (「baidu.com」 for
    /// 「www.baidu.com」, a letter misread or 「m.」 before it allowed).
    static func safariShown(_ rows: [[Piece]], link: String? = nil) -> Bool {
        // a domain as compared: no scheme, no 「www.」, nothing from its first 「/」, letters and digits only
        func host(_ s: String) -> String {
            var t = s.lowercased()
            for head in ["https://", "http://", "www."] where t.hasPrefix(head) { t.removeFirst(head.count) }
            return String(t.prefix { $0 != "/" }).filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        }
        let key = link.flatMap { url(in: $0) }.map(host) ?? ""
        return rows.joined().contains { p in
            guard Double(p.box.midY) < 0.08 else { return false }
            if p.text.lowercased().contains("safari") { return true }
            let seen = host(p.text.trimmingCharacters(in: .whitespaces))
            guard key.count >= 4, seen.count >= 4 else { return false }
            return seen.contains(key) || key.hasSuffix(seen) || sameLink(key, seen)
        }
    }

    /// 190 (N29): a copy in a long-press menu: the bubble's 「复制」, a link's own 「复制链接」/「复制网址」, or iOS's 「拷贝」.
    static func copyItem(_ rows: [[Piece]]) -> CGPoint? {
        button(rows, "复制链接") ?? button(rows, "复制网址") ?? menuItem(rows, "复制") ?? menuItem(rows, "拷贝")
    }

    /// 190 (N29): the address as read, opened by Echo in Safari (x-safari-, whatever the default browser): only a place
    /// to start, the copied address is pasted over it. 「www.…」 gets https://.
    static func safariURL(_ address: String) -> URL? {
        let a = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !a.isEmpty, !a.contains(" ") else { return nil }
        let full = a.lowercased().hasPrefix("http://") || a.lowercased().hasPrefix("https://") ? a : "https://" + a
        return URL(string: "x-safari-" + full)
    }

    // MARK: messages with no words of their own, as lines

    /// 188 (11-27 note: 「沒有文字的訊息（影片、語音、圖片）也要成為一行（例如「[视频] 0:09」），不能只靠列表預覽補最新
    /// 一則」): a window's pieces with its voice notes, videos and pictures as lines of their own: 「[语音] 4"」 (a length on a
    /// bubble, or WeChat's 「转文字」 beside one), 「[视频] 0:09」 (a length label off the middle), 「[图片]」 (a block of picture
    /// beside someone's avatar). The words OCR read off a picture or a video are not lines; neither is a voice note's
    /// speaker read as a stray sign. Read every time the chat is, so the history knows them, a new one is reported and
    /// looked at (paneRead → XiaoLanMediaRead), in an open chat too.
    static func withMedia(_ pieces: [WatchOCR.Piece], _ px: WatchOCR.Pixels, top: Double, bottom: Double) -> [WatchOCR.Piece] {
        var out: [WatchOCR.Piece] = []
        var voiceRows: [Double] = []
        func onVoiceRow(_ y: Double) -> Bool { voiceRows.contains { abs($0 - y) < 0.02 } }
        // voice: lengths first, then WeChat's 转文字 where no length was read on that row
        for p in pieces {
            guard let s = voiceSeconds(p.text) else { continue }
            out.append(WatchOCR.Piece(text: "[语音] \(s)\"", box: p.box, kind: p.kind == .mine ? .mine : .theirs))
            voiceRows.append(Double(p.box.midY))
        }
        for p in pieces {
            let t = p.text.filter { !$0.isWhitespace }
            guard t.contains("转文字"), !t.contains("取消"), t.count <= 6, !onVoiceRow(Double(p.box.midY)) else { continue }
            let note = CGRect(x: 0.16, y: Double(p.box.minY), width: 0.08, height: Double(p.box.height))
            out.append(WatchOCR.Piece(text: "[语音]", box: note, kind: .theirs))
            voiceRows.append(Double(p.box.midY))
        }
        // videos: their length labels; pictures: blocks beside an avatar, with no label in them
        var videos: [CGRect] = []
        for p in pieces {
            guard let s = clockSeconds(p.text), s > 0, abs(Double(p.box.midX) - 0.5) > 0.06, Double(p.box.height) < 0.016 else { continue }
            out.append(WatchOCR.Piece(text: "[视频] \(clock(s))", box: p.box, kind: Double(p.box.midX) < 0.5 ? .theirs : .mine))
            videos.append(p.box)
        }
        let blocks = pictureBlocks(px, pieces: pieces, top: top, bottom: bottom)
        let pictures = blocks.filter { b in !videos.contains { v in b.insetBy(dx: -0.05, dy: -0.05).contains(CGPoint(x: v.midX, y: v.midY)) } }
        for b in pictures {
            let label = channelsAuthor(pieces, in: b).map { "[视频号] \($0)" } ?? "[图片]"  // 192 (N43)
            out.append(WatchOCR.Piece(text: label, box: CGRect(x: Double(b.minX), y: Double(b.minY), width: 0.08, height: 0.02), kind: .theirs))
        }
        let covered = blocks  // a video's thumbnail is one of them; words on one not found are .other, never lines anyway
        // 198 (B13/B17): a shared card or a contact's card is one line; the words on it are none of their own
        let cards = cardLines(pieces.filter { p in !covered.contains { $0.contains(CGPoint(x: p.box.midX, y: p.box.midY)) } },
                              px, top: top, bottom: bottom)
        out += cards.lines
        for p in pieces {
            if cards.used.contains(p.box) { continue }
            if voiceSeconds(p.text) != nil { continue }
            let t = p.text.filter { !$0.isWhitespace }
            if t.contains("转文字"), !t.contains("取消"), t.count <= 6 { continue }
            if clockSeconds(p.text) != nil, videos.contains(p.box) { continue }
            let centre = CGPoint(x: p.box.midX, y: p.box.midY)
            if p.kind != .grey, covered.contains(where: { $0.contains(centre) }) { continue }  // words on a picture
            if p.kind != .grey, p.kind != .mine, onVoiceRow(Double(p.box.midY)),
               p.text.filter({ $0.isLetter || $0.isNumber }).count <= 2 { continue }  // a voice note's speaker
            out.append(p)
        }
        return out
    }

    // MARK: 198 cards (user 11-28: 名片回報「[名片] 名字」就好；公眾號文章、分享卡片要點開讀)

    /// 198: where someone's bubble starts on the row `y`: from `x0` (white, just left of its words) leftward over its
    /// white padding to its edge, the chat's grey (237; WeCom's 236 237 241) beyond it (WeChat's edge 0.171 of the
    /// window, 11-28 d2; the avatar never looked at). Nil when `x0` is not white or no grey is beyond (a picture).
    static func bubbleLeft(_ px: WatchOCR.Pixels, y: Double, from x0: Double) -> Double? {
        func white(_ x: Double) -> Bool { let (r, g, b) = px.rgb(x, y); return min(r, g, b) >= 246 }
        guard white(x0) else { return nil }
        var at = x0, v = x0, miss = 0
        while miss < 2, v > 0.1 {
            v -= 0.003
            if white(v) { (at, miss) = (v, 0) } else { miss += 1 }
        }
        let (r, g, b) = px.rgb(at - 0.008, y)
        guard min(r, g, b) >= 222, min(r, g, b) < 246, max(r, g, b) - min(r, g, b) <= 10 else { return nil }
        return at
    }

    /// 198: a bubble's white up and down from `y` along the column `x` (inside its left padding) until the chat's grey
    /// between messages; two samples off white let by (JPEG). Nil when `x, y` is not white.
    static func whiteSpan(_ px: WatchOCR.Pixels, x: Double, y: Double, top: Double, bottom: Double) -> ClosedRange<Double>? {
        func white(_ v: Double) -> Bool { let (r, g, b) = px.rgb(x, v); return min(r, g, b) >= 246 }
        guard white(y) else { return nil }
        func reach(_ step: Double) -> Double {
            var at = y, v = y, miss = 0
            while miss <= 2 {
                v += step
                guard v > top, v < bottom else { break }
                if white(v) { (at, miss) = (v, 0) } else { miss += 1 }
            }
            return at
        }
        let (up, down) = (reach(-0.002), reach(0.002))
        return min(up, y)...max(down, y)
    }

    /// 198: a file's size on its card (「21K」, 「12KB」, 「1.2 MB」).
    static func sizeLabel(_ text: String) -> Bool {
        text.filter { !$0.isWhitespace }.range(of: #"^\d+(\.\d+)?[KMG]B?$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// 198: one bubble's words, top first, with their heights, as one line, or nil when it is a plain message:
    /// - its last words 「个人名片」: 「[名片] 名字」 (Echo 197 11-28, B17; its page only offers 添加到通讯录: never opened);
    /// - three or more words of two sizes in a tall bubble (an article's title over its cover's or summary's small print
    ///   and its account, 11-28 d2: three garbled messages before, B13): 「[链接] 标题」, the title its biggest words from
    ///   the top. A bubble with an address, a file, a voice note or a quote is read its own way.
    static func cardLine(_ items: [(text: String, height: Double)], spanHeight: Double, quoted: Bool, picture: Bool = false,
                         inks: [Int] = []) -> String? {
        let words = items.map { (t: $0.text.trimmingCharacters(in: .whitespaces), h: $0.height) }.filter { !$0.t.isEmpty }
        // 205 (Echo 204 11-29 14:39: a 公众号 card whose picture was pale — 「10句含金量贼高的提示词…」 — told by neither its
        // picture nor its sizes, reported as plain words and never opened; measured on it: the title's ink 18–20, its
        // summary's and its account's 106–108): a title in black over two lines or more in grey ink is a card's
        // (`inks`: each line's, 0 black, 1 grey, 2 neither)
        if !quoted, inks.count == items.count, items.count >= 3, spanHeight >= 0.07, inks.first == 0,
           inks.filter({ $0 == 1 }).count >= 2,
           !items.contains(where: { url(in: $0.text) != nil || fileName($0.text) != nil || voiceSeconds($0.text) != nil || sizeLabel($0.text) }) {
            let title = zip(items, inks).prefix { $0.1 == 0 }.prefix(2).map { $0.0.text.trimmingCharacters(in: .whitespaces) }.joined()
            if title.count >= 2 { return "[链接] \(title.prefix(60))" }
        }
        // (a quote is told by its box, not by a colon: a cover's 「10:08」 is none)
        guard words.count >= 2, !quoted else { return nil }
        if let last = words.last, ["个人名片", "個人名片"].contains(last.t.filter { !$0.isWhitespace }) {
            // 202 (Echo 201 11-28 21:00: WeCom's card read 「•微信 方舱科技」): its 「@微信」 tag is no part of the name
            let name = words.dropLast().map { $0.t }.joined(separator: " ")
                // 203 (Echo 202 11-29 01:05: the tag read 「●微信」 and 「喝微信」): any one mark before it
                .replacingOccurrences(of: #"^.?\s*微信\s*"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            return name.isEmpty || words.count > 4 || name.count > 40 ? nil : "[名片] \(name)"
        }
        // 202 (Echo 201 11-28 21:00: a 公众号 link card — title, summary a little smaller, a picture at its right, 易博通eSender
        // under it — not told by size): a colour picture in the bubble beside the words is a card's; its title the first
        // line or two of its biggest words
        if picture, words.count >= 2, spanHeight >= 0.07,
           !words.contains(where: { url(in: $0.t) != nil || fileName($0.t) != nil || voiceSeconds($0.t) != nil || sizeLabel($0.t) }) {
            let top = words[0].h
            let title = words.prefix(2).prefix { $0.h >= 0.85 * top }.map { $0.t }.joined()
            if title.count >= 2 { return "[链接] \(title.prefix(60))" }
        }
        guard words.count >= 3, spanHeight >= 0.09,
              !words.contains(where: { url(in: $0.t) != nil || fileName($0.t) != nil || voiceSeconds($0.t) != nil || sizeLabel($0.t) }),
              let tall = words.map({ $0.h }).max(), tall > 0,
              // small print, not a stray mark OCR boxed small (a lone 「，」 in a long message): six characters or more
              words.filter({ $0.h < 0.62 * tall }).map({ $0.t.count }).reduce(0, +) >= 6,
              let first = words.firstIndex(where: { $0.h >= 0.8 * tall }) else { return nil }
        var title = ""
        for w in words[first...] {
            guard w.h >= 0.8 * tall, title.count < 60 else { break }
            title += w.t
        }
        return title.count >= 2 ? "[链接] \(title.prefix(60))" : nil
    }

    /// 198: the shared cards and contact cards among someone's words on the window, as lines (at each card's first
    /// words), and the boxes of the words they took.
    static func cardLines(_ pieces: [WatchOCR.Piece], _ px: WatchOCR.Pixels, top: Double, bottom: Double)
        -> (lines: [WatchOCR.Piece], used: [CGRect]) {
        var lines: [WatchOCR.Piece] = [], used: [CGRect] = [], seen: [ClosedRange<Double>] = []
        // words on a white bubble read .theirs; a name beside a card's own picture (名片's) reads by the picture's colour
        // (.other or .grey): taken by where it is, in the bubble's white span
        let theirs = pieces.filter { $0.kind != .mine && (0.12...0.62).contains(Double($0.box.minX)) }
            .sorted { $0.box.minY < $1.box.minY }
        for p in theirs where p.kind == .theirs && !seen.contains(where: { $0.contains(Double(p.box.midY)) }) {
            guard let left = bubbleLeft(px, y: Double(p.box.midY), from: Double(p.box.minX) - 0.004),
                  // 0.02 in: past the bubble's tail toward the avatar by its first line (d2: the edge 0.162 there, 0.175 under)
                  let span = whiteSpan(px, x: left + 0.02, y: Double(p.box.midY), top: top, bottom: bottom) else { continue }
            seen.append(span)
            let inside = theirs.filter { span.contains(Double($0.box.midY)) && Double($0.box.minX) > left - 0.005 }
            // WeCom's quote box in a bubble (N73): 「名字：…」 on its 248 grey; a card's cover is off-white too (249–252,
            // d2), so the grey alone is no quote
            let quoted = inside.contains { quoteHead($0.text) && onQuote($0.box, px) }
            guard let line = cardLine(inside.map { (text: $0.text, height: Double($0.box.height)) },
                                      spanHeight: span.upperBound - span.lowerBound, quoted: quoted,
                                      picture: colourPicture(px, in: span, from: left) || pictureBlock(px, in: span, from: left),
                                      inks: inside.map { ink(px, $0.box) }),
                  let head = inside.first else { continue }
            lines.append(WatchOCR.Piece(text: line, box: CGRect(x: Double(head.box.minX), y: Double(head.box.minY), width: 0.08, height: 0.02),
                                        kind: .theirs))
            used += inside.map(\.box)
        }
        return (lines, used)
    }

    /// 205: the ink of words, by the darkest of a grid over their box: 0 black (under 70; measured 18–60), 1 a neutral
    /// grey (95–170; a card's summary measured 106–108), 2 neither (a blue address, pale words).
    static func ink(_ px: WatchOCR.Pixels, _ box: CGRect) -> Int {
        var darkest = (luma: 255, spread: 0)
        for fy in [0.3, 0.45, 0.6, 0.75] {
            var x = Double(box.minX) + 0.002
            while x < Double(box.maxX) - 0.002 {
                let (r, g, b) = px.rgb(x, Double(box.minY) + fy * Double(box.height))
                let luma = (r * 3 + g * 6 + b) / 10
                if luma < darkest.luma { darkest = (luma, max(r, g, b) - min(r, g, b)) }
                x += 0.003
            }
        }
        if darkest.luma < 70 { return 0 }
        return (95...170).contains(darkest.luma) && darkest.spread <= 25 ? 1 : 2
    }

    /// 202: a colour picture in someone's bubble at its right (a link card's thumbnail): of a grid over 0.5–0.85 across in
    /// the bubble's height, a share of 15 % or more in colour (a channel 30 apart from another).
    static func colourPicture(_ px: WatchOCR.Pixels, in span: ClosedRange<Double>, from left: Double) -> Bool {
        var n = 0, colour = 0
        for y in stride(from: span.lowerBound + 0.01, to: span.upperBound - 0.01, by: 0.004) {
            for x in stride(from: max(left + 0.3, 0.5), to: 0.85, by: 0.006) {
                let (r, g, b) = px.rgb(x, y)
                n += 1
                if max(r, g, b) - min(r, g, b) > 30 { colour += 1 }
            }
        }
        return n > 0 && Double(colour) / Double(n) >= 0.15
    }

    /// 203 (Echo 202 11-29 00:37: a 公众号 card whose picture was a dark photo of a chip — little colour — not told for a
    /// card, its words reported as a plain line, never opened): a block of picture at the bubble's right, of any colour —
    /// 0.06 of the window across or more of columns that are 35 % or more not white over the bubble's height (words are
    /// thinner: a column through lines of text ~20 %).
    /// 242 (Echo 241 on the iPad, 12-10 05:26, 企微测试群: 辅助触控's grey button, by the screen's right edge, lay over the
    /// right end of a long white bubble of words — filled columns from 0.82 of the window to the scan's end, 0.08 —
    /// 「a picture」, the bubble a link card, 13 s spent clicking it, and the next one, read 「a little differently」,
    /// dropped as read before): a run still going at the scan's right end is not a card's picture (a card's ends at
    /// ~0.77 of the window, white after it, inside its bubble).
    static func pictureBlock(_ px: WatchOCR.Pixels, in span: ClosedRange<Double>, from left: Double) -> Bool {
        var run = 0, best = 0
        for x in stride(from: max(left + 0.3, 0.5), to: 0.9, by: 0.005) {
            var n = 0, filled = 0
            for y in stride(from: span.lowerBound + 0.005, to: span.upperBound - 0.005, by: 0.003) {
                let (r, g, b) = px.rgb(x, y)
                n += 1
                if (r * 3 + g * 6 + b) / 10 < 200 || max(r, g, b) - min(r, g, b) > 30 { filled += 1 }
            }
            if n > 0, Double(filled) / Double(n) >= 0.35 { run += 1 } else { best = max(best, run); run = 0 }
        }
        return Double(best) * 0.005 >= 0.06
    }

    /// 218: a page opened by a card's click whose title is a file's name the card's title does not hold: the file
    /// under the card was clicked, not the card (the chat moved up meanwhile).
    static func fileOpenedFor(card title: String, pageTitle: String) -> Bool {
        guard let name = fileName(pageTitle) else { return false }
        let stem = plain((name as NSString).deletingPathExtension)
        return stem.count >= 2 && !plain(title).contains(String(stem.prefix(8)))
    }

    /// 198: the title a card's line names (「[链接] 标题」 with no address), nil for any other line.
    static func cardTitle(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.hasPrefix("[链接]"), url(in: t) == nil else { return nil }
        let title = t.dropFirst("[链接]".count).trimmingCharacters(in: .whitespaces)
        return title.isEmpty ? nil : title
    }

    /// 277: the words of a private chat wait for what came with them; a group's do not (its lines are many people's), nor
    /// does the owner's own hand.
    static func wordsWait(group: Bool, jobs: Int, byHand: Bool) -> Bool { !group && jobs > 0 && !byHand }
    /// What was seen goes over the words, in the order it was looked at: the words are mostly about it.
    static func seenBeforeWords(_ held: [ReadMessage], _ seen: ReadMessage) -> [ReadMessage] {
        let at = held.lastIndex { kind(of: $0.text) != nil }.map { $0 + 1 } ?? 0
        return Array(held[..<at]) + [seen] + Array(held[at...])
    }

    /// 276 (小藍 274 on the iPad, 12-29 07:25 Taipei, the owner's forwarded 「群聊的聊天记录」: its keyboard put down, the
    /// window read once more, and the card on it 「没在聊天里找到」): the title is read off the screen twice, and had to come
    /// out the same letter for letter. The start of the title with one letter read another way (two in a line of twelve or
    /// more), a line of five or more, as long as the title's own first line can be.
    static func cardTitleAlike(_ line: String, _ title: String) -> Bool {
        let t = Array(line.filter { !$0.isWhitespace }), want = Array(title.filter { !$0.isWhitespace })
        guard t.count >= 5, t.count <= want.count else { return false }
        return zip(t, want).filter { $0 != $1 }.count <= (t.count >= 12 ? 2 : 1)
    }

    /// 198: where to click a card on the window: its first title words (the start of `title`), the `rank`-th from the
    /// newest; window fractions.
    static func cardSpot(_ rows: [[Piece]], title: String, rank: Int) -> CGPoint? {
        let want = title.filter { !$0.isWhitespace }
        let there = rows.joined().filter { (0.12...0.62).contains(Double($0.box.minX)) && (0.08...0.93).contains(Double($0.box.midY)) }
            .sorted { $0.box.midY > $1.box.midY }
        var hits = there.filter { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t.count >= 3 && want.hasPrefix(t)
        }
        // 276: none read just as before — one a letter off (cardTitleAlike)
        if hits.isEmpty { hits = there.filter { cardTitleAlike($0.text, want) } }
        guard let p = rank < hits.count ? hits[rank...].first : hits.first else { return nil }
        return CGPoint(x: p.box.midX, y: p.box.midY)
    }

    /// A message beside someone's avatar (the window's left strip) that is a block of picture rather than a bubble of
    /// words: at least 0.12 wide and 0.06 tall, under half of it a bubble's plain colour (white, WeChat's green, WeCom's
    /// blue). Its top is level with the avatar's, under the sender's name in a group.
    /// 218 (user 12-02 22:00: 「轉賬什么的，也不用你點」 — calls, red packets and transfers are left alone): a red packet's or a
    /// transfer's bubble — orange, little of a bubble's plain colour, its words on the orange — takes a picture's place;
    /// its words tell it (any part of them, read on or by the block), and it is never a picture to click.
    /// 219: WeChat's notice over a chat when a voice note has no words it can write out.
    static let noWordsHeard = "未识别到文字"
    static func noWordsToast(_ pieces: [Piece]) -> Bool {
        pieces.contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t.contains("未识别到文字") || t.contains("未識別到文字")
        }
    }

    static let moneyWords = ["红包", "紅包", "恭喜发财", "恭喜發財", "大吉大利", "转账", "轉賬", "转帐", "轉帳", "收款", "已收款", "已领取", "已領取",
                             "已被领完", "已被領完", "专属红包", "拼手气", "拼手氣", "￥", "¥", "企业红包", "企業紅包"]
    static func moneyBlock(_ pieces: [WatchOCR.Piece], in r: CGRect) -> Bool {
        let around = r.insetBy(dx: -0.01, dy: -0.02)
        return pieces.contains { p in
            around.contains(CGPoint(x: p.box.midX, y: p.box.midY)) && moneyWords.contains { p.text.contains($0) }
        }
    }

    static func pictureBlocks(_ px: WatchOCR.Pixels, pieces: [WatchOCR.Piece], top: Double, bottom: Double, lenient: Bool = false) -> [CGRect] {
        var blocks: [CGRect] = []
        func consider(_ start: Double, cut: Bool) {
            guard let r = block(px, from: start, bottom: bottom), r.width >= 0.12, r.height >= 0.06, !moneyBlock(pieces, in: r),  // 218
                  !cut || (Double(r.minX) < 0.25 && Double(r.maxX) < 0.78),
                  isPicture(px, r, pieces: pieces, lenient: lenient), !blocks.contains(where: { $0.intersects(r) }) else { return }
            blocks.append(r)
        }
        // 192 (N43, Echo 191 11-27 15:45: the 视频号 card at the window's top, its avatar scrolled off, was never found):
        // a message cut by the top is looked at too — someone else's (left, short of the right side where mine end)
        consider(top, cut: true)
        var y = top
        var wasAvatar = avatarAt(px, y)
        while y < bottom - 0.06 {
            y += 0.004
            let isAvatar = avatarAt(px, y)
            defer { wasAvatar = isAvatar }
            guard isAvatar, !wasAvatar else { continue }
            var start = y
            if let name = pieces.first(where: { $0.kind == .grey && Double($0.box.minX) < 0.3 && abs(Double($0.box.minY) - y) < 0.02 }) {
                start = Double(name.box.maxY) + 0.004
            }
            consider(start, cut: false)
        }
        return blocks.sorted { $0.minY < $1.minY }
    }

    /// A block of picture, not a bubble of words: under half of it a bubble's plain colour; or (192, N48, Echo 191
    /// 11-27 16:23: a photo of a white form — a portrait, a barcode, small print — taken for a white bubble, so the
    /// chat itself went to the model) mostly white and tall, with next to no chat-sized words in it (a link's card, white
    /// too, has its title in them).
    /// 210 `lenient` (an image's job, its line already 「[图片]」): only a message of words is none — a white picture full of
    /// print (WeCom 11-30 23:14: a phone's product list, 0.58 white, its names chat-sized) is one all the same.
    static func isPicture(_ px: WatchOCR.Pixels, _ r: CGRect, pieces: [WatchOCR.Piece], lenient: Bool = false) -> Bool {
        // 208 (Echo 207 11-29 17:49 and 18:14, WeChat: an image's job clicked a link's card — its cover picture took its
        // white under half — and a share's bubble; the article they opened was told for the picture; measured on that
        // chat: the cards' and the share's chat-sized words 0.66–0.77 of their height, the phone screenshot's 0): words
        // of a chat's size over a quarter of it, and it is a message of words
        // 208 review (measured on that chat 11-29: of the 83 rows through the link's card 12 cut a block's right edge
        // short on its title's letters — a strip 0.125 wide down the card, none of its lines' middles in it, so 「no
        // words」 and a picture; the click at the strip's middle opened the article): words count when they reach into
        // the block (chatWordsShare), and only words on a bubble's own colour (a card's, a share's) make it a message —
        // a poster's big letters sit on its picture
        if chatWordsShare(pieces.filter { $0.kind == .theirs || $0.kind == .mine }, in: r) >= 0.25 { return false }
        if lenient { return true }  // 210
        if bubbleShare(px, r) < 0.5 { return true }
        // 211 (Echo 210 11-30 00:52, WeChat: a screenshot of a page of specs sent, 「基本参数」 its chat-sized title — 0.11 of
        // it in chat-sized words, over the 0.1 a white picture may hold — taken for a bubble of words; its print reported as
        // five messages 「素4N口INeeC」, 「基本参数 新入KIEVIA…」, and the picture never looked at): a white block none of whose
        // words sit on a bubble's own white (its paper a grey) is a picture; a bubble's or a card's words sit on the white
        // (0.69–0.77 measured there)
        if Double(r.height) >= 0.1, chatWordsShare(pieces.filter { $0.kind == .theirs || $0.kind == .mine }, in: r) < 0.05 { return true }
        return Double(r.height) >= 0.1 && chatWordsShare(pieces, in: r) < 0.1
    }

    /// 208 review (Echo 207 11-29 17:49: the image's job took the video's thumbnail over it — the lowest 「picture」 in
    /// view, the phone's screenshot not found — and the video's frame was told for the image): the pictures an image's
    /// job may open — pictureBlocks without the videos' thumbnails (their length on them, as the chat's lines tell them).
    static func photoBlocks(_ px: WatchOCR.Pixels, pieces: [WatchOCR.Piece], top: Double, bottom: Double, lenient: Bool = false) -> [CGRect] {
        let lengths = pieces.filter { p in
            guard let s = clockSeconds(p.text), s > 0 else { return false }
            return abs(Double(p.box.midX) - 0.5) > 0.06 && Double(p.box.height) < 0.016
        }.map(\.box)
        return pictureBlocks(px, pieces: pieces, top: top, bottom: bottom, lenient: lenient).filter { b in
            !lengths.contains { v in b.insetBy(dx: -0.05, dy: -0.05).contains(CGPoint(x: v.midX, y: v.midY)) }
        }
    }

    /// 209 (Echo 208 11-29 20:59, WeChat: a file card clicked for a picture opened its page — 「全新行车记录仪.docx / 文件大小：
    /// 305KB / 预览 / 下载 / 14天内可以预览和下载」): a file's own page, 预览 in its lower part and 下载 on it.
    static func filePage(_ rows: [[Piece]]) -> Bool {
        button(rows, "预览", top: 0.4) != nil && rows.joined().contains { $0.text.filter { !$0.isWhitespace } == "下载" }
    }

    /// 208: a dialog over the window asking to go on (WeChat's 「即将打开公众号…的内容」 取消 / 允许) — no picture viewer.
    static func goOnDialog(_ rows: [[Piece]]) -> Bool {
        let all = Array(rows.joined())
        func bare(_ p: Piece) -> String { p.text.filter { !$0.isWhitespace } }
        if all.contains(where: { bare($0).hasPrefix("即将打开") }) { return true }
        let allow = all.filter { bare($0) == "允许" }, cancel = all.filter { bare($0) == "取消" }
        return allow.contains { a in cancel.contains { c in abs(Double(a.box.midY - c.box.midY)) < 0.02 } }
    }

    /// The share of a block's height under words of a chat's size (0.013 of the window tall or more; a page's print in
    /// a photo is half that): a bubble of words is most of it.
    static func chatWordsShare(_ pieces: [WatchOCR.Piece], in r: CGRect) -> Double {
        // 208 review: a line counts when its middle is level with the block and it reaches into it from either side
        let spans = pieces.filter { p in
            guard Double(p.box.height) >= 0.013 else { return false }
            let level = p.box.midY >= r.minY && p.box.midY <= r.maxY
            let reaches = p.box.maxX > r.minX && p.box.minX < r.maxX
            return level && reaches
        }.map { (Double($0.box.minY), Double($0.box.maxY)) }.sorted { $0.0 < $1.0 }
        var covered = 0.0, end = Double(r.minY)
        for (a, b) in spans {
            let s = max(a, end)
            if b > s { covered += b - s; end = b }
        }
        return r.height > 0 ? covered / Double(r.height) : 0
    }

    /// 192 (N43, a 视频号 card, 11-27 15:45: a photo, its author over its bottom left — 「凶露露Iulu0517」, the icon read as
    /// a sign — nothing else written on it): the author, a name with a handle's letters or digits; else nil.
    static func channelsAuthor(_ pieces: [WatchOCR.Piece], in block: CGRect) -> String? {
        let inside = pieces.filter { block.contains(CGPoint(x: $0.box.midX, y: $0.box.midY)) && !plain($0.text).isEmpty }
        guard (1...2).contains(inside.count), let p = inside.max(by: { $0.box.midY < $1.box.midY }),
              Double(block.maxY) - Double(p.box.midY) < 0.05, Double(p.box.minX) - Double(block.minX) < 0.06 else { return nil }
        let name = String(p.text.drop(while: { !($0.isLetter || $0.isNumber) }))
        let n = plain(name)
        guard (3...24).contains(n.count), n.contains(where: { $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return name
    }

    /// An avatar in the window's left strip at this height: colour, or light and dark side by side.
    static func avatarAt(_ px: WatchOCR.Pixels, _ y: Double) -> Bool {
        var lo = 255, hi = 0
        for i in 0..<12 {
            let (r, g, b) = px.rgb(0.015 + Double(i) * 0.01, y)
            if max(r, g, b) - min(r, g, b) > 40 { return true }
            let l = (r * 3 + g * 6 + b) / 10
            (lo, hi) = (min(lo, l), max(hi, l))
        }
        return hi - lo > 45
    }

    static func isBackground(_ c: (Int, Int, Int)) -> Bool { WatchOCR.kind(of: c) == .grey }

    /// 193 (Echo 193 11-27 21:14: a lone 「1」 gave OCR no words, and counting lines reached an old message): the tops of
    /// the avatars of others' messages (the window's left strip, avatarAt), lowest first, between `top` and `bottom`;
    /// each message of theirs has its own (measured on the iPad: WeChat 10–20 and WeCom 13–17, quote, voice, link, 1, 2
    /// all one each; a voice note's words under it none).
    /// 198 (B13): others' lines under one avatar (from its top down to the next avatar's) joined into one message, in
    /// their order; mine, and lines over the first avatar seen (theirs scrolled off), as they are.
    static func oneLinePerAvatar(_ lines: [WatchReport.Line], tops: [Double]) -> [WatchReport.Line] {
        let sorted = tops.sorted()
        guard !sorted.isEmpty else { return lines }
        var out: [WatchReport.Line] = []
        var lastAvatar: Int?
        for l in lines {
            guard !l.mine, let y = l.y, let a = sorted.lastIndex(where: { $0 <= y + 0.012 }) else {
                out.append(l)
                lastAvatar = nil
                continue
            }
            if let last = out.last, !last.mine, lastAvatar == a, last.sender == l.sender {
                var joined = last
                joined.text += " " + l.text
                out[out.count - 1] = joined
            } else {
                out.append(l)
            }
            lastAvatar = a
        }
        return out
    }

    static func avatarTops(_ px: WatchOCR.Pixels, top: Double = 0.09, bottom: Double) -> [Double] {
        var tops: [Double] = []
        let step = 1.0 / Double(px.h)
        var y = bottom - step
        var runEnd: Double?
        while y > top {
            if avatarAt(px, y) {
                if runEnd == nil { runEnd = y }
            } else if let end = runEnd {
                let start = y + step
                if end - start >= 0.02 { tops.append(start) }
                runEnd = nil
            }
            y -= step
        }
        return tops
    }

    /// 195 (N76, Echo 194 11-28 00:12: WeCom's mark said 2, 「1」's avatar was counted but OCR gave the lone 「1」 no words,
    /// so only 「2」 was reported): others' messages whose avatar has no line read beside it, their bubble read as digits
    /// (XiaoLanBadge.bubbleDigits); each one's digits and the top of their ink, lowest first. A picture, a sticker or a
    /// bubble of words OCR missed is no digits: nothing.
    static func unreadDigits(_ px: WatchOCR.Pixels, tops: [Double], lines: [WatchReport.Line], bottom: Double) -> [(text: String, y: Double)] {
        tops.compactMap { avatar -> (text: String, y: Double)? in
            // N84: from its bubble's top (a group's name row is between the avatar's top and it)
            let top = bubbleTop(px, from: avatar)
            let read = lines.contains { l in !l.mine && (l.y.map { $0 >= top - 0.012 && $0 <= top + 0.045 } ?? false) }
            guard !read, let b = block(px, from: top, bottom: bottom), b.width > 0.02, b.height > 0.015,
                  bubbleShare(px, b) >= 0.7, let d = XiaoLanBadge.bubbleDigits(px, in: b) else { return nil }
            return (text: d.text, y: d.top)
        }
    }

    /// 195 (N84, 195's review on 测试群 of 11-28 00:12: the bubble began 0.015 under the avatar's top — its name row
    /// over it — and block's row across, 0.015 down, fell on its first white row by one pixel; a taller name row, and the
    /// name's width is measured, not the bubble's): the first row from an avatar's top, within 0.045, with a run of a
    /// bubble's white (0.02 of the window wide) right of the avatars; none, the avatar's top (a private chat's bubble
    /// starts there).
    static func bubbleTop(_ px: WatchOCR.Pixels, from top: Double) -> Double {
        let need = max(3, Int(0.02 * Double(px.w)))
        let x0 = Int(0.15 * Double(px.w)), x1 = Int(0.45 * Double(px.w))  // past the avatars (WeChat to 0.144; a white one is no bubble)
        var y = Int(top * Double(px.h))
        let last = min(px.h - 1, Int((top + 0.045) * Double(px.h)))
        while y <= last {
            var run = 0
            for x in x0..<x1 {
                let i = (y * px.w + x) * 4
                if px.bytes[i] >= 247 && px.bytes[i + 1] >= 247 && px.bytes[i + 2] >= 247 {
                    run += 1
                    if run >= need { return Double(y) / Double(px.h) }
                } else { run = 0 }
            }
            y += 1
        }
        return top
    }

    /// 195 (N85): of the digits read off bubbles, those under the last line the history goes on from (XiaoLanBatch.anchor,
    /// where this read's new lines start); one over it is an old message OCR never gave, not a new one. (Not by the words
    /// read before: 「2」 sent again is new though 「2」 was read before.) No line to go on from: under every line of mine.
    /// N88 (测试群 on the iPad 11-28 01:20: 「2」 came onto the window after the read, as 小藍's keyboard pushed the chat
    /// up, and was over my two answers when read again after the sends; under every line of mine left it out for good):
    /// with a line to go on from, my lines say nothing (an answer sent meanwhile is under what came in before it).
    @MainActor static func belowRead(_ found: [(text: String, y: Double)], lines: [WatchReport.Line], history: [WatchReport.Line]) -> [(text: String, y: Double)] {
        let floor: Double
        if let start = XiaoLanBatch.anchor(lines, history: history), start.index > 0, start.index <= lines.count,
           let y = lines[start.index - 1].y {
            floor = y
        } else {
            floor = lines.filter(\.mine).compactMap(\.y).max() ?? 0
        }
        return found.filter { $0.y > floor }
    }

    /// 195 (N76/N80): the lines read with those digits put in their places (by height on the window), each one's sender
    /// the nearest other's line over it, else `sender` (the chat's name). N81 (测试群 11-28 00:12: OWNER_NAME's 「你好」, then
    /// OWNER_WECHAT_REMARK's lone 「1」 — the line over it was another's): in a group, the name over its bubble (`rows`).
    @MainActor static func withDigits(_ lines: [WatchReport.Line], _ found: [(text: String, y: Double)], sender: String,
                           group: Bool = false, rows: [[Piece]] = []) -> [WatchReport.Line] {
        var out = lines
        for d in found {
            let named = group ? nameOver(rows, y: d.y) : nil
            let who = named ?? out.last(where: { !$0.mine && ($0.y ?? 0) < d.y })?.sender ?? sender
            let at = out.firstIndex { ($0.y ?? 0) > d.y } ?? out.count
            out.insert(WatchReport.Line(sender: who, text: d.text, mine: false, y: d.y), at: at)
        }
        return out
    }

    /// 195 (N83, 测试群 on the iPad 11-28 00:12: 「2」 went to the server as 「主人监海乐」's, its name row read with 蓝 as 监,
    /// the same name read right two rows up): a sender read once that is one character off another read more often (on
    /// the window, or `known`: the history's) is that one; names of four characters or more only (WatchReport.sameName).
    /// N89 (测试群 on the iPad 11-28 01:20: every name row of OWNER_WECHAT_REMARK read 「主人监海乐」 — small grey letters, 蓝 as 监 each
    /// time — so no name was read more often): first a name one character off one of `names` (the chats' names read off
    /// the lists, large and read right) is that name.
    /// 197 (N83's edge: a new member 「主人蓝海东」 who wrote once, beside OWNER_WECHAT_REMARK who wrote often, was taken for him):
    /// one character off counts as OCR's slip only when the two characters are ones it mixes up (on these windows: 蓝 read
    /// as 监; the rest look alike in the same way); any other difference is another person.
    static let slips: [Set<Character>] = [["蓝", "监", "篮", "藍"], ["乐", "樂"], ["己", "已", "巳"], ["未", "末"], ["土", "士"],
                                          ["人", "入", "八"], ["日", "曰"], ["王", "玉"], ["大", "太", "犬"], ["天", "夭"],
                                          ["刀", "力"], ["干", "千", "于"], ["贝", "见"], ["白", "自"], ["0", "O", "o"], ["1", "l", "I"]]
    static func ocrSlip(_ a: String, _ b: String) -> Bool {
        guard a != b, WatchReport.sameName(a, b) else { return false }
        return zip(Array(a), Array(b)).filter { $0.0 != $0.1 }.allSatisfy { p in slips.contains { $0.contains(p.0) && $0.contains(p.1) } }
    }

    static func steadySenders(_ lines: [WatchReport.Line], known: [String], names: Set<String> = []) -> [WatchReport.Line] {
        let listed = lines.map { l -> WatchReport.Line in
            guard !l.mine, !l.sender.isEmpty, !names.contains(l.sender),
                  let right = names.first(where: { ocrSlip($0, l.sender) }) else { return l }
            var fixed = l
            fixed.sender = right
            return fixed
        }
        var count: [String: Int] = [:]
        for s in listed.filter({ !$0.mine }).map(\.sender) + known where !s.isEmpty { count[s, default: 0] += 1 }
        return listed.map { l in
            guard !l.mine, count[l.sender] == 1,
                  let steady = count.filter({ $0.key != l.sender && $0.value >= 2 && ocrSlip($0.key, l.sender) })
                    .max(by: { $0.value < $1.value })?.key else { return l }
            var fixed = l
            fixed.sender = steady
            return fixed
        }
    }

    /// 195 (N81): a group's name row right over a message whose words start at `y` (as WatchOCR.lines takes a name:
    /// just right of the avatars, short; measured 11-28: OWNER_WECHAT_REMARK 0.555, its 「1」's ink from 0.579), in the list's
    /// form; nil: none read there.
    @MainActor static func nameOver(_ rows: [[Piece]], y: Double) -> String? {
        rows.joined().filter { p in
            let mid = Double(p.box.midY), t = p.text.trimmingCharacters(in: .whitespaces)
            return mid >= y - 0.04 && mid <= y - 0.008 && Double(p.box.minX) < 0.2 && Double(p.box.maxX) < 0.6
                && (1...20).contains(t.count) && !WatchReport.timeLabel(t)
        }.max { $0.box.midY < $1.box.midY }
            .map { XiaoLanPanes.listName($0.text.trimmingCharacters(in: .whitespaces)) }
    }

    /// 195 (N77, Echo 194 11-28 00:11: WeChat's 「3」, read when it came, was in no OCR piece when its answer came to be
    /// quoted — 「not on the window; replied without a quote」): a quote of one to three digits found by others' bubbles,
    /// the newest first, read as digits; its bubble's middle, or nil.
    static func digitSpot(_ px: WatchOCR.Pixels, rows: [[Piece]], quote: String) -> CGPoint? {
        let want = plain(quote)
        guard (1...3).contains(want.count), want.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        let bottom = min(px.inputTop(from: 0.3) ?? 0.93, quickBarTop(rows) ?? 1) - 0.005
        for avatar in avatarTops(px, bottom: bottom) {
            let top = bubbleTop(px, from: avatar)  // N84
            guard let b = block(px, from: top, bottom: bottom), b.width > 0.02, b.height > 0.015, bubbleShare(px, b) >= 0.7,
                  let d = XiaoLanBadge.bubbleDigits(px, in: b), d.text == want else { continue }
            // N82: on the digits themselves (~0.013 tall), never by a group's name row over the bubble
            return CGPoint(x: b.midX, y: d.top + 0.007)
        }
        return nil
    }

    /// 195 (N70b, Echo 194 11-28 00:11: WeCom's menu up, 「引用」 read in none of four looks — the pointer moved off it
    /// too — and the reply went without its quote): where 「引用」 is when its neighbours are read. WeCom's one row 复制
    /// 转发 引用 添加至 翻译 多选 (measured 11-28 00:13: 转发 0.239, 引用 0.375, 添加至 0.509 of the window); WeChat's
    /// second row 引用 提醒 连续朗读 under 收藏 背景播放 转文字 (11-27 19:57). The place one step (the menu's spacing) left of
    /// 添加至 or 提醒, nothing read there, with 转发 one step further left on its row, or another row's item right above
    /// or under it; nil otherwise (nothing clicked blind).
    /// 208 review (Echo 207 11-29 17:52 and 17:53: WeCom's menu read 「转发」 「5用」 「导入全」 … — 「引用」 as 「5用」, and
    /// 「51用」 by hand at 22:0x — something read in its place, so no slot either, and both replies went without their
    /// quote): a menu item of two or three characters ending in 「用」 is 「引用」 (no other item of either app's menus
    /// ends so: 复制 转发 收藏 删除 多选 提醒 翻译 搜一搜 连续朗读 添加至 转存 问大圆).
    static func quoteItemLoose(_ rows: [[Piece]], in band: ClosedRange<Double>) -> CGPoint? {
        rows.joined().first { p in
            let t = p.text.filter { !$0.isWhitespace }
            return band.contains(Double(p.box.midY)) && (2...3).contains(t.count) && t.hasSuffix("用")
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    static func quoteSlot(_ rows: [[Piece]], in band: ClosedRange<Double>) -> CGPoint? {
        func word(_ p: Piece) -> String { p.text.filter { !$0.isWhitespace } }
        let items = rows.joined().filter { band.contains(Double($0.box.midY)) && (1...4).contains(word($0).count) }
        // the step: the spacing of items side by side on one row (a row: middles within 0.008 of its first)
        var rowsOfItems: [[Piece]] = []
        for p in items.sorted(by: { $0.box.midY < $1.box.midY }) {
            if let first = rowsOfItems.last?.first, abs(Double(p.box.midY - first.box.midY)) <= 0.008 {
                rowsOfItems[rowsOfItems.count - 1].append(p)
            } else { rowsOfItems.append([p]) }
        }
        let gaps = rowsOfItems.flatMap { row -> [Double] in
            let xs = row.map { Double($0.box.midX) }.sorted()
            return zip(xs.dropFirst(), xs).map { $0 - $1 }.filter { $0 > 0.03 }
        }.sorted()
        guard gaps.count >= 2 else { return nil }
        let step = gaps[gaps.count / 2]
        guard step > 0.05, step < 0.3 else { return nil }
        for next in ["添加至", "提醒"] {
            guard let n = items.first(where: { word($0) == next }) else { continue }
            let y = Double(n.box.midY), x = Double(n.box.midX) - step
            guard x > 0.02 else { continue }
            let row = items.filter { abs(Double($0.box.midY) - y) < 0.01 }
            // 198 (Echo 197 11-28 06:16: WeCom's 「引用」 read 「51用」 right at its place, so the place was given up and the
            // reply went unquoted): a piece there holding 引 or 用 is 引用 misread, clicked; any other word there is not
            guard !row.contains(where: { p in
                abs(Double(p.box.midX) - x) < 0.4 * step && !word(p).contains("引") && !word(p).contains("用")
            }) else { continue }
            let forward = row.contains { word($0).contains("转发") && abs(Double($0.box.midX) - (x - step)) < 0.25 * step }
            let column = items.contains { abs(Double($0.box.midY) - y) >= 0.03 && abs(Double($0.box.midX) - x) < 0.25 * step }
            if forward || column { return CGPoint(x: x, y: y) }
        }
        return nil
    }

    /// The top of WeCom's quick bar over its input field (服务总结, 企业名片, 发起收款, 客户转账); nil: none showing.
    static func quickBarTop(_ rows: [[Piece]]) -> Double? {
        let words = ["服务总结", "企业名片", "发起收款", "客户转账", "服務總結", "企業名片", "發起收款", "客戶轉賬"]
        return rows.joined().filter { p in words.contains { p.text.contains($0) } }.map { Double($0.box.minY) }.min()
    }

    /// The message's extent from `start`: right of the avatar until the chat's grey, down until three rows of it.
    static func block(_ px: WatchOCR.Pixels, from start: Double, bottom: Double) -> CGRect? {
        // 192 (N48/N43, Echo 191 11-27 16:23: on the iPad's WeChat window the avatar ends right at 0.14, so the block
        // began on its edge, 0 wide, and no picture was ever found): past the avatar, then the gap, to the message
        func across(_ y: Double) -> (left: Double, right: Double)? {
            var x = 0.06
            while x < 0.3, !isBackground(px.rgb(x, y)) { x += 0.005 }
            while x < 0.6, isBackground(px.rgb(x, y)) { x += 0.005 }
            guard x < 0.6 else { return nil }
            let left = x
            var right = x, grey = 0
            while x < 0.86 {
                if isBackground(px.rgb(x, y)) {
                    grey += 1
                    if grey >= 3 { break }
                } else {
                    (grey, right) = (0, x)
                }
                x += 0.005
            }
            return (left, right)
        }
        // 208 (Echo 207 11-29 17:49, WeChat: a phone's screenshot sent, its top a WeChat page's grey — the chat's own grey —
        // so its row under the avatar's top began 0.1 inside it, 0.105 wide, too narrow for a picture; a card was clicked
        // for it): its edges across two rows, the widest
        guard let a = across(start + 0.015) else { return nil }
        let b = start + 0.035 < bottom ? across(start + 0.035) : nil
        let left = min(a.left, b?.left ?? a.left), right = max(a.right, b?.right ?? a.right)
        var grey = 0
        let mid = (left + right) / 2
        var yy = start, filled = start
        grey = 0
        while yy < bottom {
            if isBackground(px.rgb(mid, yy)) && isBackground(px.rgb(left + 0.01, yy)) {
                grey += 1
                if grey >= 3 { break }
            } else {
                (grey, filled) = (0, yy)
            }
            yy += 0.004
        }
        return CGRect(x: left, y: start, width: right - left, height: filled - start)
    }

    /// The share of a block in a bubble's plain colour (white, or a bubble of mine): a bubble of words is mostly that.
    static func bubbleShare(_ px: WatchOCR.Pixels, _ r: CGRect) -> Double {
        var n = 0, plainColour = 0
        for i in 1...6 {
            for j in 1...8 {
                let c = px.rgb(Double(r.minX) + Double(r.width) * Double(j) / 9, Double(r.minY) + Double(r.height) * Double(i) / 7)
                n += 1
                // 193 (N73, Echo 193 11-27 21:35: WeCom's question quoting a file — its quote box 248, in a white bubble —
                // came to 0.31 of white, was taken for a picture, and its words, the question among them, were dropped as
                // words on a picture): a quote box's light grey (240–251, neutral) is a bubble's too. Checked on Echo 191's
                // and 192's frames: of 327 pictures found only WeCom's two quote bubbles change.
                let quoteGrey = max(c.0, c.1, c.2) - min(c.0, c.1, c.2) <= 8 && min(c.0, c.1, c.2) >= 240
                if WatchOCR.kind(of: c) == .mine || (c.0 >= 250 && c.1 >= 250 && c.2 >= 250) || quoteGrey { plainColour += 1 }
            }
        }
        return Double(plainColour) / Double(n)
    }

    /// 211 (measured on the iPad 11-30 01:24: WeCom's quote of a picture clicked took the chat to that picture, its middle
    /// 0.48 of the window down — the chat's middle — tinted orange for a second): the block whose middle is nearest `y`.
    static func nearest(_ blocks: [CGRect], y: Double) -> CGRect? {
        blocks.min { abs(Double($0.midY) - y) < abs(Double($1.midY) - y) }
    }

    /// Of the same things top to bottom, the one `rank` from the bottom (0: the lowest); fewer, the lowest.
    static func pick<T>(_ items: [T], rank: Int) -> T? {
        guard !items.isEmpty else { return nil }
        return rank < items.count ? items[items.count - 1 - rank] : items.last
    }

    /// 204 (Echo 204 11-29 14:37: the new 3" note under iOS's keyboard, the old 5" one — already turned into words — the
    /// only note in view and pressed for it): with `seconds` (the job's), only notes of that length.
    static func voiceSpots(_ rows: [[Piece]], seconds: Int? = nil) -> [CGPoint] {
        pieces(rows).filter { p in voiceSeconds(p.text).map { s in seconds.map { $0 == s } ?? true } ?? false }
            .map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 211 (Echo 210 11-30 00:52, WeChat: a new 2" note, its 「转文字」 button beside it, its length not read — 「没找到语音的
    /// 泡泡」, though the chat's bottom had been told by that button): a note found by its own 「转文字」 (WeChat's, by a note
    /// not turned into words yet), `rank` from the bottom — its bubble at the button's height, at the bubble's start (every
    /// note's bubble starts by the avatar, 0.17 of the window; a 2" note's ends 0.37, the button 0.5).
    static func voiceByButton(_ rows: [[Piece]], rank: Int) -> CGPoint? {
        pick(voiceButtons(rows).filter { Double($0.x) > 0.3 }, rank: rank).map { CGPoint(x: 0.26, y: Double($0.y)) }
    }

    static func voiceButtons(_ rows: [[Piece]]) -> [CGPoint] {
        pieces(rows).filter { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t.contains("转文字") && !t.contains("取消") && t.count <= 6
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 192 (N47, Echo 191 11-27 16:21: two notes, only the older had 「转文字」 beside it, and the newer's job clicked
    /// it): this note's own 「转文字」, right of its bubble at its height; nil when it has none.
    static func voiceButton(_ rows: [[Piece]], beside bubble: CGPoint) -> CGPoint? {
        let y = Double(bubble.y)
        return voiceButtons(rows).filter { abs(Double($0.y) - y) < 0.02 && Double($0.x) > Double(bubble.x) }
            .min { abs(Double($0.y) - y) < abs(Double($1.y) - y) }
    }

    static func videoLabels(_ rows: [[Piece]]) -> [Piece] {
        pieces(rows).filter { p in
            guard let s = clockSeconds(p.text), s > 0 else { return false }
            return abs(Double(p.box.midX) - 0.5) > 0.06 && Double(p.box.height) < 0.016
        }
    }

    /// A line of a link: its address, or (191, N37) a share's own words with no address shown (Douyin's folded share).
    static func linkSpots(_ rows: [[Piece]]) -> [Piece] { pieces(rows).filter { url(in: $0.text) != nil || shareText($0.text) } }

    // MARK: 191 shares (N37, N38)

    /// 191 (N37, Echo 190 11-27 首爾 15:06: Douyin's and Kuaishou's shares came folded, 「…更多」, Douyin's address not
    /// shown at all, so neither was a link): a share's own words, its address shown or not.
    static let shareMarks = ["复制打开抖音", "复制打开快手", "打开【快手】", "去【小红书】", "打开【小红书】", "复制打开小红书",
                             "v.douyin.com", "kuaishou.com", "xhslink", "xiaohongshu.com"]
    static func shareText(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        return shareMarks.contains { t.contains($0) }
    }

    /// WeChat's fold: a long message cut, 「…更多」 at its end (OCR: 「聊赚钱.更多」, 「LENRb...更多」).
    static func folded(_ text: String) -> Bool { text.filter { !$0.isWhitespace }.hasSuffix("更多") }

    /// The lines of the bubble whose line `p` is: `p` and those just under it (a line's gap, measured 0.022 apart; the
    /// next bubble 0.05 lower).
    static func bubbleLines(_ rows: [[Piece]], from p: Piece) -> [Piece] {
        var lines = [p]
        for q in pieces(rows) where Double(q.box.minY) > Double(lines.last!.box.minY) + 0.005 {
            guard Double(q.box.minY) - Double(lines.last!.box.maxY) < 0.03,
                  abs(Double(q.box.minX) - Double(p.box.minX)) < 0.12 else { continue }
            lines.append(q)
        }
        return lines
    }

    /// The 「更多」 of a folded message whose line `p` is: the middle of the last two characters of the bubble's line
    /// that ends with it.
    static func moreSpot(_ rows: [[Piece]], from p: Piece) -> CGPoint? {
        guard let q = bubbleLines(rows, from: p).first(where: { folded($0.text) }) else { return nil }
        let n = Double(max(q.text.count, 2))
        return CGPoint(x: Double(q.box.minX) + Double(q.box.width) * (n - 1) / n, y: Double(q.box.midY))
    }

    /// 191 (N38, Echo 190 11-27: the report said Kuaishou's address, Xiaohongshu's line was clicked): the line of this
    /// job's link — its address read alike (or the start of it, cut by a fold), else its words' start — else the rank's.
    /// 192 (N38 still, N49): the line of this job's link message, chosen among messages, not lines (a share is two to
    /// four lines, each looking like a link, so a rank counted in lines landed on another share: Douyin's job clicked
    /// Kuaishou's 「打开【快手】」, 11-27 15:38; WeCom's Xiaohongshu job clicked the line under the address, 16:24):
    /// its address read alike, else its words most alike, else the rank's message. The line given is the one holding
    /// the address's own characters (an address wrapped after 「https://」 is on the next line), else the message's first.
    static func linkLine(_ rows: [[Piece]], text: String, rank: Int) -> Piece? {
        let bubbles = linkBubbles(rows)
        if let key = linkKey(text), let b = bubbles.last(where: { b in
            guard let k = b.url.flatMap(linkKey) else { return false }
            return sameLink(k, key) || (k.count >= 8 && key.hasPrefix(k)) || (key.count >= 8 && k.hasPrefix(key))
        }) { return b.line }
        let want = plain(text.replacingOccurrences(of: "[链接]", with: ""))
        if want.count >= 4 {
            let scored = bubbles.map { ($0, likeness(want, plain($0.words))) }
            if let top = scored.map({ $0.1 }).max(), top >= 0.5, let b = scored.last(where: { $0.1 == top }) { return b.0.line }
        }
        return pick(bubbles, rank: rank)?.line
    }

    /// 192: a link message on the window: its lines, its words (lines joined, ends trimmed: an address wrapped across
    /// them is whole again), its address, and the line holding the address's own characters (else its first).
    struct LinkBubble { let lines: [Piece]; let words: String; let url: String?; let line: Piece }

    static func linkBubbles(_ rows: [[Piece]]) -> [LinkBubble] {
        let all = pieces(rows)
        var taken = Set<Int>()
        var out: [LinkBubble] = []
        for (i, p) in all.enumerated() where !taken.contains(i) {
            let lines = bubbleLines(rows, from: p)
            for q in lines { if let j = all.firstIndex(where: { $0.box == q.box && $0.text == q.text }) { taken.insert(j) } }
            let words = lines.map { $0.text.trimmingCharacters(in: .whitespaces) }.joined()
            let u = url(in: words)
            guard u != nil || lines.contains(where: { shareText($0.text) || url(in: $0.text) != nil }) else { continue }
            // a share with no address: its own words' line, never a group's name line over the bubble
            let line = addressHolder(lines) ?? lines.first(where: { shareText($0.text) }) ?? lines[0]
            out.append(LinkBubble(lines: lines, words: words, url: u, line: line))
        }
        return out
    }

    /// Of a message's lines, the one the address's own characters are on: a line with a whole address; the line after
    /// one ending in a cut 「https://」 or 「www.」 (WeCom, 11-27: 「粉粉嫩嫩的，阳光也偏爱～ https://」 /
    /// 「xhslink.cn/o/gLh9ko7VJj 把这段复」); a line starting with a host and path.
    static func addressHolder(_ lines: [Piece]) -> Piece? {
        if let p = lines.first(where: { url(in: $0.text) != nil }) { return p }
        for (i, p) in lines.enumerated() where i + 1 < lines.count {
            let t = p.text.trimmingCharacters(in: .whitespaces).lowercased()
            if t.hasSuffix("://") || t.hasSuffix("http") || t.hasSuffix("https") || t.hasSuffix("https:") || t.hasSuffix("www.") {
                return lines[i + 1]
            }
        }
        return lines.first { hostRun($0.text) != nil }
    }

    /// The run of an address's characters on a line: from 「http」/「www.」, else a host and path at the line's start
    /// (「xhslink.cn/o/gLh9ko7VJj 把这段复」); in characters.
    static func hostRun(_ text: String) -> Range<Int>? {
        let chars = Array(text)
        let isAddress: (Character) -> Bool = { c in
            c.isASCII && (c.isLetter || c.isNumber || "-._~:/?#[]@!$&'()*+,;=%".contains(c))
        }
        let lower = text.lowercased()
        var start: Int?
        if let r = lower.range(of: "http") ?? lower.range(of: "www.") {
            start = lower.distance(from: lower.startIndex, to: r.lowerBound)
        } else if let first = chars.firstIndex(where: { !$0.isWhitespace }), isAddress(chars[first]) {
            start = first
        }
        guard let s = start else { return nil }
        var e = s
        while e < chars.count, isAddress(chars[e]) { e += 1 }
        let run = String(chars[s..<e])
        guard e - s >= 6, run.contains("."), run.contains("/") || run.lowercased().hasPrefix("http") || run.lowercased().hasPrefix("www.") else {
            return nil
        }
        return s..<e
    }

    /// Where the `at`th character of a line sits across it, wide (Chinese) characters counted whole and narrow ones
    /// (letters, digits, marks) a little over half (an address is half the width its count says beside Chinese).
    static func characterX(_ p: Piece, at: Double) -> Double {
        let chars = Array(p.text)
        guard !chars.isEmpty else { return Double(p.box.midX) }
        let widths = chars.map { CandidatePicker.isWide($0) ? 1.0 : 0.55 }
        let total = widths.reduce(0, +)
        let whole = min(max(0, Int(at)), chars.count)
        var before = widths[0..<whole].reduce(0, +)
        if whole < chars.count { before += widths[whole] * (at - Double(whole)) }
        return Double(p.box.minX) + Double(p.box.width) * min(before / total, 0.97)
    }

    /// Where an address starts on its line (a full text's 「最... https://v.douyin.com/」): its 「h」's place, a little in;
    /// 192: also a wrapped address's rest at a line's start (「xhslink.cn/o/…」).
    /// 212 (Echo 211 11-30 08:13 and 08:30, WeChat's full text of a Douyin share, its line 「田# 丰... https://」 — the
    /// address cut at its scheme by the line's end, its host on the next line: 「https://」 has no dot, so `hostRun` gave
    /// no run and the click went to the line's middle, 0.157 across — the very edge between 「...」 and 「https://」
    /// (measured on the frames: the address starts at 0.167): seen 0.150 it opened the page, seen 0.144 it hit the
    /// 「...」, the text closed, and the link went to Safari; the first unit test of this, on the simulator, said so):
    /// such a line's run is from its 「http」 on (`schemeRun`), and the click four characters into the run, or half of
    /// it when shorter — on that line 0.205 across, as clicked on the iPad four times of four.
    static func addressStart(_ p: Piece) -> CGPoint {
        guard let r = hostRun(p.text) ?? schemeRun(p.text) else { return CGPoint(x: Double(p.box.midX), y: Double(p.box.midY)) }
        return CGPoint(x: characterX(p, at: Double(r.lowerBound) + min(4, Double(r.count) / 2)), y: Double(p.box.midY))
    }

    /// 212: an address's scheme alone at a line's end (「… https://」): from 「http」 through the address's characters
    /// that follow on the line; nil without 「http」.
    static func schemeRun(_ text: String) -> Range<Int>? {
        let chars = Array(text), lower = text.lowercased()
        guard let r = lower.range(of: "http") else { return nil }
        let s = lower.distance(from: lower.startIndex, to: r.lowerBound)
        var e = s
        while e < chars.count, chars[e].isASCII, !chars[e].isWhitespace { e += 1 }
        return e - s >= 4 ? s..<e : nil
    }

    /// 192 (N49): the middle of an address's characters on its line (the first click), else the line's middle.
    static func addressMiddle(_ p: Piece) -> CGPoint {
        guard let r = hostRun(p.text) else { return CGPoint(x: Double(p.box.midX), y: Double(p.box.midY)) }
        return CGPoint(x: characterX(p, at: Double(r.lowerBound + r.upperBound) / 2), y: Double(p.box.midY))
    }

    /// How alike two lines' words are (0–1): the share of the shorter's character pairs (its first 40 characters)
    /// found in the other; OCR's misreads (「1.07」 read 「107」) cost a pair or two, not the match.
    static func likeness(_ a: String, _ b: String) -> Double {
        func pairs(_ s: String) -> [String] {
            let c = Array(s.prefix(40))
            return c.count < 2 ? [s] : (0..<(c.count - 1)).map { String(c[$0...($0 + 1)]) }
        }
        let (x, y) = (pairs(a), Set(pairs(b)))
        let (short, long) = x.count <= y.count ? (x, y) : (pairs(b), Set(x))
        guard !short.isEmpty else { return 0 }
        return Double(short.filter { long.contains($0) }.count) / Double(short.count)
    }

    /// 191 (measured 11-27 15:12: Douyin's page in WeChat 「抱歉出错了 / 请尝试在抖音内观看 / 打开抖音」): a page that only
    /// sends you to the app.
    static func appOnlyPage(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            // 192 (N39, Echo 191 15:36: Kuaishou's playable page had a 「打开快手」 button and went to ··· for it): only an
            // error page counts, never an app's button
            return t.contains("抱歉出错") || t.contains("请尝试在") || t.contains("内观看")
        }
    }

    /// 192 (N41, measured 11-27 15:37; user: 「可能離開微信打開第三方這種啊，你都要點取消…不點取消的話，你返回不了」):
    /// WeChat's 「可能离开微信，打开第三方应用」 sheet (取消 / 继续), raised by a page's video at its end or by its app
    /// button. Its 取消, where it shows.
    static func leaveSheet(_ rows: [[Piece]]) -> CGPoint? {
        let all = Array(rows.joined())
        guard all.contains(where: { leaveWords($0.text) }) else { return nil }
        return button(rows, "取消")
    }
    /// 193 (N56, WeCom 11-27 18:30: 「即将离开，打开"小红书"」 (取消 / 允许) not known, the video waited out its 180 s): WeCom's
    /// wording too.
    static func leaveWords(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        return t.contains("离开微信") || t.contains("打开第三方应用") || t.contains("第三方应用")
            || t.contains("即将离开") || t.contains("即將離開") || t.contains("离开企业微信") || t.contains("離開企業微信")
    }

    /// 192 (measured 11-27 15:45: Douyin's video in WeChat ran its 3:01 to 「去抖音重播」; Kuaishou's and Xiaohongshu's end
    /// on the 「离开微信」 sheet): a line that says the video is over.
    static func videoOver(_ line: String) -> Bool {
        let t = line.filter { !$0.isWhitespace }
        return t.contains("重播") || leaveWords(t)
    }

    /// 191: 「用默认浏览器打开」 in a page's ··· menu (measured 11-27: the first row's last item, its label cut by the
    /// window's edge, read 「用默认」 / 「用默认浏览器打开」).
    static func defaultBrowserItem(_ rows: [[Piece]]) -> Piece? {
        rows.joined().first { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t.hasPrefix("用默认") || t.contains("默认浏览器") || t.contains("浏览器打开")
        }
    }

    /// 191 (measured 11-27 15:11: Xiaohongshu's note in WeChat, its video paused under a faint ▶, the author's 「关注」,
    /// 「发弹幕」, 「App内打开」): a page with a video to start by a click on its middle; where (the window's share).
    static func pageVideoSpot(_ rows: [[Piece]]) -> CGPoint? {
        let all = Array(rows.joined())
        // 192 (N39, measured 11-27 15:36–15:41: Kuaishou's 「打开快手，看更多精彩视频」 「分享」, Douyin's 「打开抖音看精彩视频」
        // 「打开App」 「展开」): any of these pages, its video started by a click between its top bar and its first mark
        let marks = all.filter { p in
            let t = p.text.filter { !$0.isWhitespace }
            return t == "关注" || t == "+关注" || t == "分享" || t == "展开" || t.contains("发弹幕") || t.contains("App内打开")
                || t.contains("打开App") || t.contains("看更多精彩视频") || t.contains("看精彩视频") || t == "打开快手"
                || t.contains("xiaohongshu") || t.contains("kuaishou") || t.contains("chenzhongtech") || t.contains("douyin")
        }
        guard marks.count >= 2 else { return nil }
        let below = marks.map { Double($0.box.minY) }.filter { $0 > 0.3 }.min() ?? 0.6
        return CGPoint(x: 0.45, y: min(0.6, max(0.25, (0.15 + below) / 2)))
    }

    /// 191 (measured 11-27 15:18: a 视频号 card in the chat, a picture with a ▶ and its author at the bottom, 「♥露露lulu0517」;
    /// clicked, its player over the window, playing, the author again at its bottom): the author's name on a block.
    static func cardAuthor(_ rows: [[Piece]], in block: CGRect) -> String? {
        let inside = rows.joined().filter { block.insetBy(dx: -0.01, dy: -0.01).contains(CGPoint(x: $0.box.midX, y: $0.box.midY)) }
        guard let p = inside.max(by: { $0.box.midY < $1.box.midY }), Double(p.box.midY) > Double(block.midY) else { return nil }
        let name = String(p.text.drop(while: { !($0.isLetter || $0.isNumber) }))
        return plain(name).count >= 3 ? name : nil
    }

    // MARK: A live room (238)

    /// 238 (Echo 237 on the iPad, 12-09 12:10, the user watching: 「小蘭進了直播間了，直播間，他是在右上角點叉」. A 视频号
    /// card with 「直播中」 on it — the list's preview 「[视频号]…」 — was clicked for a picture: a live room opened over the
    /// window, playing; the click in place closed nothing, and the three backs went to its top left, where a live room
    /// has the host's avatar, no arrow: the host's page opened, whose back is the live room again, round and round, and
    /// every order after it failed with 「微信没有回到会话列表」): a card with 「直播中」 marked on its upper part is a live
    /// room's door, no picture; it is not clicked.
    static func liveCard(_ rows: [[Piece]], in block: CGRect) -> Bool {
        let around = block.insetBy(dx: -0.01, dy: -0.01), upper = Double(block.minY) + Double(block.height) * 0.4
        return rows.joined().contains {
            around.contains(CGPoint(x: $0.box.midX, y: $0.box.midY)) && Double($0.box.midY) < upper && liveMark($0.text)
        }
    }

    /// 「直播中」 as a card's mark reads (its dot before it read as a sign or a letter: 「◎直播中」), nothing more on it.
    static func liveMark(_ text: String) -> Bool {
        let t = plain(text)
        return t.count <= 6 && t.contains("直播中")
    }

    /// What a live room shows over a window, by that day's frames (no title bar; the host's avatar and name at its top
    /// left, its ✕ at the top right): 「25人看过」 under the host's name, 「聊一聊」 at its bottom left — each only where
    /// the live room has it, and nothing more on the line (a chat's words are no page's: 213).
    static func liveRoomSigns(_ rows: [[Piece]]) -> (watched: Bool, talk: Bool) {
        var watched = false, talk = false
        for p in rows.joined() {
            let t = plain(p.text), x = Double(p.box.midX), y = Double(p.box.midY)
            if y < 0.16, x < 0.45, t.count <= 10,
               t.range(of: #"^\d+(万|萬)?人(看过|看過)$"#, options: .regularExpression) != nil { watched = true }
            if y > 0.9, x < 0.4, t == "聊一聊" { talk = true }
        }
        return (watched, talk)
    }

    /// A live room: both of its lines; or one of them on a window that has no chat's grey (the live's picture may hide
    /// either line; the host's name at its top left may read as a chat's title, so the title says nothing).
    static func liveRoom(_ rows: [[Piece]], chatGrey: Bool) -> Bool {
        let s = liveRoomSigns(rows)
        return (s.watched && s.talk) || ((s.watched || s.talk) && !chatGrey)
    }

    /// 238: a live room's ✕, in the fractions of a window as wide as the ones measured on (35 px from its right edge,
    /// 75 px down a 960 x 1280 frame; clicked there by hand that day, and the chat came back).
    static let liveRoomClose = CGPoint(x: 0.926, y: 0.065)

    /// The same author at the bottom of what opened, OR unmistakable WeChat Channels player UI markers
    /// (e.g. long-form landscape 视频号 with 「稍后看」「作者提醒」「仅供参考」「倍速」 or a [视频号] card).
    static func channelsPlayer(_ rows: [[Piece]], author: String?, jobText: String = "") -> Bool {
        if let author {
            let want = String(plain(author).suffix(6))
            if want.count >= 3,
               rows.joined().contains(where: { Double($0.box.midY) > 0.7 && plain($0.text).contains(want) }) {
                return true
            }
        }
        let jt = jobText.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "［", with: "[").replacingOccurrences(of: "］", with: "]")
        if jt.hasPrefix("[视频号]") || jt.hasPrefix("[視頻號]") || jt.contains(":[视频号]") || jt.contains("：[视频号]") {
            return true
        }
        // 288 (01-01 08:09: a phone's screenshot of a 视频号 page sent to a group: its 「稍后看」, and its clock 「06:41」 taken
        // for a length): a phone's clock at the top of what opened is a picture's; the iPad's own shows above a window's bar
        if phoneClock(rows) { return false }
        let markers = ["稍后看", "稍後看", "作者提醒", "仅供参考", "僅供參考", "朋友赞过", "朋友贊過", "发弹幕", "發彈幕", "添加评论", "添加評論"]
        let all = rows.joined()
        var hits = 0
        for p in all where Double(p.box.midY) > 0.12 {
            let t = p.text
            if markers.contains(where: { t.contains($0) }) { hits += 1 }
        }
        if hits >= 2 { return true }
        // Single strong marker + a MM:SS duration badge (e.g. "稍后看" + "14:19")
        if hits >= 1 && channelsDuration(rows) != nil { return true }
        return false
    }

    /// 288: a phone's status bar inside the window, its clock alone at the left: a screenshot is open, not a page.
    static func phoneClock(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            return Double(p.box.midX) < 0.35 && (0.04...0.2).contains(Double(p.box.midY))
                && t.range(of: #"^([01]?\d|2[0-3])[:：][0-5]\d\D{0,2}$"#, options: .regularExpression) != nil
        }
    }

    /// 2026-12-12 (Build 257): Parse a 视频号 / player duration clock like "14:19", "65:00", "1:02:15", or progress bar "00:15 / 1:05:00" (always taking total duration after '/').
    static func channelsDuration(_ rows: [[Piece]]) -> Int? {
        func parseClock(_ raw: Substring) -> Int? {
            let parts = raw.split(separator: ":").compactMap { Int($0) }
            if parts.count == 2, parts[1] < 60 {
                let secs = parts[0] * 60 + parts[1]
                return (secs >= 10 && secs <= 36000) ? secs : nil
            } else if parts.count == 3, parts[1] < 60, parts[2] < 60 {
                let secs = parts[0] * 3600 + parts[1] * 60 + parts[2]
                return (secs >= 10 && secs <= 36000) ? secs : nil
            }
            return nil
        }
        // OCR may split the two clocks and the separator into three adjacent pieces.
        for row in rows {
            let visible = row.filter { (0.08...0.96).contains(Double($0.box.midY)) }
            let t = visible.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ")
                .replacingOccurrences(of: "：", with: ":").replacingOccurrences(of: "／", with: "/")
            if let r = t.range(of: #"(?<!\d)(?:\d{1,2}:)?\d{1,4}:[0-5]\d\s*/\s*(?:\d{1,2}:[0-5]\d:[0-5]\d|\d{1,4}:[0-5]\d)(?!\d)"#, options: .regularExpression),
               let totalSub = t[r].split(separator: "/").last {
                let cleanTotal = Substring(totalSub.trimmingCharacters(in: .whitespaces))
                if let secs = parseClock(cleanTotal) { return secs }
            }
        }
        // Pass 2: Standalone duration badge
        for p in rows.joined() where Double(p.box.midY) >= 0.08 && Double(p.box.midY) <= 0.96 {
            let t = p.text.replacingOccurrences(of: "：", with: ":")
            if let range = t.range(of: #"(?<!\d)(?:\d{1,2}:[0-5]\d:[0-5]\d|\d{1,4}:[0-5]\d)(?!\d)"#, options: .regularExpression),
               let secs = parseClock(t[range]) {
                return secs
            }
        }
        return nil
    }

    /// Where a message a reply quotes is, when it is a voice note, a video, a picture, a file or a link (the quote is
    /// what was reported: 「[语音] 4"\n语音转文字：…」): the newest of that kind on the window.
    /// 197 (N78, Echo 195 11-28: two photos in one batch, both answers quoted the newest): `fromEnd`, which of that kind
    /// counting from the newest (1); answers go oldest first, so an earlier one quotes an earlier one.
    static func mediaQuoteSpot(_ rows: [[Piece]], _ px: WatchOCR.Pixels?, quote: String, fromEnd: Int = 1) -> CGPoint? {
        func nth<T>(_ all: [T]) -> T? { all.isEmpty ? nil : all[max(0, all.count - max(1, fromEnd))] }
        let first = quote.split(separator: "\n").first.map { String($0) } ?? quote
        var found: Kind? = tag(first)
        if found == nil, url(in: first) != nil { found = .link }
        if found == nil, fileName(first) != nil { found = .file }
        guard let kind = found else { return nil }
        switch kind {
        case .voice: return nth(voiceSpots(rows)) ?? nth(voiceButtons(rows)).map { CGPoint(x: max(0.16, Double($0.x) - 0.12), y: Double($0.y)) }
        case .video: return nth(videoLabels(rows)).map(videoSpot)
        case .file: return fileCard(rows, hint: first)
        case .link: return nth(linkSpots(rows)).map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
        case .image:
            guard let px else { return nil }
            let words = rows.joined().map { WatchOCR.Piece(text: $0.text, box: $0.box, kind: WatchOCR.kind($0.box, px)) }  // 208
            // 195 (N78: a photo's answer is quoted by 「[图片]」 now): only the chat's part, never the input bar or a keyboard
            let bottom = min(px.inputTop(from: 0.3) ?? 0.93, quickBarTop(rows) ?? 1, 0.93)
            return nth(photoBlocks(px, pieces: words, top: 0.09, bottom: bottom)).map { CGPoint(x: $0.midX, y: $0.midY) }
        }
    }

    /// 188 (大藍's joinVoiceText): a line that is the words a voice note was turned into here (WeChat puts them under
    /// it as a bubble of their own, WeCom inside the note's) is no new message: it was reported with its voice note.
    static func isEcho(_ text: String, of transcripts: [String]) -> Bool {
        var t = text
        let voice = tag(t) == .voice
        if voice, let close = t.firstIndex(where: { $0 == "]" || $0 == "］" }) { t = String(t[t.index(after: close)...]) }
        let rest = plain(t).filter { !$0.isNumber }
        guard voice ? !rest.isEmpty : rest.count >= 2 else { return false }
        return transcripts.contains { e in
            let p = plain(e).filter { !$0.isNumber }
            return !p.isEmpty && (p.contains(rest) || (rest.count >= 4 && rest.contains(p)))
        }
    }

    /// A window's picture as a 48×96 grey grid, to tell whether it changed since the last read.
    static func signature(_ px: WatchOCR.Pixels) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(48 * 96)
        for j in 0..<96 {
            for i in 0..<48 {
                let (r, g, b) = px.rgb((Double(i) + 0.5) / 48, (Double(j) + 0.5) / 96)
                out.append(UInt8(min(255, (r * 3 + g * 6 + b) / 10)))
            }
        }
        return out
    }

    /// 221 (220 on the iPad, 12-03 18:30–18:40: the owner left WeChat's chat with its field chosen and the watch never
    /// went on after his hand — the caret blinking in the field, two cells of 4,608 changing every frame, the
    /// recording mark in the status bar one more): still enough for a hand gone — at most `cells` cells moved by more
    /// than 10. A finger scrolling or a page turning moves hundreds.
    static func nearlySameSignature(_ a: [UInt8], _ b: [UInt8], cells: Int = 8) -> Bool {
        guard a.count == b.count, !a.isEmpty else { return false }
        var moved = 0
        for (x, y) in zip(a, b) where abs(Int(x) - Int(y)) > 10 {
            moved += 1
            if moved > cells { return false }
        }
        return true
    }

    /// Unchanged: the same size and no cell moved by more than 10 (a red mark coming moves a few by far more).
    static func sameSignature(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        guard a.count == b.count, !a.isEmpty else { return false }
        return !zip(a, b).contains { abs(Int($0) - Int($1)) > 10 }
    }

    // MARK: what it said

    /// A video player's time (「00:04/00:09」 WeChat, 「00:00:00:09」 WeCom: now and length run together): its length in
    /// seconds; nil: no player on the window.
    static func playerLength(_ rows: [[Piece]]) -> Int? {
        for p in rows.joined() where Double(p.box.midY) > 0.6 {
            let t = p.text.filter { !$0.isWhitespace }
            if let r = t.range(of: #"^\d{1,2}:\d{2}/(\d{1,2}:\d{2}(:\d{2})?)$"#, options: .regularExpression) {
                let total = t[r].split(separator: "/").last.map { String($0) } ?? ""
                if let s = clockSeconds(total) { return s }
            }
            if t.range(of: #"^\d{2}:\d{2}:\d{2}:\d{2}$"#, options: .regularExpression) != nil {
                let parts = t.split(separator: ":").compactMap { Int($0) }
                if parts.count == 4 { return parts[2] * 60 + parts[3] }
            }
        }
        return nil
    }

    /// 255 (owner 12-12): Tiered video learning thresholds:
    /// - <= 120 s (2 min): XiaoLan watches directly (private DM & study whitelist groups only)
    /// - 121..600 s (2..10 min): quick 2 s cover capture -> server smart-judges & auto-dispatches 大蓝
    /// - > 600 s (> 10 min): quick 2 s cover capture + forward original card to owner DM (if from study group) -> ask owner
    static let videoMost = 120
    static let videoShortMost = 120
    static let videoAskOwnerMin = 600

    /// 284 (owner 12-31, his own video of 5:59 sent to 小藍, its cover alone looked at and 大藍 sent to search for it:
    /// 「像這種的話，就讓他看完吧」): how much of a video sent into a chat is watched, in seconds; nil: its cover only. The
    /// owner's own is watched to its end, ten minutes at most; anyone else's as before (255).
    static func videoSpan(_ length: Int, eligible: Bool, owner: Bool) -> Int? {
        guard eligible, owner || length <= videoShortMost else { return nil }
        return max(1, min(length, owner ? videoAskOwnerMin : videoShortMost))
    }

    /// 286 (285, the same video: its thumbnail read on the window as 「[图片]」, the list's preview saying 「［视频］」 — told as
    /// a picture, answered, and then told as a video as well): the window's newest line, read as a picture under a mark
    /// for no more than what was read, is the video its preview says. The place of that job, nil: another message.
    static func previewsVideo(_ preview: Kind, newest: Kind?, jobs: [Kind], marked: Int?, read: Int) -> Int? {
        guard preview == .video, newest == .image, jobs.last == .image, (marked ?? 1) <= read else { return nil }
        return jobs.count - 1
    }

    /// The pictures taken while `span` seconds of it play, after the first.
    static func videoLooks(_ span: Int) -> Int { span <= videoShortMost ? 2 : min(7, span / 60 + 1) }

    /// 285 (284: the pointer over a video told as a mark in it, though told not to be spoken of): what is said of
    /// a red ring is left out; nothing but that said, it is left as it was.
    static func withoutPointer(_ said: String) -> String {
        let ring = ["红色圆圈", "红色圆环", "红色的圆圈", "红圈", "鼠标指针"]
        guard ring.contains(where: said.contains) else { return said }
        var kept = "", part = ""
        for c in said + "\u{0}" {
            if c != "\u{0}" { part.append(c) }
            guard "，。；\u{0}".contains(c) else { continue }
            if !ring.contains(where: part.contains) { kept += part } else if c == "。", !kept.isEmpty {
                if let last = kept.last, "，；".contains(last) { kept.removeLast() }
                if kept.last != "。" { kept.append("。") }
            }
            part = ""
        }
        return kept.isEmpty ? said : kept
    }

    /// Its length, and how much of it was watched when that was not all of it.
    static func videoWatched(_ length: Int, span: Int, stoppedAt: Int?) -> String {
        if let at = stoppedAt, at + 5 < span { return "时长 \(clock(length))（看到 \(clock(at)) 有别的消息要发，先停了）" }
        return "时长 \(clock(length))" + (length > span ? "（只看了前 \(span / 60) 分钟）" : "")
    }
    static let pageVideoMost = 120
    static let channelsOwnerShortMost = 120

    /// 191: a model's answer that it could not see (then the other model is asked): too short, or its own words of
    /// doubt.
    static let unsureMarks = ["看不清", "看不出", "无法看清", "无法识别", "无法判断", "无法确定", "不能确定", "不确定", "不清楚",
                              "模糊不清", "抱歉"]
    static func unsure(_ answer: String) -> Bool {
        let t = answer.filter { !$0.isWhitespace }
        return t.count < 8 || unsureMarks.contains { t.contains($0) }
    }

    /// WeCom's player ✕ (an icon OCR cannot read) at the window's top left: measured at the screen's (0.529, 0.053),
    /// the right window starting at ~0.505 and ~0.495 wide.
    static let weworkPlayerClose = CGPoint(x: 0.05, y: 0.053)
    /// WeChat's file preview sheet: its ∨ at the top left, level with its title 「预览」 (the screen's 0.035 of a left
    /// window ~0.49 wide); clicked once, the sheet becomes the whole page and its words can be read.
    static let wechatSheetGrow = 0.07

    static func clock(_ seconds: Int) -> String {
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
        }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    static func durationTag(_ seconds: Int) -> String {
        "时长 \(clock(seconds))（共\(seconds)秒）"
    }

    /// Rejoin OCR fragments before comparing a recipient name.
    static func pickExactForwardTarget(in rows: [[Piece]], ownerChat: String) -> Piece? {
        let normOwner = ownerChat.filter { !$0.isWhitespace }
        guard !normOwner.isEmpty else { return nil }
        let allValid = rows.joined()
            .filter { Double($0.box.midY) > 0.16 && Double($0.box.midY) < 0.90 && !$0.text.filter({ !$0.isWhitespace }).isEmpty }
            .sorted { $0.box.midY < $1.box.midY }
        var bands: [[Piece]] = []
        for p in allValid {
            if let idx = bands.firstIndex(where: { abs(Double($0[0].box.midY - p.box.midY)) < 0.024 }) {
                bands[idx].append(p)
            } else {
                bands.append([p])
            }
        }
        var uniqueMatches: [Piece] = []
        for band in bands {
            let sorted = band.sorted { $0.box.minX < $1.box.minX }
            let rowJoined = sorted.map(\.text).joined().filter { !$0.isWhitespace }
            if rowJoined == normOwner, let first = sorted.first {
                uniqueMatches.append(first)
            }
        }
        return uniqueMatches.count == 1 ? uniqueMatches[0] : nil
    }

    /// The button we tap must be the only plausible send button on the confirmation sheet.
    static func forwardSendButton(_ rows: [[Piece]]) -> Piece? {
        let buttons = rows.joined().filter {
            ($0.text == "发送" || $0.text == "發送") &&
            (0.45...0.85).contains(Double($0.box.midY)) &&
            (0.12...0.88).contains(Double($0.box.midX))
        }
        return buttons.count == 1 ? buttons.first : nil
    }

    static func confirmSheetMatchesOwner(rows: [[Piece]], ownerChat: String) -> Bool {
        let normOwner = ownerChat.filter { !$0.isWhitespace }
        guard !normOwner.isEmpty, let button = forwardSendButton(rows) else { return false }
        let sendY = Double(button.box.midY)
        let modalTop = max(0.22, sendY - 0.42)
        let modalPieces = rows.joined().filter { p in
            let x = Double(p.box.midX), y = Double(p.box.midY)
            return x >= 0.12 && x <= 0.88 && y >= modalTop && y < sendY - 0.02 && !p.text.filter({ !$0.isWhitespace }).isEmpty
        }.sorted { $0.box.midY < $1.box.midY }
        var bands: [[Piece]] = []
        for p in modalPieces {
            if let idx = bands.firstIndex(where: { abs(Double($0[0].box.midY - p.box.midY)) < 0.024 }) {
                bands[idx].append(p)
            } else {
                bands.append([p])
            }
        }
        // A matching name elsewhere on the screen cannot override a different labelled recipient.
        let labels = ["发送给", "發送給"]
        let lines = bands.map { band in
            band.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined().filter { !$0.isWhitespace }
        }
        guard !lines.contains(where: { line in
            ["多选", "多選", "分别发送", "分別發送", normOwner + "(", normOwner + "（"].contains(where: { line.contains($0) })
        }) else { return false }
        let labelled = lines.indices.filter { i in labels.contains(where: { lines[i].hasPrefix($0) }) }
        guard labelled.count == 1, let i = labelled.first else { return false }
        var recipient = String(lines[i].dropFirst(3))
        if recipient.first == "：" || recipient.first == ":" { recipient.removeFirst() }
        if recipient.isEmpty {
            guard i + 1 < lines.count,
                  let label = bands[i].first, let next = bands[i + 1].first,
                  next.box.midY - label.box.midY <= 0.16 else { return false }
            recipient = lines[i + 1]
        }
        return recipient == normOwner
    }

    /// The words that came onto the window after a voice note was turned into words: what is new, below `below`, without
    /// the apps' own marks (「转换完成」, the seconds, 「转文字」).
    /// 189 (N27/N28, Echo 189, 11-27 12:40 首爾: a voice note's words read as 「小））で"多少錢？G+在这」 — its own length
    /// and the input bar with them — and another's as 「我们按套餐收费：基础版」, a line of my older reply that scrolled into
    /// view as the words came in under the note): with the note's length given, only what is new under that note (the
    /// `rank`-th newest of that length), within 0.2 of the window, is its words.
    static func added(before: [Piece], after: [Piece], below: Double = 0.3, seconds: Int? = nil, rank: Int = 0) -> String {
        let known = Set(before.map { plain($0.text) })
        var floor = below, ceiling = 1.0
        if let seconds {
            let notes = after.filter { voiceSeconds($0.text) == seconds }.sorted { $0.box.midY > $1.box.midY }
            if !notes.isEmpty {  // not found: everything new below `below`, as before
                floor = Double(notes[min(rank, notes.count - 1)].box.maxY)
                ceiling = floor + 0.2
            }
        }
        // 212 (Echo 211 11-30 08:37, WeChat: the message under the note, 「这里写的是什么」, read 「这里写是什么」 once the words
        // came, and joined to them as new): a line much like one on the window before (0.75 of its pairs) is no new word
        let knownLines = known.filter { $0.count >= 4 }
        let new = after.filter { p in
            let t = plain(p.text), y = Double(p.box.midY)
            if t.count >= 4, knownLines.contains(where: { likeness(t, $0) >= 0.75 }) { return false }
            return y > floor && y <= ceiling && !t.isEmpty && !known.contains(t) && !t.contains("转换完成")
                && !t.contains("转文字") && voiceSeconds(p.text) == nil && t != "✓"
        }.sorted { $0.box.midY < $1.box.midY }
        return new.map(\.text).joined()
    }

    /// 189 (N30, Echo 189, 11-27 12:40 首爾: WeCom's voice note from OWNER_NAME was already turned into words — 「有优惠吗？」 and
    /// 「转換完成」 under it — so its menu had no 转文字, and it was reported 「没能打开看」): the words under the note (the
    /// `rank`-th newest of its length) up to that 「…完成」 mark; nil when there is no such mark.
    static func convertedWords(_ pieces: [Piece], seconds: Int?, rank: Int = 0, px: WatchOCR.Pixels? = nil) -> String? {
        guard let seconds else { return nil }
        let notes = pieces.filter { voiceSeconds($0.text) == seconds }.sorted { $0.box.midY > $1.box.midY }
        guard !notes.isEmpty else { return nil }
        let note = notes[min(rank, notes.count - 1)]
        let bottom = Double(note.box.maxY)
        let under = pieces.filter { Double($0.box.midY) > bottom && Double($0.box.midY) <= bottom + 0.2 }
            .sorted { $0.box.midY < $1.box.midY }
        func done(_ t: String) -> Bool {
            let p = t.filter { !$0.isWhitespace }
            return p.count <= 6 && p.contains("完成") && (p.contains("转") || p.contains("轉"))
        }
        guard let end = under.firstIndex(where: { done($0.text) }), end > 0 else {
            // 193 (N47, Echo 192 18:05: WeChat's note turned into words before, its words not known, its menu tried again):
            // WeChat puts them in a box of their own under the note with no mark — the lines right under it, starting at
            // its left, with no avatar beside them (the next message has one), never a bubble of mine
            guard let px else { return nil }
            var words: [String] = []
            var last = bottom
            for p in under {
                if Double(p.box.minY) - last > 0.035 { break }
                // on a white box (the chat's grey under the note — 「「OWNER_NAME」已回收一則訊息」, a time — is none)
                guard abs(Double(p.box.minX) - Double(note.box.minX)) < 0.06, !avatarAt(px, Double(p.box.midY)),
                      WatchOCR.kind(p.box, px) == .theirs, recaller(p.text) == nil, voiceSeconds(p.text) == nil,
                      !p.text.contains("转文字") else { break }
                words.append(p.text)
                last = Double(p.box.maxY)
            }
            let w = words.joined()
            return w.isEmpty ? nil : w
        }
        let words = under[..<end].map(\.text).joined()
        return words.isEmpty ? nil : words
    }

    /// 189 (N32): a link's address as compared: lowercased, no scheme, no 「www.」, letters and digits only; nil when
    /// the line holds no address.
    /// 208 (Echo 207 11-29 17:48–17:53, WeChat: one Douyin share, folded — no address showing — read 「…现在多」, 「…现在.更乡」
    /// and 「…现在.更多」, each taken for a link not read before, opened and reported, three times): a link with no address
    /// read is known by its words before the fold.
    static func foldKey(_ line: String) -> String? {
        var t = line.replacingOccurrences(of: "[链接]", with: "").filter { !$0.isWhitespace }
        for tail in ["更多", "更乡", "多"] where t.hasSuffix(tail) { t.removeLast(tail.count); break }
        let key = t.filter { $0.isLetter || $0.isNumber }
        return key.count >= 10 ? "fold" + String(key.prefix(30)) : nil
    }

    static func linkKey(_ line: String) -> String? {
        guard var u = url(in: line)?.lowercased() else { return nil }
        for head in ["https://", "http://", "www."] where u.hasPrefix(head) { u.removeFirst(head.count) }
        if u.hasPrefix("www.") { u.removeFirst(4) }
        let key = u.filter { $0.isLetter || $0.isNumber }
        return key.count >= 4 ? key : nil
    }

    /// Two link keys alike but for a misread letter (as the iPad reads 「baidu」: 「baiau」, 「bardu」), two in a long one
    /// (16+ letters); a short link's code differing by more is another link.
    static func sameLink(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        let most = min(x.count, y.count) >= 16 ? 2 : 1
        guard abs(x.count - y.count) <= most, !x.isEmpty, !y.isEmpty else { return a == b }
        var row = Array(0...y.count)
        for i in 1...x.count {
            var next = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                next[j] = min(row[j] + 1, next[j - 1] + 1, row[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            row = next
        }
        return row[y.count] <= most
    }

    /// A voice note's length in its line as reported (「[语音] 9"」 → 9).
    static func noteSeconds(_ line: String) -> Int? {
        guard let r = line.range(of: #"(\d{1,2})["″”“'’]"#, options: .regularExpression)
                ?? line.range(of: #"(?<=[)）])\s*(\d{1,2})%"#, options: .regularExpression) else { return nil }  // 204
        return Int(line[r].filter(\.isNumber))
    }

    // MARK: 204 the album's photo found by its look

    /// 204: a picture's look — 3×3 mean colours of `r` (fractions of `px`) less a tenth at each edge, left to right, top
    /// to bottom; an album's cell and the saved picture's middle square are looked at alike.
    static func squareLook(_ px: WatchOCR.Pixels, in r: CGRect, inset: Double = 0.1) -> [(Int, Int, Int)] {
        let x0 = Double(r.minX) + inset * Double(r.width), y0 = Double(r.minY) + inset * Double(r.height)
        let cw = Double(r.width) * (1 - 2 * inset) / 3, ch = Double(r.height) * (1 - 2 * inset) / 3
        var out: [(Int, Int, Int)] = []
        for gy in 0..<3 {
            for gx in 0..<3 {
                var sum = (0, 0, 0)
                for sy in 0..<4 {
                    for sx in 0..<4 {
                        let (red, green, blue) = px.rgb(x0 + (Double(gx) + (Double(sx) + 0.5) / 4) * cw, y0 + (Double(gy) + (Double(sy) + 0.5) / 4) * ch)
                        sum = (sum.0 + red, sum.1 + green, sum.2 + blue)
                    }
                }
                out.append((sum.0 / 16, sum.1 / 16, sum.2 / 16))
            }
        }
        return out
    }

    /// 204: how far apart two looks are — the mean of each cell's largest channel gap; the top right cell (the album's
    /// ring and count) left out, and for a video the bottom row too (its length and camera mark).
    static func lookGap(_ a: [(Int, Int, Int)], _ b: [(Int, Int, Int)], video: Bool = false) -> Double {
        guard a.count == 9, b.count == 9 else { return .infinity }
        let gaps = (0..<9).filter { $0 != 2 && !(video && $0 >= 6) }.map { i in
            max(abs(a[i].0 - b[i].0), abs(a[i].1 - b[i].1), abs(a[i].2 - b[i].2))
        }
        return Double(gaps.reduce(0, +)) / Double(gaps.count)
    }

    /// 208 (Echo 208 11-29 20:43: the album's photo opened whole by a missed ring): the look of a photo shown whole in a
    /// viewer — its picture's bounds (rows and columns under a third dark, between 0.08 and 0.82 of the window, the
    /// viewer's bars left out), their centred square, as XiaoLanMedia.photoLook takes a saved photo's; nil: no picture.
    /// Measured on that frame: the photo just saved 1.6 from its look, two other pictures 139 and 163.
    static func previewLook(_ px: WatchOCR.Pixels) -> [(Int, Int, Int)]? {
        func dark(_ c: (Int, Int, Int)) -> Bool { max(c.0, c.1, c.2) <= 40 }
        let top = 0.08, bottom = 0.82, n = 60
        let ys = (0..<n).map { top + (bottom - top) * (Double($0) + 0.5) / Double(n) }
        let xs = (0..<n).map { (Double($0) + 0.5) / Double(n) }
        let rows = ys.filter { y in Double(xs.filter { !dark(px.rgb($0, y)) }.count) > 0.3 * Double(n) }
        let cols = xs.filter { x in Double(ys.filter { !dark(px.rgb(x, $0)) }.count) > 0.3 * Double(n) }
        guard let y0 = rows.first, let y1 = rows.last, let x0 = cols.first, let x1 = cols.last, y1 > y0, x1 > x0 else { return nil }
        // its centred square, in pixels (the window is not square)
        let wPx = (x1 - x0) * Double(px.w), hPx = (y1 - y0) * Double(px.h), side = min(wPx, hPx)
        let sw = side / Double(px.w), sh = side / Double(px.h)
        let square = CGRect(x: (x0 + x1) / 2 - sw / 2, y: (y0 + y1) / 2 - sh / 2, width: sw, height: sh)
        return squareLook(px, in: square)
    }

    /// 205: a look of a cell with no photo — the album's white throughout.
    static func blankLook(_ look: [(Int, Int, Int)]) -> Bool { !look.isEmpty && look.allSatisfy { min($0.0, $0.1, $0.2) >= 240 } }

    /// 204: two looks this close are the same picture (a thumbnail's scaling and the screen's JPEG apart).
    static let lookSame = 30.0

    /// 204: an album's cells in view (window fractions), four a row under its title bar (`header`, its middle), each
    /// square on the screen — `aspect`, the window's width over its height in pixels (measured 11-29 on WeCom's window:
    /// the grid 0.027 under the title's middle, a cell 0.25 × 0.107); those reaching its foot bar left out.
    static func albumCells(header: Double, aspect: Double) -> [CGRect] {
        let w = 0.25, h = 0.25 * aspect
        guard h > 0.02 else { return [] }
        var cells: [CGRect] = []
        var y = header + 0.027
        while y + h <= 0.9 {
            for c in 0..<4 { cells.append(CGRect(x: Double(c) * w, y: y, width: w, height: h)) }
            y += h
        }
        return cells
    }

    /// 213 (Echo 212 11-30 14:59–15:08, the owner away, pictures nobody had sent before — a striped jpg, a gif, a tall
    /// png: 「相册里没找到刚存的那张」 four times of four. The album had grown past seven rows: scrolled to its end it
    /// shows eight, the newest photo in the eighth, 0.84–0.955 down the window — and `albumCells(header:aspect:)` stops
    /// at rows ending by 0.9; its rows, a quarter of the width tall, are also 1–2 px a row too tall (WeChat's 115.5 px
    /// for 116.5, WeCom's 118 for 120), 0.009 off by the seventh — a cell of the very picture read 33 and 39 from its
    /// look, over `lookSame`. The blue test picture had 「worked」 only by its dozens of older copies: an older one was
    /// sent each time): the rows as they are on the picture — the thin lines between them are edges nearly all the
    /// way across, one cell apart: the height (the width's quarter, up to 3 px either way) and phase with the most edge
    /// on their lines. Checked on the recorded albums: WeChat's rows at 0.118 … 0.850, WeCom's 0.090 … 0.838, the new
    /// jpg's cell 12 and 11 from its look, the gif's 4, the tall png's 20; the last blue copy still the one chosen.
    static func albumRows(_ px: WatchOCR.Pixels, header: Double) -> (tops: [Double], height: Double)? {
        let w = px.w, h = px.h
        guard w > 80, h > 200 else { return nil }
        func luma(_ x: Int, _ y: Int) -> Int {
            let i = (y * w + x) * 4
            return (Int(px.bytes[i]) * 3 + Int(px.bytes[i + 1]) * 6 + Int(px.bytes[i + 2])) / 10
        }
        let xs = (0..<48).map { min(w - 1, Int((Double($0) + 0.5) / 48 * Double(w))) }
        let top = Int((header + 0.012) * Double(h)), foot = Int(0.985 * Double(h))
        guard top >= 0, foot - top > 100 else { return nil }
        var score = [Double](repeating: 0, count: h)
        for y in (top + 2)..<foot {
            score[y] = Double(xs.filter { abs(luma($0, y) - luma($0, y - 2)) >= 25 }.count) / Double(xs.count)
        }
        var best: (mean: Double, height: Double, phase: Int)?
        for step in -6...6 {
            let cell = Double(w) / 4 + Double(step) * 0.5
            guard cell > 20 else { continue }
            for phase in 0..<Int(cell) {
                var sum = 0.0, lines = 0
                var y = Double(top + phase)
                while y < Double(foot) {
                    let at = Int(y.rounded()), lo = max(top, at - 2), hi = min(foot - 1, at + 2)
                    if lo <= hi { sum += score[lo...hi].max() ?? 0 }
                    lines += 1
                    y += cell
                }
                if lines >= 3, sum / Double(lines) > (best?.mean ?? -1) + 1e-9 { best = (sum / Double(lines), cell, phase) }
            }
        }
        // lines nearly all the way across (0.94–1.00 on the recorded albums); less than half, no grid is told
        guard let grid = best, grid.mean >= 0.5 else { return nil }
        let height = grid.height / Double(h)
        var tops: [Double] = []
        var y = Double(top + grid.phase)
        while y < Double(foot) {
            if y / Double(h) + height <= 0.985 { tops.append(y / Double(h)) }
            y += grid.height
        }
        return tops.isEmpty ? nil : (tops, height)
    }

    /// 213: the album's cells in view, four a row, its rows as found on its picture (`albumRows`); no grid told there,
    /// the measured ones of 204.
    static func albumCells(_ px: WatchOCR.Pixels, header: Double) -> [CGRect] {
        guard let rows = albumRows(px, header: header) else { return albumCells(header: header, aspect: Double(px.w) / Double(px.h)) }
        return rows.tops.flatMap { t in (0..<4).map { CGRect(x: Double($0) * 0.25, y: t, width: 0.25, height: rows.height) } }
    }

    /// 213: a cell with no photo in it — the album's own black (WeChat) or white (WeCom) throughout, after its last
    /// photo: never the saved one, whatever that looks like.
    static func emptyCell(_ look: [(Int, Int, Int)]) -> Bool {
        !look.isEmpty && (look.allSatisfy { max($0.0, $0.1, $0.2) <= 30 } || blankLook(look))
    }

    /// 204: a cell's ring (measured 11-28 on WeChat's first cell: (0.199, title + 0.052)).
    static func cellRing(_ cell: CGRect) -> CGPoint { CGPoint(x: Double(cell.minX) + 0.199, y: Double(cell.minY) + 0.025) }

    // MARK: 192 a page wider than its window (N50)

    /// 192 (N50, Echo 191 11-27 16:26: WeCom's preview of a .docx in the half-screen window is wider than it, every line
    /// cut at the window's right edge, 「…大赤天中、黄」; dragged left, the rest showed, 「黄金殿内，召」): three lines or
    /// more reaching the right edge.
    static func cutOnRight(_ rows: [[Piece]], from top: Double = 0.08) -> Bool {
        pieces(rows, top: top, bottom: 0.97).filter { Double($0.box.maxX) >= 0.96 && $0.text.count >= 4 }.count >= 3
    }

    /// The lines of a wide page read in parts (each dragged further left), each part's line joined to the line at its
    /// height so far by the characters they share; a line only in a later part is added at its height.
    static func joinWide(_ parts: [[Piece]]) -> [String] {
        var lines: [(y: Double, text: String)] = []
        for part in parts {
            for p in part.sorted(by: { $0.box.midY < $1.box.midY }) {
                let y = Double(p.box.midY)
                if let i = lines.indices.min(by: { abs(lines[$0].y - y) < abs(lines[$1].y - y) }), abs(lines[i].y - y) < 0.012 {
                    lines[i].text = overlapJoin(lines[i].text, p.text)
                } else {
                    lines.append((y: y, text: p.text))
                    lines.sort { $0.y < $1.y }
                }
            }
        }
        return lines.map { $0.text }
    }

    /// Two reads of one line, the second further right: joined where the first's end is the second's start (OCR may
    /// misread a character there, so the second's first four are looked for near the first's end); the second alone
    /// when it holds the first; the first when the second adds nothing.
    static func overlapJoin(_ a: String, _ b: String) -> String {
        let x = Array(a), y = Array(b)
        guard !x.isEmpty else { return b }
        guard !y.isEmpty else { return a }
        if b.contains(a) { return b }
        if a.contains(b) { return a }
        for k in stride(from: min(x.count, y.count), through: 2, by: -1) where Array(x.suffix(k)) == Array(y.prefix(k)) {
            return a + String(y.dropFirst(k))
        }
        // 193 (N50b, Echo 192 18:31: one passage read 「九天财库禄库君、九享籍掌算君」 in one part and 「…九亨籍掌算君」 in the
        // next: no seam found, the passage came twice): the seam with a misread character in it (two in ten or more)
        for k in stride(from: min(x.count, y.count), through: 5, by: -1) {
            let differ = zip(x.suffix(k), y.prefix(k)).filter { $0 != $1 }.count
            if differ <= (k >= 10 ? 2 : 1) { return a + String(y.dropFirst(k)) }
        }
        let head = Array(y.prefix(6))
        if head.count >= 4 {
            for start in stride(from: x.count - head.count, through: max(0, x.count - 40), by: -1) where start >= 0 {
                let differ = zip(x[start..<(start + head.count)], head).filter { $0 != $1 }.count
                if differ <= (head.count >= 6 ? 1 : 0) { return String(x[..<start]) + b }
            }
        }
        return a + b
    }

    /// A page's words top to bottom (a file's preview, a link's page), without its bars, at most `most` characters.
    /// 198 (Echo 197 11-28 05:50: Douyin's page in Safari read 「正在加载」 in its address bar, blank under it): still
    /// loading by its own word there (nothing is looked at by the model then)
    static func pageLoading(_ rows: [[Piece]]) -> Bool {
        let bar = pageText(rows, from: 0.03, to: 0.12, most: 200)
        return ["正在加载", "正在載入", "加载中", "載入中"].contains { bar.contains($0) }
    }
    /// 198: hardly a word under Safari's bars yet (waited for a little; a video's page may stay so, and is looked at)
    static func pageNearlyWordless(_ rows: [[Piece]]) -> Bool {
        pageText(rows, from: 0.12, most: 400).filter { !$0.isWhitespace }.count < 12
    }

    static func pageText(_ rows: [[Piece]], from top: Double = 0.08, to bottom: Double = 0.95, most: Int = 800) -> String {
        let lines = rows.compactMap { row -> String? in
            let inside = row.filter { (top...bottom).contains(Double($0.box.midY)) }.sorted { $0.box.minX < $1.box.minX }
            return inside.isEmpty ? nil : inside.map(\.text).joined(separator: " ")
        }
        let all = lines.joined(separator: "\n")
        return all.count > most ? String(all.prefix(most)) + "…" : all
    }

    /// 204 (user 11-29: 「從預覽打開，然後往下滑著看…公衆號打開也是的」): a page's next screen joined to the lines read so
    /// far — by one of the last four lines so far (four characters or more) found again on the new screen: the lines so
    /// far up to it (a line the window's foot cut is read whole on the next screen), then the new screen's after it;
    /// none found, the new screen's lines all follow.
    static func scrollJoin(_ have: [String], _ next: [String]) -> [String] {
        func bare(_ s: String) -> [Character] { Array(s.filter { !$0.isWhitespace }) }
        // the same line read twice may differ by a character or two (205): of one length, an eighth of it apart at most
        func alike(_ a: [Character], _ b: [Character]) -> Bool {
            guard a.count == b.count else { return false }
            return zip(a, b).filter { $0 != $1 }.count <= a.count / 8
        }
        let fresh = next.map(bare)
        for j in have.indices.suffix(6).reversed() {
            let key = bare(have[j])
            guard key.count >= 4, let at = fresh.firstIndex(where: { alike($0, key) }) else { continue }
            return Array(have[...j]) + next[(at + 1)...]
        }
        return have + next
    }

    /// 224: whether scrollJoin finds one of the last lines read on the next screen (the screens overlap).
    static func scrollOverlaps(_ have: [String], _ next: [String]) -> Bool {
        let joined = scrollJoin(have, next)
        return joined.count < have.count + next.count
    }

    /// 249 (owner 12-11, Echo 247: scrolled 26 screens / 140 s inside an ad card): cap link/document reading at 6 screens.
    static let scrollMost = 6

    /// What the report says: the line as read, then what was seen. Failing, why (so the line is never lost).
    // MARK: 192 a question quoting a message (N45)

    /// 192 (N45; user 11-27: 「我引用這個抖音鏈接：『這裡面是什麼？』…你就會點開它去看…然後你再引用我這句話回我」;
    /// measured 15:58: under 「这里面讲了什么」 a grey box 「OWNER_NAME：9.20复制打开抖音，看 / 看【爱折腾的JOE的作品】赢了…」, or
    /// 「OWNER_NAME：📄中国经济今明两 / 年深度研判，pdf」 with a PDF mark at its right): the quote under the line of others whose
    /// words are `line` — its words without 「name：」, and its first line's middle (a click there opens what it quotes:
    /// a link's message to its full text, a file to its page). `isBox`: off a bubble (the quote's grey).
    /// `rank`: which of the lines with these words, from the bottom (two 「这里面讲了什么」 asked about two messages).
    /// `pictureHead` (211, WeCom's): a quote over the line may be a picture's — its 「name：」 over a thumbnail (quoteAbove).
    static func quoteUnder(_ rows: [[Piece]], line: String, rank: Int = 0, pictureHead: Bool = false,
                           isBox: (CGRect) -> Bool) -> (text: String, at: CGPoint)? {
        let ps = pieces(rows)
        let want = plain(line)
        guard want.count >= 2, let top = pick(ps.filter({ p in
            let t = plain(p.text)
            return t.count >= 2 && !isBox(p.box) && (want.hasPrefix(t) || t.hasPrefix(want))
        }), rank: rank) else { return nil }
        var bottom = Double(top.box.maxY)
        var head: Piece?
        for p in ps where Double(p.box.minY) > Double(top.box.minY) + 0.005 && abs(Double(p.box.minX) - Double(top.box.minX)) < 0.06 {
            if Double(p.box.minY) - bottom > 0.05 { break }
            if isBox(p.box) {
                if quoteHead(p.text) { head = p }
                break
            }
            bottom = Double(p.box.maxY)  // another line of the bubble
        }
        guard let head else { return quoteAbove(ps, line: top, pictureHead: pictureHead, isBox: isBox) }
        var text = head.text, last = head
        for p in ps where Double(p.box.minY) > Double(head.box.maxY) - 0.004 {
            if Double(p.box.minY) - Double(last.box.maxY) > 0.012 { break }
            guard abs(Double(p.box.minX) - Double(head.box.minX)) < 0.04, isBox(p.box) else { continue }  // 「PDF」 beside it
            text += p.text
            last = p
        }
        guard let colon = text.firstIndex(where: { $0 == "：" || $0 == ":" }) else { return nil }
        let body = String(text[text.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        // 209 (Echo 208 11-29 21:03, WeChat: 「这里面是什么」 quoting the owner's picture — its box 「OWNER_NAME：」 and a thumbnail,
        // no words — dropped here as 「nothing quoted」 and reported bare, though quotedKind (198) takes a writer alone for a
        // picture's quote): the writer alone is given back, its thumbnail (right of it) the place to click
        if body.isEmpty {
            return (text.trimmingCharacters(in: .whitespaces), CGPoint(x: Double(head.box.maxX) + 0.03, y: Double(head.box.midY)))
        }
        return (body, CGPoint(x: Double(head.box.midX), y: Double(head.box.midY)))
    }

    /// 209 (Echo 208 11-29 21:02, WeCom: 「这里面是什么」 quoting a .doc — the box's 「OWNER_NAME：」, on WeCom's 248 read as the
    /// bubble's white, joined to the question, 「OWNER_NAME： 这里面是什么」 — so the question's own line was never found and the
    /// doc never opened): the question without a quote's 「name：」 joined at its front; nil when there is none.
    static func questionAfterHead(_ text: String) -> String? {
        guard quoteHead(text), let i = text.firstIndex(where: { $0 == "：" || $0 == ":" }) else { return nil }
        let rest = text[text.index(after: i)...].trimmingCharacters(in: .whitespaces)
        return rest.count >= 2 ? rest : nil
    }

    /// 193 (N60, WeCom on the iPad 11-27 18:25: 「这里面是什么东西」 quoting 「账户交易明细(1).xls」 — WeCom puts the quote in
    /// the question's own bubble, a grey box over its words: 「OWNER_NAME：」 / 「Ⓧ 账户交易明细（1）.xIs」 / 「这里面是什么东西」): the
    /// quote over the line, the grey box's lines up to its 「name：」, and where to click it (its line under the name).
    /// 211 (Echo 210 11-30 01:00, WeCom: 「这是什么东西」 quoting a picture — 「OWNER_NAME：」 on the box, the picture's thumbnail
    /// under it (no words), then the question, 0.087 of the window under the name — taken for a line of words, the picture
    /// never looked at and the question answered with another message's account): with `pictureHead` (WeCom's), a 「name：」
    /// alone on the box up to 0.12 over the line is a picture's quote — its writer given back, its thumbnail (between the
    /// two, at the box's left) the place to click.
    static func quoteAbove(_ ps: [Piece], line top: Piece, pictureHead: Bool = false, isBox: (CGRect) -> Bool) -> (text: String, at: CGPoint)? {
        let above = ps.filter { p in
            Double(p.box.maxY) <= Double(top.box.minY) + 0.004 && Double(top.box.minY) - Double(p.box.minY) < 0.12
                && Double(p.box.minX) >= Double(top.box.minX) - 0.015 && Double(p.box.minX) - Double(top.box.minX) < 0.09
        }.sorted { $0.box.midY > $1.box.midY }
        var box: [Piece] = []
        var lowest = Double(top.box.minY)
        for p in above {
            if lowest - Double(p.box.maxY) > 0.03 {
                if pictureHead, box.isEmpty, lowest - Double(p.box.maxY) <= 0.12, isBox(p.box), quotedKind(p.text) == .image {
                    return (p.text.trimmingCharacters(in: .whitespaces),
                            CGPoint(x: Double(p.box.minX) + 0.04, y: (Double(p.box.maxY) + lowest) / 2))
                }
                break
            }
            guard isBox(p.box) else { break }
            box.insert(p, at: 0)
            lowest = Double(p.box.minY)
            if quoteHead(p.text) { break }
        }
        guard let head = box.first, quoteHead(head.text) else { return nil }
        let text = box.map(\.text).joined()
        guard let colon = text.firstIndex(where: { $0 == "：" || $0 == ":" }) else { return nil }
        let body = String(text[text.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        let click = box.count > 1 ? box[1] : head
        return body.isEmpty ? nil : (body, CGPoint(x: Double(click.box.midX), y: Double(click.box.midY)))
    }

    /// 211: the words of WeChat's page of a file (its size, 预览 and 下载) — no file's content.
    static func filePageWords(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        return t.contains("文件大小") && t.contains("预览") && t.contains("下载") && t.count < 160
    }

    /// 211: a quote of a link's card — its icon (read 「♪」, 「♫」, 「🔗」) or 「[链接]」 before its title, no address — and its title.
    static func cardQuoteTitle(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard url(in: t) == nil else { return nil }
        for mark in ["[链接]", "♪", "♫", "🔗", "♩"] where t.hasPrefix(mark) {
            let title = t.dropFirst(mark.count).trimmingCharacters(in: .whitespaces)
            return title.count >= 4 ? title : nil
        }
        return nil
    }

    /// 193 (measured on the iPad 11-27 19:54, normal light: a bubble of theirs is white, 254–255, on WeChat and WeCom
    /// alike; WeCom's quote box in the question's bubble is 248, WeChat's quote box under it 224 — WatchOCR.kind took
    /// WeCom's 248 for a bubble, 247 and up, so its quotes were never found): a line sits on a quote's box (or on the
    /// chat's grey), not on a bubble — what is just left of its first letter is a neutral grey, not 252+ white, and
    /// no bubble of mine.
    static func onQuote(_ box: CGRect, _ px: WatchOCR.Pixels) -> Bool {
        for dx in [0.006, 0.010, 0.004] {
            let c = px.rgb(Double(box.minX) - dx, Double(box.midY))
            if WatchOCR.kind(of: c) == .mine { return false }
            let lo = min(c.0, c.1, c.2), hi = max(c.0, c.1, c.2)
            guard hi - lo <= 8 else { continue }
            if lo >= 252 { return false }
            if lo >= 215 { return true }
        }
        return false
    }

    /// 193 (measured 11-27 19:55): WeCom's quote clicked takes the chat to the message it quotes and shows
    /// 「回到引用位置」 at its right (read 「♥回到引用位置」); where to click to go back down.
    static func backToQuote(_ rows: [[Piece]]) -> CGPoint? {
        rows.joined().first { $0.text.filter { !$0.isWhitespace }.contains("回到引用位置") }
            .map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 193 (N54): a line's words on the window — all of it, or a piece of it (or it of a piece) four characters or more.
    static func shows(_ rows: [[Piece]], _ line: String) -> Bool {
        let want = plain(line)
        guard !want.isEmpty else { return true }
        return rows.joined().contains { p in
            let t = plain(p.text)
            guard !t.isEmpty else { return false }
            return t == want || (min(t.count, want.count) >= 4 && (want.contains(t) || t.contains(want)))
        }
    }

    /// The newest line read with words of its own (not a 「[图片]」 made for a message with none), for `shows`.
    static func newestWords(_ lines: [String]) -> String {
        lines.last { !$0.hasPrefix("[") && plain($0).count >= 2 } ?? ""
    }

    /// A quote's first line: 「name：…」, the name 1–20 long.
    static func quoteHead(_ text: String) -> Bool {
        guard let i = text.firstIndex(where: { $0 == "：" || $0 == ":" }) else { return false }
        return (1...20).contains(text.distance(from: text.startIndex, to: i)) && !text.hasPrefix("http")
    }

    /// What a quote quotes: a kind of message read by opening it; a file's name read loosely (「研判，pdf」, 「研判 .pdf」).
    static func quotedKind(_ text: String) -> Kind? {
        if let k = kind(of: text) { return k }
        // 211 (Echo 210 11-30 00:56, WeChat: 「这里说的是什么」 quoting an article's card — its quote 「♪不用敲一行代码！…」, the
        // link's icon read 「♪」 — taken for a quote of words, the article never opened): a card's quote is a link's
        if cardQuoteTitle(text) != nil { return .link }
        // 198 (Echo 197 11-28 05:30: WeChat's quote of a picture reads its writer only, 「OWNER_NAME:」 — the thumbnail beside
        // it has no words — so 「这是什么」 and 「这又是什么」 went without the pictures they asked about): a writer and
        // nothing after is a picture's quote (clicked, it opens in the viewer)
        if quoteHead(text), let i = text.firstIndex(where: { $0 == "：" || $0 == ":" }),
           text[text.index(after: i)...].allSatisfy({ $0.isWhitespace }) { return .image }
        let t = text.lowercased().filter { !$0.isWhitespace }
        for ext in fileExtensions where t.count > ext.count + 1 && t.hasSuffix(ext) {
            if let c = t.dropLast(ext.count).last, ".，,。".contains(c) { return .file }
        }
        return nil
    }

    /// 192 (user 11-27: 「別人發了一個…我一時半會兒沒問你…過一段時間我會問你，你也能知道」): what a message is known by
    /// in a chat's memory of what was seen — its address, its file's name, else its first words.
    static func memoryKey(_ text: String) -> String {
        if let k = linkKey(text) { return k }
        if let f = fileName(text) { return plain(f.lowercased()) }
        return String(plain(text.lowercased()).prefix(12))
    }
    static func sameMemory(_ a: String, _ b: String) -> Bool {
        a == b || (a.count >= 8 && b.count >= 8 && (a.hasPrefix(b) || b.hasPrefix(a) || sameLink(a, b)))
    }

    /// The question reported with what it quotes and what was seen in it (or why not).
    static func quotedReport(question: String, quoted: String, kind: Kind, seen: String?, failed: String?) -> String {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let what = "引用的\(label(kind))：\(quoted)"
        if let seen, !seen.isEmpty { return "\(q)\n（\(what)；小蓝看了：\(seen)）" }
        return "\(q)\n（\(what)；小蓝没能打开看：\(failed ?? "原因不明")）"
    }

    static func report(_ line: String, kind: Kind, seen: String?, failed: String?) -> String {
        let head = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let mark = "[\(label(kind))]"
        let first = tag(head) == kind ? head : (head.isEmpty ? mark : "\(mark) \(head)")
        if let seen, !seen.isEmpty { return "\(first)\n\(seen)" }
        return "\(first)\n（小蓝没能打开看：\(failed ?? "原因不明")）"
    }

    /// 193 (N53, Echo 192 18:08: a photo of an ID card reported with its holder's name and visa details, and every word
    /// read off it sent along; the owner's bank statement .xls tried too): an ID, a bank card, a statement and the like —
    /// said what it is; the words read off a picture of one are not sent, and runs of digits are masked.
    static let sensitiveWords = ["身份证", "身份證", "居民身份", "护照", "護照", "签证", "簽證", "居留", "外国人登录", "外國人登錄",
                                 "驾驶证", "駕駛證", "驾照", "銀行卡", "银行卡", "借记卡", "信用卡", "卡号", "卡號", "对账单", "对帐单",
                                 "對帳單", "交易明细", "交易明細", "账户", "帳戶", "流水", "余额", "餘額", "社保", "户口", "证件", "證件",
                                 "passport", "visa", "residence card", "bank", "statement", "id card", "identity card", "iban"]
    static func sensitive(_ text: String) -> Bool {
        let t = text.lowercased()
        return sensitiveWords.contains { t.contains($0) }
    }

    /// Runs of four digits or more (spaces, dashes, dots, commas, slashes or colons inside them) as 「****」.
    static func masked(_ text: String) -> String {
        guard let re = try? NSRegularExpression(pattern: #"\d[\d \-.,/:]*\d"#) else { return text }
        let ns = text as NSString
        var out = text
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)).reversed() {
            let run = ns.substring(with: m.range)
            guard run.filter(\.isNumber).count >= 4, let r = Range(m.range, in: out) else { continue }
            out.replaceSubrange(r, with: "****")
        }
        return out
    }

    /// For the model looking at pictures and video frames: what it is, briefly, in Chinese; no numbers of a person.
    /// 192: which app a look is made in, said before the ask (the window's bar names both).
    static func appSaid(_ app: XiaoLanOrders.App) -> String {
        app == .wework ? "（这是在企业微信里。）" : "（这是在微信里，不是企业微信。）"
    }

    /// 218 (Echo 217, 12-02 17:48–18:03, pictures and videos sent from a phone: 「右上角有录屏和满电标识」, 「红色圆圈」,
    /// 「这是企业微信里的手机录屏界面」 in what was told of them — the pointer left on the picture, the iPad's status bar
    /// over it): the screen's own things named, not to be told.
    static let lookSystem = """
    你是聊天助手的眼睛。用户发来的是聊天软件里一张图片、一个视频的几帧截图，或者点开的网页截图。\
    用简体中文简短说明内容（不超过120字）：是什么东西、主要的人和物、画面里写着的重要文字。\
    如果是证件、银行卡、合同等含个人信息的，只说是什么类型，不要抄写姓名以外的号码（身份证号、手机号、卡号等）。\
    截图顶部的状态栏可能同时写着「微信」「企业微信」等几个 App 的名字，不要据此说是在哪个 App 里；问题里说了是哪个 App 才照说。\
    截图是从平板屏幕上截下来的，下面这些是平板和聊天软件自己的东西，不是内容，不要描述也不要提到：\
    画面上的红色圆圈（鼠标指针）；最上面一条写着时间、日期、电量、录屏红点的状态栏；返回箭头、关闭按钮、播放进度条、窗口的圆角和边框。\
    只说图片或视频本身拍的、画的、写的是什么，不要说「这是某某软件的截图／录屏界面」。\
    只输出说明本身，不要加前缀。
    """

    // MARK: @me

    /// 188 (B29): the owner's names in the words, @ as OCR reads it (full-width 「＠」 on WeChat, a space after it).
    static func atMe(_ text: String, names: [String]) -> Bool {
        let t = text.replacingOccurrences(of: "＠", with: "@").replacingOccurrences(of: "@ ", with: "@")
        return names.contains { !$0.isEmpty && t.contains("@" + $0) }
    }

    static func plain(_ s: String) -> String {
        s.filter { !$0.isWhitespace && !$0.isPunctuation && !$0.isSymbol }
    }
}

/// 188: each kind of message can be read or left alone (user 11-27: 「不是所有的都要看」; what is looked at when is the
/// user's to say later), and replies can quote or not. All on until told otherwise (test channel POST /media).
enum MediaSettings {
    static func key(_ k: XiaoLanMediaFind.Kind) -> String { "media_\(k.rawValue)_onV1" }
    static let quoteKey = "media_quote_onV1"

    static func on(_ k: XiaoLanMediaFind.Kind) -> Bool { UserDefaults.standard.object(forKey: key(k)) as? Bool ?? true }
    static func set(_ k: XiaoLanMediaFind.Kind, _ on: Bool) { UserDefaults.standard.set(on, forKey: key(k)) }
    static var quoteOn: Bool {
        get { UserDefaults.standard.object(forKey: quoteKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: quoteKey) }
    }
}
