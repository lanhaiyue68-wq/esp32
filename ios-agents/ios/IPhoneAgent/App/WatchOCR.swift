import UIKit

/// 小藍 (164): a WeChat chat read like 智微兔 reads it, without a model (docs/xiaolan-engine-logic.md). 智微兔 reads the
/// text of WeChat's controls; iOS lets no app read another app's, so here the text comes from the system's own
/// recognizer (CandidatePicker.rows: Apple Vision, on the device, free and offline) and who wrote a line from the
/// colour just left of it. Measured on the customer's iPad 9, light mode, 11-25: the chat background (237, 237, 237),
/// their bubble white (254), my bubble green (~150, 235, 106). Grey left beside the avatars = a sender's name (groups);
/// grey elsewhere = a time or a system line (left out). Lines of one bubble that follow each other are one message.
enum WatchOCR {
    enum Kind: Equatable { case mine, theirs, grey, other }

    /// The frame's pixels, RGBA, top row first.
    struct Pixels {
        let w: Int, h: Int
        let bytes: [UInt8]

        init?(_ jpeg: Data) {
            guard let image = UIImage(data: jpeg)?.cgImage else { return nil }
            let w = image.width, h = image.height
            guard w > 10, h > 10 else { return nil }
            var bytes = [UInt8](repeating: 0, count: w * h * 4)
            let drawn: Bool = bytes.withUnsafeMutableBytes { buffer in
                guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                return true
            }
            guard drawn else { return nil }
            self.w = w
            self.h = h
            self.bytes = bytes
        }

