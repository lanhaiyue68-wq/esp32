import UIKit

/// 197 (user 11-28: group orders 「寫成固定步驟」; N90: the model's own clicks in a split window fell ~2 % low, on the
/// next button, and 206 never got past WeChat's ＋): create (206), change (207) and dissolve (219) a group by fixed
/// steps in its app's window, as the user's screens were walked by hand on Echo 195, 11-28 02:03–02:35 (docs/
/// shots-2026-11-28-group, w = WeChat, q = WeCom, b = WeChat with curves):
/// - ＋ → 发起群聊 → each member searched by name (小藍's keyboard), the first result named exactly so that the 完成
///   count then counts (same names: WeChat lists 主人 twice; one already picked is grey and does not count) → 完成
///   (WeChat's at the top right, WeCom's over the keyboard) → the new group's chat opens.
/// - ··· → the group's page: WeChat's rows 群聊名称 / 群公告 / 群管理, WeCom's name line at the top (✎) and 群公告 /
///   群管理; the member grid ends with a ＋ and a − tile that have no words (`tiles`).
/// - 群聊名称 → its page, the field focused → 确定. 群公告 → the editor (an announcement already there: its page, 编辑) →
///   完成 / 发布 → 「发布」 in the alert; WeChat then shows the chat, WeCom the announcement (back once).
/// - − → 移出成员 → the member searched and picked → 完成 / 确定 (WeChat asks 「移出」 again; WeCom does not).
/// - ＋ → 选择联系人 / 添加群成员 → as when creating → 完成 / 确定 (neither asks).
/// - 群管理 → 解散该群聊 (WeChat: 「解散」 in the sheet under it; the chat then says 你已解散此群) / 解散群聊 (WeCom: 「解散」
///   in the alert; back on the list with 你已经解散群聊).
@MainActor enum XiaoLanGroups {
    typealias Piece = CandidatePicker.Piece

    /// The list's ＋ and a chat's ••• (window fractions, measured on the iPad 11-28).
    static func plus(_ app: XiaoLanOrders.App) -> CGPoint { app == .wework ? CGPoint(x: 0.924, y: 0.059) : CGPoint(x: 0.927, y: 0.064) }
    static func more(_ app: XiaoLanOrders.App) -> CGPoint { app == .wework ? CGPoint(x: 0.922, y: 0.059) : CGPoint(x: 0.933, y: 0.059) }

    static func bare(_ s: String) -> String { s.filter { !$0.isWhitespace } }