        func rgb(_ x: Double, _ y: Double) -> (Int, Int, Int) {
            let px = min(max(Int(x * Double(w)), 0), w - 1), py = min(max(Int(y * Double(h)), 0), h - 1)
            let i = (py * w + px) * 4
            return (Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2]))
        }

        /// The top of the input bar or the keyboard: the first row below `from` that is white nearly edge to edge (the
        /// chat's own rows are grey at the sides).
        /// 214 (Echo 213 on the iPad, 12-01 00:32, 00:39 and 01:22, each time WeCom typed with WeChat's chat open:
        /// WeChat's bar rises with WeCom's keyboard and stays up when it goes, a blank white under it; WeCom's window,
        /// the front one, darkens the right third of WeChat's with its shadow — 247 down to 243 at 0.74 of the window
        /// and 214 at its edge — so no row was white edge to edge, no bar was told, the chat was read down to the
        /// window's bottom, the voice button passed for an avatar and the field with the blank under it for a picture
        /// of theirs: 「し[图片]」 reported three times of three, looked at and answered. A bubble showing through the
        /// bar's top does the same to a chat scrolled up): with no such row, the first row white over its left or its
        /// right 0.62, its edge there white too — the neighbour's shadow, or a bubble under the bar, is on one side; a
        /// chat's own rows have the grey margin and the avatars' column on either. A row white edge to edge anywhere below comes first, as
        /// before. Over 26,500 windows of recorded frames (11-28 to 12-01) every answer there was stays; where there was
        /// none, the bar's top is given (WeChat's 0.78 raised, 0.93 at the bottom; WeCom's 0.75 and 0.88).
        func inputTop(from: Double) -> Double? {
            let step = max(1, h / 400), across = max(1, w / 60)
            let n = (w + across - 1) / across
            let part = max(1, Int((Double(n) * 0.62).rounded()))
            var y = Int(from * Double(h)), onOneSide: Double?
            while y < h {
                var white = 0, left = 0, right = 0, leftEdge = 0, rightEdge = 0, k = 0
                for x in stride(from: 0, to: w, by: across) {
                    let i = (y * w + x) * 4
                    if bytes[i] >= 243 && bytes[i + 1] >= 243 && bytes[i + 2] >= 243 {  // the bar is 246, the chat 237
                        white += 1
                        if k < part { left += 1 }
                        if k >= n - part { right += 1 }
                        if k < 3 { leftEdge += 1 }
                        if k >= n - 3 { rightEdge += 1 }
                    }
                    k += 1
                }
                if white * 10 >= n * 9 { return Double(y) / Double(h) }
                // white from the window's very edge too: a chat's row through a white avatar and a long white bubble
                // beside it has the margin's grey there
                if onOneSide == nil, (left * 10 >= part * 9 && leftEdge >= 2) || (right * 10 >= part * 9 && rightEdge >= 2) {
                    onOneSide = Double(y) / Double(h)
                }
                y += step
            }
            return onOneSide
        }
    }

    static func kind(of c: (Int, Int, Int)) -> Kind {
        let (r, g, b) = c
        if g > r + 40 && g > b + 60 { return .mine }
        // 172: WeCom's own bubble is light blue; its chat background (236, 237, 241) is only a little blue.
        if b >= 230 && b - r >= 20 && g >= 200 && r >= 150 { return .mine }
        if r >= 247 && g >= 247 && b >= 247 { return .theirs }
        if abs(r - g) < 10 && abs(g - b) < 10 && (222...246).contains(r) { return .grey }
        return .other
    }

    /// What a line of text sits on: a few points left of its first letter, past the anti-aliasing, still inside a
    /// bubble's padding.
    static func kind(_ box: CGRect, _ px: Pixels) -> Kind {
        for dx in [0.006, 0.010, 0.004] {
            let k = kind(of: px.rgb(Double(box.minX) - dx, Double(box.midY)))
            if k != .other { return k }
        }
        return .other
    }

    /// "测试群(6)" → ("测试群", group); a private chat has no head count.
    static func titled(_ title: String) -> (name: String, group: Bool) {
        var t = withoutIconTail(title.trimmingCharacters(in: .whitespaces))
        // 202 (Echo 201 11-28 22:16: a new WeCom group's title read 「Echo201测试群企微（3）◎…」 — its logo and a 「…」 after the
        // head count — so 207 and 219 found it 「not the group」): up to three marks after the head count, none Chinese,
        // are no part of the name
        if let r = t.range(of: #"[（(]\d+[)）][^()（）\p{Han}]{1,3}$"#, options: .regularExpression),
           let close = t[r].firstIndex(where: { $0 == ")" || $0 == "）" }) {
            t = String(t[...close])
        }
        guard let open = t.lastIndex(where: { $0 == "(" || $0 == "（" }), t.hasSuffix(")") || t.hasSuffix("）") else { return (t, false) }
        let inside = t[t.index(after: open)..<t.index(before: t.endIndex)]
        guard !inside.isEmpty, inside.allSatisfy(\.isNumber) else { return (t, false) }
        return (String(t[..<open]).trimmingCharacters(in: .whitespaces), true)
    }

    /// 180 (Echo 178 on the iPad, 11-25: "企微测试群（7）Q", list "企微测试群Q"): the WeCom logo after an external group's
    /// name is read as a "Q"; one Q right after a CJK character or a bracket is that icon, not the name.
    /// 181 (Echo 180 on the iPad, 11-25: "企微测试群（7）0", the chat not taken for 企微测试群 and its new line kept as
    /// history): right after the head count the logo is read as a 0 or an O too. The（7）is the head count, no name.
    /// 182 (Echo 181, 11-26: "企微测试群（7）9", the chat not taken for 企微测试群: the reply order failed, and its old
    /// lines were reported as new under a chat of that name): after the head count nothing of the name follows, so any
    /// one character there is the logo, whatever it is read as.
    static func withoutIconTail(_ s: String) -> String {
        guard let last = s.last, s.count >= 2 else { return s }
        let before = s[s.index(before: s.index(before: s.endIndex))]
        let afterCount = before == ")" || before == "）"
        let logo = "QqＱ".contains(last) && before.unicodeScalars.contains(where: { $0.value >= 0x2E80 })
            || afterCount && last != ")" && last != "）" && !last.isWhitespace
        return logo ? String(s.dropLast()).trimmingCharacters(in: .whitespaces) : s
    }

    /// 182 (Echo 181, 11-26): words of the apps' own controls read as messages and reported: 文件传输助手's
    /// "按住说话" (the voice bar, while recording), WeCom's "哦。•转换完成" (a voice note's transcript and its label).
    /// A line that is only such words is dropped; the label after a transcript is cut off.
    static let uiPhrases = ["按住说话", "按住說話", "松开发送", "鬆開發送", "松开取消", "鬆開取消", "滑到这里转文字",
                            "滑到這裡轉文字", "上滑取消"]
    static let uiTails = ["转换完成", "轉換完成", "转文字完成", "轉文字完成"]
    /// WeCom's quick bar over a chat's input (180, 182: it tells WeCom's chats).
    /// 184 (C14; Echo 183, 11-26: "企业名片 ¥发起收款 客户转账" reported from a private chat): a private chat's bar
    /// has 服务总结 and 客户转账 too.
    static let quickBarWords = ["企业名片", "企業名片", "快捷回复", "快捷回覆", "发起收款", "發起收款", "推荐客服", "推薦客服",
                                "服务总结", "服務總結", "客户转账", "客戶轉賬", "客户转帐", "客戶轉帳"]

    /// 183 (Echo 182 overnight, 11-26: "¥发起收款 •推荐客服", "发起收款 ●推荐客服" reported 24 times): a line that is
    /// WeCom's quick bar (its buttons read with their icons as ¥ • ●, a stray character at most) is dropped too.
    /// 218 (the owner's rule of 12-02: a call is left alone — not answered, not asked about; Echo 217 21:37, WeChat: the
    /// two calls not taken that night stood in the chat as 「の未應答」 and 「口未應答」 — the handset's and the camera's
    /// mark read as a stray character — were reported as two messages and answered 「不好意思，我没太明白您的意思」):
    /// a call's own record in a chat is no message. Told by its words alone when only a call says them; 「已取消」 and
    /// 「已拒绝」, which a person may write, only with the mark's stray character by them.
    static let callRecords = ["未应答", "未應答", "未接听", "未接聽", "对方已取消", "對方已取消", "对方无应答", "對方無應答",
                              "对方已拒绝", "對方已拒絕", "忙线未接听", "忙線未接聽", "对方忙线中", "對方忙線中",
                              // 246 (Echo 245 on the iPad, 12-11 03:23 台北: a friend's call taken on another device stood in
                              // the chat as 「コ已在其他裝置接聽」, was reported as their message and answered 「咋发乱码啦」)
                              "已在其他设备接听", "已在其他装置接听", "已在其他裝置接聽", "已在其他設備接聽", "已在其他設備接听", "已在其它设备接听", "已在其它装置接听"]
    static let callRecordsMarked = ["已取消", "已拒绝", "已拒絕"]
    static func callRecord(_ text: String) -> Bool {
        var bare = text.filter { !$0.isWhitespace }
        for tag in ["[语音通话]", "[視頻通話]", "[视频通话]", "[語音通話]", "［语音通话］", "［视频通话］", "语音通话", "视频通话", "語音通話", "視頻通話", "視訊通話"] {
            bare = bare.replacingOccurrences(of: tag, with: "")
        }
        if bare.range(of: #"^.{0,2}(通话时长|通話時長|聊天时长|聊天時長)\d{1,2}[:：]\d{2}([:：]\d{2})?.{0,1}$"#, options: .regularExpression) != nil { return true }
        if callRecords.contains(where: { bare.hasSuffix($0) && bare.count <= $0.count + 2 || bare.hasPrefix($0) && bare.count <= $0.count + 2 }) { return true }
        // one stray character with it, and that no word's: the mark as it is read (「し」, 「の」, 「C」, 「口」) — 「订单已取消」 is a message
        func mark(_ rest: Substring) -> Bool {
            guard rest.count == 1, let c = rest.unicodeScalars.first else { return false }
            return rest == "口" || !c.properties.isIdeographic
        }
        return callRecordsMarked.contains { p in
            (bare.hasSuffix(p) && mark(bare.dropLast(p.count))) || (bare.hasPrefix(p) && mark(bare.dropFirst(p.count)))
        }
    }

    /// 247 (owner 12-11: list preview 「视频通话］」 / 「[语音通话]」 after a call): never reopen a chat without a red mark for a call preview.
    static func isCallPreview(_ text: String) -> Bool {
        if callRecord(text) { return true }
        let bare = text.filter { !$0.isWhitespace }.trimmingCharacters(in: CharacterSet(charactersIn: "[]［］()（）"))
        return ["视频通话", "语音通话", "視頻通話", "語音通話", "視訊通話", "通话已结束", "通話已結束"].contains(bare)
    }

    static func withoutUIWords(_ text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let bare = t.filter { !$0.isWhitespace }
        if uiPhrases.contains(bare) { return "" }
        if callRecord(bare) { return "" }  // 218
        // 193 (N75, Echo 193 11-27 21:35: a stray 「し」 read off WeChat's window went to the server as a message and was
        // answered): a line of one or two kana only is no one's words here (the chats are Chinese; an icon read as kana)
        if (1...2).contains(bare.count), bare.unicodeScalars.allSatisfy({ (0x3040...0x30FF).contains($0.value) }) { return "" }
        // 185 (B19, Echo 184, 11-26: WeChat's voice notes 2" and 6" were reported as 「小）2"」「小）6"」): a line that is
        // a voice note's length (its speaker read as a stray character or two) is no text.
        if bare.range(of: #"^[^0-9]{0,2}[0-9]{1,2}["”″＂']$"#, options: .regularExpression) != nil { return "" }
        let squeezed = bare.filter { !"¥￥•·・●○◎".contains($0) }
        // 189 (N24, Echo 189, 11-27 12:29 首爾: WeCom's private chat with 主人: the quick bar's ¥ of 「¥发起收款」, read on
        // a line of its own, was reported as a message 「¥」 and answered): a line of the bar's icons alone is no text
        if squeezed.isEmpty && !bare.isEmpty { return "" }
        var rest = squeezed
        for w in quickBarWords { rest = rest.replacingOccurrences(of: w, with: "") }
        if rest.count < squeezed.count && rest.count <= 1 { return "" }
        // 184 (C14): two of the bar's buttons on one line is the bar, whatever else was read with it.
        if quickBarWords.filter({ squeezed.contains($0) }).count >= 2 { return "" }
        for tail in uiTails where bare.hasSuffix(tail) {
            if let r = t.range(of: tail, options: .backwards) { t = String(t[..<r.lowerBound]) }
            t = t.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "•·・●")))
        }
        return t
    }

    /// 182 (Echo 181, 11-26: WeCom's line to 企微测试群 dropped in over WeChat's 测试群 as a banner, and was reported as
    /// 测试群's): an in-app banner sits in the title bar's band, left-aligned, "name: message". The chat's own title is
    /// centred and has no colon there. While one shows, the chat is not read (it goes in a few seconds).
    static func bannerShown(_ pieces: [CandidatePicker.Piece], px: Pixels? = nil) -> Bool { bannerPiece(pieces, px: px) != nil }
    /// 218 (Echo 217, 12-02 20:38: Echo's own notice 「小蓝有一条回复没发出去 / 「主人」：小蓝输入法没有发送成功…」 lay
    /// across the screen's top, from 0.16 to 0.84, over both windows' title bars; neither window's own picture holds a
    /// banner's 「name: message」 at its left, so none was told — WeCom's title read 「现在」, the banner's time, and its
    /// back arrow's click fell on the banner: Echo came to the front and the watch stopped): a notice of the system's,
    /// by the whole screen's top band — a line of words there 0.3 of the screen wide or more that runs across the
    /// screen's middle. A window's own title is short and centred in its window; with two windows the gap is there.
    static func screenBanner(_ pieces: [CandidatePicker.Piece]) -> Bool {
        pieces.contains { p in
            (0.02...0.09).contains(Double(p.box.midY)) && Double(p.box.width) >= 0.3
                && Double(p.box.minX) < 0.45 && Double(p.box.maxX) > 0.55
        }
    }
    /// 188 (B45, Echo 187, 11-27: twice the owner's line in 测试群 was lost under its red mark, nothing logged): a
    /// window's words are read from its very top, so WeChat's window had the iPad's status bar in them, 「◀企业微信 01:00
    /// 11月27日周五 微信」 at y ~0.016 with its time's colon, on the band's top edge (0.02): a box a little lower made every
    /// read of the chat "under a banner", so not read at all. A banner's line with a colon is its message, under its
    /// title (~0.05–0.10): from 0.03 down; the status bar and a chat's own time labels are never one.
    /// 188 (B45 again, Echo 187, 11-27 17:35: WeCom's 企微测试群 opened for a quote and a video, nothing read, nothing
    /// logged: 小藍's own blue line 「【模拟服务器】收到：［图片］」 sat at the window's top, from 0.26 across, a colon in
    /// it): a banner is two lines, its title and right under it its message, starting at the same place; one line with
    /// a colon is none.
    /// 188 night (Echo 188, 11-27 08:00: my own long green bubble 「…长消息：这一条故意写得比较长，」, two lines from the same
    /// place at the window's top, was taken for a banner: the back waited 5 s and WeCom's order with it, 25.5 s): a line
    /// on a bubble of mine (green, WeCom's blue) is no banner's, with the window's picture at hand.
    static func bannerPiece(_ pieces: [CandidatePicker.Piece], px: Pixels? = nil) -> CandidatePicker.Piece? {
        let messageLine = pieces.first { p in
            if let px, kind(p.box, px) == .mine { return false }
            return (0.03...0.14).contains(Double(p.box.midY)) && Double(p.box.minX) < 0.3 && p.text.count >= 4
                && (p.text.contains(":") || p.text.contains("："))
                && !(Double(p.box.midY) < 0.045 && statusBar(p.text)) && !WatchReport.timeLabel(p.text)
                && pieces.contains { t in
                    !(t.box == p.box && t.text == p.text) && (0.012...0.05).contains(Double(p.box.midY - t.box.midY))
                        && abs(Double(t.box.minX - p.box.minX)) <= 0.04
                }
        }
        if let messageLine, !stuckBanner(messageLine) { return messageLine }
        // 210 (Echo 209 11-30 23:14, WeCom: Echo's own notification down over the window's top — 「…去。请看一下这个聊天，
        // 需要的话 / 手动回复。」, no colon — its words read as the chat's title, and a chat 「去。请看一下这个聊天，需要话」
        // made up and reported): a banner's own time, 「现在」 or 「刚刚」, by the window's top right
        return pieces.first { p in
            let t = p.text.filter { !$0.isWhitespace }
            return ["现在", "現在", "刚刚", "剛剛"].contains(t) && (0.01...0.13).contains(Double(p.box.midY)) && Double(p.box.minX) > 0.7
        }
    }
    /// 243 (Echo 241 on the iPad, 12-10 05:26, WeCom's 企微测试群: the lower half of a long white bubble right under the
    /// title bar — 「…：一」 under its line before, from the same place — taken for a banner 「name: message」 for 22 s,
    /// the chat read under its band and the back waited for it to go): a banner slides away in a few seconds; the same
    /// words at the same place over `bannerStays` seconds are the chat's own line, no banner. Kept only while the watch
    /// runs (`bannerClock` set by it); nil — the tests — no memory.
    struct BannerSeen { var text: String; var y: Double; var first: Double; var last: Double }
    static var bannerClock: (() -> Double)?
    static var bannersSeen: [BannerSeen] = []
    static let bannerStays = 6.0
    static func stuckBanner(_ p: CandidatePicker.Piece) -> Bool {
        guard let clock = bannerClock else { return false }
        let t = clock(), y = Double(p.box.midY)
        bannersSeen.removeAll { t - $0.last > 15 }  // not seen a while: a new one if it comes again
        if let i = bannersSeen.firstIndex(where: { $0.text == p.text && abs($0.y - y) < 0.01 }) {
            bannersSeen[i].last = t
            return t - bannersSeen[i].first > bannerStays
        }
        bannersSeen.append(BannerSeen(text: p.text, y: y, first: t, last: t))
        if bannersSeen.count > 20 { bannersSeen.removeFirst() }
        return false
    }
    /// 188 (B45): under a banner the window is still read, its top (the banner's band) left out: the new lines are at
    /// the bottom, and nothing is lost when the banner was not one.
    static let bannerBand = 0.15
    /// 188: the iPad's status bar as read: a time with a date or weekday, or the ◀ back to the app before.
    static func statusBar(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        return t.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression) != nil
            && (t.contains("月") || t.contains("周") || t.contains("星期") || t.hasPrefix("◀") || t.hasPrefix("<"))
    }

    /// A read line: what the recognizer found and what it sits on.
    struct Piece: Equatable { var text: String; var box: CGRect; var kind: Kind }

    /// The chat's messages, oldest first, from the pieces between the title bar and the input bar.
    static func lines(_ pieces: [Piece], title: String) -> WatchReport.Screen {
        let (name, group) = titled(title)
        var lines: [WatchReport.Line] = []
        var sender = group ? "" : name
        var open: (kind: Kind, text: String, top: Double, bottom: Double, height: Double)?
        // 219 (218 on the iPad, 12-03 07:51: 简体拼音 on its way up under WeChat's field, three of its keys read on a row —
        // 「9 e t」 — a line of 主人's, reported and answered): a line made of three or more pieces, each one letter or
        // digit, is a keyboard's keys; a person's 「1 2 3」 is read in one piece
        var parts = 0, keys = 0
        func key(_ t: String) -> Bool {
            let s = t.filter { !$0.isWhitespace }
            return s.count == 1 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
        }
        func close() {
            if parts >= 3, keys == parts { open = nil }
            if let o = open {
                var text = XiaoLanMediaFind.dotMisread(withoutUIWords(o.text))  // 211
                if let card = XiaoLanMediaFind.fileCardLine(text) { text = card }  // 204: a file card the same as it comes in
                if !text.isEmpty {
                    lines.append(WatchReport.Line(sender: o.kind == .mine ? "我" : (sender.isEmpty ? name : sender), text: text,
                                                  mine: o.kind == .mine, y: o.top))  // 193: its place, to count by avatars
                }
            }
            open = nil
        }
        let sorted = pieces.sorted { abs($0.box.midY - $1.box.midY) < min($0.box.height, $1.box.height) / 2
            ? $0.box.minX < $1.box.minX : $0.box.midY < $1.box.midY }
        for p in sorted {
            // 198 (Echo 197 11-28 05:16: WeCom's floating 「↓ 1条新消息」 chip, read 「¥1条新消息」, reported as the owner's line
            // and answered): the chip is no message
            if newMessagesChip(p.text) { continue }
            if moneyChip(p) { continue }  // 219
            // 209 (Echo 207 and 208 11-29, WeChat: a .doc card read 「全新行车 / 记录仪.docx」, its icon 「W」 on its light blue —
            // taken for a bubble of mine by that blue — and 「305KB未下载」: the W closed the card's line, so its size came out
            // a message of its own, reported, and the card was never opened): a file icon's letters right by a file's name
            // are no line
            if let o = open, XiaoLanMediaFind.fileIconLetters(p.text), XiaoLanMediaFind.fileName(o.text) != nil,
               Double(p.box.minY) - o.bottom < 0.03 { continue }
            let top = Double(p.box.minY), bottom = Double(p.box.maxY), height = Double(p.box.height)
            switch p.kind {
            case .mine, .theirs:
                if var o = open, o.kind == p.kind {
                    let sameRow = abs((top + bottom) / 2 - (o.top + o.bottom) / 2) < min(height, o.height) / 2
                    let nextRow = top - o.bottom < 0.7 * max(height, o.height)
                    // 192 (B28, Echo 185 11-26: 「6原生家庭创伤治愈.docx」 and 「12KB未下载」 reported as two messages): a file
                    // card's size, smaller and lower under its name, is the card's
                    let cardSize = XiaoLanMediaFind.fileSizeLine(p.text) && XiaoLanMediaFind.fileName(o.text) != nil && top - o.bottom < 0.05
                    if sameRow || nextRow || cardSize {
                        (parts, keys) = (parts + 1, keys + (sameRow && key(p.text) ? 1 : 0))
                        o.text += sameRow ? " " + p.text : p.text
                        o.bottom = max(o.bottom, bottom)
                        open = o
                        continue
                    }
                }
                close()
                open = (p.kind, p.text, top, bottom, height)
                (parts, keys) = (1, key(p.text) ? 1 : 0)
            case .grey:
                close()
                // 192 (B30, Echo 185 11-26: 测试群's 「185要撤回」 recalled, the chat's grey 「"OWNER_WECHAT_REMARK" 撤回了一条消息」 not
                // reported, the server keeping what was taken back): someone's recall is a line of its own
                if let who = XiaoLanMediaFind.recaller(p.text) {
                    lines.append(WatchReport.Line(sender: who, text: XiaoLanMediaFind.recallLine(who), mine: false, y: top))
                    continue
                }
                // A name sits just right of the avatars, short; times and system lines are centred and wide.
                if group, p.box.minX < 0.2, p.box.maxX < 0.6 { sender = p.text.trimmingCharacters(in: .whitespaces) }
            case .other:
                continue
            }
        }
        close()
        return WatchReport.Screen(title: name, group: group, lines: lines)
    }

    /// 219 (218 on the iPad, 12-03: 「托底测试会转账」, 「[语音] 6"公红包」 — a line of theirs at the chat's top read with
    /// more words after it, never read so before, and new again; the whole screen read 11:40: 「会转账」 by itself at 0.90
    /// across the window, 0.12 down): the chip WeChat floats at a chat's top right while a red packet or a transfer
    /// is not taken (「« 红包」, 「« 转账」; its mark read as a character or two) is no line and no part of one. A line of
    /// mine with those words starts further left and is on my colour.
    static func moneyChip(_ p: Piece) -> Bool {
        let t = p.text.filter { !$0.isWhitespace }
        guard p.kind != .mine, Double(p.box.minX) >= 0.78, Double(p.box.midY) < 0.2, (2...4).contains(t.count) else { return false }
        return ["红包", "紅包", "转账", "轉賬", "转帐", "轉帳"].contains { t.hasSuffix($0) }
    }

    /// 198: the chip a chat floats when new lines came in below the view (「↓ 1条新消息」, 「3條新消息」, its arrow read as
    /// a mark or two: 「¥1条新消息」); a line that only mentions new messages in a sentence is longer.
    static func newMessagesChip(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        // 211 (Echo 210 11-30 01:00, WeCom: 「↓ 7条新消息」 read 「会7条新消息」 — its arrow a character — and taken for a line
        // of mine): one character of any kind before the count
        return t.range(of: #"^.?[^\p{Han}0-9]{0,2}[0-9]{1,3}\+?[条條則则]新(消息|訊息)$"#, options: .regularExpression) != nil
    }

    /// 165: where to tap to type in a chat, with no model: in the white field just under the input bar's top (iPad
    /// WeChat 11-25: bar from 0.645, field centre ~0.672 with the keyboard up; at the bottom without it).
    static func inputBox(_ jpeg: Data) -> CGPoint? {
        guard let px = Pixels(jpeg), let top = px.inputTop(from: 0.3) else { return nil }
        let y = min(top + 0.027, 0.985)
        let (r, g, b) = px.rgb(0.45, y)
        return r >= 250 && g >= 250 && b >= 250 ? CGPoint(x: 0.45, y: y) : nil
    }

    /// The chat on screen (its title already read and checked by the caller), or nil when the frame cannot be read or
    /// a banner covers its top. 182 (user 11-26: "速度太慢了"): `rows`, the window's words already read for this very
    /// frame, are used as they are instead of reading the picture a second time.
    /// `banner` false: read even under a banner (checking my own newest line after a send; a banner is never mine).
    static func screen(_ jpeg: Data, title: String, rows: [[CandidatePicker.Piece]]? = nil, banner: Bool = true) -> WatchReport.Screen? {
        guard let px = Pixels(jpeg) else { return nil }
        let bottom = px.inputTop(from: 0.12) ?? 0.95
        let read = Array((rows ?? CandidatePicker.rows(in: jpeg, top: 0.08, bottom: bottom)).joined())
        let top = banner && bannerShown(read, px: px) ? bannerBand : 0.085  // 188 (B45): the banner's band left out, not the window
        let pieces = read
            .filter { Double($0.box.minY) > top && Double($0.box.maxY) < bottom }
            .map { Piece(text: $0.text, box: $0.box, kind: kind($0.box, px)) }
        // 188: voice notes, videos and pictures as lines of their own; words read off a picture are none
        return lines(bySide(XiaoLanMediaFind.withMedia(pieces, px, top: top, bottom: bottom), px), title: title)
    }

    /// 173 (user 11-25 on WeCom: "我發的那個泡泡…他就還是白色嘛"): who wrote a bubble is the side its avatar is on, not
    /// its colour alone (WeCom's bubbles can be white both ways). A bubble's first line sits beside its avatar: an avatar
    /// on the left only = theirs, on the right only = mine. The lines under it (past the avatar) keep that bubble's
    /// side. Grey (names, times) stays as it is.
    /// 182 (Echo 181, 11-26: the owner's wide green bubble "【小蓝测试】181 个微发消息 / 0001" had its second line
    /// reported five times as someone else's): a green (WeChat) or blue (WeCom) bubble is always mine, whatever the
    /// strips beside it show (a wide bubble's own edge reaches into the left avatar strip). Only a white line is told by
    /// the side of its avatar.
    /// 202 (Echo 201 11-28 23:45 and 11-29 00:01: every video in either app — 「0:03」 on its thumbnail's corner, read —
    /// never a line in the watch, its 「[视频] 0:03」 taken by 198's rule for 「words on a picture」 and dropped; with a red
    /// mark the list's preview 「[视频]」 saved it, one that came in while the chat was open was lost): the lines
    /// withMedia makes for messages with no words (a video, a picture, a voice note) are lines, on a picture or not.
    /// 244: a 视频号 card's line (「[视频号] author」, a picture block) too: whether it is new is told by its place, as a
    /// picture's is, never by the words read on it (XiaoLanSelf.plain)
    static func mediaLine(_ text: String) -> Bool {
        ["[视频]", "[图片]", "[语音]", "[视频号]", "[視頻號]"].contains { text.hasPrefix($0) }
    }

    static func bySide(_ pieces: [Piece], _ px: Pixels) -> [Piece] {
        let sorted = pieces.sorted { $0.box.midY < $1.box.midY }
        var out: [Piece] = []
        var last: Piece?
        for var p in sorted {
            if p.kind == .theirs {
                switch avatarSide(p.box, px) {
                case .some(.theirs): p.kind = .theirs
                case .some(.mine): p.kind = .mine
                default:
                    // 242 (Echo 241 on the iPad, 12-10 15:13, a private chat: the owner's own 6" voice note, sent by hand,
                    // and WeChat's words for it in a white box right under it — no avatar beside them, white — read as the
                    // friend's line; the voice was opened, written out and answered as the friend's, the owner: 「他回的口吻
                    // 相當於我是對方一樣，他怎麼接我的話」): white words with no avatar beside them, right under a voice note
                    // of mine (0.027 below it there), are that note's words: mine. Their later lines follow them (below).
                    if let l = last, l.kind == .mine, l.text.hasPrefix("[语音]"), Double(p.box.minY - l.box.maxY) < 0.06 {
                        p.kind = .mine
                    } else
                    // No avatar beside it: a later line of the bubble above, if it follows on closely in the same colour.
                    if let l = last, l.kind == .mine || l.kind == .theirs,
                       Double(p.box.minY - l.box.maxY) < 0.8 * Double(max(p.box.height, l.box.height)),
                       kind(p.box, px) == kind(l.box, px) {
                        p.kind = l.kind
                    } else if !inBubble(p.box, px), !mediaLine(p.text) {
                        // 198 (Echo 198 11-28 18:11: 「2」 and 「9 W e t」 off my own photo of a keyboard in the chat taken for
                        // 主人's lines and answered twice): no avatar beside it and no bubble's edge left of it: words on a
                        // picture, no line
                        p.kind = .other
                    }
                }
            }
            if p.kind != .other { last = p }
            out.append(p)
        }
        return out
    }

    /// 198: whether words on white sit in a bubble: leftward from them (over glyphs and the bubble's white) to the chat's
    /// grey, three samples running; just right of that grey, a bubble's white (≥ 246). A picture's words meet the grey
    /// beside the picture's own colours. No chat grey on the row (a page, a drawing): nothing to tell, kept.
    static func inBubble(_ box: CGRect, _ px: Pixels) -> Bool {
        let y = Double(box.midY)
        var x = Double(box.minX) - 0.004, greys = 0
        while x > 0.08 {
            let (r, g, b) = px.rgb(x, y)
            let grey = min(r, g, b) >= 222 && min(r, g, b) < 246 && max(r, g, b) - min(r, g, b) <= 10
            greys = grey ? greys + 1 : 0
            if greys >= 3 {
                let (r2, g2, b2) = px.rgb(x + 0.015, y)  // past the grey run (0.006) and the bubble's soft edge
                return min(r2, g2, b2) >= 246
            }
            x -= 0.003
        }
        return true
    }

    /// Which side has an avatar level with the top of this line: a picture in the left strip (0.01–0.14 across) or the
    /// right one (0.86–0.99), told by its contrast or colour. A window's own shading by the gap between split windows
    /// (11-25: 222 fading to 205 over the right strip) is neither.
    static func avatarSide(_ box: CGRect, _ px: Pixels) -> Kind? {
        let y = Double(box.minY) + 0.004
        func avatar(_ from: Double) -> Bool {
            var lo = 255, hi = 0
            for i in 0..<14 {
                let (r, g, b) = px.rgb(from + Double(i) * 0.01, y)
                if max(r, g, b) - min(r, g, b) > 40 { return true }
                let l = (r * 3 + g * 6 + b) / 10
                (lo, hi) = (min(lo, l), max(hi, l))
            }
            return hi - lo > 45
        }
        let left = avatar(0.01), right = avatar(0.86)
        if left && !right { return .theirs }
        if right && !left { return .mine }
        return nil
    }
}