    /// The topmost piece within `band` whose words (spaces dropped) contain one of `words` (are one, `exact`).
    static func find(_ rows: [[Piece]], _ words: [String], exact: Bool = false, band: ClosedRange<Double> = 0...1) -> CGPoint? {
        rows.joined()
            .filter { p in
                let t = bare(p.text)
                return band.contains(Double(p.box.midY)) && words.contains { exact ? t == $0 : t.contains($0) }
            }
            .min { $0.box.midY < $1.box.midY }
            .map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 210 (Echo 209 11-30 23:04, WeCom: the docx sent, its card in the chat read 「EChoTest218.docx」, and 「EchoTest218」
    /// not found in it — 「结果不明」, though it had gone): a file's name in the rows, whatever case its letters were read in.
    static func findFile(_ rows: [[Piece]], _ stem: String, band: ClosedRange<Double> = 0...1) -> CGPoint? {
        let want = bare(stem).lowercased()
        guard !want.isEmpty else { return nil }
        // 214 (Echo 213 on the iPad, 12-01 00:57, WeCom: the pdf sent, its card in the chat read 「ECholest218.paf」 — its
        // T an l — and 「EchoTest218」 not found in it: 「结果不明」 for a file that had gone): a name of six characters or
        // more with one of its letters read as another is that name; never a digit (EchoTest219 is another file)
        func shows(_ text: String) -> Bool {
            let t = bare(text).lowercased()
            if t.contains(want) { return true }
            let w = Array(want), r = Array(t)
            guard w.count >= 6, r.count >= w.count else { return false }
            for i in 0...(r.count - w.count) {
                let differ = zip(r[i..<(i + w.count)], w).filter { $0 != $1 }
                // 218 (Echo 217, 12-02 18:08, WeChat: 「EchoTest_note.txt」 sent, its card at the chat's foot read
                // 「Ecnolest_note.txt」 — an h and a T — 「结果不明」 again): one letter in six may be read as another
                // (two of a name of twelve; 「ECholesl218」 for 「EchoTest218」, two of eleven, is still another name)
                if (1...max(1, w.count / 6)).contains(differ.count), !differ.contains(where: { $0.isNumber || $1.isNumber }) { return true }
            }
            return false
        }
        return rows.joined()
            .filter { band.contains(Double($0.box.midY)) && shows($0.text) }
            .min { $0.box.midY < $1.box.midY }
            .map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// Where 小藍's bar or a keyboard starts (1: none): nothing at or under it is the page's.
    /// 198 (218): a file's name without its extension, bare (the picker's grid shows 「EchoTest218」 for 「EchoTest218.pdf」).
    static func fileStem(_ name: String) -> String {
        let s = (name as NSString).deletingPathExtension
        return bare(s.isEmpty ? name : s)
    }

    /// 198 (218): the ＋ panel under the input bar (WeChat 照片 拍摄 视频通话 位置…, WeCom 照片 拍摄 收藏 语音通话…; page 2
    /// 个人名片 文件 / 发起收款 文件 应用): two of its words in the window's lower half.
    static func plusPanel(_ rows: [[Piece]]) -> Bool {
        ["照片", "拍摄", "位置", "文件", "个人名片", "收藏"].filter { find(rows, [$0], exact: true, band: 0.5...0.97) != nil }.count >= 2
            && !panelLabelRows(rows).isEmpty  // 204
    }

    static let panelLabels: Set<String> = ["照片", "拍摄", "视频通话", "位置", "红包", "礼物", "转账", "收藏", "文件", "个人名片",
                                           "语音输入", "音乐", "卡券", "发起收款", "应用", "语音通话", "文档", "日程", "快速会议"]

    /// 204 (Echo 203 11-29 02:18: a 个人名片 card in 主人's chat, 「个人名片」 under it in the lower half, over the open ＋
    /// panel: taken for the panel's highest label, the panel's top put 0.11 over it, and a white card above it clicked
    /// for the input bar's ＋ — 「输入栏的＋没点开」): the heights of the panel's label rows (window fractions, top first),
    /// each with two of its labels or more side by side; a lone label word in the chat is none.
    static func panelLabelRows(_ rows: [[Piece]]) -> [Double] {
        let hits = rows.joined().filter { p in
            (0.5...0.97).contains(Double(p.box.midY)) && panelLabels.contains(bare(p.text))
        }
        var ys: [Double] = []
        for h in hits {
            let y = Double(h.box.midY)
            guard hits.filter({ abs(Double($0.box.midY) - y) < 0.015 }).count >= 2,
                  !ys.contains(where: { abs($0 - y) < 0.015 }) else { continue }
            ys.append(y)
        }
        return ys.sorted()
    }

    /// 202 (Echo 201 11-28 21:27, user: 「這個界面…點左上角那個返回啊，你這從哪進的？」: the ＋ panel left open over 主人,
    /// its lower row of white tiles taken for the input field — 「its ＋ clicked again」 pressed 收藏, the field's tap 礼物,
    /// its second tap 永恒玫瑰 in the gift list, a 微信小店 page opened in a narrower window of its own): the top of an
    /// open ＋ panel (window fraction) — its highest label less its tile and a gap (h03: label 0.749, tile 0.672–0.729
    /// of the screen, the window 0.873 tall: 0.088 of the window) — the input field looked for only above it; nil with
    /// no panel open.
    static func plusPanelTop(_ rows: [[Piece]]) -> Double? {
        guard plusPanel(rows) else { return nil }
        return panelLabelRows(rows).first.map { $0 - 0.11 }  // 204: the panel's rows only
    }

    /// 202: the input bar over an open ＋ panel — found above the panel's top, and white across the window's middle (the
    /// field is; a row of the panel's tiles is grey there, between its second and third tile), nil otherwise.
    static func barOverPanel(_ px: WatchOCR.Pixels, top: Double) -> CGPoint? {
        guard let bar = XiaoLanPanes.inputField(px, above: top) else { return nil }
        let (r, g, b) = px.rgb(0.5, Double(bar.y))
        return r >= 250 && g >= 250 && b >= 250 ? bar : nil
    }

    /// 198 (Echo 198 11-28 18:13, user: 「你點的是『照片』那兩個字，不是那個圖標，應該點上面的圖標才對」: the label opens
    /// nothing, and 红包's tile is right under it): a ＋ panel item's tile over its label, its middle 0.054 of the window
    /// higher (WeChat 11-28 h03: label 0.749, tile 0.672–0.729 of the screen, the window 0.873 tall; clicked there, the
    /// album opened).
    static func panelTile(_ label: CGPoint) -> CGPoint { CGPoint(x: label.x, y: label.y - 0.054) }

    /// 202 (Echo 201 11-28: a sideways drag on the ＋ panel turned nothing and narrowed WeChat's window, twice): the
    /// panel's page dots, left to right (window fractions) — small grey dots on its light grey (246) at the window's foot
    /// (measured 11-28 h03c: 0.477 and 0.520 across, 0.985 down); a page is turned by clicking its dot, never by a drag.
    static func pageDots(_ px: WatchOCR.Pixels) -> [CGPoint] {
        var xs: [Double] = [], ys: [Double] = []
        for y in stride(from: 0.94, through: 0.995, by: 0.002) {
            for x in stride(from: 0.35, through: 0.65, by: 0.003) {
                let (r, g, b) = px.rgb(x, y)
                let v = (r + g + b) / 3
                if v < 225, v > 60, max(r, g, b) - min(r, g, b) <= 12 { xs.append(x); ys.append(y) }
            }
        }
        guard !xs.isEmpty else { return [] }
        // clusters along x, a gap over 0.012 apart; a dot is 0.01–0.035 wide
        let pts = zip(xs, ys).sorted { $0.0 < $1.0 }
        var groups: [[(Double, Double)]] = []
        for p in pts {
            if let last = groups.last?.last, p.0 - last.0 <= 0.012 { groups[groups.count - 1].append(p) } else { groups.append([p]) }
        }
        return groups.compactMap { g -> CGPoint? in
            guard let lo = g.map({ $0.0 }).min(), let hi = g.map({ $0.0 }).max(), hi - lo <= 0.035, g.count >= 3 else { return nil }
            let cx = g.map { $0.0 }.reduce(0, +) / Double(g.count), cy = g.map { $0.1 }.reduce(0, +) / Double(g.count)
            return CGPoint(x: cx, y: cy)
        }
    }

    /// 198 (218): iOS's file picker (its tabs 最近项目 and 浏览 at its foot on every page).
    /// 219 (218 on the iPad, 12-03 07:39–07:42: WeChat's picker open on 我的 iPad three times, its 浏览 tab — lit, a pale pill
    /// round it — read 「浏觉」, the picker not taken for one, 「微信的「文件 › 手机文件 › 选取」没打开」 3／3): the tab read with
    /// its second character wrong, or 共享 between them, is its foot too.
    /// 219: a file picker of either kind up: the one with tabs at its foot (filePicker) or the one with a side bar
    /// (最近项目 over 位置 / 我的 iPad / iCloud 云盘), as WeCom full screen opens it.
    static func pickerUp(_ rows: [[Piece]]) -> Bool {
        filePicker(rows) || (find(rows, ["最近项目", "最近項目"], exact: true) != nil
            && find(rows, ["我的iPad", "我的 iPad", "iCloud云盘", "iCloud 云盘", "位置"], exact: true) != nil)
    }

    /// 219: the ＋ panel on its first page — 照片 or 拍摄 among its tiles, no 文件.
    static func panelOnFirstPage(_ rows: [[Piece]]) -> Bool {
        find(rows, ["文件"], exact: true, band: 0.5...0.97) == nil && find(rows, ["照片", "拍摄", "拍攝"], exact: true, band: 0.5...0.97) != nil
    }

    static func filePicker(_ rows: [[Piece]]) -> Bool {
        guard let recent = find(rows, ["最近项目", "最近項目"], exact: true) else { return false }
        if find(rows, ["浏览", "瀏覽", "共享"], exact: true) != nil { return true }
        return rows.joined().contains { p in
            let t = bare(p.text)
            return (t.hasPrefix("浏") || t.hasPrefix("瀏")) && t.count == 2 && abs(Double(p.box.midY) - Double(recent.y)) < 0.02
        }
    }

    /// 198 (218): the file in the picker by its name (a long one may show cut).
    static func pickerFile(_ rows: [[Piece]], _ stem: String) -> CGPoint? {
        let want = bare(stem).lowercased()
        guard !want.isEmpty else { return nil }
        let hits = rows.joined().filter { p in
            let t = bare(p.text).lowercased()
            guard Double(p.box.midY) > 0.1, Double(p.box.midY) < 0.9, t.count >= 3 else { return false }
            if t == want || t.hasPrefix(want + ".") { return true }
            // A relay's numeric reference must match in full. A truncated prefix is insufficient.
            if want.allSatisfy(\.isNumber) || want.hasPrefix("tb") { return false }
            let cut = t.replacingOccurrences(of: "…", with: "")
            return want.count >= 6 && (t.hasPrefix(want) || (cut != t && cut.count >= 6 && want.hasPrefix(cut)))
        }
        guard hits.count == 1, let p = hits.first else { return nil }
        return CGPoint(x: p.box.midX, y: p.box.midY)
    }

    /// 198 (218): the picker's next step down to Documents/orders: by its title, Echo's orders folder, Echo in 我的 iPad,
    /// 我的 iPad among the places; anywhere else, its 浏览 tab.
    /// 205 (measured 11-29 15:30–15:37 on WeCom's picker, iPadOS's Files: a click on a folder's NAME does nothing, once or
    /// twice; one click on its ICON opens it; one click on a file's icon sends the file at once): a grid item's icon over
    /// its name (the name 0.611, the icon's middle 0.557 of the screen, the window 0.873 tall).
    static func pickerIcon(_ name: CGPoint) -> CGPoint { CGPoint(x: name.x, y: name.y - 0.06) }

    /// 205 (Echo 204 11-29 14:26: 「测试群204」 typed, the field held 「测试群20」 — a backspace of the board's, late through
    /// Bluetooth — and it was saved): what a field reads after `text` was typed when it reads cut short at its end —
    /// a line that is the text's start less its last one to three characters; nil when the text is read whole, or
    /// nothing tells (its glyphs misread, a long text scrolled in its field).
    static func typedShort(_ rows: [[Piece]], _ text: String) -> String? {
        let want = XiaoLanSelf.plain(text)
        guard want.count >= 3 else { return nil }
        let read = rows.joined().filter { (0.08...0.75).contains(Double($0.box.midY)) }.map { (text: $0.text, plain: XiaoLanSelf.plain($0.text)) }
        if read.contains(where: { $0.plain == want || $0.plain.hasPrefix(want) }) { return nil }
        guard let short = read.first(where: { $0.plain.count >= max(2, want.count - 3) && $0.plain.count < want.count && want.hasPrefix($0.plain) }) else {
            return nil
        }
        // its last characters on a line of their own (a long text wrapped) are no cut
        let rest = String(want.dropFirst(short.plain.count))
        return read.contains(where: { $0.plain == rest || $0.plain.hasPrefix(rest) }) ? nil : short.text
    }

    /// 204: the picker's title (its middle top words, bare), to tell a page that opened from one that did not.
    static func pickerTitle(_ rows: [[Piece]]) -> String {
        bare(rows.joined().filter { Double($0.box.midY) < 0.09 && (0.25...0.75).contains(Double($0.box.midX)) }.map(\.text).joined())
    }

    static func pickerNext(_ rows: [[Piece]]) -> (at: CGPoint, what: String)? {
        // a title may read with its ⌄ glued on (「Echov」, 「ordersv」)
        func title(_ w: [String]) -> Bool { find(rows, w, band: 0...0.09) != nil }
        func item(_ w: [String]) -> CGPoint? { find(rows, w, exact: true, band: 0.1...0.9) }
        if title(["Echo"]), let at = item(["orders"]) { return (at, "orders") }
        if title(["我的iPad"]), let at = item(["Echo"]) { return (at, "Echo") }
        if title(["浏览", "瀏覽"]), let at = item(["我的iPad"]) { return (at, "我的 iPad") }
        if let tab = find(rows, ["浏览", "瀏覽"], exact: true, band: 0.75...0.99) { return (tab, "浏览") }
        return nil
    }

    /// 198 (218 pictures): an app's album opened from ＋ › 照片 (WeChat's foot: 预览 原图 发送).
    static func originalLabel(_ rows: [[Piece]]) -> CGPoint? {
        if let at = find(rows, ["原图", "原圖"], exact: true, band: 0.8...1) { return at }
        // 262 (Echo 261 on the iPad, 12-18 01:15Z and 01:20Z, an album of two photos: the label read together with its
        // empty ring, 「•原图」 at (0.235, 0.876) of the screen, 0.071 wide — 「未找到原图开关，未发送压缩图」): one mark
        // before the two characters is the ring. The label's own middle is 0.275 of the piece in from its right end
        // (the label alone is 0.039 of the screen wide and ends where the piece ends).
        let ringed = rows.joined().first(where: { p in
            let t = bare(p.text)
            guard Double(p.box.midY) >= 0.8, t.count == 3, t.hasSuffix("原图") || t.hasSuffix("原圖"),
                  let mark = t.unicodeScalars.first else { return false }
            return !(0x3400...0x9FFF).contains(Int(mark.value))
        })
        return ringed.map { CGPoint(x: $0.box.maxX - $0.box.width * 0.275, y: $0.box.midY) }
    }
    static func originalSelected(_ label: CGPoint, _ px: WatchOCR.Pixels) -> Bool {
        var green = 0
        for x in stride(from: max(0, Double(label.x) - 0.105), through: Double(label.x) - 0.015, by: 0.003) {
            for y in stride(from: max(0, Double(label.y) - 0.011), through: min(0.999, Double(label.y) + 0.011), by: 0.002) {
                let (r, g, b) = px.rgb(x, y)
                if g > 110 && g - r > 55 && g - b > 25 { green += 1 }
            }
        }
        return green >= 6
    }
    /// 261 (Echo 260 on the owner's iPad, 12-17 13:15Z and 12-18 00:14Z: 原图 clicked, its ring went green with 「共 35KB」
    /// under the label — and the pointer lay over 「原」, the label was not read again, so "not ticked"; six seconds on
    /// the same spot was clicked once more, which took the tick off, 「原图选中状态未确认，未发送压缩图」): the ring is
    /// looked for left of the label where it is read, else of `known`, the label's place as read before the click.
    static func originalOn(_ rows: [[Piece]], _ px: WatchOCR.Pixels, known: CGPoint?) -> Bool {
        guard let at = originalLabel(rows) ?? known else { return false }
        return originalSelected(at, px)
    }

    static func photoAlbum(_ rows: [[Piece]]) -> Bool {
        // 203 (Echo 202 11-29 01:20: WeCom's album, the photos allowed whole, showed 「预览 标注 … 发送」 at its foot, no 原图;
        // taken for no album, 「＋面板的「照片」没打开相册」): 预览 with any of 原图, 标注, 发送
        find(rows, ["预览", "預覽"], band: 0.8...1) != nil && find(rows, ["原图", "原圖", "标注", "標註", "发送", "發送"], band: 0.8...1) != nil
    }

    /// 198 (218 pictures): the album's 「发送(1)」 — one chosen, no other count — at its foot; nil otherwise.
    static func photoSend(_ rows: [[Piece]]) -> CGPoint? {
        rows.joined().first { p in
            // 204: WeCom's 「发送 · 1」 too (Echo 203 11-29 12:50)
            Double(p.box.midY) > 0.8 && bare(p.text).range(of: #"^(发送|發送|完成)([(（]1[)）]|[·・•‧.-]1)$"#, options: .regularExpression) != nil
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 208 (Echo 208 11-29 20:43, WeCom: the saved photo's ring clicked, the click landing 0.014 under it, on the photo,
    /// which opened whole — 原图 标注 发送 at its foot, no 预览; the owner: 「這種情況應該直接點右下角的發送」; walked: that 发送
    /// sent the photo and the chat came back): the photo opened whole from the album — its foot's 发送, no count, no
    /// 预览 beside it, and 原图, 标注 or 编辑 there — and where its 发送 is (window fractions).
    static func photoPreviewSend(_ rows: [[Piece]]) -> CGPoint? {
        guard find(rows, ["预览", "預覽"], band: 0.8...1) == nil,
              find(rows, ["原图", "原圖", "标注", "標註", "编辑", "編輯"], band: 0.8...1) != nil else { return nil }
        return find(rows, ["发送", "發送"], exact: true, band: 0.8...1)
    }

    /// 198 (218 pictures): the album's title row (「最近项目」 by its ✕), window fractions; measured WeChat 0.057.
    static func albumHeaderY(_ rows: [[Piece]]) -> Double {
        find(rows, ["最近项目", "最近項目", "所有照片", "相机胶卷", "相機膠卷", "Recents"], band: 0...0.12).map { Double($0.y) } ?? 0.057
    }

    /// 198 (218 pictures): the newest photo's ring — the first cell's top right, four cells a row (measured on WeChat's
    /// window 11-28: (0.199, 0.109) with its title at 0.057).
    static func newestRing(_ rows: [[Piece]]) -> CGPoint {
        CGPoint(x: 0.199, y: albumHeaderY(rows) + 0.052)
    }

    /// 198 (205): 「选择聊天」, the page 转发 opens (both apps).
    static func forwardPage(_ rows: [[Piece]]) -> Bool {
        find(rows, ["选择聊天", "選擇聊天", "选择一个聊天", "選擇一個聊天"], band: 0...0.09) != nil
    }

    /// 198 (205): a chat's name as 「选择聊天」 shows it, bare: its tags (@微信, 外部), a head count 「(6人)」 「(7)」 off.
    static func forwardName(_ text: String) -> String {
        var t = XiaoLanPanes.listName(text)
        if let r = t.range(of: #"[（(]\d+人?[）)]$"#, options: .regularExpression) { t.removeSubrange(r) }
        return bare(t)
    }

    /// 198 (205): a chat's row on 「选择聊天」 by its exact name, never one it only resembles (WeCom's list there holds a
    /// 150-member real group).
    static func forwardRow(_ rows: [[Piece]], _ name: String) -> CGPoint? {
        let want = bare(name)
        return rows.joined().first { p in
            Double(p.box.midY) > 0.12 && Double(p.box.midY) < 0.95 && p.box.midX < 0.75 && forwardName(p.text) == want
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 198 (205): the 「发送给」 sheet's 发送 (WeChat's green button, WeCom's blue word); nil when no such sheet is up.
    static func sendSheet(_ rows: [[Piece]]) -> CGPoint? {
        guard find(rows, ["发送给", "發送給"], band: 0.1...0.9) != nil else { return nil }
        return find(rows, ["发送", "發送"], exact: true, band: 0.25...0.95)
    }

    /// 198 (226): my own message reading `want`, the newest, above any keyboard.
    /// 198 (Echo 198 11-28 17:56: my 「Echo198测试C1：这句等一下会撤回」 in a wide green bubble, its words left in it —
    /// every line's middle in the window's left half — read 「Echo」「138测试C1：这句等一」「下会撤回」: never found, 226 and
    /// 205 failed): my lines told by the bubble they sit on (`px`: WeChat's green, WeCom's light blue; none: a line ending
    /// right of 0.6), one bubble's lines read together, taken with OCR's slips (near); its first line.
    static func mineLine(_ rows: [[Piece]], _ want: String, _ px: WatchOCR.Pixels? = nil) -> CGPoint? {
        let floor = keyboardFloor(rows), target = XiaoLanSelf.plain(want)
        guard !target.isEmpty else { return nil }
        func mine(_ p: Piece) -> Bool { px.map { WatchOCR.kind(p.box, $0) == .mine } ?? (Double(p.box.maxX) > 0.6) }
        let lines = rows.joined().filter { p in Double(p.box.midY) > 0.1 && Double(p.box.maxY) < floor && mine(p) }
            .sorted { abs(Double($0.box.midY - $1.box.midY)) < 0.008 ? $0.box.minX < $1.box.minX : $0.box.midY < $1.box.midY }
        var bubbles: [[Piece]] = []
        for p in lines {
            if let last = bubbles.last?.last, Double(p.box.minY) - Double(last.box.maxY) < 0.02 {
                bubbles[bubbles.count - 1].append(p)
            } else {
                bubbles.append([p])
            }
        }
        func read(_ b: [Piece]) -> String { XiaoLanSelf.plain(b.map(\.text).joined()) }
        // the exact one first: a newer one a slip away is another message
        // 202 (Echo 201 11-28 20:48: 「…X2：这句要转」 read, its second line 「发到测试群」 not): last, a bubble read short — its
        // words the target's start, 8 characters and half of it at least
        func cut(_ r: String) -> Bool { r.count >= max(8, target.count / 2) && target.hasPrefix(r) }
        guard let b = bubbles.last(where: { read($0) == target }) ?? bubbles.last(where: { near(read($0), target) })
            ?? bubbles.last(where: { cut(read($0)) }) else { return nil }
        return CGPoint(x: b[0].box.midX, y: b[0].box.midY)
    }

    /// 198: two plain texts the same but for OCR's slips: equal, or six characters or more with an edit in eight (one at
    /// least) between them (「Echo138测试C1…」 for 「Echo198测试C1…」).
    static func near(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let x = Array(a), y = Array(b), most = max(1, y.count / 8)
        guard min(x.count, y.count) >= 6, abs(x.count - y.count) <= most else { return false }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            prev = cur
        }
        return prev[y.count] <= most
    }

    /// 211: an alert asking whether to leave an editor (WeCom's 群公告: 「退出本次编辑？ 继续编辑 / 退出」; WeChat's: 「保留此次
    /// 编辑？ 不保留 / 保留」) — where to leave it keeping nothing; nil: none.
    static func leaveEditing(_ rows: [[Piece]]) -> CGPoint? {
        let ps = Array(rows.joined()).filter { Double($0.box.midY) > 0.2 }
        func at(_ w: String) -> CGPoint? { ps.first { bare($0.text) == w }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) } }
        if ps.contains(where: { bare($0.text).contains("继续编辑") }) { return at("退出") }
        if ps.contains(where: { bare($0.text).contains("保留此次编辑") }) { return at("不保留") }
        return nil
    }

    /// 198 (226): the grey 「你撤回了一条消息」 lines on the window (WeChat's, WeCom's, Traditional too), counted.
    /// 211 (Echo 210 11-30 02:04, the night's test: the recall done — 「你撤回了一条消息 重新编辑」 under the pointer, which had
    /// clicked 撤回 just there — its words covered by the pointer, 「not seen」, the spot clicked once more and 「结果不明」
    /// told): a line with only its 「重新编辑」 read (its words covered) counts too; one line counts once.
    /// 212 (Echo 211 11-30 07:30: the recall done, the pointer left on the line's middle — where the alert's 确定 was —
    /// and nothing of it counted in six looks: 「结果不明」): 「重新编辑」 anywhere in a piece (「消息重新编辑」, its head
    /// covered) counts, and a row's pieces are one line.
    static func recalledCount(_ rows: [[Piece]]) -> Int {
        var ys: [Double] = []
        for p in rows.joined() {
            let t = bare(p.text)
            guard t.hasPrefix("你撤回") || t.hasPrefix("你已撤回") || t.contains("撤回了一")
                    || t.contains("重新编辑") || t.contains("重新編輯") else { continue }
            let y = Double(p.box.midY)
            if !ys.contains(where: { abs($0 - y) < 0.012 }) { ys.append(y) }
        }
        return ys.count
    }

    /// 198 (226): an alert asking before taking it back (取消 beside 撤回 / 确定), its yes; nil when there is none.
    static func recallConfirm(_ rows: [[Piece]]) -> CGPoint? {
        let ps = Array(rows.joined())
        guard ps.contains(where: { ["取消", "Cancel"].contains(bare($0.text)) && Double($0.box.midY) > 0.25 }) else { return nil }
        return ps.first { p in ["撤回", "确定", "确认", "確定", "確認"].contains(bare(p.text)) && Double(p.box.midY) > 0.25 }
            .map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// 202 (Echo 201 11-28 20:55: WeCom's 「和微信联系人聊天，你可以撤回2分钟内发送的消息 / 我知道了」 left up after a 撤回, the six
    /// WeCom orders after it all failed under it; user: 「你要點知道了嘛。要會點啦」): a notice's 「我知道了」/「知道了」 button —
    /// alone in its piece, across the window's middle (a chat's 「知道了」 bubble is at a side) — nil when none shows.
    static func gotIt(_ rows: [[Piece]]) -> CGPoint? {
        rows.joined().first { p in
            ["我知道了", "知道了"].contains(bare(p.text)) && (0.15...0.92).contains(Double(p.box.midY)) && (0.3...0.7).contains(Double(p.box.midX))
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    static func keyboardFloor(_ rows: [[Piece]]) -> Double {
        let bar = rows.joined().filter { p in ["已填入", "输入法", "輸入法"].contains { p.text.contains($0) } }.map { Double($0.box.minY) }.min()
        return min(bar ?? 1, XiaoLanPanes.keyboardTop(rows) ?? 1, 1)
    }

    /// A picker's 完成 / 确定 and the number on it (「完成（2）」「完成(2)」「完成·2」「完成・2」「确定·1」; 0 bare), above any
    /// keyboard (小藍's own keys read 完成 too).
    static func doneButton(_ rows: [[Piece]]) -> (at: CGPoint, count: Int)? {
        let floor = keyboardFloor(rows)
        let marks: Set<Character> = ["（", "(", ")", "）", "·", "・", "•", ".", "-", "‧"]
        return rows.joined().compactMap { p -> (at: CGPoint, count: Int, y: Double)? in
            let t = bare(p.text)
            guard Double(p.box.maxY) <= floor, let word = ["完成", "确定", "確定"].first(where: { t.hasPrefix($0) }) else { return nil }
            let rest = t.dropFirst(word.count)
            let digits = rest.filter { $0.isASCII && $0.isNumber }
            guard rest.count <= 6, rest.allSatisfy({ ($0.isASCII && $0.isNumber) || marks.contains($0) }) else { return nil }
            return (CGPoint(x: p.box.midX, y: p.box.midY), Int(String(digits)) ?? 0, Double(p.box.midY))
        }
        .min { $0.y < $1.y }
        .map { (at: $0.at, count: $0.count) }
    }

    /// One name as a picker shows it: spaces, 「@微信」 and 「外部」 dropped (XiaoLanPanes.listName).
    /// 202 (follow): a private chat's 聊天详情 — the friend's name under the avatar (0.1–0.3 down): the same name, or one
    /// read with a mark more or less (「主人」 as 「主人.」, 「蓝海」); nil when not there.
    static func memberName(_ rows: [[Piece]], _ friend: String) -> Piece? {
        let ps = rows.joined().filter { (0.1...0.3).contains(Double($0.box.midY)) }
        let b = bare(friend)
        return ps.first { sameMember($0.text, friend) } ?? ps.first { p in
            let a = XiaoLanPanes.listName(p.text)
            return a.count >= 2 && abs(a.count - b.count) <= 1 && (a.contains(b) || b.contains(a))
        }
    }

    static func sameMember(_ shown: String, _ name: String) -> Bool {
        let a = XiaoLanPanes.listName(shown), b = bare(name)
        return !a.isEmpty && WatchReport.sameName(a, b)
    }

    /// The rows named `name` under a picker's search field (under its 联系人 header when there is one), above the
    /// keyboard, top first.
    static func results(_ name: String, _ rows: [[Piece]]) -> [CGPoint] {
        let header = rows.joined().filter { p in
            let t = bare(p.text)
            return (0.1...0.5).contains(Double(p.box.midY)) && t.count <= 4 && (t.hasSuffix("联系人") || t.hasSuffix("聯絡人") || t.hasSuffix("聯繫人"))
        }.map { Double($0.box.maxY) }.min()
        let top = header ?? 0.15, floor = keyboardFloor(rows)
        return rows.compactMap { row -> (text: String, box: CGRect)? in
            let left = row.filter { $0.box.minX < 0.85 }
            guard !left.isEmpty else { return nil }
            return (left.map(\.text).joined(), left.reduce(CGRect.null) { $0.union($1.box) })
        }
        .filter { Double($0.box.midY) > top && Double($0.box.maxY) < floor && sameMember($0.text, name) }
        .sorted { $0.box.midY < $1.box.midY }
        .map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// The group's own page (WeChat's 聊天信息, WeCom's 群信息).
    /// 204 (Echo 203 11-29 13:07: WeCom's name page is titled 「群聊名称」; its 确定 missed, the page was taken for the
    /// group's and the rename for done — the name never saved): 「群聊名称」 counts below a page's title only.
    static func infoPage(_ rows: [[Piece]]) -> Bool {
        find(rows, ["群聊名称", "群聊名稱"], band: 0.1...1) != nil || find(rows, ["查看全部群成员", "查看全部群成員"]) != nil
            || (find(rows, ["群公告"]) != nil && find(rows, ["群管理"]) != nil)
    }

    /// A member picker: its title (发起群聊, 选择联系人, 添加群成员, 移出成员, 移出群成员) and its search field.
    static func picker(_ rows: [[Piece]], titles: [String]) -> Bool {
        find(rows, titles, band: 0...0.09) != nil && find(rows, ["搜索", "搜尋"], band: 0.07...0.3) != nil
    }
    static let createTitles = ["发起群聊", "發起群聊"]
    static let addTitles = ["选择联系人", "選擇聯絡人", "添加群成员", "添加群成員", "添加成员", "邀请成员"]
    static let removeTitles = ["移出成员", "移出群成员", "移出成員", "移出群成員", "删除成员"]

    /// The ＋ and − tiles at the end of a group's member grid (window fractions): neither has a word, each a thin grey
    /// glyph (~175) on white inside a dashed square. Measured 11-28 (960-wide frames): arms 21–27 px (0.043–0.059 of
    /// the window), the square's dashes ≤ 7 px (0.015); found in the band from under the title to the first row of the
    /// page under the grid. A glyph inside a word read (十, 一) is no tile.
    static func tiles(_ px: WatchOCR.Pixels, _ rows: [[Piece]]) -> (plus: CGPoint?, minus: CGPoint?) {
        let under = ["群聊名称", "群聊名稱", "查看全部群成员", "查看全部群成員", "查看更多", "群公告", "群二维码"]
        let stop = rows.joined().filter { p in under.contains { bare(p.text).hasPrefix($0) } }
            .map { Double($0.box.minY) }.filter { $0 > 0.1 }.min()
        let bottom = min((stop ?? 0.56) - 0.005, 0.9)
        let w = px.w, h = px.h
        let y0 = Int(0.075 * Double(h)), y1 = min(h - 1, Int(bottom * Double(h)))
        guard y1 > y0, w > 20 else { return (nil, nil) }
        func at(_ x: Int, _ y: Int) -> (Int, Int, Int) {
            let i = (y * w + x) * 4
            return (Int(px.bytes[i]), Int(px.bytes[i + 1]), Int(px.bytes[i + 2]))
        }
        func glyph(_ x: Int, _ y: Int) -> Bool {
            let c = at(x, y)
            return max(c.0, c.1, c.2) - min(c.0, c.1, c.2) <= 14 && (390...615).contains(c.0 + c.1 + c.2)
        }
        func white(_ x: Int, _ y: Int) -> Bool { let c = at(x, y); return min(c.0, c.1, c.2) >= 236 }
        let minL = max(4, Int(0.03 * Double(w))), maxL = Int(0.085 * Double(w))
        var plus: [CGPoint] = [], minus: [CGPoint] = []
        func near(_ p: CGPoint, _ list: [CGPoint]) -> Bool { list.contains { abs($0.x - p.x) < 0.02 && abs($0.y - p.y) < 0.02 } }
        for y in y0...y1 {
            var x = 4
            while x < w - 4 {
                guard glyph(x, y) else { x += 1; continue }
                let s = x
                while x < w - 1, glyph(x, y) { x += 1 }
                let len = x - s
                if (minL...maxL).contains(len), s >= 4, x + 3 < w, white(s - 4, y), white(x + 3, y) {
                    let cx = (s + x - 1) / 2
                    var t = y, b = y
                    while t > 0, glyph(cx, t - 1) { t -= 1 }
                    while b < h - 1, glyph(cx, b + 1) { b += 1 }
                    let v = b - t + 1
                    if Double(v) >= 0.6 * Double(len), Double(v) <= 1.4 * Double(len) {
                        let p = CGPoint(x: Double(cx) / Double(w), y: Double(t + b) / 2 / Double(h))
                        if !near(p, plus) { plus.append(p) }
                    } else if v <= 5, white(cx, max(0, y - 6)), white(cx, min(h - 1, y + 6)) {
                        let p = CGPoint(x: Double(cx) / Double(w), y: Double(y) / Double(h))
                        if !near(p, minus) { minus.append(p) }
                    }
                }
                x += 1
            }
        }
        let words = rows.joined().map { $0.box.insetBy(dx: -0.005, dy: -0.005) }
        func free(_ p: CGPoint) -> Bool { !words.contains { $0.contains(p) } }
        return (plus.first(where: free), minus.first(where: free))
    }

    /// The chat's title as a group's name (its count dropped), to be compared exactly before anything is dissolved.
    static func titleName(_ view: XiaoLanPanes.View) -> String? {
        guard case .chat(let t) = view else { return nil }
        return WatchReport.fullTitle(WatchOCR.titled(t).name)
    }

    // MARK: 跟圈 (260, WeChat only: WeCom shows no one's 朋友圈) and 爬楼 (515), user 11-28: 「跟圈也做成固定程序…還有爬樓」

    /// One post on a friend's 朋友圈 page (WeChat's album, m03 11-28: a date at the left, 「13 8月」 read 「138月」, then a
    /// picture with its words beside it, or the words alone in a grey box).
    struct Post: Equatable {
        var date: String
        var top: Double, bottom: Double
        var text: String
        var picture: CGRect?
    }

    /// A post's date as the album shows it (spaces dropped): 「138月」 (13 8月), 「今天」, 「昨天」.
    static func postDate(_ text: String) -> Bool {
        let t = bare(text)
        return ["今天", "昨天"].contains(t) || t.range(of: #"^\d{2,4}月$"#, options: .regularExpression) != nil
    }

    /// The share of a rect that is neither white nor the album's grey text box (a picture's is ~0.9, a text post's
    /// box with its words ~0.15; m03).
    static func busy(_ px: WatchOCR.Pixels, _ r: CGRect) -> Double {
        var n = 0, hit = 0
        for y in stride(from: Double(r.minY), to: Double(min(r.maxY, 0.995)), by: 0.004) {
            for x in stride(from: Double(r.minX), to: Double(min(r.maxX, 0.995)), by: 0.006) {
                let (cr, cg, cb) = px.rgb(x, y)
                n += 1
                if !(min(cr, cg, cb) >= 236 && max(cr, cg, cb) - min(cr, cg, cb) <= 10) { hit += 1 }
            }
        }
        return n == 0 ? 0 : Double(hit) / Double(n)
    }

    /// The posts on an album screen, top first: each from its date to the next one's; the words right of the date
    /// column (a picture's own words, read inside it, left out); a picture when the place right of the date is busy.
    static func posts(_ rows: [[Piece]], _ px: WatchOCR.Pixels?) -> [Post] {
        let floor = min(keyboardFloor(rows), 0.97), all = Array(rows.joined())
        // 198: a date at the window's very foot (its post's top under the floor) is a cut post, left for the next
        // screen; kept, its top...floor would be no range and stop the app
        let anchors = rows.compactMap { row -> (text: String, y: Double)? in
            let left = row.filter { $0.box.minX < 0.16 }
            guard !left.isEmpty, Double(left[0].box.midY) > 0.08 else { return nil }
            let text = left.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined()
            return postDate(text) ? (bare(text), Double(left.map(\.box.midY).min() ?? 0)) : nil
        }.filter { $0.y - 0.012 < floor }.sorted { $0.y < $1.y }
        return anchors.enumerated().map { i, d in
            let top = d.y - 0.012, bottom = i + 1 < anchors.count ? anchors[i + 1].y - 0.012 : floor
            var picture: CGRect?
            if let px {
                let r = CGRect(x: 0.21, y: d.y - 0.02, width: 0.22, height: 0.085)
                if busy(px, r) > 0.5 { picture = r }
            }
            let words = all.filter { p in
                let c = CGPoint(x: p.box.midX, y: p.box.midY)
                return Double(p.box.minX) > 0.18 && (top...bottom).contains(Double(c.y)) && !(picture?.contains(c) ?? false)
            }
            .sorted { abs($0.box.midY - $1.box.midY) < 0.008 ? $0.box.minX < $1.box.minX : $0.box.midY < $1.box.midY }
            .map(\.text).joined()
            return Post(date: d.text, top: top, bottom: bottom, text: words, picture: picture)
        }
    }

    /// A year header on the album (「2025年」), for the posts under it.
    static func yearHeader(_ rows: [[Piece]]) -> [(year: Int, y: Double)] {
        rows.joined().compactMap { p in
            let t = bare(p.text)
            guard p.box.minX < 0.2, t.range(of: #"^\d{4}年$"#, options: .regularExpression) != nil, let n = Int(t.dropLast()) else { return nil }
            return (n, Double(p.box.midY))
        }
    }

    /// The day a post's date stands for: 「138月」 is 13 August (two digits of day, then the month), of `year` or else
    /// this year (last year when that would be ahead of today).
    static func postDay(_ date: String, year: Int?, now: Date = Date()) -> Date? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let today = cal.startOfDay(for: now), t = bare(date)
        if t == "今天" { return today }
        if t == "昨天" { return cal.date(byAdding: .day, value: -1, to: today) }
        let digits = t.dropLast()
        guard t.hasSuffix("月"), digits.count >= 3, digits.allSatisfy(\.isNumber),
              let day = Int(digits.prefix(2)), let month = Int(digits.dropFirst(2)), (1...12).contains(month), (1...31).contains(day) else { return nil }
        var c = DateComponents()
        c.year = year ?? cal.component(.year, from: today)
        c.month = month
        c.day = day
        guard var d = cal.date(from: c) else { return nil }
        if year == nil, d > today, let back = cal.date(byAdding: .year, value: -1, to: d) { d = back }
        return d
    }

    /// 211: the window's lowest time label, what it stands for (XiaoLanBatch.pick's `stale` when two hours or more back).
    /// 212 (Echo 211 11-30 08:12–08:16, WeChat: the owner's video's length 「0:05」, white on its thumbnail at 0.40 of the
    /// window, read as a time label — 00:05, 487 min back — so the video, an article, a voice note and two quotes sent
    /// while the chat was open were taken for older lines, 「none new」): a label is centred (±0.06) and printed on the
    /// chat's own grey (measured 237 beside WeChat's 「01:57」 and 「07:29」), looked at just left of it.
    static func lowestTimeLabel(_ rows: [[Piece]], _ px: WatchOCR.Pixels?, now: Date = Date()) -> Date? {
        rows.joined().compactMap { p -> (Double, Date)? in
            guard abs(Double(p.box.midX) - 0.5) <= 0.06, let d = chatTime(p.text, now: now) else { return nil }
            if let px {
                let (r, g, b) = px.rgb(max(0, Double(p.box.minX) - 0.015), Double(p.box.midY))
                guard max(r, g, b) - min(r, g, b) <= 12, (220...250).contains((r * 3 + g * 6 + b) / 10) else { return nil }
            }
            return (Double(p.box.midY), d)
        }.max { $0.0 < $1.0 }?.1
    }

    /// When a chat's time line stands for: 「01:20」 today, 「昨天12:10」, 「星期一 10:08」, 「11月20日 10:08」,
    /// 「2025年6月25日 10:08」, with 上午 / 下午 / 晚上 … for a 12-hour clock; nil for anything else.
    static func chatTime(_ label: String, now: Date = Date()) -> Date? {
        let t = bare(label)
        guard AgentLoop.isChatTimeLine(t), let r = t.range(of: #"\d{1,2}:\d{2}$"#, options: .regularExpression) else { return nil }
        let hm = t[r].split(separator: ":").compactMap { Int($0) }
        guard hm.count == 2 else { return nil }
        var hour = hm[0]
        if ["下午", "晚上", "傍晚"].contains(where: { t.contains($0) }), hour < 12 { hour += 12 }
        if t.contains("中午"), hour < 11 { hour += 12 }
        if ["凌晨", "半夜"].contains(where: { t.contains($0) }), hour == 12 { hour = 0 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let today = cal.startOfDay(for: now)
        var day = today
        if t.contains("前天") {
            day = cal.date(byAdding: .day, value: -2, to: today) ?? today
        } else if t.contains("昨天") {
            day = cal.date(byAdding: .day, value: -1, to: today) ?? today
        } else if let w = t.range(of: #"(星期|周)[一二三四五六日天]"#, options: .regularExpression), let last = t[w].last {
            let names: [Character] = ["日", "一", "二", "三", "四", "五", "六"]
            if let want = names.firstIndex(of: last == "天" ? "日" : last) {
                var back = (cal.component(.weekday, from: today) - 1 - want + 7) % 7
                if back == 0 { back = 7 }
                day = cal.date(byAdding: .day, value: -back, to: today) ?? today
            }
        } else if let md = t.range(of: #"\d{1,2}月\d{1,2}日"#, options: .regularExpression) {
            let nums = t[md].split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
            guard nums.count == 2 else { return nil }
            var c = DateComponents()
            let y = t.range(of: #"\d{4}年"#, options: .regularExpression).flatMap { Int(t[$0].dropLast()) }
            c.year = y ?? cal.component(.year, from: today)
            c.month = nums[0]
            c.day = nums[1]
            guard var d = cal.date(from: c) else { return nil }
            if y == nil, d > today, let back = cal.date(byAdding: .year, value: -1, to: d) { d = back }
            day = d
        }
        return cal.date(bySettingHour: min(hour, 23), minute: hm[1], second: 0, of: day)
    }

    /// A post's own page (详情, m06 11-28): the words between the writer's name and the post's time (「2026年8月8日22:40」,
    /// 「昨天 22:40」, 「3小时前」), and that time; nil when no time line is read.
    static func postDetail(_ rows: [[Piece]], friend: String) -> (text: String, time: String)? {
        let all = rows.joined().filter { (0.07...0.95).contains(Double($0.box.midY)) }
        func isTime(_ s: String) -> Bool {
            let t = bare(s)
            return t.range(of: #"^\d{4}年\d{1,2}月\d{1,2}日\d{1,2}:\d{2}$"#, options: .regularExpression) != nil
                || AgentLoop.isChatTimeLine(t) || t.range(of: #"^\d{1,2}(分钟|小时|分鐘|小時)前$"#, options: .regularExpression) != nil
        }
        guard let time = all.filter({ isTime($0.text) }).min(by: { $0.box.midY < $1.box.midY }) else { return nil }
        let name = all.filter { sameMember($0.text, friend) && $0.box.midY < time.box.midY }.min { $0.box.midY < $1.box.midY }
        let top = Double(name?.box.maxY ?? 0.07)
        let body = all.filter { Double($0.box.midY) > top && $0.box.midY < time.box.minY }
            .sorted { abs($0.box.midY - $1.box.midY) < 0.008 ? $0.box.minX < $1.box.minX : $0.box.midY < $1.box.midY }
        return (body.map(\.text).joined(), bare(time.text))
    }

    /// A picture opened from the album (m04): its title is the post's time; its words sit just over the 赞 / 评论 bar.
    static func viewerTitle(_ rows: [[Piece]]) -> String? {
        rows.joined().first { Double($0.box.midY) < 0.09 && $0.text.contains(":") && $0.text.contains(where: \.isNumber) }.map { bare($0.text) }
    }
    static func viewerCaption(_ rows: [[Piece]]) -> String {
        let all = Array(rows.joined())
        guard let bar = all.filter({ Double($0.box.midY) > 0.85 && ($0.text.contains("评论") || $0.text.contains("評論")) }).map({ Double($0.box.minY) }).min()
        else { return "" }
        return all.filter { Double($0.box.maxY) <= bar && Double($0.box.midY) > bar - 0.09 && $0.box.minX < 0.5 }
            .sorted { $0.box.midY < $1.box.midY }.map(\.text).joined()
    }

    /// A read up a chat, oldest first: each screen's lines not on the screens below it go before them (screens in the
    /// order read, newest first; AgentLoop.readUpMerge's way, the sender kept).
    static func climbMerge(_ screens: [[WatchReport.Line]]) -> [WatchReport.Line] {
        var seen = Set<String>(), out: [WatchReport.Line] = []
        for lines in screens {
            let fresh = lines.filter { l in
                !l.text.isEmpty && seen.insert((l.mine ? "\u{1}" : l.sender) + "\u{2}" + bare(l.text)).inserted
            }
            out = fresh + out
        }
        return out
    }
}

/// 198 (user 11-28: 「自動通過好友…加一個頻率和開關…一分鐘通過幾個…時間不要有槼律…從最下面的開始往上加…企微和個微各
/// 一個」): friend requests accepted while watching, each app by its own switch, at most `perMinute` a minute, the gaps
/// random, the oldest (lowest on the list) first. Screens of Echo 197, 11-28 04:55–05:00 (docs/shots-2026-11-28-group f20–f34):
/// WeChat: 通讯录's tab mark → 新的朋友 → a row's 「查看」 → 「前往验证」 → 通过朋友验证 → 「完成」 (its page then has 发消息);
/// WeCom: 通讯录's tab mark → 添加客户 (its own mark) → 新的客户, a row's blue 「查看」 → 「通过验证」 → 为对方添加备注 →
/// 「完成」 (客户详情, 发消息). Done rows read 「已添加」.
@MainActor enum AutoAccept {
    // read by the settings' @AppStorage as it is made: no actor needed for constants
    nonisolated static let wechatKey = "xiaolanAcceptWeChatV1", weworkKey = "xiaolanAcceptWeComV1", perMinuteKey = "xiaolanAcceptPerMinuteV1"
    nonisolated static let defaultPerMinute = 5
    static func on(_ app: XiaoLanOrders.App) -> Bool { UserDefaults.standard.bool(forKey: app == .wework ? weworkKey : wechatKey) }
    static var perMinute: Int {
        let n = UserDefaults.standard.integer(forKey: perMinuteKey)
        return n == 0 ? defaultPerMinute : min(max(n, 1), 30)
    }

    /// The red share of a rect of a window (a mark is ~0.11–0.14 of the place over the tab's word; none, 0; the pointer's
    /// red ring beside it ~0.04).
    static func redShare(_ px: WatchOCR.Pixels, _ r: CGRect) -> Double {
        var n = 0, red = 0
        for y in stride(from: Double(max(r.minY, 0)), to: Double(min(r.maxY, 1)), by: 0.002) {
            for x in stride(from: Double(max(r.minX, 0)), to: Double(min(r.maxX, 1)), by: 0.003) {
                let (cr, cg, cb) = px.rgb(x, y)
                n += 1
                if cr > 200 && cg < 110 && cb < 110 { red += 1 }
            }
        }
        return n == 0 ? 0 : Double(red) / Double(n)
    }

    /// The tab bar's word (通讯录, 微信, 消息), window fractions.
    static func tab(_ rows: [[CandidatePicker.Piece]], _ words: [String]) -> CGPoint? {
        XiaoLanGroups.find(rows, words, exact: true, band: 0.85...1)
    }

    /// A red mark over 通讯录 on the tab bar (WeChat ~(+0.033, −0.040) from the word, WeCom ~(+0.036, −0.034); f20).
    static func contactsMarked(_ rows: [[CandidatePicker.Piece]], _ px: WatchOCR.Pixels) -> Bool {
        guard let w = tab(rows, ["通讯录", "通訊錄"]) else { return false }
        return redShare(px, CGRect(x: Double(w.x) - 0.01, y: Double(w.y) - 0.07, width: 0.09, height: 0.055)) >= 0.06
    }

    /// The requests' page: 新的朋友 (WeChat) or 新的客户 (WeCom) at its top.
    static func requestsPage(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        XiaoLanGroups.find(rows, ["新的朋友", "新朋友", "新的客户", "新的客戶"], band: 0...0.09) != nil
    }

    /// The waiting requests' buttons (「查看」, 「接受」 at a row's right end), top first; done rows read 「已添加」.
    static func waiting(_ rows: [[CandidatePicker.Piece]]) -> [CGPoint] {
        let floor = XiaoLanGroups.keyboardFloor(rows)
        return rows.joined().filter { p in
            ["查看", "接受"].contains(XiaoLanGroups.bare(p.text)) && p.box.midX > 0.75 && Double(p.box.midY) > 0.1 && Double(p.box.maxY) < floor
        }
        .sorted { $0.box.midY < $1.box.midY }
        .map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// Who a request's row is from: the name left of its button, on its line.
    static func requester(_ rows: [[CandidatePicker.Piece]], at y: Double) -> String {
        rows.joined().filter { abs(Double($0.box.midY) - y) < 0.03 && $0.box.midX < 0.7 && $0.box.minX > 0.12 }
            .min { $0.box.midY < $1.box.midY }.map { XiaoLanPanes.listName($0.text) } ?? "?"
    }

    /// The gap before the next one: random around 60 / perMinute (a quarter to one and three quarters of it), never
    /// under 3 s; no rhythm to see.
    static func gap(_ perMinute: Int, random: (ClosedRange<Double>) -> Double = { Double.random(in: $0) }) -> Double {
        max(3, 60 / Double(max(perMinute, 1)) * random(0.25...1.75))
    }

    /// Whether one more may go now: under `perMinute` in the last 60 s and the random gap gone by.
    static func due(_ times: [Double], next: Double, at t: Double, perMinute: Int) -> Bool {
        t >= next && times.filter { t - $0 < 60 }.count < perMinute
    }

    /// Whether older requests may be under the window's end: the lowest waiting button near its bottom (an iPad window
    /// shows ~7–9 rows; user 11-28: 10 at once, the lowest first).
    static func maybeBelow(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        guard let low = waiting(rows).last else { return false }
        return Double(low.y) > 0.75
    }

    // the watch's clock per app: when they went, when the next may, when to look again after nothing was waiting
    static var accepted: [XiaoLanOrders.App: [Double]] = [:]
    static var nextAt: [XiaoLanOrders.App: Double] = [:]
    static var idleUntil: [XiaoLanOrders.App: Double] = [:]
    /// Apps whose requests' page was opened and may still have some waiting: opening it takes 通讯录's mark away, so
    /// the rest go on by this until the page shows none (else 10 at once would stop after the first).
    static var more: Set<XiaoLanOrders.App> = []
}

#if XIAOLAN
extension AppModel {
    /// 197: a group order (206 / 207 / 219) by fixed steps in its app's window; nothing is left to the model (N90).
    func paneGroupOrder(_ order: ChatToolLink.Command, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        let f = XiaoLanOrders.Fields(order.raw), app = order.app
        if let why = XiaoLanOrders.problem(order.type, app, f) { return (false, why) }
        let typed = [f.s("groupName"), f.s("groupAnnouncement"), f.s("newGroupName"), f.s("newGroupAnnouncement")].filter { !$0.isEmpty }
        if typed.contains(where: { PrivacyGuard.check($0, words: WatchSettings.privateWords, numbers: WatchSettings.blockNumbers) != nil }) {
            return (false, ChatToolLink.reasonPrivacy)
        }
        var skipped: [String] = []
        if !f.s("groupRemark").isEmpty { skipped.append("群备注") }
        if !f.s("groupTemplate").isEmpty { skipped.append("群模板") }
        let note = skipped.isEmpty ? "" : "（\(skipped.joined(separator: "、"))还没有固定步骤，没有设置）"
        var result: (ok: Bool, why: String)
        switch order.type {
        case 206: result = await groupCreate(app, f, &state)
        case 207: result = await groupChange(app, f, &state)
        default: result = await groupDissolve(app, f.s("groupName"), &state)
        }
        _ = await groupList(app, &state)  // back to the list whatever happened
        if result.ok { result.why = note }
        DebugLog.write("watch: group: order \(order.type) (\(app.rawValue)) " + (result.ok ? "done" : "failed: \(result.why)"))
        return result
    }

    private func groupAppName(_ app: XiaoLanOrders.App) -> String { app == .wework ? "企业微信" : "微信" }

    /// 197: a moment between the group's changes (WeChat asked for a new login once, 11-28 02:09, after five of them
    /// in six minutes).
    private func groupPause() async {
        try? await Task.sleep(nanoseconds: UInt64(Double.random(in: 0.8...1.5) * 1_000_000_000))
    }

    /// Tap `p` in `l`'s window, then look at it again until `done` (six looks); nil when it never does.
    /// 217: `again` finds the spot on the window as it is now, before it is clicked once more (N92); nil from it, not
    /// clicked again.
    private func groupStep(_ l: PaneLook, _ p: CGPoint, _ what: String, wide: Double = 0.1, tall: Double = 0.012,
                           again: ((PaneLook) -> CGPoint?)? = nil, until done: (PaneLook) -> Bool) async -> PaneLook? {
        let words = Set(l.rows.joined().map { XiaoLanGroups.bare($0.text) })
        var p = p
        for attempt in 0..<2 {
            guard await paneTap(p, in: l.rect, wide: wide, tall: tall) else {
                // 206 (Echo 206 11-29 18:11: ••• aimed at, the first stop 0.07 off, the pointer lost while correcting,
                // nothing clicked — and the new group was dissolved; the same ••• took a click 2 s later): nothing was
                // clicked, so once more, the pointer found again first
                if attempt == 0 {
                    DebugLog.write("watch: group: \(what): not clicked (the pointer not seen there); once more")
                    continue
                }
                DebugLog.write("watch: group: \(what): not clicked")
                return nil
            }
            if let n = await paneLook(l.side, after: now(), tries: 6, until: done), done(n) {
                DebugLog.write("watch: group: \(what)")
                // 197 (N94, Echo 197 11-28: the page read while it slid in, 群公告 not yet on it, a tile where a row moved
                // to): the window once more when it has stopped, kept when it still shows what was waited for
                let settled = await groupSettled(n)
                return done(settled) ? settled : n
            }
            // 197 (N92, Echo 197 11-28: WeCom's new group's page took no click 1.5 s after it showed): the same page
            // still there, nothing else read, the spot is clicked once more
            guard attempt == 0, let still = await paneLooks(side: l.side).first(where: { $0.side == l.side }),
                  XiaoLanPanes.titleLine(still.rows) == XiaoLanPanes.titleLine(l.rows) else { break }
            // 218 (Echo 217, 12-02 16:06 and 16:12, WeChat's ＋ for a file with its bar held up the window — WeCom's
            // keyboard just gone down: the click only let the bar drop to the window's bottom, the chat's lines moved
            // with it, so the window was not "the same" and nothing more was tried, 「输入栏的＋没点开」; the picture kept
            // shows the ＋ 0.15 of the window lower and the pointer left on my avatar): the spot itself moved — it is
            // clicked where it is now, once.
            if done(still) {  // what should follow is there on this look after all: nothing more is clicked
                DebugLog.write("watch: group: \(what) (shown a look later)")
                return still
            }
            if let again, let q = again(still), abs(Double(q.x - p.x)) > 0.01 || abs(Double(q.y - p.y)) > 0.01 {
                DebugLog.write("watch: group: \(what): the spot moved, (\(String(format: "%.3f, %.3f", Double(p.x), Double(p.y)))) to (\(String(format: "%.3f, %.3f", Double(q.x), Double(q.y)))), and nothing followed its click; clicked where it is now")
                p = q
                continue
            }
            let readNow = Set(still.rows.joined().map { XiaoLanGroups.bare($0.text) })
            guard !words.isEmpty, Double(words.intersection(readNow).count) / Double(words.count) >= 0.8 else { break }
            // 217 (Echo 216, 12-02 14:47, WeChat's ＋ for a file: its input bar was held up the window — WeCom's keyboard
            // had just gone down — the first click only let the bar drop back to the bottom, and the second, on the
            // same spot, fell on my own avatar: my profile page opened and four orders after it were lost): the spot
            // is found again on the window as it is now; not found, it is not clicked again
            if let again {
                guard let q = again(still) else {
                    DebugLog.write("watch: group: \(what): the window did not change and the spot is not found on it again; not clicked once more")
                    break
                }
                if abs(Double(q.x - p.x)) > 0.01 || abs(Double(q.y - p.y)) > 0.01 {
                    DebugLog.write("watch: group: \(what): the spot moved, (\(String(format: "%.3f, %.3f", Double(p.x), Double(p.y)))) to (\(String(format: "%.3f, %.3f", Double(q.x), Double(q.y)))); clicked where it is now")
                }
                p = q
            }
            DebugLog.write("watch: group: \(what): the window did not change; clicked once more (N92)")
        }
        DebugLog.write("watch: group: \(what): the window did not show what should follow")
        return nil
    }

    /// The app's window back on its chat list (from a chat, a group's page, a picker), at most four backs.
    @discardableResult
    private func groupList(_ app: XiaoLanOrders.App, _ state: inout PaneWatchState) async -> PaneLook? {
        var backMissed = 0
        for _ in 0..<5 {
            guard let l = await paneFind(app, &state) else { return nil }
            if XiaoLanPanes.plusMenu(l.rows) { await paneCloseMenu(l); continue }  // the ＋ menu: closed, none of its rows
            if let c = XiaoLanPanes.cancelButton(l.rows), Double(c.x) > 0.5 { await paneCloseSearch(l.side); continue }  // a search
            // 211 (Echo 210 11-30 02:17, the night's test: 群公告's 发布 not clicked, the backs on its editor brought 「退出本次
            // 编辑？ 继续编辑 / 退出」 and stopped there — the next WeCom order 「没有回到会话列表」): an editor's leave alert left
            // by 退出 (nothing of it published)
            if let leave = XiaoLanGroups.leaveEditing(l.rows) {
                DebugLog.write("watch: group: an editor's leave alert up; left without keeping it")
                _ = await groupStep(l, leave, "退出本次编辑 (退出)", wide: 0.04, tall: 0.01, until: { XiaoLanGroups.leaveEditing($0.rows) == nil })
                continue
            }
            if l.view == .list { return l }
            // a chat, a group's page, a picker: its back, 取消 or ✕ at the top left
            // 224 (Echo 223 12-04 01:16Z: the short hop rested by WeChat's arrow, out of its box, nothing clicked — as it
            // should be — and a picture's order was given up at once, 「微信没有回到会话列表」; user 12-04 「一下給我修好」):
            // a round that clicked nothing is the next round's to do, as the other backs do; two such rounds, given up
            guard await paneBackClick(l, app.rawValue) else {
                backMissed += 1
                if backMissed >= 2 { return nil }
                DebugLog.write("watch: \(app.rawValue): back clicked nothing this round; once more")
                continue
            }
            try? await Task.sleep(nanoseconds: 300_000_000)
        }
        return nil
    }

    /// A group's chat opened by its name: its row on the list, else the list's search. `exact`: its title must read
    /// the name exactly (before a dissolve), not with OCR's one slipped character.
    private func groupOpen(_ app: XiaoLanOrders.App, _ name: String, exact: Bool, _ state: inout PaneWatchState) async -> (look: PaneLook?, why: String) {
        let appName = groupAppName(app)
        func isIt(_ l: PaneLook) -> Bool {
            guard let t = XiaoLanGroups.titleName(l.view) else { return false }
            return exact ? XiaoLanGroups.bare(t) == XiaoLanGroups.bare(name) : WatchChatOpen.sameChat(t, listName: name)
        }
        if let l = await paneFind(app, &state), isIt(l) { return (l, "") }
        guard let list = await groupList(app, &state) else { return (nil, "\(appName)没有回到会话列表") }
        var row = XiaoLanPanes.entries(list.rows).first { WatchChatOpen.sameChat(name, listName: $0.name) }.map { CGPoint(x: 0.5, y: $0.box.midY) }
        if row == nil {
            let found = await paneSearch(name, list)
            if let why = found.why { return (nil, "\(appName)\(why)") }
            row = found.row
        }
        guard let at = row else { return (nil, "\(appName)里找不到群「\(name)」") }
        guard var open = await groupStep(list, at, "open 「\(name)」", wide: 0.3, tall: Self.rowTall, until: { $0.view != .list }) else {
            return (nil, "\(appName)里没有打开群「\(name)」")
        }
        // 262 (Echo 261 on the iPad, 12-18 01:04–01:18Z, the owner's chat opened from the list's search, four files of
        // six: the chat was on the window and its title bar stayed bare — no arrow, no name — for 1 s (01:19:41) to
        // 5 s (01:17:54–59); read 1.5 s in, 「?」 opened, 「标题对不上」, the file not sent): a title not read yet is
        // no other chat's. It is looked for again, 小藍's keyboard put down on the way (the next step puts it down
        // anyway), 6 s at the most. Another chat's title read is another chat at once, as before.
        var looks = 0
        while XiaoLanGroups.titleName(open.view) == nil, looks < 8, watching, !Task.isCancelled {
            looks += 1
            if looks == 3, keyboardBridge.onScreen() || CandidatePicker.ourKeyboardShown(rows: open.rows) {
                _ = await keyboardBridge.type("", enter: false, within: 2, dismiss: true)
                _ = await smallKeyboard(up: false, within: 1.5)
            }
            try? await Task.sleep(nanoseconds: 700_000_000)
            if let again = await paneLooks(after: now(), side: open.side).first(where: { $0.side == open.side }) { open = again }
        }
        if looks > 0 {
            let read = XiaoLanGroups.titleName(open.view) == nil ? "still not read" : "read"
            DebugLog.write("watch: group: 「\(name)」's title \(read) after \(looks) more look(s)")
        }
        guard isIt(open) else {
            DebugLog.write("watch: group: 「\(XiaoLanGroups.titleName(open.view) ?? "?")」 opened, not 「\(name)」")
            return (nil, "\(appName)打开的不是群「\(name)」（标题对不上），没有动它")
        }
        return (open, "")
    }

    /// 202 (Echo 201 11-28 20:55: a notice left up on WeCom's window failed every WeCom order after it; 22:13: a menu
    /// left up, then a sheet asking to delete): before an order, the app's window cleared of a notice (its 「我知道了」),
    /// a sheet asking to delete or recall (its 取消) and a long-press menu. True when anything was.
    @discardableResult func paneDismissNotice(_ app: XiaoLanOrders.App, _ state: inout PaneWatchState) async -> Bool {
        guard let l = await paneFind(app, &state) else { return false }
        if let ok = XiaoLanGroups.gotIt(l.rows) {
            DebugLog.write("watch: \(app.rawValue): a notice (「我知道了」) up on its window before an order; clicked away first")
            return await groupStep(l, ok, "我知道了", wide: 0.05, tall: 0.01, until: { XiaoLanGroups.gotIt($0.rows) == nil }) != nil
        }
        if let px = WatchOCR.Pixels(l.crop), XiaoLanPanes.sheetClose(px) != nil, let cancel = XiaoLanPanes.actionSheetCancel(l.rows) {
            DebugLog.write("watch: \(app.rawValue): a sheet asking to delete or recall up before an order; its 取消 clicked")
            return await groupStep(l, cancel, "取消 (a sheet asking to delete)", wide: 0.1, tall: 0.012,
                                   until: { XiaoLanPanes.actionSheetCancel($0.rows) == nil }) != nil
        }
        if XiaoLanMediaFind.menuBand(l.rows) != nil {
            DebugLog.write("watch: \(app.rawValue): a long-press menu up before an order; closed first")
            return await paneClosePressMenu(l)
        }
        return false
    }

    /// 202 (Echo 201 11-28 22:13: a long-press menu left up — its close by the title bar refused, the pointer not seen up
    /// there — and the watch's next click, to open a picture, landed on its 删除: 「此消息删除后将无法撤回」 came up): a menu
    /// up is closed by the title bar, else by the input field (a click outside a menu only closes it; one on the field
    /// brings a keyboard at most) — never by a spot of the chat, where a picture or a card may be. True: gone.
    @discardableResult func paneClosePressMenu(_ l: PaneLook) async -> Bool {
        var look = l
        for step in 0..<2 {
            guard XiaoLanMediaFind.menuBand(look.rows) != nil else { return true }
            if step == 0 {
                _ = await paneTap(CGPoint(x: 0.5, y: 0.055), in: look.rect, wide: 0.1, tall: 0.01)
            } else {
                guard let px = WatchOCR.Pixels(look.crop), let field = XiaoLanPanes.inputField(px), Double(field.y) >= 0.8 else { break }
                DebugLog.write("watch: a long-press menu still up; closed by a click on the input field")
                _ = await paneTap(field, in: look.rect, wide: 0.05, tall: 0.008)
            }
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) else { break }
            look = again
        }
        let gone = XiaoLanMediaFind.menuBand(look.rows) == nil
        if !gone { DebugLog.write("watch: a long-press menu still up after two closes") }
        return gone
    }

    /// 203 (Echo 202 11-29 00:59, WeChat: the page dot clicked, the panel not turned — 「＋面板里没找到「文件」」; WeCom's dot
    /// sits 0.01 over its window's foot, a click there 01:11 fell past it onto Echo's window behind. Tried by hand 01:16
    /// on WeCom: the pointer seen in the panel, then the quick press-and-arc of the rows' slide (186) turned it, the
    /// windows unchanged. 201's drag that narrowed WeChat's window most likely began at its edge, the pointer reckoned
    /// 0.05–0.06 off): the panel turned by that drag from its first row of labels, three quarters across (a quarter
    /// back) — never pressed where the pointer is not seen (revealRowActions) — and the window's size checked after;
    /// changed, nothing more is done.
    func paneTurnPanel(_ panel: PaneLook, next: Bool) async -> (look: PaneLook?, why: String) {
        guard let row = XiaoLanGroups.panelLabelRows(panel.rows).first else {  // 204: the panel's rows only
            return (nil, "＋面板的图标没读到，没有翻页")
        }
        // 204 (Echo 203 11-29 02:17, WeChat: dragged 0.75 → 0.42 of the window — 0.4 asked, cut to 0.16 of the screen — and
        // the page sprang back, a page turning only past half its width): 0.85 → 0.25 of the window
        // 205 (user 11-29: 「起點隨機…長度隨機」): from 0.80–0.88 of the window (back: 0.12–0.20), 0.56–0.64 of it across —
        // past half the page each time, never the same drag twice
        let from = next ? Double.random(in: 0.80...0.88) : Double.random(in: 0.12...0.20)
        let start = XiaoLanPanes.onScreen(CGPoint(x: from, y: row + Double.random(in: -0.006...0.006)), in: panel.rect)
        do {
            // 205 (user 11-29: 「翻頁也要用貝塞爾曲綫」): dragged along one Bezier curve (the row's quick flick is 290's alone)
            try await pointer.revealRowActions(Double(start.x), Double(start.y), room: Double.random(in: 0.56...0.64) * Double(panel.rect.width),
                                               scroll: false, rightward: !next, most: 0.32, curve: true)
        } catch {
            return (nil, "＋面板没翻页：\(error.localizedDescription)")
        }
        let after = await groupSettled(panel)
        if abs(Double(after.rect.width - panel.rect.width)) > 0.01 || abs(Double(after.rect.minX - panel.rect.minX)) > 0.01 {
            DebugLog.write("watch: the window's size changed after the ＋ panel's drag: \(panel.rect) → \(after.rect); stopped")
            return (nil, "翻＋面板后窗口大小变了，已停下（请检查窗口）")
        }
        DebugLog.write("watch: the ＋ panel dragged to its \(next ? "next" : "first") page")
        return (after, "")
    }

    /// 203 (Echo 202 11-29 01:05: WeCom's first 照片 asked 「允许"企业微信"访问照片图库？ 选择照片 / 允许完全访问 / 不允许」 over both
    /// windows; not answered, the album never came and every WeCom order after it failed; the owner's rule: iOS's
    /// permission windows on the iPad are allowed): its 允许完全访问 clicked, on the pointer seen there. True when clicked.
    func paneAllowPhotos() async -> Bool {
        guard let frame = feed.frame else { return false }
        let pieces = await CandidatePicker.rowsOffMain(in: frame, top: 0.2, bottom: 0.95).joined()
        guard pieces.contains(where: { p in ["访问照片", "訪問照片", "照片图库", "照片圖庫", "取用照片"].contains { p.text.contains($0) } }),
              let allow = pieces.first(where: { p in
                  ["允许完全访问", "允許完全取用", "允许访问所有照片", "允許取用所有照片"].contains(p.text.filter { !$0.isWhitespace })
              }) else { return false }
        DebugLog.write("watch: iOS asks for the photos; 允许完全访问 clicked (the owner's rule: allow)")
        return await paneSeenTap(CGPoint(x: allow.box.midX, y: allow.box.midY), half: (0.08, 0.012))
    }

    /// From a group's chat to its page (•••).
    private func groupInfo(_ chat: PaneLook, _ app: XiaoLanOrders.App) async -> PaneLook? {
        // 197 (N93, Echo 197 11-28: WeChat's ＋ clicked 0.012 off its middle, beside the icon): these icons ±0.0095 across
        await groupStep(chat, XiaoLanPanes.fitted(XiaoLanGroups.more(app), to: chat.rect), "the group's page (•••)", wide: 0.02, tall: 0.008, until: { XiaoLanGroups.infoPage($0.rows) })
    }

    /// Each of `names` searched in a picker and picked: the first result named so whose pick the 完成 count then counts.
    private func groupPick(_ names: [String], _ start: PaneLook, _ app: XiaoLanOrders.App) async -> (look: PaneLook?, why: String) {
        var l = start
        for (i, name) in names.enumerated() {
            // the first always by its box (a keyboard up may be another field's); after a pick the field keeps it
            if i == 0 || !keyboardBridge.onScreen() {
                guard let box = XiaoLanGroups.find(l.rows, ["搜索", "搜尋"], band: 0.07...0.3) else { return (nil, "成员选择页上找不到搜索框") }
                guard await paneTap(box, in: l.rect, wide: 0.3, tall: 0.012) else { return (nil, "没点到成员选择页的搜索框") }
                try? await Task.sleep(nanoseconds: 600_000_000)
            }
            guard await typeWithLanAgentKeyboard(name, enter: false) else { return (nil, "小蓝输入法没有打出「\(name)」（请在\(groupAppName(app))里把键盘切成小蓝）") }
            guard let shown = await paneLook(l.side, after: now(), tries: 6, until: { !XiaoLanGroups.results(name, $0.rows).isEmpty }) else {
                return (nil, "搜不到成员「\(name)」")
            }
            let hits = XiaoLanGroups.results(name, shown.rows)
            guard !hits.isEmpty else { return (nil, "搜不到成员「\(name)」") }
            let before = XiaoLanGroups.doneButton(shown.rows)?.count ?? 0
            var picked: PaneLook?
            for hit in hits.prefix(3) {
                let after = await groupStep(shown, hit, "picked 「\(name)」", wide: 0.3, tall: 0.015,
                                            until: { (XiaoLanGroups.doneButton($0.rows)?.count ?? 0) > before })
                if let a = after { picked = a; break }
                DebugLog.write("watch: group: 「\(name)」 there, the count did not go up (grey: picked or in the group already); the next one")
            }
            guard let p = picked else { return (nil, "「\(name)」选不上（可能已经在群里）") }
            l = p
            await groupPause()
        }
        return (l, "")
    }

    /// A picker's 完成 / 确定, then `done`; an alert asking again (WeChat's 移出) answered with `confirm`.
    private func groupDone(_ l: PaneLook, confirm: [String], until done: (PaneLook) -> Bool) async -> PaneLook? {
        guard let button = XiaoLanGroups.doneButton(l.rows) else { return nil }
        let next = await groupStep(l, button.at, "完成 (\(button.count))", wide: 0.06, until: { n in
            done(n) || XiaoLanGroups.find(n.rows, confirm, exact: true, band: 0.25...0.95) != nil
        })
        guard let n = next else { return nil }
        if done(n) { return n }
        guard let ok = XiaoLanGroups.find(n.rows, confirm, exact: true, band: 0.25...0.95) else { return nil }
        return await groupStep(n, ok, "confirmed (\(confirm.first ?? ""))", wide: 0.1, until: done)
    }

    /// The field focused on a page: emptied, `text` typed with 小藍's keyboard.
    private func groupType(_ text: String, _ app: XiaoLanOrders.App) async -> String? {
        do {
            try await pointer.clearField()  // 204: its keys landed before the typing
        } catch {
            DebugLog.write("watch: group: clearing the field failed: \(error.localizedDescription)")
        }
        return await typeWithLanAgentKeyboard(text, enter: false) ? nil : "小蓝输入法没有打出字（请在\(groupAppName(app))里把键盘切成小蓝）"
    }

    private func groupRename(_ info: PaneLook, _ app: XiaoLanOrders.App, to name: String) async -> (look: PaneLook?, why: String) {
        let row = app == .wework
            ? info.rows.joined().filter { (0.08...0.16).contains(Double($0.box.midY)) && $0.box.minX < 0.6 }
                .min { $0.box.midY < $1.box.midY }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
            : XiaoLanGroups.find(info.rows, ["群聊名称", "群聊名稱"]).map { CGPoint(x: 0.3, y: $0.y) }
        guard let at = row else { return (nil, "群信息页上找不到群名") }
        let titles = app == .wework ? ["群聊名称", "群聊名稱"] : ["修改群聊名称", "修改群聊名稱"]
        // 205 (Echo 204 11-29 14:56, WeCom: 「未设置群名」 clicked 0.006 under its middle — within ±0.012 — took no click,
        // twice, and the new group was dissolved; the clicks that opened it, 11-28 and 11-29, were within 0.004): WeCom's
        // name is clicked within ±0.005 of its middle
        // 207 (Echo 205–207 11-29, WeCom's new group, every click on 「未设置群名」 logged: seen at 0.095–0.100 of the screen
        // its page opened, five of five; at 0.105–0.106 nothing, four of four — the words' middle 0.099; 207's ±0.004 about
        // the middle never settled, the corrections going round it): its upper half aimed at (0.006 over the middle),
        // landing within 0.006; nothing opened, higher still once more
        var page: PaneLook?
        let opened: (PaneLook) -> Bool = { XiaoLanGroups.find($0.rows, titles, band: 0...0.2) != nil }
        if app == .wework {
            // 209: every click now lands where it is asked (Pointer.padClickOffset): its middle, then a little higher
            for (lift, note) in [(0.0, "the name's page"), (0.005, "the name's page (higher)")] where page == nil {
                pointer.aimTightly(0.008, 0.006)
                page = await groupStep(info, CGPoint(x: Double(at.x), y: Double(at.y) - lift), note, wide: 0.2, tall: 0.006, until: opened)
            }
        } else {
            page = await groupStep(info, at, "the name's page", wide: 0.2, tall: 0.012, until: opened)
        }
        guard let page else {
            return (nil, "群名的修改页没有打开")
        }
        try? await Task.sleep(nanoseconds: 400_000_000)
        if let why = await groupType(name, app) { return (nil, why) }
        let confirm = ["确定", "確定"]
        guard var shown = await paneLook(page.side, after: now(), tries: 4, until: { XiaoLanGroups.find($0.rows, confirm, exact: true) != nil }) else {
            return (nil, "群名修改页上找不到「确定」")
        }
        // 205: the name as the field shows it, before 确定 — cut short, typed once more; still short, nothing is saved
        if let cut = XiaoLanGroups.typedShort(shown.rows, name) {
            DebugLog.write("watch: group: the name typed reads 「\(cut)」, short of 「\(name)」; typed once more")
            if let why = await groupType(name, app) { return (nil, why) }
            guard let again = await paneLook(page.side, after: now(), tries: 4, until: { XiaoLanGroups.find($0.rows, confirm, exact: true) != nil }) else {
                return (nil, "群名修改页上找不到「确定」")
            }
            if let still = XiaoLanGroups.typedShort(again.rows, name) {
                _ = await paneBackClick(again, app.rawValue)
                return (nil, "群名打出来不完整（读到「\(still)」），没有保存")
            }
            shown = again
        }
        guard let ok = XiaoLanGroups.find(shown.rows, confirm, exact: true) else { return (nil, "群名修改页上找不到「确定」") }
        // 204: 确定 by the window's top right, clicked within ±0.015 (203 took a stop 0.03 right of it, off the button);
        // back on the group's page — its name page's title gone — with the new name read there (its first six, a long
        // name cut), else no rename is claimed
        guard let back = await groupStep(shown, ok, "renamed 「\(name)」", wide: 0.03, until: { l in
            XiaoLanGroups.infoPage(l.rows) && XiaoLanGroups.find(l.rows, titles, band: 0...0.09) == nil
        }) else {
            return (nil, "点「确定」后没有回到群信息页（群名没改）")
        }
        guard XiaoLanGroups.find(back.rows, [String(XiaoLanGroups.bare(name).prefix(6))]) != nil else {
            DebugLog.write("watch: group: the new name not read on the group's page; the rename not claimed")
            return (nil, "群信息页上没看到新群名「\(name)」（群名可能没改成）")
        }
        return (back, "")
    }

    /// The announcement written and published; WeChat goes on to the chat, WeCom to the announcement (back to the page).
    private func groupAnnounce(_ info: PaneLook, _ app: XiaoLanOrders.App, _ text: String) async -> (look: PaneLook?, why: String) {
        guard let row = XiaoLanGroups.find(info.rows, ["群公告"]) else { return (nil, "群信息页上找不到「群公告」") }
        let publish = app == .wework ? ["发布", "發布"] : ["完成"]
        // 204 (Echo 204 11-29 16:00, WeCom: the editor open — 取消 at its left — but its 发布, where 编辑 had been, under the
        // pointer and not read: 「群公告的「编辑」没有打开」): 取消 at the top with no 编辑 is the editor too, and its
        // button, not read, is clicked where 编辑 was
        func editor(_ l: PaneLook) -> Bool {
            XiaoLanGroups.find(l.rows, publish, exact: true, band: 0...0.09) != nil
                || (XiaoLanGroups.find(l.rows, ["取消"], exact: true, band: 0...0.09) != nil
                    && XiaoLanGroups.find(l.rows, ["编辑", "編輯"], exact: true, band: 0...0.09) == nil)
        }
        func viewer(_ l: PaneLook) -> Bool { XiaoLanGroups.find(l.rows, ["编辑", "編輯"], exact: true, band: 0...0.09) != nil }
        var editAt: CGPoint?
        guard var page = await groupStep(info, CGPoint(x: 0.3, y: row.y), "群公告", wide: 0.2, until: { editor($0) || viewer($0) }) else {
            return (nil, "群公告没有打开")
        }
        if !editor(page), let edit = XiaoLanGroups.find(page.rows, ["编辑", "編輯"], exact: true, band: 0...0.09) {
            guard let e = await groupStep(page, edit, "编辑 the announcement", wide: 0.05, until: editor) else { return (nil, "群公告的「编辑」没有打开") }
            (page, editAt) = (e, edit)
        }
        try? await Task.sleep(nanoseconds: 400_000_000)
        if let why = await groupType(text, app) { return (nil, why) }
        guard var shown = await paneLook(page.side, after: now(), tries: 3, until: editor) else { return (nil, "群公告页上找不到「\(publish[0])」") }
        // 205: its words as the editor shows them, before they are published (typedShort)
        if let cut = XiaoLanGroups.typedShort(shown.rows, text) {
            DebugLog.write("watch: group: the announcement typed reads 「\(cut)」, short of its text; typed once more")
            if let why = await groupType(text, app) { return (nil, why) }
            guard let again = await paneLook(page.side, after: now(), tries: 3, until: editor) else { return (nil, "群公告页上找不到「\(publish[0])」") }
            if let still = XiaoLanGroups.typedShort(again.rows, text) { return (nil, "群公告打出来不完整（读到「\(still)」），没有发布") }
            shown = again
        }
        guard let go = XiaoLanGroups.find(shown.rows, publish, exact: true, band: 0...0.09) ?? editAt else { return (nil, "群公告页上找不到「\(publish[0])」") }
        let ask = ["发布", "發布"]
        guard let alert = await groupStep(shown, go, publish[0], wide: 0.05, until: { XiaoLanGroups.find($0.rows, ask, exact: true, band: 0.25...0.8) != nil }),
              let yes = XiaoLanGroups.find(alert.rows, ask, exact: true, band: 0.25...0.8) else { return (nil, "没有出现「发布」确认") }
        guard let after = await groupStep(alert, yes, "announcement published", wide: 0.1, until: { l in
            XiaoLanGroups.find(l.rows, ask, exact: true, band: 0.25...0.8) == nil && (viewer(l) || XiaoLanGroups.titleName(l.view) != nil)
        }) else { return (nil, "点「发布」后页面没有变") }
        if viewer(after) {  // WeCom: the announcement as published; back to the group's page
            guard await paneBackClick(after, app.rawValue),
                  let back = await paneLook(after.side, after: now(), tries: 5, until: { XiaoLanGroups.infoPage($0.rows) }) else {
                return (nil, "发布后没有回到群信息页")
            }
            return (back, "")
        }
        return (after, "")
    }

    private func groupAdd(_ info: PaneLook, _ app: XiaoLanOrders.App, _ names: [String]) async -> (look: PaneLook?, why: String) {
        guard let px = WatchOCR.Pixels(info.crop), let plus = XiaoLanGroups.tiles(px, info.rows).plus else { return (nil, "群信息页上找不到成员格的「+」") }
        guard let page = await groupStep(info, plus, "＋ (add)", wide: 0.04, tall: 0.015, until: { XiaoLanGroups.picker($0.rows, titles: XiaoLanGroups.addTitles) }) else {
            return (nil, "拉人的选择页没有打开")
        }
        let picked = await groupPick(names, page, app)
        guard let p = picked.look else { return (nil, picked.why) }
        guard let back = await groupDone(p, confirm: ["确定", "確定", "邀请", "邀請", "发送", "發送"], until: { XiaoLanGroups.infoPage($0.rows) }) else {
            return (nil, "拉人点「完成」后没有回到群信息页")
        }
        return (back, "")
    }

    private func groupRemove(_ info: PaneLook, _ app: XiaoLanOrders.App, _ names: [String]) async -> (look: PaneLook?, why: String) {
        guard let px = WatchOCR.Pixels(info.crop), let minus = XiaoLanGroups.tiles(px, info.rows).minus else { return (nil, "群信息页上找不到成员格的「−」（不是群主或群管理员？）") }
        guard let page = await groupStep(info, minus, "− (remove)", wide: 0.04, tall: 0.015, until: { XiaoLanGroups.picker($0.rows, titles: XiaoLanGroups.removeTitles) }) else {
            return (nil, "踢人的选择页没有打开")
        }
        let picked = await groupPick(names, page, app)
        guard let p = picked.look else { return (nil, picked.why) }
        guard let back = await groupDone(p, confirm: ["移出", "删除", "刪除"], until: { XiaoLanGroups.infoPage($0.rows) }) else {
            return (nil, "踢人点「完成」后没有回到群信息页")
        }
        return (back, "")
    }

    private func groupCreate(_ app: XiaoLanOrders.App, _ f: XiaoLanOrders.Fields, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        let appName = groupAppName(app)
        watchStatus = "创建群…"
        guard let list = await groupList(app, &state) else { return (false, "\(appName)没有回到会话列表") }
        guard let menu = await groupStep(list, XiaoLanPanes.fitted(XiaoLanGroups.plus(app), to: list.rect), "＋", wide: 0.02, tall: 0.008, until: { XiaoLanGroups.find($0.rows, XiaoLanGroups.createTitles) != nil }),
              let item = XiaoLanGroups.find(menu.rows, XiaoLanGroups.createTitles) else { return (false, "\(appName)的＋菜单没有打开") }
        guard let page = await groupStep(menu, item, "发起群聊", wide: 0.08, tall: 0.010, until: { XiaoLanGroups.picker($0.rows, titles: XiaoLanGroups.createTitles) }) else {
            return (false, "\(appName)的发起群聊页没有打开")
        }
        let picked = await groupPick(f.list("selectList"), page, app)
        guard let p = picked.look else { return (false, picked.why) }
        guard var chat = await groupDone(p, confirm: ["确定", "確定"], until: { l in
            XiaoLanGroups.titleName(l.view) != nil && !XiaoLanGroups.picker(l.rows, titles: XiaoLanGroups.createTitles)
        }) else {
            return (false, "点「完成」后没有进到新群")
        }
        let created = XiaoLanGroups.titleName(chat.view) ?? ""
        DebugLog.write("watch: group: created (「\(created)」)")
        let name = f.s("groupName"), notice = f.s("groupAnnouncement")
        guard !name.isEmpty || !notice.isEmpty else { return (true, "") }
        await groupPause()
        // 198 (B5, user 11-28 chose 「立刻解散重來」: WeCom's new group left unnamed — its list line the members' names, its
        // chat titled 「群聊」 — could never be found by a name again): not named, the new group is dissolved and deleted
        // at once, and the order fails for the server to send again
        func undone(_ why: String) async -> (ok: Bool, why: String) {
            let undo = await groupUndoCreate(app, chat, created: created, &state)
            return (false, (undo ? "" : OrderOutcome.partialMark) + "群建好了，但\(why)；" + (undo ? "已把这个新群解散并从列表删掉，请重发" : "这个新群没能解散，请手动处理（列表上显示成员名）"))
        }
        guard var info = await groupInfo(chat, app) else { return await undone("群信息页没有打开") }
        if !name.isEmpty {
            let r = await groupRename(info, app, to: name)
            guard let l = r.look else { return await undone(r.why) }
            info = l
            await groupPause()
        }
        if !notice.isEmpty {
            let r = await groupAnnounce(info, app, notice)
            guard let l = r.look else { return (false, OrderOutcome.partialMark + "群建好了，但" + r.why) }
            chat = l
        }
        return (true, "")
    }

    private func groupChange(_ app: XiaoLanOrders.App, _ f: XiaoLanOrders.Fields, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        watchStatus = "修改群 \(f.s("groupName"))…"
        let opened = await groupOpen(app, f.s("groupName"), exact: false, &state)
        guard let chat = opened.look else { return (false, opened.why) }
        guard var info = await groupInfo(chat, app) else { return (false, "群信息页没有打开") }
        var done: [String] = []
        func failed(_ why: String) -> (ok: Bool, why: String) { (false, (done.isEmpty ? "" : OrderOutcome.partialMark + "已做完：\(done.joined(separator: "、"))；") + why) }
        if !f.s("newGroupName").isEmpty {
            let r = await groupRename(info, app, to: f.s("newGroupName"))
            guard let l = r.look else { return failed(r.why) }
            (info, done) = (l, done + ["改群名"])
            await groupPause()
        }
        if !f.list("removeList").isEmpty {
            let r = await groupRemove(info, app, f.list("removeList"))
            guard let l = r.look else { return failed(r.why) }
            (info, done) = (l, done + ["踢人"])
            await groupPause()
        }
        if !f.list("selectList").isEmpty {
            let r = await groupAdd(info, app, f.list("selectList"))
            guard let l = r.look else { return failed(r.why) }
            (info, done) = (l, done + ["拉人"])
            await groupPause()
        }
        if !f.s("newGroupAnnouncement").isEmpty {  // last: WeChat leaves the group's page for its chat after it
            let r = await groupAnnounce(info, app, f.s("newGroupAnnouncement"))
            guard r.look != nil else { return failed(r.why) }
            done.append("改公告")
        }
        return (true, "")
    }

    /// 219: only the group whose chat title reads the name exactly; only by its owner (no 解散 for anyone else).
    private func groupDissolve(_ app: XiaoLanOrders.App, _ name: String, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        watchStatus = "解散群 \(name)…"
        let opened = await groupOpen(app, name, exact: true, &state)
        guard let chat = opened.look else { return (false, opened.why) }
        guard let info = await groupInfo(chat, app) else { return (false, "群信息页没有打开") }
        return await groupDissolveOpened(info, app, name, listName: name, &state)
    }

    /// 198 (B5): a new group left unnamed undone: the window back on its page (its chat's title the one it had when made,
    /// nothing else), dissolved, its line deleted. True when it went.
    private func groupUndoCreate(_ app: XiaoLanOrders.App, _ chat: PaneLook, created: String, _ state: inout PaneWatchState) async -> Bool {
        guard !created.isEmpty else { return false }
        DebugLog.write("watch: group: 「\(created)」 not named; dissolved again (B5)")
        var l = await paneLooks(side: chat.side).first(where: { $0.side == chat.side }) ?? chat
        for _ in 0..<2 where XiaoLanGroups.find(l.rows, ["群管理"], exact: true) == nil {
            if case .chat = l.view {
                guard XiaoLanGroups.titleName(l.view) == created, let i = await groupInfo(l, app) else { return false }
                l = i
            } else {
                guard await paneBackClick(l, app.rawValue) else { return false }
                l = await groupSettled(l)
            }
        }
        guard XiaoLanGroups.find(l.rows, ["群管理"], exact: true) != nil else { return false }
        return await groupDissolveOpened(l, app, created, listName: created, &state).ok
    }

    /// 219 from the group's page on: 群管理 → 解散该群聊 → 解散, then its line deleted from the list (`listName`).
    private func groupDissolveOpened(_ info: PaneLook, _ app: XiaoLanOrders.App, _ name: String, listName: String,
                                     _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        guard let manage = XiaoLanGroups.find(info.rows, ["群管理"], exact: true) else { return (false, "群信息页上没有「群管理」（不是群主？），没有解散") }
        let words = ["解散该群聊", "解散該群聊", "解散群聊"]
        guard let page = await groupStep(info, CGPoint(x: 0.3, y: manage.y), "群管理", wide: 0.2, until: { XiaoLanGroups.find($0.rows, words) != nil || XiaoLanGroups.find($0.rows, ["转让群主", "群主管理权转让", "群管理员"]) != nil }) else {
            return (false, "群管理页没有打开")
        }
        guard let item = XiaoLanGroups.find(page.rows, words) else { return (false, "群管理里没有「解散群聊」（不是群主），没有解散") }
        let yes = ["解散"]
        guard let ask = await groupStep(page, item, "解散群聊", wide: 0.2, until: { XiaoLanGroups.find($0.rows, yes, exact: true, band: 0.25...0.97) != nil }),
              let go = XiaoLanGroups.find(ask.rows, yes, exact: true, band: 0.25...0.97) else { return (false, "没有出现解散的确认") }
        DebugLog.write("watch: group: dissolving 「\(name)」 (\(app.rawValue))")
        guard await groupStep(ask, go, "dissolved", wide: 0.15, until: { l in
            l.view == .list || XiaoLanGroups.find(l.rows, ["已解散", "已经解散", "已經解散"]) != nil
        }) != nil else { return (false, OrderOutcome.unknownMark + "点了「解散」，但没有看到已解散") }
        // 198 (user 11-28: 「你解散的群要給他從聊天列表中刪除掉」): its chat deleted from the list too, as order 290 does
        // (back to the list, the row swiped, its red 删除, confirmed); dissolved all the same when that does not go
        let gone = await paneDelete(listName, app: app, &state)
        DebugLog.write("watch: group: 「\(name)」 dissolved; its chat " + (gone.ok ? "deleted from the list" : "not deleted from the list: \(gone.why)"))
        return (true, "")
    }

    // MARK: 226 撤回 by fixed steps (198, user 11-28: 「撤回轉發發文件…大概步驟要做成固定程序」; Echo 197's model run for
    // it flicked home twice, slid a row of WeCom's list open and did nothing in 78 s)

    /// 226: my own line reading `originalContent` (the newest of them, right side) long-pressed, 「撤回」 in its menu, and
    /// 「你撤回了一条消息」 seen. No 撤回 in the menu (past the apps' time for it, or not mine): the menu closed, failed.
    func paneRecallOrder(_ order: ChatToolLink.Command, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        let app = order.app, want = XiaoLanSelf.plain(order.quote)
        guard !want.isEmpty else { return (false, "缺少要撤回的消息（originalContent）") }
        watchStatus = "撤回 \(order.chat) 的消息…"
        let opened = await groupOpen(app, order.chat, exact: true, &state)
        guard var chat = opened.look else { return (false, opened.why) }
        // 小藍's keyboard down first (198 N72's lesson: a press on a line read before it came up lands on its keys)
        if keyboardBridge.onScreen() || CandidatePicker.ourKeyboardShown(rows: chat.rows) {
            _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
            _ = await smallKeyboard(up: false, within: 1.0)
            chat = await groupSettled(chat)
        }
        var found = XiaoLanGroups.mineLine(chat.rows, want, WatchOCR.Pixels(chat.crop))
        if found == nil {  // 198: the chat may still be moving (just opened, a keyboard going): once more when it stops
            chat = await groupSettled(chat)
            found = XiaoLanGroups.mineLine(chat.rows, want, WatchOCR.Pixels(chat.crop))
        }
        let before = XiaoLanGroups.recalledCount(chat.rows)  // older 「你撤回了」 lines may show already
        guard let line = found else {
            return (false, "聊天里没看到我发的这条（「\(order.quote.prefix(20))」），没有撤回")
        }
        // 202 (Echo 201 11-28 20:55, WeCom, the line sent at 20:54: 撤回 answered by 「和微信联系人聊天，你可以撤回2分钟内发送的
        // 消息 / 我知道了」, left up; user: 「你要點知道了嘛」): 我知道了 clicked; not recalled under it, 撤回 once more; the notice
        // again: over the 2 minutes, not recalled
        var (onChat, at) = (chat, line)
        for round in 0..<2 {
            let pressed = await groupMenuItem(onChat, at, "撤回", refind: { XiaoLanGroups.mineLine($0.rows, want, WatchOCR.Pixels($0.crop)) })
            guard let menu = pressed.menu, let item = pressed.item else {
                if round == 1 { return (false, "关掉「我知道了」提示后长按菜单里没有「撤回」了（超过撤回时间），没有撤回") }
                return (false, pressed.why.isEmpty ? "长按菜单里没有「撤回」（超过撤回时间，或不是我发的），没有撤回" : pressed.why)
            }
            guard let after = await groupStep(menu, item, "撤回", wide: 0.04, tall: 0.01, until: { l in
                XiaoLanGroups.recalledCount(l.rows) > before || XiaoLanGroups.recallConfirm(l.rows) != nil || XiaoLanGroups.gotIt(l.rows) != nil
            }) else { return (false, OrderOutcome.unknownMark + "点了「撤回」，没看到已撤回") }
            if let ok = XiaoLanGroups.gotIt(after.rows), XiaoLanGroups.recalledCount(after.rows) <= before {
                DebugLog.write("watch: \(app.rawValue): \(order.chat): 撤回 answered by a notice (「我知道了」); clicked away")
                guard let shut = await groupStep(after, ok, "我知道了", wide: 0.05, tall: 0.01, until: { XiaoLanGroups.gotIt($0.rows) == nil }) else {
                    return (false, "撤回后弹出「我知道了」提示框，没能关掉")
                }
                if XiaoLanGroups.recalledCount(shut.rows) > before { break }
                guard round == 0, let again = XiaoLanGroups.mineLine(shut.rows, want, WatchOCR.Pixels(shut.crop)) else {
                    return (false, "超过撤回时间：和微信联系人只能撤回2分钟内发的消息，没有撤回（已点「我知道了」）")
                }
                (onChat, at) = (shut, again)
                continue
            }
            if let yes = XiaoLanGroups.recallConfirm(after.rows), XiaoLanGroups.recalledCount(after.rows) <= before {
                guard await groupStep(after, yes, "撤回 confirmed", wide: 0.06, tall: 0.012, until: { XiaoLanGroups.recalledCount($0.rows) > before }) != nil else {
                    // 212 (Echo 211 11-30 07:30, WeChat: 确定 clicked, the window looked at for 6 s with no 「你撤回了」, 「结果
                    // 不明」 told — and 12 s later the list's line read 「你撤回了一条消息」; the recall's line comes where the
                    // message was, under the alert's 确定 — under the pointer, as 211's night test saw): the pointer moved
                    // off it to the window's middle (no click, as N70's menu) and the window looked at again
                    let aside = XiaoLanPanes.onScreen(CGPoint(x: 0.5, y: 0.4), in: after.rect)
                    try? await pointer.point(Double(aside.x), Double(aside.y), aim: false, rehome: false)
                    if let late = await paneLook(after.side, after: now(), tries: 4, until: { XiaoLanGroups.recalledCount($0.rows) > before }),
                       XiaoLanGroups.recalledCount(late.rows) > before {
                        DebugLog.write("watch: \(app.rawValue): \(order.chat): the recall's line read with the pointer moved off it")
                        break
                    }
                    return (false, OrderOutcome.unknownMark + "确认撤回后没看到「你撤回了一条消息」")
                }
            }
            break
        }
        DebugLog.write("watch: \(app.rawValue): \(order.chat): 「\(order.quote.prefix(20))」 recalled")
        return (true, "")
    }

    // MARK: 205 转发 by fixed steps (198; walked on the iPad 11-28 06:26–06:29, docs/shots-2026-11-28-forward: both apps
    // the same — long press → 转发 → 「选择聊天」 (关闭, 多选, 搜索, 最近聊天) → a chat → 「发送给」 sheet (留言, 取消 发送) →
    // 发送 → back on the chat. WeCom's list holds a 150-member real group: a target is taken only by its exact name)

    /// 205: `originalContent` in the chat `titleList` names, forwarded to every name of `nameList` (one: its row; more:
    /// 多选, each row, 完成), with `extraText` as its note. A name not found exactly (on the list, then by its search):
    /// the page closed, nothing sent.
    func paneForwardOrder(_ order: ChatToolLink.Command, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        let app = order.app, f = XiaoLanOrders.Fields(order.raw)
        let targets = f.list("nameList").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let note = f.s("extraText")
        guard !targets.isEmpty, !order.quote.isEmpty else { return (false, "缺少转发对象（nameList）或要转发的消息（originalContent）") }
        if PrivacyGuard.check(note, words: WatchSettings.privateWords, numbers: WatchSettings.blockNumbers) != nil {
            return (false, ChatToolLink.reasonPrivacy)
        }
        watchStatus = "转发 \(order.chat) 的消息…"
        let opened = await groupOpen(app, order.chat, exact: true, &state)
        guard var chat = opened.look else { return (false, opened.why) }
        if keyboardBridge.onScreen() || CandidatePicker.ourKeyboardShown(rows: chat.rows) {
            _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true)
            _ = await smallKeyboard(up: false, within: 1.0)
            chat = await groupSettled(chat)
        }
        func spot(_ l: PaneLook) -> CGPoint? {
            // 202: my own message by its bubble first, then by its words off the grey (never a quote box's)
            XiaoLanGroups.mineLine(l.rows, order.quote, WatchOCR.Pixels(l.crop))
                ?? XiaoLanMediaFind.quoteSpot(l.rows, quote: order.quote, px: WatchOCR.Pixels(l.crop))
        }
        var found = spot(chat)
        if found == nil {  // 198: the chat may still be moving (just opened, a keyboard going): once more when it stops
            chat = await groupSettled(chat)
            found = spot(chat)
        }
        guard let line = found else {
            return (false, "聊天里没看到要转发的这条（「\(order.quote.prefix(20))」）")
        }
        let pressed = await groupMenuItem(chat, line, "转发", refind: spot)
        guard let menu = pressed.menu, let item = pressed.item else {
            return (false, pressed.why.isEmpty ? "长按菜单里没有「转发」" : pressed.why)
        }
        guard var page = await groupStep(menu, item, "转发", wide: 0.04, tall: 0.01, until: { XiaoLanGroups.forwardPage($0.rows) }) else {
            return (false, "点了「转发」，没打开选择聊天")
        }
        let many = targets.count > 1
        if many {
            guard let multi = XiaoLanGroups.find(page.rows, ["多选", "多選"], exact: true, band: 0...0.09),
                  let m = await groupStep(page, multi, "多选", wide: 0.03, tall: 0.01, until: { XiaoLanGroups.find($0.rows, ["多选", "多選"], exact: true, band: 0...0.09) == nil })
            else { return await forwardClose(page, "选择聊天里没点到「多选」") }
            page = m
        }
        var sheet: PaneLook?
        for name in targets {
            var row = XiaoLanGroups.forwardRow(page.rows, name)
            if row == nil {  // not among the recent chats: by its search (an exact name only)
                let found = await paneSearch(name, page)
                if let r = found.row, let l = await paneLooks(side: page.side).first(where: { $0.side == page.side }) {
                    page = l
                    row = r
                }
            }
            guard let at = row else { return await forwardClose(page, "转发对象「\(name)」没找到（只按完整名字选），没有转发") }
            if many {
                _ = await paneTap(at, in: page.rect, wide: 0.15, tall: 0.012)
                page = await groupSettled(page)
            } else {
                sheet = await groupStep(page, at, "转发给 \(name)", wide: 0.15, tall: 0.012, until: { XiaoLanGroups.sendSheet($0.rows) != nil })
            }
        }
        if many, let done = XiaoLanGroups.doneButton(page.rows) {
            sheet = await groupStep(page, done.at, "完成(\(done.count))", wide: 0.03, tall: 0.01, until: { XiaoLanGroups.sendSheet($0.rows) != nil })
        }
        guard var ask = sheet, XiaoLanGroups.sendSheet(ask.rows) != nil else { return await forwardClose(page, "没出现「发送给」确认") }
        if !note.isEmpty, let field = XiaoLanGroups.find(ask.rows, ["发消息", "留言", "给朋友留言", "給朋友留言"], band: 0.2...0.95) {
            if await paneTap(field, in: ask.rect, wide: 0.15, tall: 0.01) {
                try? await Task.sleep(nanoseconds: 600_000_000)
                if !(await typeWithLanAgentKeyboard(note, enter: false)) { DebugLog.write("watch: forward: its note not typed") }
                ask = await groupSettled(ask)
            }
        }
        guard let send = XiaoLanGroups.sendSheet(ask.rows) else { return await forwardClose(ask, "「发送给」确认里没有「发送」") }
        // 199 (the kernel's 「发送前核对 · 渠道与目标」; WeCom's list holds a 150-member real group): one target, its name on
        // the 「发送给」 sheet before 发送; not there, cancelled
        if !many, let only = targets.first, !ask.rows.joined().contains(where: { p in
            XiaoLanGroups.forwardName(p.text) == XiaoLanGroups.bare(only) || XiaoLanGroups.bare(p.text).contains(XiaoLanGroups.bare(only))
        }) {
            return await forwardClose(ask, "「发送给」确认里看不到「\(only)」，没有转发")
        }
        guard await groupStep(ask, send, "发送 (forward)", wide: 0.05, tall: 0.012, until: { l in
            XiaoLanGroups.sendSheet(l.rows) == nil && !XiaoLanGroups.forwardPage(l.rows)
        }) != nil else { return (false, OrderOutcome.unknownMark + "点了「发送」，确认框没有消失") }
        DebugLog.write("watch: \(app.rawValue): \(order.chat): 「\(order.quote.prefix(20))」 forwarded to \(targets.joined(separator: ", "))")
        return (true, "")
    }

    /// 198 (226/205): the message at `line` (window fractions) long-pressed and `word` found in its menu
    /// (menuItemLoose), read again 0.6 s later when not (the menu still drawing); not found, the words of the menu's band
    /// logged and the menu closed by the title bar. `why` says what else went wrong.
    private func groupMenuItem(_ chat: PaneLook, _ line: CGPoint, _ word: String,
                               refind: ((PaneLook) -> CGPoint?)? = nil) async -> (menu: PaneLook?, item: CGPoint?, why: String) {
        var (window, spot) = (chat, line)
        var last: PaneLook?
        for press in 0..<2 {
            let s = XiaoLanPanes.onScreen(spot, in: window.rect)
            pointer.aimLoosely(0.04 * Double(window.rect.width), 0.012)
            do { try await pointer.longPress(Double(s.x), Double(s.y), seconds: 0.8) } catch {
                return (nil, nil, "长按没有成功：\(error.localizedDescription)")
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            var menuSeen = false
            for attempt in 0..<2 {
                if attempt > 0 { try? await Task.sleep(nanoseconds: 600_000_000) }
                guard let menu = await paneLooks(after: now(), side: window.side).first(where: { $0.side == window.side }) else { continue }
                last = menu
                guard let band = XiaoLanMediaFind.menuBand(menu.rows) else { continue }
                menuSeen = true
                if let item = XiaoLanMediaFind.menuItemLoose(menu.rows, word, in: band) { return (menu, item, "") }
            }
            // 202 (Echo 201 11-28 20:47: the line pressed where it was read as the chat still moved — no menu at all): the
            // window once it stops, the line found again there and pressed once more
            guard !menuSeen, press == 0, let refind else { break }
            let settled = await groupSettled(window)
            guard let again = refind(settled) else { break }
            DebugLog.write("watch: no menu after the long press; the line found again and pressed once more")
            (window, spot) = (settled, again)
        }
        guard let menu = last else { return (nil, nil, "长按后没看到窗口") }
        let read = XiaoLanMediaFind.menuBand(menu.rows).map { XiaoLanMediaFind.menuWordsRead(menu.rows, in: $0) } ?? "no menu"
        DebugLog.write("watch: 「\(word)」 not in the menu; read there: \(read)")
        // 202 (Echo 201 11-28 22:13: the title bar's click refused — the pointer not seen up there — the menu left up, the
        // watch's next click landing on its 删除): a menu seen is closed and looked at till gone (paneClosePressMenu)
        if XiaoLanMediaFind.menuBand(menu.rows) != nil {
            _ = await paneClosePressMenu(menu)
        } else {
            _ = await paneTap(CGPoint(x: 0.5, y: 0.055), in: menu.rect, wide: 0.1, tall: 0.01)  // nothing on the title bar opens
        }
        return (menu, nil, "")
    }

    /// 205: 「选择聊天」 closed by its 关闭 (a 「发送给」 sheet over it cancelled first), nothing sent.
    private func forwardClose(_ page: PaneLook, _ why: String) async -> (ok: Bool, why: String) {
        var l = page
        if XiaoLanGroups.sendSheet(l.rows) != nil, let no = XiaoLanGroups.find(l.rows, ["取消"], exact: true, band: 0.2...0.95) {
            _ = await paneTap(no, in: l.rect, wide: 0.05, tall: 0.012)
            l = await groupSettled(l)
        }
        if let x = XiaoLanGroups.find(l.rows, ["关闭", "關閉"], exact: true, band: 0...0.09) {
            _ = await paneTap(x, in: l.rect, wide: 0.03, tall: 0.01)
        }
        DebugLog.write("watch: forward: \(why)")
        return (false, why)
    }

    // MARK: 218 发文件 by fixed steps (198; walked on the iPad 11-28 13:30–13:37, docs/shots-2026-11-28-file. WeChat: ＋ →
    // its panel's page 2 → 文件 → 选择文件's 手机文件 → 选取 → the picker; WeCom: ＋ → page 2 → 文件 (beside 发起收款) →
    // 从本地文件选择 → the picker. The picker opened on 最近项目: 浏览 → 我的 iPad → Echo → orders → the file; WeChat's
    // then 打开 → 「已选中1个文件」 发送, WeCom's sends on the file's click. Page 1 holds 红包 and 转账, page 2 发起收款: only
    // the exact words asked for are ever clicked)

    /// 218: the file at `fileUrl` fetched into Documents/orders (Files: 我的 iPad › Echo › orders) and sent in the chat
    /// `titleList` names; its card seen there. Nil: no file (a picture or a video goes the model's way through 照片).
    func paneSendFileOrder(_ order: ChatToolLink.Command, _ state: inout PaneWatchState) async -> (ok: Bool, why: String)? {
        let app = order.app, f = XiaoLanOrders.Fields(order.raw)
        let url = f.s("fileUrl"), kind = XiaoLanOrders.mediaKind(fileType: f.s("fileType"), url: url)
        guard kind != .none else { return nil }
        // 219 (218 on the iPad, 12-03 09:09: WeCom over the whole screen — two columns — opens the file picker with a
        // side bar, which is not the one these steps know; it was left up over WeCom): not sent there yet, and said
        // before anything is clicked
        if app == .wework, let frame = feed.frame, let px = WatchOCR.Pixels(frame), XiaoLanPanes.windows(px).count == 1,
           XiaoLanPanes.columns(px) != nil {
            return (false, "企业微信全屏时还不能发文件和图片，请把它缩成半屏（和微信并排）再发")
        }
        let name = XiaoLanOrders.fileName(f), stem = XiaoLanGroups.fileStem(name)
        watchStatus = "发文件到 \(order.chat)…"
        let downloads: [OrderDownload]
        do {
            downloads = try await XiaoLanMedia.fetch([url], kind: kind, names: [name],
                                                     expected: f.s("sha256"), temporary: true)
        } catch {
            return (false, "文件没下载下来：\(error.localizedDescription)")
        }
        defer {
            for entry in downloads { entry.finish(in: XiaoLanMedia.folder) }
            if kind == .photos { XiaoLanMedia.lastPhoto = nil }
        }
        let opened = await groupOpen(app, order.chat, exact: true, &state)
        guard var chat = opened.look else { return (false, opened.why) }
        // 198 (Echo 198 11-28 18:11: looked at as the chat opened, 小藍's keyboard on its way up — 「没找到输入栏」 1 s in,
        // the watch's own reply not finding the field either at that moment): the window once it stops, then any keyboard
        // over the input bar put down (WeChat opens a chat with 简体拼音 up: a system one switched to 小藍, which puts
        // itself down), the field looked for once more when not found
        chat = await groupSettled(chat)
        var barSeenAt: Double?  // 212: where on the screen the bar was found a look ago
        for attempt in 0..<3 {
            var keyboard = XiaoLanPanes.keyboardTop(chat.rows) != nil || keyboardBridge.onScreen()
                || CandidatePicker.ourKeyboardShown(rows: chat.rows)
            // 210 (Echo 209 11-30 22:58: 小藍's keyboard left up across the screen's foot — under the window, none of the
            // chat's rows — and 「没找到输入栏」 2.5 s in, while the watch's own check, which looks at the whole screen
            // (paneMediaKeyboardDown), found it 30 s on): the whole screen looked at too
            if !keyboard, let frame = feed.frame { keyboard = await CandidatePicker.keyboardUpOffMain(in: frame) }
            if keyboard {
                if !keyboardBridge.onScreen(), !CandidatePicker.ourKeyboardShown(rows: chat.rows) { _ = await showLanAgentKeyboard() }
                _ = await keyboardBridge.type("", enter: false, within: 2, dismiss: true)
                _ = await smallKeyboard(up: false, within: 1.5)
                chat = await groupSettled(chat)
            }
            // 212 (the screens Echo kept of two sends that failed 「输入栏的＋没点开」 — 211 11-30 07:39, WeChat: 小藍's
            // keyboard on its way up, no keyboard told yet, the window measured only down to it, 0.824, the input bar
            // under that cut off its picture, and a white file card 0.34 down taken for the field: ＋ clicked on my avatar
            // beside the card; 210 11-29 23:41: the keyboard on its way down after WeCom's send, the bar found over it at
            // 0.718 and ＋ clicked there, the bar by then at the bottom): the bar's place is taken when two looks in a row
            // find it at one height (within 0.01 of the screen) in the window's lower part (0.72 or lower of the window in
            // every send measured); else the window is looked at again when still — a keyboard come since is put down
            let barAt = WatchOCR.Pixels(chat.crop).flatMap({ XiaoLanPanes.inputField($0) })
            let at = barAt.map { Double($0.y) * Double(chat.rect.height) }
            if let barAt, let at, Double(barAt.y) >= 0.6, let before = barSeenAt, abs(before - at) <= 0.01 { break }
            if attempt == 2 { break }
            barSeenAt = at
            chat = await groupSettled(chat)
        }
        guard XiaoLanPanes.keyboardTop(chat.rows) == nil else { return (false, "键盘盖住了输入栏，没能收起来") }
        // 202: with the ＋ panel already open (a send before left it), the bar above it, and the panel used as it is — its
        // ＋ clicked would close it, and the panel's white tiles are no field
        let panelTop = XiaoLanGroups.plusPanelTop(chat.rows)
        guard let px = WatchOCR.Pixels(chat.crop),
              let field = panelTop.flatMap({ XiaoLanGroups.barOverPanel(px, top: $0) }) ?? (panelTop == nil ? XiaoLanPanes.inputField(px) : nil) else {
            return (false, "没找到输入栏")
        }
        if panelTop == nil, Double(field.y) < 0.6 {  // 212: still a 「field」 up in the chat: nothing clicked there
            DebugLog.write("watch: group: the input bar's field found \(String(format: "%.2f", Double(field.y))) down the window, no keyboard told; nothing clicked")
            return (false, "没找到输入栏（键盘可能正在弹出），没有点")
        }
        // ＋ at the bar's right end (measured: WeChat 0.925, WeCom 0.935 of the window); its panel must show, else nothing more
        let plusAt = CGPoint(x: app == .wework ? 0.935 : 0.925, y: field.y)
        var shown: PaneLook? = chat
        if panelTop == nil {
            // 210 (Echo 210 11-30 00:41, WeChat: the ＋ clicked with the pointer seen 0.008 off — inside the 0.012 taken — its
            // click by the button's rim, and no panel): a round button 0.02 across, landed within 0.007 of its middle
            let plusX = plusAt.x
            shown = await groupStep(chat, plusAt, "＋ (input bar)", wide: 0.018, tall: 0.007,
                                    again: { l in  // 217: the bar where it is now (in the window's lower part), its ＋ at its right end
                                        guard let px2 = WatchOCR.Pixels(l.crop), let f = XiaoLanPanes.inputField(px2), Double(f.y) >= 0.6 else { return nil }
                                        return CGPoint(x: plusX, y: f.y)
                                    },
                                    until: { XiaoLanGroups.plusPanel($0.rows) })
        } else {
            DebugLog.write("watch: \(app.rawValue): \(order.chat): the ＋ panel already open; used as it is")
        }
        guard var panel = shown else {
            return (false, "输入栏的＋没点开")
        }
        if kind == .photos {  // a picture or a video: 照片, page 1
            let r = await sendNewestPhoto(panel, app, original: f.s("fileType").lowercased() == "original")
            if r.ok { DebugLog.write("watch: \(app.rawValue): \(order.chat): 「\(name)」 sent from the album (its newest)") }
            return r
        }
        if XiaoLanGroups.find(panel.rows, ["文件"], exact: true, band: 0.5...0.97) == nil,
           XiaoLanGroups.find(panel.rows, ["照片", "拍摄"], exact: true, band: 0.5...0.97) != nil {
            // 202 (Echo 201 11-28 21:03 and 21:15: the panel dragged sideways in one quick stroke never turned, and WeChat's
            // window came out narrower both times, the pointer left on 红包): no drag — its page dot clicked
            // 203: its dot clicked turned nothing (WeChat) and sits by the window's foot (WeCom): the panel's drag, seen
            // 219 (218 on the iPad, 12-03 09:19 and 09:50, WeChat, 2 of the soak's 12 file sends: the panel dragged as every
            // other time — press 55 and 151 ms, the stroke 0.3 s, release — and its first page sprang back; 「the ＋ panel
            // dragged to its next page」 was written all the same, 文件 not found on it, the send failed; the frames kept
            // show 照片 拍摄 … 红包 礼物 转账 收藏 and the first dot lit): its first page still showing after the drag,
            // the drag is made once more (another start and length, as each is); a press that took too long to go
            // (Pointer.pressTooSlow) is waited out and counts as one
            var turns = 0
            while turns < 2 {
                turns += 1
                let turned = await paneTurnPanel(panel, next: true)
                guard let t = turned.look else {
                    if turns < 2, turned.why.contains("按住送得太慢") {
                        try? await Task.sleep(nanoseconds: 1_000_000_000)
                        continue
                    }
                    return (false, turned.why)
                }
                panel = t
                if !XiaoLanGroups.panelOnFirstPage(panel.rows) { break }
                if turns < 2 { DebugLog.write("watch: \(app.rawValue): \(order.chat): the ＋ panel's first page still shows after the drag (it sprang back); dragged once more") }
            }
        }
        guard var fileItem = XiaoLanGroups.find(panel.rows, ["文件"], exact: true, band: 0.5...0.97) else { return (false, "＋面板里没找到「文件」") }
        // 217 (Echo 216, 12-02 15:12, WeCom: the panel's next page still sliding in when it was read — 文件 found 0.87
        // across, at rest 0.69 — the click, and the one more on the same spot, fell between 应用 and 位置, and the file was
        // not sent): the tile's place is taken when two looks in a row find it at one place; gone from the panel on
        // the second look, nothing is clicked
        for _ in 0..<3 {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let again = await paneLooks(after: now(), side: panel.side).first(where: { $0.side == panel.side }) else { break }
            guard let f2 = XiaoLanGroups.find(again.rows, ["文件"], exact: true, band: 0.5...0.97) else { return (false, "＋面板里没找到「文件」") }
            let still = abs(Double(f2.x - fileItem.x)) <= 0.01 && abs(Double(f2.y - fileItem.y)) <= 0.01
            if !still {
                DebugLog.write("watch: group: 文件's tile was still moving (\(String(format: "%.3f", Double(fileItem.x))) → \(String(format: "%.3f", Double(f2.x))) across); looked at again")
            }
            (panel, fileItem) = (again, f2)
            if still { break }
        }
        // 217: and should its click be made once more (N92), the tile is found again first
        let fileAgain: (PaneLook) -> CGPoint? = { l in
            XiaoLanGroups.find(l.rows, ["文件"], exact: true, band: 0.5...0.97).map { XiaoLanGroups.panelTile($0) }
        }
        var picker: PaneLook
        if app == .wework {
            guard let sheet = await groupStep(panel, XiaoLanGroups.panelTile(fileItem), "文件", wide: 0.035, tall: 0.012, again: fileAgain, until: { XiaoLanGroups.find($0.rows, ["从本地文件选择"]) != nil }),
                  let local = XiaoLanGroups.find(sheet.rows, ["从本地文件选择"]),
                  let p = await groupStep(sheet, local, "从本地文件选择", wide: 0.2, tall: 0.012, until: { XiaoLanGroups.filePicker($0.rows) })
            else { await closePicker(panel); return (false, "企业微信的「文件 › 从本地文件选择」没打开") }  // 219: a picker it opened, not taken for one, closed
            picker = p
        } else {
            guard let page = await groupStep(panel, XiaoLanGroups.panelTile(fileItem), "文件", wide: 0.035, tall: 0.012, again: fileAgain, until: { XiaoLanGroups.find($0.rows, ["手机文件"], exact: true) != nil }),
                  let tab = XiaoLanGroups.find(page.rows, ["手机文件"], exact: true),
                  let tabbed = await groupStep(page, tab, "手机文件", wide: 0.05, tall: 0.01, until: { XiaoLanGroups.find($0.rows, ["选取"], exact: true, band: 0.2...0.9) != nil }),
                  let choose = XiaoLanGroups.find(tabbed.rows, ["选取"], exact: true, band: 0.2...0.9),
                  let p = await groupStep(tabbed, choose, "选取", wide: 0.08, tall: 0.012, until: { XiaoLanGroups.filePicker($0.rows) })
            else { await closePicker(panel); return (false, "微信的「文件 › 手机文件 › 选取」没打开") }  // 219
            picker = p
        }
        // the picker, wherever it opened (it may keep its last place): down to orders, then the file
        // 205 (Echo 204 11-29 14:25 and the picker walked by hand 15:30–15:37. WeCom's — iPadOS's Files, one file to
        // choose: a click on a folder's name did nothing and left the pointer over the name, which was then not read —
        // Echo → 浏览 → 我的 iPad → Echo… round and round, the picker left up over WeCom; one click on a folder's icon
        // opens it, and one click on a file's icon SENDS it at once: two clicks back to back opened Echo's folder and
        // sent the file under them, twice. WeChat's — several to choose, 打开 at its top — takes a click on the name):
        // WeCom's items by their icons, WeChat's by their names (their icons when a name's click changes nothing);
        // never two clicks without a look between; no step more than twice; the picker closed when the file is not found
        var chosen: PaneLook?
        var visits: [String: Int] = [:]
        for _ in 0..<8 {
            // The folder title can appear several frames before Files renders its PDF grid.
            // Do not jump back to Browse while the expected folder is loading.
            if XiaoLanGroups.pickerTitle(picker.rows).lowercased() == "orders",
               XiaoLanGroups.pickerFile(picker.rows, stem) == nil {
                for _ in 0..<4 {
                    try? await Task.sleep(nanoseconds: 550_000_000)
                    guard let fresh = await paneLooks(after: now(), side: picker.side).first(where: { $0.side == picker.side }),
                          XiaoLanGroups.pickerTitle(fresh.rows).lowercased() == "orders" else { break }
                    picker = fresh
                    if XiaoLanGroups.pickerFile(fresh.rows, stem) != nil { break }
                }
            }
            if let file = XiaoLanGroups.pickerFile(picker.rows, stem) {
                chosen = await groupStep(picker, app == .wework ? XiaoLanGroups.pickerIcon(file) : file, "the file \(name)", wide: 0.04, tall: 0.012, until: { l in
                    !XiaoLanGroups.filePicker(l.rows) || XiaoLanGroups.find(l.rows, ["打开", "打開"], exact: true, band: 0...0.09) != nil
                })
                break
            }
            guard let next = XiaoLanGroups.pickerNext(picker.rows) else { break }
            visits[next.what, default: 0] += 1
            guard visits[next.what, default: 0] <= 2 else {
                DebugLog.write("watch: group: picker: \(next.what) a third time; going round, stopped")
                break
            }
            let before = XiaoLanGroups.pickerTitle(picker.rows)
            let folder = next.what == "Echo" || next.what == "orders"  // a grid item: its icon over its name
            let first = folder && app == .wework ? XiaoLanGroups.pickerIcon(next.at) : next.at
            guard let l = await groupStep(picker, first, "picker: \(next.what)", wide: 0.04, tall: 0.012, until: { _ in true }) else { break }
            picker = await groupSettled(l)
            if folder, app != .wework, XiaoLanGroups.pickerTitle(picker.rows) == before,
               let opened = await groupStep(picker, XiaoLanGroups.pickerIcon(next.at), "picker: \(next.what) (its icon)", wide: 0.04, tall: 0.012,
                                            until: { XiaoLanGroups.pickerTitle($0.rows) != before }) {
                picker = await groupSettled(opened)
            }
        }
        guard var sent = chosen else {
            await closePicker(picker)
            return (false, "文件选择器里没找到「\(name)」（我的 iPad › Echo › orders），选择器已关")
        }
        if let open = XiaoLanGroups.find(sent.rows, ["打开", "打開"], exact: true, band: 0...0.09) {  // WeChat's picker
            guard let s = await groupStep(sent, open, "打开", wide: 0.03, tall: 0.01, until: { XiaoLanGroups.find($0.rows, ["已选中"]) != nil }) else {
                return (false, "点了「打开」，没回到微信")
            }
            sent = s
        }
        if XiaoLanGroups.find(sent.rows, ["已选中"]) != nil, let go = XiaoLanGroups.find(sent.rows, ["发送"], exact: true, band: 0.1...0.9) {
            guard let s = await groupStep(sent, go, "发送 (file)", wide: 0.03, tall: 0.01, until: { XiaoLanGroups.find($0.rows, ["已选中"]) == nil }) else {
                return (false, OrderOutcome.unknownMark + "点了「发送」，文件还在「已选中」里")
            }
            sent = s
        }
        var card = await paneLook(sent.side, after: now(), tries: 6) { XiaoLanGroups.findFile($0.rows, stem, band: 0.1...0.95) != nil }
        // 205 (Echo 205 11-29 17:39, WeCom: the file went out at the icon's click, its card in the chat a moment later,
        // but the six looks were taken as the picker slid away and read no card — 「结果不明」): not seen, the window
        // looked at again once it has stopped
        if card.map({ XiaoLanGroups.findFile($0.rows, stem, band: 0.1...0.95) == nil }) ?? true {
            await feed.settled(quiet: 0.6, least: 1.0, most: 3.0)
            card = await paneLook(sent.side, after: now(), tries: 4) { XiaoLanGroups.findFile($0.rows, stem, band: 0.1...0.95) != nil }
        }
        // 207 (Echo 207 11-29 18:34, WeCom: the file sent, its card in view, and ten looks at its side read no
        // card — the second time in three runs): every window looked at, and what was read said when none shows it
        if card.map({ XiaoLanGroups.findFile($0.rows, stem, band: 0.1...0.95) == nil }) ?? true {
            let all = await paneLooks(after: now())
            if let other = all.first(where: { XiaoLanGroups.findFile($0.rows, stem, band: 0.1...0.95) != nil }) {
                DebugLog.write("watch: \(app.rawValue): 「\(name)」 found on side \(other.side), not \(sent.side)")
                card = other
            } else {
                for l in all {
                    let low = l.rows.joined().filter { Double($0.box.midY) > 0.4 }.map(\.text).joined(separator: " | ")
                    DebugLog.write("watch: \(app.rawValue): no 「\(stem)」 on side \(l.side) \(l.rect): \(low.prefix(240))")
                }
            }
        }
        guard let card, XiaoLanGroups.findFile(card.rows, stem, band: 0.1...0.95) != nil else {
            return (false, OrderOutcome.unknownMark + "选了文件，但聊天里没看到「\(name)」")
        }
        DebugLog.write("watch: \(app.rawValue): \(order.chat): 「\(name)」 sent")
        return (true, "")
    }

    /// 198 (218, a picture or a video; WeChat walked 11-28 14:57–14:59 — ＋ → 照片 → its album 「最近项目」 (✕ at its
    /// left; 预览 原图 发送 at its foot), the newest first at the top left, its ring at the cell's top right → 「发送(1)」;
    /// WeCom's taken to be alike, not yet walked): the newest — just saved, dated now — chosen by its ring and sent only
    /// when the foot says one is chosen; else the album closed and nothing sent (the owner's own photos are never sent).
    private func sendNewestPhoto(_ panel: PaneLook, _ app: XiaoLanOrders.App, original: Bool) async -> (ok: Bool, why: String) {
        var p = panel
        if XiaoLanGroups.find(p.rows, ["照片"], exact: true, band: 0.5...0.97) == nil,
           XiaoLanGroups.find(p.rows, ["文件", "个人名片"], exact: true, band: 0.5...0.97) != nil {
            // 203: back to page 1 by the panel's drag the other way (paneTurnPanel)
            let turned = await paneTurnPanel(p, next: false)
            guard let t = turned.look else { return (false, turned.why) }
            p = t
        }
        guard let photos = XiaoLanGroups.find(p.rows, ["照片"], exact: true, band: 0.5...0.97) else { return (false, "＋面板里没找到「照片」") }
        var opened = await groupStep(p, XiaoLanGroups.panelTile(photos), "照片", wide: 0.035, tall: 0.012, until: { XiaoLanGroups.photoAlbum($0.rows) })
        if opened == nil, await paneAllowPhotos() {  // 203: iOS asked for the photos first
            opened = await paneLook(p.side, after: now(), tries: 6, until: { XiaoLanGroups.photoAlbum($0.rows) })
        }
        // 220 (219 on the iPad, 12-03 15:14: 照片 clicked, the album slow — 「照片: the window did not show what should
        // follow」 7 s on, and its 「最近项目」 on the window a second later; the send failed with the album left open): the
        // album looked for a while longer before it is given up
        if opened == nil {
            opened = await paneLook(p.side, after: now(), tries: 8, until: { XiaoLanGroups.photoAlbum($0.rows) })
            if opened.map({ XiaoLanGroups.photoAlbum($0.rows) }) == true {
                DebugLog.write("watch: \(app.rawValue): album: open after all, slow to come")
            }
        }
        guard let album = opened, XiaoLanGroups.photoAlbum(album.rows) else { return (false, "＋面板的「照片」没打开相册") }
        // 204 (Echo 203 11-29 12:50: WeCom's album shows the newest LAST, WeChat's first; WeCom's first cell — a photo of the
        // owner's — was chosen, and only 「发送 · 1」 unread kept it from being sent): the cell is the one whose look is
        // the picture just saved — WeChat's first such, WeCom's last — never a place taken on trust; none, nothing chosen
        guard let saved = XiaoLanMedia.lastPhoto, let want = await XiaoLanMedia.photoLook(saved.url, video: saved.video),
              let px = WatchOCR.Pixels(album.crop) else {
            await closeAlbum(album)
            return (false, "刚存进相册的那张没能拿来比对，没有发送")
        }
        // 213: the cells where the album's rows are on its picture (its last row, the newest photos, was never looked at;
        // XiaoLanMediaFind.albumRows); an empty cell after the last photo is none
        let cells = XiaoLanMediaFind.albumCells(px, header: XiaoLanGroups.albumHeaderY(album.rows))
        let looks = cells.map { XiaoLanMediaFind.squareLook(px, in: $0) }
        let gaps = looks.map { XiaoLanMediaFind.lookGap($0, want, video: saved.video) }
        let near = cells.indices.filter { gaps[$0] <= XiaoLanMediaFind.lookSame && !XiaoLanMediaFind.emptyCell(looks[$0]) }
        DebugLog.write("watch: \(app.rawValue): album: \(cells.count) cell(s), gaps " + gaps.map { String(format: "%.0f", $0) }.joined(separator: " ")
                       + "; like the saved one: \(near.map { String($0) }.joined(separator: ","))")
        // 205 (Echo 205 11-29 17:37, WeChat: cells 0–4 the owner's photos, 5–15 copies of the test picture — WeChat's album
        // too shows the newest LAST, as WeCom's; 「its first like it」 took cell 5, the oldest copy; the owner: 「個微那邊不應
        // 該也是選擇最新的圖片嗎」): the newest is the album's last photo, in both apps — taken only when it is the one just
        // saved; a photo of anyone's after it, or none like it, and nothing is sent
        // 206 (Echo 206 11-29 18:08: the cells under the album's last row — its foot bar, 预览 原图 发送 — read as photos,
        // the 「last photo」 was the bar, and nothing was sent; the owner: 「爲啥沒有發圖啊」): the newest copy of the one just
        // saved is the last cell like it (the album shows the newest last in both apps); only a cell like it is chosen
        guard let pick = near.last else {
            await closeAlbum(album)
            return (false, "相册里没找到刚存的那张（缩图都对不上），没有发送")
        }
        // 208 (Echo 208 11-29 20:43, WeCom: the ring aimed at, the pointer seen 0.005 under it, the click 0.009 lower still
        // — on the photo, which opened whole; XiaoLanPanes.textLift): the ring aimed at as a line of text is, over its
        // middle; should the photo open all the same, its own 发送 (the owner's way), once it shows the photo just saved
        let ring = XiaoLanPanes.onText(XiaoLanMediaFind.cellRing(cells[pick]), in: album.rect)
        let picked: (PaneLook) -> Bool = { XiaoLanGroups.photoSend($0.rows) != nil || XiaoLanGroups.photoPreviewSend($0.rows) != nil }
        var chosenLook = await groupStep(album, ring, "the saved photo's ring (cell \(pick))", wide: 0.015, tall: 0.008, until: picked)
        // 220 (219 on the iPad, 12-03 15:15: the ring clicked, seen on it, and 「发送·1」 not read 6 s on — the send failed;
        // the next order's same click took): looked at once more — chosen after all, it goes on; the album as it was, its
        // ring clicked once more (never a second click on a ring that took: that would let the photo go again)
        if chosenLook == nil, let fresh = await paneLooks(side: album.side).first(where: { $0.side == album.side }) {
            if picked(fresh) {
                chosenLook = fresh
            } else if XiaoLanGroups.photoAlbum(fresh.rows) {
                DebugLog.write("watch: \(app.rawValue): album: the ring's click did not take; clicked once more")
                chosenLook = await groupStep(fresh, ring, "the saved photo's ring once more (cell \(pick))", wide: 0.015, tall: 0.008, until: picked)
            }
        }
        guard var chosen = chosenLook else {
            await closeAlbum(album)
            return (false, "相册里没选上刚存的那张（没看到「发送·1」），没有发送")
        }
        if original {
            guard let at = XiaoLanGroups.originalLabel(chosen.rows) else {
                await closeAlbum(album)
                return (false, "未找到原图开关，未发送压缩图")
            }
            // 261: the label's place from before the click stands while the album's foot is still there (originalOn)
            func checked(_ page: PaneLook) -> Bool {
                guard let pixel = WatchOCR.Pixels(page.crop) else { return false }
                return XiaoLanGroups.originalOn(page.rows, pixel, known: picked(page) ? at : nil)
            }
            if !checked(chosen) {
                guard let page = await groupStep(chosen, at, "原图", wide: 0.012, tall: 0.008, until: checked),
                      checked(page), picked(page) else {
                    await closeAlbum(album)
                    return (false, "原图选中状态未确认，未发送压缩图")
                }
                chosen = page
            }
        }
        if XiaoLanGroups.photoSend(chosen.rows) == nil, let previewSend = XiaoLanGroups.photoPreviewSend(chosen.rows) {
            let gap = WatchOCR.Pixels(chosen.crop).flatMap { XiaoLanMediaFind.previewLook($0) }
                .map { XiaoLanMediaFind.lookGap($0, want, video: saved.video) } ?? .infinity
            DebugLog.write("watch: \(app.rawValue): album: the photo opened whole (its ring missed); its look \(String(format: "%.0f", gap)) from the one saved")
            guard gap <= XiaoLanMediaFind.lookSame else {
                _ = await paneBackClick(chosen, "photo")
                await closeAlbum(album)
                return (false, "相册里点开的不是刚存的那张，没有发送")
            }
            guard await groupStep(chosen, previewSend, "发送 (the photo opened)", wide: 0.03, tall: 0.01, until: {
                !XiaoLanGroups.photoAlbum($0.rows) && XiaoLanGroups.photoPreviewSend($0.rows) == nil
            }) != nil else {
                return (false, OrderOutcome.unknownMark + "点了打开的照片上的「发送」，照片页没有关")
            }
            return (true, "")
        }
        guard let send = XiaoLanGroups.photoSend(chosen.rows) else {
            await closeAlbum(album)
            return (false, "相册里没选上刚存的那张（没看到「发送·1」），没有发送")
        }
        guard await groupStep(chosen, send, "发送(1)", wide: 0.03, tall: 0.01, until: { !XiaoLanGroups.photoAlbum($0.rows) }) != nil else {
            return (false, OrderOutcome.unknownMark + "点了「发送(1)」，相册没有关")
        }
        return (true, "")
    }

    /// 204: the file picker closed by its 取消 or ✕ (its top), on the pointer seen there; nothing when it is not up.
    private func closePicker(_ l: PaneLook) async {
        // 219 (218 on the iPad, 12-03 09:09: WeCom full screen, its picker the one with a side bar — 最近项目, 位置, 我的 iPad,
        // no tabs at its foot — not taken for a picker and left up over WeCom after the send failed): either picker
        guard let shown = await paneLooks(side: l.side).first(where: { $0.side == l.side }), XiaoLanGroups.pickerUp(shown.rows),
              let x = XiaoLanGroups.find(shown.rows, ["取消", "✕", "X", "×", "x"], exact: true, band: 0...0.09) else { return }
        DebugLog.write("watch: group: the file picker closed (nothing chosen)")
        _ = await paneSeenTap(XiaoLanPanes.onScreen(x, in: shown.rect), half: (0.012, 0.01))
    }

    /// 204 (Echo 203 11-29 12:50: the album left open after a failed choice, one photo chosen in it): closed by its ✕
    /// (WeCom's measured at 0.077 of the window, by its title), on the pointer seen there; said when it stays.
    private func closeAlbum(_ album: PaneLook) async {
        guard let l = await paneLooks(side: album.side).first(where: { $0.side == album.side }), XiaoLanGroups.photoAlbum(l.rows) else { return }
        // 206 (Echo 206 11-29 18:08: the ✕ aimed at alone, the pointer ended on the screen's left edge, unseen, and nothing
        // was clicked): the ✕ sits where a page's back arrow does; clicked as a back is — straight on, else the stop
        // below it and the short hop (paneBackClick)
        _ = await paneBackClick(l, "album")
        if let after = await paneLooks(after: now(), side: album.side).first(where: { $0.side == album.side }), XiaoLanGroups.photoAlbum(after.rows) {
            DebugLog.write("watch: the album is still open after its ✕; left for the watch (nothing sent)")
        }
    }

    // MARK: 跟圈 260 and 爬楼 515 by fixed steps (user 11-28: 「讀完所有朋友圈的内容…要會看日期」「今天群裏發的…過去兩小時…
    // 要記住每次爬樓和跟圈都看到哪裏了，下次再讓看好知道到哪裏結束」)

    /// N94: the window again once it has stopped moving (a page sliding in reads half old, half new).
    private func groupSettled(_ l: PaneLook) async -> PaneLook {
        await feed.settled(quiet: 0.4, least: 0.3, most: 2.0)
        return await paneLooks(side: l.side).first(where: { $0.side == l.side }) ?? l
    }

    private func groupSignature(_ l: PaneLook) -> [UInt8] { WatchOCR.Pixels(l.crop).map(XiaoLanMediaFind.signature) ?? [] }

    /// A slow drag in a window (window fractions), its pointer's curve as every move's.
    private func groupDrag(_ l: PaneLook, from a: CGPoint, to b: CGPoint) async {
        let ends = XiaoLanPanes.dragEnds(a, b)  // 205: from another spot each time
        let s = XiaoLanPanes.onScreen(ends.a, in: l.rect), e = XiaoLanPanes.onScreen(ends.b, in: l.rect)
        try? await pointer.swipe(Double(s.x), Double(s.y), Double(e.x), Double(e.y), hold: true)
    }

    /// 260: a friend's 朋友圈 read post by post (each opened: a picture's viewer, kept and counted; any other post's own
    /// page, its words in full), newest first, down to `days` back, else to where the last read began, else `screens`.
    func paneFollowOrder(_ order: ChatToolLink.Command, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        let f = XiaoLanOrders.Fields(order.raw)
        let friend = XiaoLanOrders.followFriend(f)
        guard !friend.isEmpty else { return (false, "缺少好友名字（friendName）") }
        let m = XiaoLanOrders.job(type: 260, app: .wechat, f: f, chat: friend)?.moments
        let backend = m.map { !$0.runId.isEmpty && $0.resultURL != nil } ?? false
        let p = f.meta.params
        let days = Int(p.s("days")) ?? Int(f.s("days"))
        let screens = max(1, min(Int(p.s("maxScreens")) ?? Int(f.s("maxScreens")) ?? (days == nil ? 6 : 30), 40))
        watchStatus = "看「\(friend)」的朋友圈…"
        let r = await followRead(friend, days: days, screens: screens, upload: backend ? m : nil, &state)
        _ = await groupList(.wechat, &state)
        if backend, let m {
            _ = await XiaoLanMedia.postMoments(m, ok: r.entries != nil, entries: r.entries, reason: r.why, host: chatTool.host)
        } else if let e = r.entries {
            chatTool.deliver(["type": 260, "friend": friend, "entries": e, "stoppedAt": r.why], for: order)
        }
        return (r.entries != nil, r.entries == nil ? r.why : "")
    }

    private func followRead(_ friend: String, days: Int?, screens: Int, upload m: XiaoLanOrders.Moments?,
                            _ state: inout PaneWatchState) async -> (entries: [[String: Any]]?, why: String) {
        let opened = await groupOpen(.wechat, friend, exact: false, &state)
        guard let chat = opened.look else { return (nil, opened.why) }
        guard var details = await groupStep(chat, XiaoLanPanes.fitted(XiaoLanGroups.more(.wechat), to: chat.rect), "聊天详情 (•••)", wide: 0.02, tall: 0.008,
                                            until: { XiaoLanGroups.find($0.rows, ["聊天详情", "聊天詳情"], band: 0...0.09) != nil }) else {
            return (nil, "「\(friend)」的聊天详情没有打开")
        }
        // 202 (Echo 201 11-28 21:53 and 22:05: 「聊天详情里找不到「主人」的头像」 twice, the page showing it under its avatar,
        // read whole on the screen at 0.160): the name once more when the page has stopped (its members come after its
        // title), a mark more or less read still the name; not found, what was read there is written down
        var name = XiaoLanGroups.memberName(details.rows, friend)
        if name == nil {
            details = await groupSettled(details)
            name = XiaoLanGroups.memberName(details.rows, friend)
        }
        guard let name else {
            let read = details.rows.joined().filter { (0.08...0.32).contains(Double($0.box.midY)) }
                .map { String(format: "%@@%.3f", $0.text, Double($0.box.midY)) }
            DebugLog.write("watch: follow: 「\(friend)」 not on 聊天详情; read there: \(read.joined(separator: " | "))")
            return (nil, "聊天详情里找不到「\(friend)」的头像")
        }
        guard let profile = await groupStep(details, CGPoint(x: name.box.midX, y: name.box.midY - 0.048), "「\(friend)」's profile",
                                            wide: 0.04, tall: 0.015, until: { l in
            XiaoLanGroups.find(l.rows, ["朋友圈"]) != nil && XiaoLanGroups.find(l.rows, ["发消息", "發消息", "音视频通话", "音視頻通話"]) != nil
        }), let row = XiaoLanGroups.find(profile.rows, ["朋友圈"]) else { return (nil, "「\(friend)」的资料页没有打开（或没有朋友圈入口）") }
        guard var album = await groupStep(profile, CGPoint(x: 0.25, y: row.y), "朋友圈", wide: 0.2, until: { l in
            !XiaoLanGroups.posts(l.rows, WatchOCR.Pixels(l.crop)).isEmpty
                || XiaoLanGroups.find(l.rows, ["仅展示", "僅展示", "暂无", "未开启朋友圈", "没有更多"]) != nil
        }) else { return (nil, "「\(friend)」的朋友圈没有打开") }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let since = days.flatMap { cal.date(byAdding: .day, value: -$0, to: cal.startOfDay(for: Date())) }
        let mark = PaneMarks.follow(friend)
        var entries: [[String: Any]] = [], seen = Set<String>(), year: Int?, why = "", shots = 0, newest: [String] = []
        screensLoop: for screen in 0..<screens {
            album = await groupSettled(album)
            if let y = XiaoLanGroups.yearHeader(album.rows).first { year = y.year }
            var posts = XiaoLanGroups.posts(album.rows, WatchOCR.Pixels(album.crop))
            let last = screen == screens - 1
            if !last, posts.count > 1 { posts.removeLast() }  // the bottom one may be cut: read whole on the next screen
            for p in posts {
                let rough = p.date + "\u{1}" + p.text
                guard seen.insert(rough).inserted else { continue }
                let day = XiaoLanGroups.postDay(p.date, year: year)
                if let since, let day, day < since { why = "读到\(days ?? 0)天前为止"; break screensLoop }
                // the post opened: a picture's viewer, or its own page
                let tapAt = p.picture.map { CGPoint(x: $0.midX, y: $0.midY) } ?? CGPoint(x: 0.5, y: p.top + 0.03)
                guard let open = await groupStep(album, tapAt, "post 「\(p.date)」 opened", wide: 0.06, tall: 0.02, until: { l in
                    XiaoLanGroups.viewerTitle(l.rows) != nil || XiaoLanGroups.postDetail(l.rows, friend: friend) != nil
                }) else {
                    // neither a picture's viewer nor a post's page (a video playing, a link's page): back, kept as seen
                    if let here = await paneLooks(side: album.side).first(where: { $0.side == album.side }),
                       XiaoLanGroups.posts(here.rows, nil).isEmpty { _ = await followBack(here) }
                    entries.append(["fp": XiaoLanOrders.fingerprint(friend + "\n" + p.date + "\n" + p.text), "text": p.text,
                                    "summary": p.picture == nil ? "打不开（\(p.date)）" : "视频或打不开的图片（\(p.date)）",
                                    "time": p.date, "locateText": p.text.isEmpty ? p.date : p.text, "isVideo": p.picture != nil,
                                    "isLink": false, "imageCount": 0, "imageUrls": [String]()])
                    guard let back = await paneLook(album.side, after: now(), tries: 5, until: { !XiaoLanGroups.posts($0.rows, nil).isEmpty }),
                          !XiaoLanGroups.posts(back.rows, nil).isEmpty else { why = "没回到朋友圈，停下"; break screensLoop }  // 211
                    album = back
                    continue
                }
                var text = p.text, time = p.date, count = 0, urls: [String] = []
                if let title = XiaoLanGroups.viewerTitle(open.rows) {
                    time = title
                    let caption = XiaoLanGroups.viewerCaption(open.rows)
                    if !caption.isEmpty { text = caption }
                    let pics = await followPictures(open, title: title, upload: shots < 9 ? m : nil)
                    (count, urls) = (pics.count, pics.urls)
                    shots += 1
                } else if let d = XiaoLanGroups.postDetail(open.rows, friend: friend) {
                    (text, time) = (d.text.isEmpty ? text : d.text, d.time)
                    _ = await followBack(open)  // 211
                }
                let key = XiaoLanOrders.fingerprint(friend + "\n" + time + "\n" + text)
                if newest.count < 3 { newest.append(key) }
                if mark.contains(key), days == nil {
                    why = "读到上次读过的地方为止"
                    if let back = await paneLook(album.side, after: now(), tries: 5, until: { !XiaoLanGroups.posts($0.rows, nil).isEmpty }) { album = back }
                    break screensLoop
                }
                let isLink = XiaoLanMediaFind.url(in: text) != nil
                var e: [String: Any] = ["fp": key, "text": text, "summary": text.isEmpty ? "图片（\(time)）" : "", "time": time,
                                        "locateText": text.isEmpty ? time : text, "isVideo": false, "isLink": isLink,
                                        "imageCount": count, "imageUrls": urls]
                if count > 0 { e["imagesComplete"] = urls.count == count }
                entries.append(e)
                // 211: not back on the album, no post of it is clicked for on whatever shows (a viewer's own click)
                guard let back = await paneLook(album.side, after: now(), tries: 5, until: { !XiaoLanGroups.posts($0.rows, nil).isEmpty }),
                      !XiaoLanGroups.posts(back.rows, nil).isEmpty else { why = "没回到朋友圈，停下"; break screensLoop }
                album = back
                await groupPause()
            }
            guard !last else { why = why.isEmpty ? "读了\(screens)屏" : why; break }
            let before = groupSignature(album)
            await groupDrag(album, from: CGPoint(x: 0.6, y: 0.8), to: CGPoint(x: 0.6, y: 0.4))
            guard let next = await paneLooks(after: now(), side: album.side).first(where: { $0.side == album.side }) else { break }
            if XiaoLanMediaFind.sameSignature(before, groupSignature(next)) { why = "读到最早一条"; break }
            album = next
        }
        if !newest.isEmpty { PaneMarks.setFollow(friend, newest) }
        // 202 (user 11-28: 「你要能記住你爬的東西」): each post kept on the iPad too, once
        ReadStore.add(entries.compactMap { e -> ReadItem? in
            guard let fp = e["fp"] as? String else { return nil }
            let words = e["text"] as? String ?? "", said = words.isEmpty ? (e["summary"] as? String ?? "") : words
            return ReadItem(kind: "跟圈", app: "wechat", place: friend, key: fp, readAt: Date().timeIntervalSince1970,
                            time: e["time"] as? String ?? "", sender: friend, text: said)
        })
        DebugLog.write("watch: 跟圈: \(entries.count) post(s) of \(friend); \(why)")
        return (entries, why)
    }

    /// A picture post's viewer: each picture kept as the window shows it (uploaded when the run wants them), the next one
    /// by a swipe, until the title (the post's time) changes or nothing moves; then back to the album. A video's player
    /// has no such title: zero pictures.
    private func followPictures(_ viewer: PaneLook, title: String, upload m: XiaoLanOrders.Moments?) async -> (count: Int, urls: [String]) {
        var look = viewer, count = 0, urls: [String] = []
        for k in 0..<9 {
            if k > 0 {
                let before = groupSignature(look)
                await groupDrag(look, from: CGPoint(x: 0.85, y: 0.5), to: CGPoint(x: 0.15, y: 0.5))
                guard let n = await paneLook(look.side, after: now(), tries: 4, until: { XiaoLanGroups.viewerTitle($0.rows) != nil }),
                      XiaoLanGroups.viewerTitle(n.rows) == title, !XiaoLanMediaFind.sameSignature(before, groupSignature(n)) else { break }
                look = n
            }
            count += 1
            guard let m else { continue }
            try? await Task.sleep(nanoseconds: 1_200_000_000)  // the picture settles
            guard let fresh = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) else { continue }
            let crop = fresh.crop
            if let jpeg = await Task.detached(operation: { XiaoLanMedia.trimmed(crop) }).value,
               let url = await XiaoLanMedia.upload(jpeg, moments: m, host: chatTool.host) { urls.append(url) }
        }
        _ = await followBack(look)  // 211
        return (count, urls)
    }

    /// 211 (Echo 210 11-30 01:40, the night's test: a picture post's viewer, its bars hidden after the swipes — WeChat hides
    /// them — and its back clicked: the click only showed the bars, the viewer stayed; the next screen's drag and the
    /// order's five backs all went to the viewer, each showing or hiding its bars; the watch's own backs later left WeChat
    /// on 聊天详情): back from a post to the album — clicked again while no post shows (a viewer's hidden bars take one
    /// click to show), three at most; nil: not back.
    private func followBack(_ from: PaneLook) async -> PaneLook? {
        var here = from
        for k in 0..<3 {
            _ = await paneBackClick(here, "wechat")
            if let back = await paneLook(here.side, after: now(), tries: 5, until: { !XiaoLanGroups.posts($0.rows, nil).isEmpty }),
               !XiaoLanGroups.posts(back.rows, nil).isEmpty { return back }
            guard k < 2, let l = await paneLooks(after: now(), side: here.side).first(where: { $0.side == here.side }) else { break }
            DebugLog.write("watch: follow: not back on the album after a back (\(XiaoLanPanes.titleLine(l.rows))); once more")
            here = l
        }
        DebugLog.write("watch: follow: not back on the album after three backs")
        return nil
    }

    /// 515 爬楼: a chat read up screen by screen, each line with the time of the time line over it, down to `minutes` back
    /// or today's start, else to where the last read began, or the words asked for, or `screens`.
    func paneClimbOrder(_ order: ChatToolLink.Command, _ state: inout PaneWatchState) async -> (ok: Bool, why: String) {
        let f = XiaoLanOrders.Fields(order.raw), app = order.app
        guard let chat = f.list("titleList").first else { return (false, "缺少会话名称（titleList）") }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let until = f.s("untilText")
        var since: Date?
        if let minutes = Int(f.s("minutes")), minutes > 0 { since = Date().addingTimeInterval(-Double(minutes) * 60) }
        if f.bool("today") == true || f.s("today") == "true" { since = cal.startOfDay(for: Date()) }
        let screens = max(1, min(Int(f.s("maxScreens")) ?? (since == nil ? 10 : 40), 60))
        watchStatus = "爬楼 \(chat)…"
        let opened = await groupOpen(app, chat, exact: false, &state)
        guard var look = opened.look else { return (false, opened.why) }
        if keyboardBridge.onScreen() { _ = await keyboardBridge.type("", enter: false, within: 1.5, dismiss: true) }
        let mark = PaneMarks.climb(app, chat)
        var pages: [[WatchReport.Line]] = [], times: [String: String] = [:], why = "", newest: [String] = []
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyy-MM-dd HH:mm"
        climb: for i in 0..<screens {
            look = await groupSettled(look)
            guard let t = XiaoLanGroups.titleName(look.view),
                  (WatchChatOpen.sameChat(t, listName: chat) || (chat.count >= 2 && t.lowercased().contains(chat.lowercased()))),
                  case .chat(let title) = look.view else {
                why = "离开了「\(chat)」（打开了别的页面），停下"
                break
            }
            let labels = look.rows.joined().compactMap { p -> (Date, Double)? in
                guard (0.3...0.7).contains(Double(p.box.midX)), let d = XiaoLanGroups.chatTime(p.text) else { return nil }
                return (d, Double(p.box.midY))
            }.sorted { $0.1 < $1.1 }
            var lines = WatchOCR.screen(look.crop, title: title, rows: look.rows)?.lines ?? []
            func when(_ l: WatchReport.Line) -> Date? { l.y.flatMap { y in labels.last(where: { $0.1 < y })?.0 } }
            if i == 0 { newest = lines.suffix(3).map { $0.sender + "\u{2}" + $0.text } }
            // 202 (Echo 201 11-28 21:07: 「息」 and 「什么需要？」 — bubbles cut by the window's top or by the input bar — kept as
            // lines of their own): with a screen above still to come, a line at the very top is left for it (read whole
            // there); after the first screen, a line low by the input bar was read whole on the screen before
            let more = i < screens - 1
            lines = lines.filter { l in
                guard let y = l.y else { return true }
                return !(more && y < 0.12) && !(i > 0 && y > 0.86)
            }
            var stop = false
            if let since {
                let kept = lines.filter { l in (when(l).map { $0 >= since }) ?? true }
                if kept.count < lines.count || (labels.first.map { $0.0 < since } ?? false) { stop = true; why = "读到要求的时间为止" }
                lines = kept
            }
            if since == nil, until.isEmpty, let at = lines.lastIndex(where: { mark.contains($0.sender + "\u{2}" + $0.text) }) {
                lines = Array(lines[(at + 1)...])
                stop = true
                why = "读到上次读过的地方为止"
            }
            for l in lines { if let d = when(l) { times[l.sender + "\u{2}" + l.text] = stamp.string(from: d) } }
            pages.append(lines)
            if !until.isEmpty, lines.contains(where: { XiaoLanGroups.bare($0.text).contains(XiaoLanGroups.bare(until)) }) { why = "读到「\(until)」为止"; break }
            if stop || i == screens - 1 { if why.isEmpty { why = "读了\(i + 1)屏" }; break }
            let before = groupSignature(look)
            await groupDrag(look, from: CGPoint(x: 0.5, y: 0.3), to: CGPoint(x: 0.5, y: 0.66))
            guard var next = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) else { break }
            if XiaoLanMediaFind.sameSignature(before, groupSignature(next)) {  // older ones may still be loading: once more
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await groupDrag(next, from: CGPoint(x: 0.5, y: 0.3), to: CGPoint(x: 0.5, y: 0.66))
                guard let again = await paneLooks(after: now(), side: look.side).first(where: { $0.side == look.side }) else { break }
                if XiaoLanMediaFind.sameSignature(before, groupSignature(again)) { why = "已经到最上面"; break climb }
                next = again
            }
            look = next
        }
        if !newest.isEmpty { PaneMarks.setClimb(app, chat, newest) }
        let lines = XiaoLanGroups.climbMerge(pages)
        let bean: [String: Any] = ["type": 515, "messageId": order.messageId, "titleList": [chat], "screens": pages.count, "stoppedAt": why,
                                   "messageList": lines.map { l -> [String: Any] in
                                       ["sender": l.mine ? "我" : l.sender, "text": l.text, "mine": l.mine,
                                        "time": times[l.sender + "\u{2}" + l.text] ?? ""]
                                   }]
        (app == .wework ? weworkTool : chatTool).deliver(bean, for: order)
        // 202 (user 11-28: 「你要能記住你爬的東西」): kept on the iPad too, each line once
        let kept = ReadStore.add(lines.map { l in
            let who = l.mine ? "我" : l.sender, time = times[l.sender + "\u{2}" + l.text] ?? ""
            return ReadItem(kind: "爬楼", app: app.rawValue, place: chat, key: who + "\u{2}" + XiaoLanGroups.bare(l.text) + "\u{2}" + time,
                            readAt: Date().timeIntervalSince1970, time: time, sender: who, text: l.text)
        })
        DebugLog.write("watch: 爬楼 \(chat) (\(app.rawValue)): \(lines.count) line(s), \(pages.count) screen(s); \(why); \(kept) new kept")
        _ = await groupList(app, &state)
        return (true, "")
    }

    // MARK: 198 friend requests accepted by themselves (AutoAccept)

    /// After a pass: a window on its chat list whose 通讯录 is marked, its app's switch on and its time come, has one
    /// request accepted (the oldest), then goes back to its chats; the next one later, after a random gap.
    func paneAutoAccept(_ looks: [PaneLook], _ state: inout PaneWatchState) async {
        for side in looks.map(\.side) {
            guard let app = state.apps[side], AutoAccept.on(app), !WatchSettings.leftAlone(app) else { continue }  // 200, 218
            let t = now()
            guard t >= AutoAccept.idleUntil[app, default: 0],
                  AutoAccept.due(AutoAccept.accepted[app, default: []], next: AutoAccept.nextAt[app, default: 0], at: t, perMinute: AutoAccept.perMinute)
            else { continue }
            // the pass's own read first (no new look on every pass), then the window as it is now (the pass may have
            // left it in a chat): on its chat list, its 通讯录 marked (or some left from the last time, the mark gone)
            let more = AutoAccept.more.contains(app)
            guard let seen = looks.first(where: { $0.side == side }), let seenPx = WatchOCR.Pixels(seen.crop),
                  more || AutoAccept.contactsMarked(seen.rows, seenPx) else { continue }
            guard let look = await paneLooks(side: side).first(where: { $0.side == side }), look.view == .list,
                  XiaoLanPanes.listTitles.contains(WatchOCR.titled(XiaoLanPanes.titleLine(look.rows)).name),
                  let px = WatchOCR.Pixels(look.crop), more || AutoAccept.contactsMarked(look.rows, px) else { continue }
            if ordersWaiting || repliesComing { return }
            watchStatus = "通过好友申请…"
            let name = await acceptOne(app, look)
            if let name {
                AutoAccept.accepted[app, default: []].append(now())
                AutoAccept.accepted[app] = AutoAccept.accepted[app]?.filter { now() - $0 < 120 }
                let g = AutoAccept.gap(AutoAccept.perMinute)
                AutoAccept.nextAt[app] = now() + g
                DebugLog.write(String(format: "watch: auto-accept: %@ %@ accepted; the next not before %.0f s", app.rawValue, name, g))
            } else {
                AutoAccept.idleUntil[app] = now() + 60  // nothing waiting after all (another mark), or it did not go: a minute
            }
            await acceptBackToChats(app, &state)
        }
    }

    /// One request, the lowest waiting on the requests' page (the first one made); its name, nil when none went.
    private func acceptOne(_ app: XiaoLanOrders.App, _ list: PaneLook) async -> String? {
        guard let tab = AutoAccept.tab(list.rows, ["通讯录", "通訊錄"]) else { return nil }
        let entry = app == .wework ? ["添加客户", "添加客戶"] : ["新的朋友", "新朋友"]
        let landmarks = entry + ["企业通讯录", "标签与朋友权限", "群聊"]
        guard var contacts = await groupStep(list, tab, "通讯录 (\(app.rawValue))", wide: 0.05, tall: 0.012,
                                             until: { XiaoLanGroups.find($0.rows, landmarks) != nil }) else { return nil }
        if XiaoLanGroups.find(contacts.rows, entry) == nil {  // the contacts scrolled down: back to their top
            await groupDrag(contacts, from: CGPoint(x: 0.5, y: 0.3), to: CGPoint(x: 0.5, y: 0.85))
            contacts = await groupSettled(contacts)
        }
        guard let row = XiaoLanGroups.find(contacts.rows, entry) else {
            DebugLog.write("watch: auto-accept: \(app.rawValue): no 「\(entry[0])」 on its contacts")
            return nil
        }
        guard var page = await groupStep(contacts, CGPoint(x: 0.4, y: row.y), entry[0], wide: 0.2,
                                         until: { AutoAccept.requestsPage($0.rows) }) else { return nil }
        for _ in 0..<4 where AutoAccept.maybeBelow(page.rows) {  // the oldest may be under the window's end: down to it
            let before = page.rows.joined().map(\.text)
            await groupDrag(page, from: CGPoint(x: 0.5, y: 0.75), to: CGPoint(x: 0.5, y: 0.35))
            let next = await groupSettled(page)
            if next.rows.joined().map(\.text) == before { break }  // the list's end
            page = next
        }
        guard let button = AutoAccept.waiting(page.rows).last else {
            AutoAccept.more.remove(app)
            DebugLog.write("watch: auto-accept: \(app.rawValue): nothing waiting on 「\(entry[0])」")
            return nil
        }
        AutoAccept.more.insert(app)  // the page is open now: its mark is gone, the rest go on by this
        let name = AutoAccept.requester(page.rows, at: Double(button.y))
        let go = ["前往验证", "通过验证", "前往驗證", "通過驗證"], verify = ["通过朋友验证", "通過朋友驗證", "为对方添加备注", "為對方添加備註"]
        guard var at = await groupStep(page, button, "查看 「\(name)」", wide: 0.04, tall: 0.012, until: { l in
            XiaoLanGroups.find(l.rows, go) != nil || XiaoLanGroups.find(l.rows, verify, band: 0...0.09) != nil
        }) else { return nil }
        if XiaoLanGroups.find(at.rows, verify, band: 0...0.09) == nil, let g = XiaoLanGroups.find(at.rows, go) {
            guard let v = await groupStep(at, g, "前往验证 「\(name)」", wide: 0.12, tall: 0.012,
                                          until: { XiaoLanGroups.find($0.rows, verify, band: 0...0.09) != nil }) else { return nil }
            at = v
        }
        guard let done = XiaoLanGroups.find(at.rows, ["完成"], exact: true) else { return nil }
        guard await groupStep(at, done, "完成 「\(name)」", wide: 0.06, tall: 0.012,
                              until: { XiaoLanGroups.find($0.rows, ["发消息", "發消息"]) != nil }) != nil else { return nil }
        return name
    }

    /// Back from the requests to the app's chat list: backs to its contacts, then its first tab (微信 / 消息).
    private func acceptBackToChats(_ app: XiaoLanOrders.App, _ state: inout PaneWatchState) async {
        guard let l = await groupList(app, &state) else { return }
        let chats = app == .wework ? ["消息"] : ["微信"]
        if XiaoLanPanes.listTitles.contains(WatchOCR.titled(XiaoLanPanes.titleLine(l.rows)).name) { return }
        guard let tab = AutoAccept.tab(l.rows, chats) else { return }
        _ = await groupStep(l, tab, "back to \(chats[0])", wide: 0.05, tall: 0.012,
                            until: { XiaoLanPanes.listTitles.contains(WatchOCR.titled(XiaoLanPanes.titleLine($0.rows)).name) })
    }
}

/// 197 (user 11-28: 「要記住每次爬樓和跟圈都看到哪裏了，下次再讓看好知道到哪裏結束」): the newest posts / lines each read
/// began with, per friend and per chat, kept across launches; the next read with no time asked stops there.
@MainActor enum PaneMarks {
    static let key = "xiaolanReadMarksV1"
    private static func all() -> [String: [String]] { UserDefaults.standard.dictionary(forKey: key) as? [String: [String]] ?? [:] }
    private static func set(_ k: String, _ v: [String]) {
        var d = all()
        d[k] = v
        UserDefaults.standard.set(d, forKey: key)
    }
    static func follow(_ friend: String) -> Set<String> { Set(all()["follow|" + friend] ?? []) }
    static func setFollow(_ friend: String, _ keys: [String]) { set("follow|" + friend, keys) }
    static func climb(_ app: XiaoLanOrders.App, _ chat: String) -> Set<String> { Set(all()["climb|\(app.rawValue)|" + chat] ?? []) }
    static func setClimb(_ app: XiaoLanOrders.App, _ chat: String, _ keys: [String]) { set("climb|\(app.rawValue)|" + chat, keys) }
}
#endif
