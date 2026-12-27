import Foundation
import UIKit

/// Where an app was found on the Home Screen (page from the first, centre of its name label), or that it is opened
/// through search (in the dock, a folder or the App Library: no label found on the first pages).
struct AppPlace: Codable, Equatable {
    var page: Int?
    var x: Double
    var y: Double
    var bySearch: Bool { page == nil }
}

/// Learned app places (phase B, specs/004): the first time an app is opened its Home Screen page and spot are kept,
/// so the next time goes straight there. Local only: app names and positions.
enum AppPlaces {
    private static let key = "appPlacesV1"

    static var all: [String: AppPlace] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let places = try? JSONDecoder().decode([String: AppPlace].self, from: data) else { return [:] }
        return places
    }

    static func set(_ place: AppPlace?, for name: String) {
        var places = all
        places[normalized(name)] = place
        if let data = try? JSONEncoder().encode(places) { UserDefaults.standard.set(data, forKey: key) }
    }

    static func place(for name: String) -> AppPlace? { all[normalized(name)] }

    /// Misses in a row on the remembered page. Build 116 over the cloud 11-10: the user had the phone in hand while Meituan
    /// was opened, its page did not show it that once, and it was forgotten for good: every open after went through Search
    /// (13 s). Now the page goes after the second miss in a row; an open there clears the count.
    private static let missKey = "appPlaceMissesV1"
    static func missed(_ name: String) -> Int {
        var misses = (UserDefaults.standard.dictionary(forKey: missKey) as? [String: Int]) ?? [:]
        let n = (misses[normalized(name)] ?? 0) + 1
        misses[normalized(name)] = n
        UserDefaults.standard.set(misses, forKey: missKey)
        return n
    }
    static func found(_ name: String) {
        var misses = (UserDefaults.standard.dictionary(forKey: missKey) as? [String: Int]) ?? [:]
        guard misses.removeValue(forKey: normalized(name)) != nil else { return }
        UserDefaults.standard.set(misses, forKey: missKey)
    }
    static var count: Int { all.count }

    /// When the pages were last read again for an app no page knew (see AppOpener.openAppNow).
    private static let readAgainKey = "appPlacesReadAgainAtV1"
    static func mayReadAgain(now: Date = Date(), every: Double = 3 * 86_400) -> Bool {
        now.timeIntervalSince1970 - UserDefaults.standard.double(forKey: readAgainKey) >= every
    }
    /// A remembered app missing from its page: the apps were moved, and the pages are read again at most this often (s).
    static let rereadAfterMiss = 600.0
    static func readAgainNow(now: Date = Date()) { UserDefaults.standard.set(now.timeIntervalSince1970, forKey: readAgainKey) }
    /// The learning page's "重新記 App 位置": the next open reads the pages at once (no wait since the last read).
    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
        UserDefaults.standard.removeObject(forKey: mappedKey)
        UserDefaults.standard.removeObject(forKey: readAgainKey)
    }

    /// User 11-09: "盡量走ocr的方式看app在哪邊位置，然後記住這個位置下次就可以直接打開". The Home Screen's pages were read
    /// once for the names under their icons; pages count from the leftmost. An app on none of them goes through Search.
    private static let mappedKey = "appPlacesMappedV1"
    static var mapped: Bool {
        get { UserDefaults.standard.bool(forKey: mappedKey) }
        set { UserDefaults.standard.set(newValue, forKey: mappedKey) }
    }

    /// Apps opened since the app started: one of these is on the phone, whatever Search says now (over USB 11-09: Weather
    /// opened, then "not on this phone" two minutes later, and the task stopped there).
    private static var opened: Set<String> = []
    static func noteOpened(_ name: String) { for v in AppNames.variants(name) { opened.insert(normalized(v)) } }
    static func wasOpened(_ name: String) -> Bool { AppNames.variants(name).contains { opened.contains(normalized($0)) } }

    /// D105, z6 on 140: WeChat's icon at (0.617, 0.722) was tapped 32 times in 19 opens and none opened it (from the
    /// corner the pointer landed off it, and with frames at 0.8–1.3 fps it was not seen to be put right); Search opened it
    /// every time: 19 opens took 506 s, 26.6 s each, against 7–9 s for the other apps. User 11-18 ("点不中就改搜索没毛病，
    /// 但是不要永久改搜索"; 142's z6: one bad open of 抖音 sent every later one through Search, 10–15 s against 6 s by its
    /// icon): an app whose icon was tapped twice for nothing is opened by Search the next time only; the time after, its
    /// icon again.
    /// D150b, user 11-19 ("板子动作也优化一下加速"): on 145 WeChat's icon missed again on every other open, each miss two
    /// taps for nothing before Search (26–30 s an open, against 12–13 s by Search alone). Still never Search for good:
    /// an icon missed again in a row is left for 1, then 2, then 4 opens by Search, and the first icon that opens the app
    /// puts it back to the icon every time.
    private static var searchLeft: [String: Int] = [:]
    private static var iconMisses: [String: Int] = [:]
    static func searchOpens(afterMisses n: Int) -> Int { n <= 0 ? 0 : min(4, 1 << min(n - 1, 2)) }

    static func noteIcon(_ name: String, missed: Bool) {
        let keys = AppNames.variants(name).map { normalized($0) }
        let streak = missed ? (keys.compactMap { iconMisses[$0] }.max() ?? 0) + 1 : 0
        for k in keys {
            iconMisses[k] = streak == 0 ? nil : streak
            searchLeft[k] = missed ? searchOpens(afterMisses: streak) : nil
        }
    }
    /// True while opens by Search are left after an icon was missed: this open goes by Search.
    static func takeSearchFirst(_ name: String) -> Bool {
        let keys = AppNames.variants(name).map { normalized($0) }
        guard let left = keys.compactMap({ searchLeft[$0] }).max(), left > 0 else { return false }
        for k in keys { searchLeft[k] = left - 1 }
        return true
    }

    /// A place that turned out wrong goes, alone: reading all the pages again cost 30-55 s each time, for WeChat, which is
    /// on no page at all (three times over USB 11-09). Next time Search is the way.
    static func forget(_ name: String) {
        var places = all
        for v in AppNames.variants(name) { places[normalized(v)] = nil }
        if let data = try? JSONEncoder().encode(places) { UserDefaults.standard.set(data, forKey: key) }
    }

    /// A folder open on the Home Screen: a few short names in the panel in the middle, and nothing else but the clock. It
    /// closes with a tap outside it (user 11-09); going Home from it took 34 s and opened the keyboard's language menu.
    static func looksLikeOpenFolder(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        let pieces = rows.flatMap { $0 }.filter { $0.box.midY > 0.07 }
        guard (3...20).contains(pieces.count) else { return false }
        return pieces.allSatisfy { piece in
            (0.12...0.88).contains(piece.box.midX) && (0.2...0.75).contains(piece.box.midY)
                && piece.text.filter { !$0.isWhitespace }.count <= 8
        }
    }

    /// The names under the icons of a page, read.
    static func names(_ rows: [[CandidatePicker.Piece]]) -> [CandidatePicker.Piece] {
        rows.flatMap { $0 }.filter { piece in
            let text = piece.text.filter { !$0.isWhitespace }
            return (1...12).contains(text.count) && (0.08...0.86).contains(piece.box.midY) && !text.allSatisfy { $0.isNumber || $0 == "°" }
                && !isPill(piece)  // D40: the Search pill is on every page, it names none
        }
    }

    static func learnPage(_ page: Int, _ rows: [[CandidatePicker.Piece]]) {
        var places = all
        for piece in names(rows) { places[normalized(piece.text)] = AppPlace(page: page, x: piece.box.midX, y: piece.box.midY) }
        if let data = try? JSONEncoder().encode(places) { UserDefaults.standard.set(data, forKey: key) }
    }

    /// The page an app was seen on, under any of its names (时钟, 時鐘, Clock).
    static func page(of name: String) -> Int? {
        let places = all
        return AppNames.variants(name).compactMap { places[normalized($0)]?.page }.first
    }

    /// Which page is in front: the page most of the names read here were seen on.
    static func page(showing rows: [[CandidatePicker.Piece]]) -> Int? {
        let places = all
        var votes: [Int: Int] = [:]
        for piece in names(rows) {
            if let page = places[normalized(piece.text)]?.page { votes[page, default: 0] += 1 }
        }
        return votes.max { $0.value < $1.value }?.key
    }

    static func normalized(_ name: String) -> String { name.lowercased().filter { !$0.isWhitespace } }

    /// The centre of the label that reads `name` (an app's name under its icon) in any of its forms (时钟, 時鐘, Clock),
    /// the topmost if several.
    static func label(_ name: String, in rows: [[CandidatePicker.Piece]], below top: Double = 0.07) -> CGPoint? {
        var wants = Set(AppNames.variants(name).map(normalized).filter { !$0.isEmpty })
        if AppNames.canonical(name) == "X" {
            wants.formUnion(["x", "×", "✕", "✖", "𝕏"])
        }
        guard !wants.isEmpty else { return nil }
        let hits = rows.flatMap { $0 }.filter { wants.contains(normalized($0.text)) && $0.box.midY > top }
        guard let first = hits.min(by: { $0.box.midY < $1.box.midY }) else { return nil }
        // An icon's own letters read too (美团 in its icon at y 0.122, 美团 under it at 0.177): the name under it.
        let under = hits.filter { abs($0.box.midX - first.box.midX) < 0.03 && $0.box.midY - first.box.midY < 0.1 }
            .max { $0.box.midY < $1.box.midY } ?? first
        return CGPoint(x: under.box.midX, y: under.box.midY)
    }

    /// The icon above a Home Screen label: its centre sits about 0.056 of the screen higher (measured on iPhone 13 mini:
    /// row 1 label 0.178 → icon 0.125 = 0.053; row 6 WeChat label 0.763 → icon 0.703 = 0.060; 0.04 landed on the bottom rim).
    static func icon(above label: CGPoint) -> CGPoint { CGPoint(x: label.x, y: max(0.05, label.y - 0.056)) }

    /// The App Library (past the last Home Screen page), by the search field at its top. build104 live 11-08: the page
    /// scan swiped into it and looked for icon labels it does not show (美團 sat in its corner), then gave up.
    static let libraryTitles: Set<String> = ["app資料庫", "app资源库", "applibrary"]
    private static func isLibraryField(_ piece: CandidatePicker.Piece) -> Bool {
        let text = normalized(piece.text)  // its magnifier can be read as a letter in front ("Q App 資料庫")
        return piece.box.midY < 0.15 && libraryTitles.contains { text.contains($0) }
    }
    static func inLibrary(_ rows: [[CandidatePicker.Piece]]) -> Bool { rows.flatMap { $0 }.contains(where: isLibraryField) }
    /// 231 hotfix (user 12-05 23:41, round 10: 「有的時候滑的時候會突然間會下滑…就是現在這個界面」): a swipe that went down
    /// pulled the App Library's list open (its field with 取消 to its right, a keyboard under it); a swipe there never
    /// gets back to the pages, its 取消 does. Where that 取消 is, nil when the list is not open.
    static func libraryCancel(in rows: [[CandidatePicker.Piece]]) -> CGPoint? {
        let pieces = rows.flatMap { $0 }
        guard let field = pieces.first(where: isLibraryField) else { return nil }
        return pieces.first { p in
            ["取消", "cancel"].contains(normalized(p.text)) && p.box.minX >= 0.7 && abs(p.box.midY - field.box.midY) <= 0.03
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }
    static func libraryField(in rows: [[CandidatePicker.Piece]]) -> CGPoint? {
        rows.flatMap { $0 }.first(where: isLibraryField).map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// Home Screen Search is open: its section headers.
    static let searchHeaders = ["siri建議", "siri建议", "sirisuggestions", "最佳搜尋結果", "最佳搜索结果", "tophit",
                                "在app中搜尋", "在app中搜索", "searchinapp", "搜尋appstore", "搜索appstore"]
    /// 233: words any page may show; Search's only with its keyboard or its field (inSearch).
    static let searchMoreWords = ["顯示較多", "显示更多", "showmore"]
    /// 234 (audit of e388ee4): true Home Screen Spotlight only (never an app/chat/note that happens to show 「显示更多」
    /// while a keyboard is up). Only true Spotlight is safe to clear with Cmd+A + Delete while going home.
    static func inSpotlight(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        let pieces = rows.flatMap { $0 }
        if pieces.contains(where: { piece in
            let text = normalized(piece.text)
            return searchHeaders.contains { text.contains($0) }
        }) { return true }
        return keyboardShown(rows) && pieces.contains { $0.text.hasPrefix("Q") && (0.5...0.65).contains($0.box.midY) && $0.box.midX < 0.5 }
    }

    static func inSearch(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        if inSpotlight(rows) { return true }
        let pieces = rows.flatMap { $0 }
        // 233 (Gemini review 12-06): 显示更多 shows on many pages (a chat's, a web page's, App Store's); it is Search's
        // only with a keyboard up or a search field at the top
        if pieces.contains(where: { p in searchMoreWords.contains { normalized(p.text).contains($0) } }),
           keyboardShown(rows) || pieces.contains(where: { p in
               let t = normalized(p.text)
               return p.box.midY < 0.15 && (p.text.hasPrefix("Q") || t.contains("搜尋") || t.contains("搜索") || t.contains("search"))
           }) { return true }
        return false
    }

    /// A Home Screen page: its Search pill, or names in the four icon columns. Apps have many short labels too (the
    /// app switcher shows them on its cards), and a flick on the Home Screen opens the switcher: so not just "many".
    static func looksLikeHome(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        guard !inLibrary(rows), !inSearch(rows) else { return false }
        // 241 (大藍 238 over the cloud, 12-10 05:45 and 12-09 23:16 Korea; read again on the phone 12-10 05:57, /ocr
        // "home: true"): WeChat's search page with Lan Agent's keyboard up has nine short pieces, all in the four icon
        // columns (最近在搜尋 and two recent searches at the left, two more at 0.60, 展開 at 0.84, the keys 下一個 0.17,
        // 空格 0.38, 搜尋 0.86). 「open 微信」 asked there found itself home at the first look, paged that page 32 times
        // ("12 Home Screen page(s) read", 88 s), typed WeChat into WeChat's own search field and tapped above it:
        // 163 s and 165 s, and what it read there was learned as pages. The Home Screen has no keyboard but Search's,
        // which is told above: a page with Lan Agent's keyboard up is not one. Going home then closes it and flicks.
        guard !keyboardShown(rows) else { return false }
        if searchPill(in: rows) != nil { return true }
        let columns = [0.15, 0.38, 0.62, 0.85]
        let names = rows.flatMap { $0 }.filter { piece in
            let text = piece.text.filter { !$0.isWhitespace }
            return (1...8).contains(text.count) && (0.1...0.9).contains(piece.box.midY) && !text.allSatisfy(\.isNumber)
        }
        let placed = names.compactMap { name in columns.firstIndex { abs($0 - Double(name.box.midX)) < 0.05 } }
        return placed.count >= 8 && Set(placed).count == 4 && placed.count * 10 >= names.count * 9
    }

    /// The app in Search's results, read from the phone: under the "App" header, or as the top hit above the web
    /// suggestions (建議: Safari's row, which also reads the name). The field is lower, above the keyboard. For 美團 the top
    /// hit was a text message with a login code, and Return opened that.
    /// 267 (owner 12-27, watching: 「輸入完不要點那個搜索啊…第一排上面就已經出現了那個APP」; measured on his iPhone, iOS
    /// 27.0.1): under 最佳搜尋結果 the apps stand in a row, each name 0.13 below the header with its icon above it. The
    /// icon opens the app; the name, where the pointer went before, does nothing, and Return can open a web search.
    static func topRowIcon(_ name: String, in rows: [[CandidatePicker.Piece]]) -> CGPoint? {
        let pieces = rows.flatMap { $0 }
        let headers = ["最佳搜索结果", "最佳搜尋結果", "tophit"]
        guard let top = pieces.filter({ p in p.box.midY < 0.35 && headers.contains { normalized(p.text).contains($0) } }).map(\.box.midY).min() else { return nil }
        let wants = Set(AppNames.variants(name).map(normalized).filter { !$0.isEmpty })
        return pieces.filter { wants.contains(normalized($0.text)) && (0.10...0.17).contains($0.box.midY - top) }
            .min { $0.box.midX < $1.box.midX }.map { icon(above: CGPoint(x: $0.box.midX, y: $0.box.midY)) }
    }

    static func searchResult(_ name: String, in rows: [[CandidatePicker.Piece]]) -> CGPoint? {
        let pieces = rows.flatMap { $0 }
        func header(_ names: [String]) -> CGFloat? {
            pieces.filter { names.contains(normalized($0.text)) }.map(\.box.midY).min()
        }
        let wants = Set(AppNames.variants(name).map(normalized).filter { !$0.isEmpty })
        let hits = pieces.filter { wants.contains(normalized($0.text)) && (0.07...0.55).contains($0.box.midY) }
            .sorted { $0.box.midY < $1.box.midY }
        let hit: CandidatePicker.Piece?
        let web = header(["建議", "建议", "suggestions"])
        if let app = header(["app"]), let under = hits.first(where: { $0.box.midY > app }) {
            hit = under
        } else if let app = header(["app"]), let part = pieces.sorted(by: { $0.box.midY < $1.box.midY }).first(where: { piece in
            // Under the App header, part of the name is enough: "open 高德" for 高德地圖.
            let text = normalized(piece.text)
            return piece.box.midY > app && piece.box.midY < (web ?? 0.55) && text.count >= 2 && text != "app"
                && wants.contains { text.contains($0) || $0.contains(text) }
        }) {
            hit = part
        } else if let web {
            hit = hits.first { $0.box.midY < web }
        } else {
            hit = hits.first
        }
        return hit.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// The Search pill above the dock (iOS 16+), by its label.
    static func searchPill(in rows: [[CandidatePicker.Piece]]) -> CGPoint? {
        rows.flatMap { $0 }.first(where: isPill).map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }
    private static func isPill(_ piece: CandidatePicker.Piece) -> Bool {
        let text = normalized(piece.text)  // its magnifier can be read as a letter in front ("Q 搜尋")
        return text.count <= 8 && ["搜索", "搜尋", "search"].contains { text.hasSuffix($0) }
            && piece.box.midY > 0.7 && abs(piece.box.midX - 0.5) < 0.12
    }

    /// Lan Agent's keyboard, read: it has no letter keys for CandidatePicker to see.
    static func keyboardShown(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        let keys = rows.flatMap { $0 }.filter { $0.box.midY > 0.6 }.map { normalized($0.text) }
        return keys.contains { ["換行", "换行", "空格", "下一個", "下一个"].contains($0) } || keys.contains { $0.hasPrefix("lanagent輸入法") || $0.hasPrefix("lanagent输入法") }
    }

    /// Search's field says what Return would do: "設定 — 打開".
    /// 254: with a hardware Bluetooth keyboard connected, iOS hides the soft keyboard so Spotlight's search bar
    /// sits near the bottom of the screen (midY ~0.85-0.97), not 0.48-0.66! Scan 0.45...0.98.
    static func returnOpens(_ rows: [[CandidatePicker.Piece]]) -> Bool {
        rows.flatMap { $0 }.contains { piece in
            let text = normalized(piece.text)
            return (0.45...0.98).contains(piece.box.midY) && ["打開", "打开", "—open", "｜open", "|open", "-open"].contains { text.contains($0) }  // "QSafari｜打開）e."
        }
    }

    /// 254: Top Hit installed-app card right below 「最佳搜索结果 / 最佳搜尋結果 / Top Hit」 in Spotlight.
    /// Catches single-character apps like "X" whose icon label Vision OCR drops, while strictly rejecting
    /// App Store download rows (获取/取得/Get) and web/Siri suggestions.
    static func topHitAppSpot(in rows: [[CandidatePicker.Piece]]) -> CGPoint? {
        let pieces = rows.flatMap { $0 }
        let topHeaders = ["最佳搜索结果", "最佳搜尋結果", "tophit"]
        guard let headerY = pieces.filter({ p in topHeaders.contains { normalized(p.text).contains($0) } && (0.05...0.35).contains(p.box.midY) })
            .map(\.box.midY).min() else { return nil }
        let stopHeaders = ["建议", "建議", "suggestions", "搜索appstore", "搜尋appstore", "在app中搜索", "在app中搜尋", "siri建议", "siri建議", "网页", "網頁"]
        let nextSectionY = pieces.filter { p in
            p.box.midY > headerY + 0.02 && stopHeaders.contains { normalized(p.text).contains($0) }
        }.map(\.box.midY).min() ?? min(headerY + 0.15, 0.48)
        let bandMax = min(nextSectionY - 0.01, headerY + 0.14)
        guard bandMax > headerY + 0.025 else { return nil }
        let band = pieces.filter { $0.box.midY > headerY + 0.015 && $0.box.midY < bandMax }
        // Never tap an uninstalled App Store row ("获取" / "取得" / "Get" / "下载").
        let storeWords = ["获取", "取得", "get", "下载", "下載", "appstore"]
        if band.contains(where: { p in storeWords.contains { normalized(p.text) == $0 || normalized(p.text).contains("appstore") } }) {
            return nil
        }
        // Prefer explicit "打开 / 打開 / Open" action button on the Top Hit card if present.
        if let openBtn = band.first(where: { ["打开", "打開", "open"].contains(normalized($0.text)) }) {
            return CGPoint(x: openBtn.box.midX, y: openBtn.box.midY)
        }
        return CGPoint(x: 0.28, y: min(bandMax - 0.02, headerY + 0.065))
    }
}

/// 253/254 (owner 12-11: 「大蓝不光是秒开X啊，是秒开任何软件」): direct iOS URL schemes for instant (<0.5 s) launch
/// whenever Pilot is in the foreground (iOS only allows UIApplication.shared.open while active).
enum AppURLSchemes {
    private static let map: [String: String] = [
        "微信": "weixin://",
        "企业微信": "wxwork://",
        "X": "twitter://",
        "抖音": "snssdk1128://",
        "小红书": "xhsdiscover://",
        "淘宝": "taobao://",
        "京东": "openapp.jdmobile://",
        "美团": "imeituan://",
        "支付宝": "alipay://",
        "拼多多": "pinduoduo://",
        "哔哩哔哩": "bilibili://",
        "知乎": "zhihu://",
        "高德地图": "iosamap://",
        "百度": "baiduboxapp://",
        "微博": "sinaweibo://",
        "快手": "kwai://",
        "网易云音乐": "orpheus://",
        "飞书": "lark://",
        "钉钉": "dingtalk://",
        "携程": "ctrip://",
        "备忘录": "mobilenotes://",
        "照片": "photos-redirect://",
        "日历": "calshow://",
        "快捷指令": "shortcuts://",
        "邮件": "message://",
        "地图": "maps://",
        "文件": "shareddocuments://",
        "YouTube": "youtube://",
        "Telegram": "tg://",
    ]

    static func url(for name: String) -> URL? {
        let canonical = AppNames.canonical(name)
        if let raw = map[canonical], let u = URL(string: raw) { return u }
        let key = AppPlaces.normalized(name)
        if let match = map.first(where: { AppPlaces.normalized($0.key) == key }), let u = URL(string: match.value) {
            return u
        }
        return nil
    }

    /// 254: extract the first target app from a natural-language instruction (e.g. "打开X看一眼...", "去小红书搜...")
    /// so RunSession can jump directly into that app in 0.3 s while Pilot is still in the foreground.
    static func detectFromTask(_ task: String) -> (app: String, url: URL)? {
        let t = task.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let triggers: [(pattern: String, app: String)] = [
            ("企业微信", "企业微信"), ("企業微信", "企业微信"), ("企微", "企业微信"), ("wecom", "企业微信"),
            ("小红书", "小红书"), ("小紅書", "小红书"), ("xhs", "小红书"),
            ("哔哩哔哩", "哔哩哔哩"), ("b站", "哔哩哔哩"), ("bilibili", "哔哩哔哩"),
            ("高德地图", "高德地图"), ("高德", "高德地图"),
            ("网易云音乐", "网易云音乐"),
            ("拼多多", "拼多多"), ("支付宝", "支付宝"), ("支付寶", "支付宝"),
            ("备忘录", "备忘录"), ("備忘錄", "备忘录"), ("快捷指令", "快捷指令"),
            ("微信", "微信"), ("wechat", "微信"),
            ("抖音", "抖音"), ("淘宝", "淘宝"), ("淘寶", "淘宝"),
            ("京东", "京东"), ("京東", "京东"), ("美团", "美团"), ("美團", "美团"),
            ("知乎", "知乎"), ("微博", "微博"), ("快手", "快手"), ("百度", "百度"),
            ("飞书", "飞书"), ("钉钉", "钉钉"), ("携程", "携程"),
            ("youtube", "YouTube"), ("telegram", "Telegram"),
            ("推特", "X"), ("twitter", "X"),
        ]
        // Only direct-launch when the instruction explicitly starts with opening/visiting the app (first 16 chars).
        let head = String(t.prefix(18)).lowercased()
        for item in triggers {
            if head.contains(item.pattern.lowercased()), let u = url(for: item.app) {
                return (item.app, u)
            }
        }
        // Single-letter "X": require explicit Chinese verb before X (e.g. 打开X / 去X / 看X / 上X / 刷X) so we never match unrelated words.
        let xVerbs = ["打开x", "打開x", "打开 x", "打開 x", "去x", "去 x", "看x", "看 x", "上x", "刷x", "查x"]
        if xVerbs.contains(where: { head.contains($0) }), let u = url(for: "X") {
            return ("X", u)
        }
        return nil
    }
}

/// An app's name as the phone shows it. The model names apps in Simplified Chinese; the test phone runs in Traditional
/// Chinese (live test 11-08: "open 时钟" and "open 无边记" each spent ~30 s on pages and Search and found nothing,
/// twice in one run). Character conversion covers most names; Taiwan names that differ, and English, come from here.
enum AppNames {
    /// What the phone's own language means for names on its screen. build105 live 11-08: a search for 无边记 found
    /// nothing on a phone that says 無邊記.
    static var languageNote: String {
        guard let language = Locale.preferredLanguages.first?.lowercased(), language.hasPrefix("zh") else { return "" }
        let traditional = language.contains("hant") || language.contains("-tw") || language.contains("-hk") || language.contains("-mo")
        return traditional
            ? "\nThis phone's language is Traditional Chinese: apps and labels read in Traditional (無邊記, 時鐘, 備忘錄). Type names in Traditional when searching."
            : "\nThis phone's language is Simplified Chinese: apps and labels read in Simplified (无边记, 时钟, 备忘录). Type names in Simplified when searching."
    }

    static let aliases: [String: (tw: String?, en: String)] = [
        "时钟": ("時鐘", "Clock"), "无边记": ("無邊記", "Freeform"), "设置": ("設定", "Settings"),
        "信息": ("訊息", "Messages"), "日历": ("行事曆", "Calendar"), "计算器": ("計算機", "Calculator"),
        "快捷指令": ("捷徑", "Shortcuts"), "文件": ("檔案", "Files"), "备忘录": ("備忘錄", "Notes"),
        "相机": ("相機", "Camera"), "照片": (nil, "Photos"), "天气": ("天氣", "Weather"), "地图": ("地圖", "Maps"),
        "提醒事项": ("提醒事項", "Reminders"), "电话": ("電話", "Phone"), "邮件": ("郵件", "Mail"),
        "音乐": ("音樂", "Music"), "钱包": ("錢包", "Wallet"), "健康": (nil, "Health"), "翻译": ("翻譯", "Translate"),
        "指南针": ("指南針", "Compass"), "图书": ("書籍", "Books"), "播客": ("Podcast", "Podcasts"),
        "通讯录": ("聯絡人", "Contacts"), "微信": ("WeChat", "WeChat"), "浏览器": ("Safari", "Safari"), "录音机": ("語音備忘錄", "Voice Memos"),
        // D40: on the Traditional phone of 11-16 京东 reads "JD" under its icon; Search for 京東 found nothing, 4 s each time.
        "京东": ("JD", "JD"),
        // 253: X/Twitter and major Chinese apps so Spotlight & icon lookup match immediately on any language.
        "X": ("X", "X"), "企业微信": ("企業微信", "WeCom"), "小红书": ("小紅書", "rednote"),
        "抖音": ("抖音", "抖音"), "支付宝": ("支付寶", "Alipay"), "淘宝": ("淘寶", "Taobao"),
        "美团": ("美團", "Meituan"), "拼多多": ("拼多多", "Pinduoduo"), "高德地图": ("高德地圖", "AMap"),
        "知乎": ("知乎", "Zhihu"), "哔哩哔哩": ("嗶哩嗶哩", "Bilibili")]

    /// Informal aliases mapped to a canonical key in `aliases`.
    private static let synonyms: [String: String] = [
        "推特": "X", "twitter": "X", "x": "X", "x.com": "X",
        "企微": "企业微信", "wecom": "企业微信", "wxwork": "企业微信",
        "wx": "微信", "xhs": "小红书", "b站": "哔哩哔哩", "bstation": "哔哩哔哩",
        "高德": "高德地图", "yt": "YouTube", "tg": "Telegram"
    ]

    static func hant(_ s: String) -> String { s.applyingTransform(StringTransform(rawValue: "Hans-Hant"), reverse: false) ?? s }
    static func hans(_ s: String) -> String { s.applyingTransform(StringTransform(rawValue: "Hant-Hans"), reverse: false) ?? s }

    /// Canonical name (resolving informal synonyms like 推特/Twitter -> X).
    static func canonical(_ name: String) -> String { base(name) }

    /// The Simplified name this one stands for: itself, its character conversion, or the name whose alias it is.
    private static func base(_ name: String) -> String {
        let key = AppPlaces.normalized(name)
        if let syn = synonyms[key] { return syn }
        let simple = hans(name)
        if let syn = synonyms[AppPlaces.normalized(simple)] { return syn }
        if aliases[simple] != nil { return simple }
        return aliases.first { AppPlaces.normalized($0.value.en) == key || $0.value.tw.map(AppPlaces.normalized) == key }?.key ?? simple
    }

    /// Every form the phone may show, the given one first.
    static func variants(_ name: String) -> [String] {
        let b = base(name), alias = aliases[b]
        var out: [String] = []
        for v in [b, name, alias?.tw, hant(b), alias?.en].compactMap({ $0 }) where !v.isEmpty && !out.contains(v) { out.append(v) }
        return out
    }

    /// The form to type into Search: the phone's own language.
    /// D218: a name in plain letters (WeChat, Safari, JD), which the board's own keyboard types as it is.
    static func plainLetters(_ s: String) -> Bool {
        !s.isEmpty && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == " ") }
    }

    static func searchName(_ name: String, language: String = Locale.preferredLanguages.first ?? "") -> String {
        let b = base(name), alias = aliases[b], l = language.lowercased()
        // An app that has one name everywhere, asked for by it: "Safari" was typed as 瀏覽器 (over USB, 11-09).
        if let alias, alias.tw == nil, alias.en.lowercased() == name.lowercased() { return name }
        if l.hasPrefix("zh-hant") || l.hasPrefix("zh-tw") || l.hasPrefix("zh-hk") || l.hasPrefix("zh-mo") { return alias?.tw ?? hant(b) }
        // Matching English and Traditional labels do not imply the Simplified label is English.
        // X is already its own canonical key, while Safari is filed under the generic browser key.
        if l.hasPrefix("zh") { return b == "浏览器" ? "Safari" : b }
        if let alias, alias.tw == alias.en, plainLetters(alias.en) { return alias.en }
        if l.hasPrefix("en") { return alias?.en ?? name }
        return name
    }

    /// 254: ordered Spotlight search queries for `name`.
    /// On Chinese iOS Spotlight, typing single-letter "X" collides with Pinyin initials (相机/小红书/闲鱼) and gets eaten
    /// by Pinyin IME, whereas "Twitter" uniquely resolves to the installed X app as Top Hit!
    static func spotlightQueries(_ name: String, language: String = Locale.preferredLanguages.first ?? "") -> [String] {
        let c = canonical(name)
        if c == "X" { return ["Twitter", "X"] }
        let primary = searchName(name, language: language)
        var out = [primary]
        if let alias = aliases[c]?.en, !alias.isEmpty, !out.contains(alias) { out.append(alias) }
        if !name.isEmpty, !out.contains(name) { out.append(name) }
        return out
    }
}

extension AppModel {
    /// Opens `name` the fastest sure way: its learned Home Screen spot, else the first Home Screen pages read for its
    /// label (and learned), else Search typed by Lan Agent's keyboard. True once a tap or search opened something;
    /// the agent's next look checks it is the right app. Opening Clock took the model ~20 steps (logs 11-08: pinyin
    /// typed 始终 for 时钟, then Google results, then the App Store).
    func openApp(_ name: String) async throws -> Bool {
        if try await openAppNow(name) {
            AppPlaces.noteOpened(name)
            return true
        }
        if AppPlaces.wasOpened(name) { throw DeviceError(message: "\(name) did not open this time, but it is on this phone") }
        return false
    }

    private func openAppNow(_ name: String) async throws -> Bool {
        let started = now()
        defer { DebugLog.write(String(format: "open %@: %.1f s", name, now() - started)) }
        // 253 (owner 12-11): if Pilot happens to be in the foreground, URL scheme opens the app in <0.5 s.
        if UIApplication.shared.applicationState == .active, let schemeURL = AppURLSchemes.url(for: name) {
            let opened = await UIApplication.shared.open(schemeURL)
            if opened {
                DebugLog.write("open \(name): direct URL scheme \(schemeURL.absoluteString)")
                await feed.settled(quiet: 0.45, least: 0.15, most: 2.5)
                return true
            }
        }
        // The page goHome read to know it was home is the page in front: no second look (build 116).
        var rows: [[CandidatePicker.Piece]]
        if let seen = try await pointer.goHomeRows() {
            rows = seen
        } else {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard let read = await homeRows(top: 0.02) else { return try await bySearch(name) }
            rows = read
        }
        // D105: an icon tapped twice for nothing the last time: Search this time (the icon again next time).
        if AppPlaces.takeSearchFirst(name) {
            DebugLog.write("open \(name): its icon was missed last time; Search this time")
            if try await bySearch(name) { return true }
            AppPlaces.noteIcon(name, missed: false)
            guard let read = await homeRows(top: 0.02) else { return false }
            rows = read
        }
        // D21: A name is tapped as an icon only on a page that looks like the Home Screen.
        if AppPlaces.looksLikeHome(rows) {
            if let spot = AppPlaces.label(name, in: rows),
               try await tapIcon(spot, name: name, on: "the page in front") { return true }
            // Passively remember the visible page without swiping.
            if let current = AppPlaces.page(showing: rows) {
                AppPlaces.learnPage(current, rows)
            } else if !AppPlaces.mapped {
                AppPlaces.learnPage(0, rows)
            }
            // Fast jump ONLY when the app is remembered on a nearby Home Screen page (<= 2 swipes).
            if let target = AppPlaces.page(of: name), let current = AppPlaces.page(showing: rows),
               target != current, abs(target - current) <= 2 {
                for _ in 0..<abs(target - current) {
                    try await swipePage(next: target > current)
                }
                if let now = await homeRows(top: 0.02), let spot = AppPlaces.label(name, in: now),
                   try await tapIcon(spot, name: name, on: "page \(target + 1), as remembered") {
                    AppPlaces.found(name)
                    return true
                }
                if AppPlaces.missed(name) >= 2 {
                    AppPlaces.forget(name)
                    AppPlaces.found(name)
                }
                try await pointer.goHome()
            }
        }
        // 253 (owner 12-11: 「竟然滑了几遍屏幕找不到X，然后才去搜…秒开任何软件」):
        // Never waste 25-45 s running full-screen page scanning (mapHomeScreen) mid-task!
        // When an app is not on the current page or a nearby remembered page, jump straight to fast Spotlight Search (~3 s).
        return try await bySearch(name)
    }

    /// Search; the pages only when Search itself would not work. An app Search does not list is not on the phone (a made-up
    /// name spent 248 s on Search, Safari's suggestions and the pages, over USB 11-09).
    private func bySearch(_ name: String) async throws -> Bool {
        switch try await openBySearch(name) {
        case .opened: return true
        case .absent:
            try await pointer.goHome()
            return false
        case .unusable: return try await openFromPages(name, lastResort: true)  // D74: nothing after it
        }
    }

    /// Read every Home Screen page once: to the leftmost, then right up to the App Library.
    private func mapHomeScreen() async throws {
        let began = now()
        for _ in 0..<8 {
            try await swipePage(next: false)
            guard let rows = await homeRows(top: 0.02) else { return }
            if !AppPlaces.looksLikeHome(rows) {  // Today's widgets, left of the first page
                try await swipePage(next: true)
                break
            }
        }
        var page = 0
        while page < 12 {
            guard var rows = await homeRows(top: 0.02) else { return }
            if !AppPlaces.inLibrary(rows), !AppPlaces.looksLikeHome(rows) {  // still sliding?
                try? await Task.sleep(nanoseconds: 800_000_000)
                guard let again = await homeRows(top: 0.02) else { return }
                rows = again
            }
            if AppPlaces.inLibrary(rows) || !AppPlaces.looksLikeHome(rows) {
                try await swipePage(next: false)
                break
            }
            AppPlaces.learnPage(page, rows)
            page += 1
            try await swipePage(next: true)
        }
        // 131 (g4): a read that got no page left "mapped" set, and with no name known every app went through Search for
        // the three days until the next read. Only a read that got a page counts.
        if page > 0 { AppPlaces.mapped = true }
        DebugLog.write(String(format: "open: %ld Home Screen page(s) read, %ld names known, %.1f s", page, AppPlaces.count, now() - began))
    }

    /// To the next page, and until it has stopped sliding: a page read in mid-slide was missed (page 3, over USB 11-09).
    private func swipePage(next: Bool) async throws {
        // From the margin: a press on an icon can open it (a swipe from an App Library tile opened Pinduoduo, 11-09).
        try await pointer.swipe(next ? 0.97 : Pointer.leftMargin, 0.5, next ? 0.15 : 0.85, 0.5, hold: false)
        try? await Task.sleep(nanoseconds: 350_000_000)
        await feed.settled(quiet: 0.3, least: 0.1, most: 1.5)
    }

    /// Only when Search would not work (no keyboard came): the pages to the right up to the App Library, then to the left.
    private func openFromPages(_ name: String, lastResort: Bool = false) async throws -> Bool {
        try await pointer.goHome()
        var (sawHome, readFailed) = (false, false)
        paging: for next in [true, false] {
            for _ in 0..<6 {
                try await swipePage(next: next)
                guard let rows = await homeRows(top: 0.02) else { readFailed = true; break paging }
                if let spot = AppPlaces.label(name, in: rows), !AppPlaces.inLibrary(rows) {
                    return try await tapIcon(spot, name: name, on: "a page, paging")
                }
                if AppPlaces.looksLikeHome(rows) || AppPlaces.inLibrary(rows) { sawHome = true }
                if AppPlaces.inLibrary(rows) || !AppPlaces.looksLikeHome(rows) { break }  // the App Library, or Today's widgets
            }
        }
        // D74, h06 on 138: Codex tapped JD on the Home Screen and 京东 opened; it then said "open 京东", home did not come
        // back (its search box was taken for a search screen six times over), Search took no name, and the pages "read"
        // were 京东's own: the app was "not on this phone", the owner was asked to install it, and the task ended. Only
        // pages that were read and looked like the Home Screen say an app is not there.
        guard !lastResort || Self.absentFromPages(sawHome: sawHome, readFailed: readFailed) else {
            throw DeviceError(message: Self.noHomeToLookIn(name))
        }
        return false
    }

    static func absentFromPages(sawHome: Bool, readFailed: Bool) -> Bool { sawHome && !readFailed }

    static func noHomeToLookIn(_ name: String) -> String {
        name + " did not open this time: the Home Screen did not come up to look for it (Search took no name, and no Home "
            + "Screen page was read), which does not mean it is not on this phone. If it is the app in front, go on in it; "
            + "otherwise go home and open it again."
    }

    /// True once the app has left the Home Screen: a tap that missed reported success, and the model then found itself on
    /// the Home Screen (8 of 27 opens, over USB 11-09). A second try goes through the eye.
    private func tapIcon(_ label: CGPoint, name: String, on place: String) async throws -> Bool {
        DebugLog.write("open \(name): \(place)")
        let icon = AppPlaces.icon(above: label)
        for aimed in [false, true] {
            try stopIfBlind(name)
            let home = feed.frame.flatMap(Vision.look)
            pointer.lastArrival = nil
            try await pointer.tap(icon.x, icon.y, aim: aimed)
            if await Self.leftHome(home, within: 0.9, look: { [weak self] in self?.feed.frame.flatMap(Vision.look) }) {
                // A whole new screen within the 0.9 s it used to wait: the app is coming up, no need to read the page.
                await feed.settled(quiet: 0.45, least: 0.15, most: 2.5)
                AppPlaces.noteIcon(name, missed: false)
                return true
            }
            guard let rows = await homeRows(top: 0.02), AppPlaces.looksLikeHome(rows), AppPlaces.label(name, in: rows) != nil else {
                await feed.settled(quiet: 0.45, least: 0.15, most: 2.5)  // an app coming up: the model looks at it once it has
                AppPlaces.noteIcon(name, missed: false)
                return true
            }
            DebugLog.write("open \(name): still on the Home Screen after the tap")
            // 267 (the same days: the grey pointer not seen on the wallpaper, the icon missed twice by reckoning, 10 s gone
            // before Search was asked): a tap whose pointer was not seen is not made again; Search needs no pointer
            if !aimed, let eye = pointer.lastArrival, eye != .onTarget { break }
        }
        AppPlaces.noteIcon(name, missed: true)
        return false
    }

    /// Whether the screen became another one than `home` (a look of the Home Screen) within `within` s, checked every
    /// 0.15 s. Opening an app waited 0.9 s and then read the page to see it had gone (build 115: ~2.9 s from the tap).
    /// A pointer or a badge moves too few cells to count. Unknown (no look): false, and the page is read as before.
    static func leftHome(_ home: [UInt8]?, within: Double, look: () -> [UInt8]?) async -> Bool {
        guard let home else {
            try? await Task.sleep(nanoseconds: UInt64(within * 1e9))
            return false
        }
        let started = now()
        while now() - started < within {
            try? await Task.sleep(nanoseconds: 150_000_000)
            if let shown = look(), !Vision.sameScreen(home, shown) { return true }
        }
        return false
    }

    private enum SearchOutcome { case opened, absent, unusable }

    private func openBySearch(_ name: String) async throws -> SearchOutcome {
        // Measured over USB 11-09: Cmd+Space opens Search from the Home Screen (not from inside an app), its last words
        // selected and with the keyboard last used. The pill or a pull down only if it does not come.
        try await pointer.key("cmd+space")
        try? await Task.sleep(nanoseconds: 350_000_000)
        // D20: slow-phone retry loop preserved (up to 1.8 s), while fast phones proceed in 0.35 s.
        var shown = await homeRows(top: 0.02)
        let askedAt = now()
        while let rows = shown, !AppPlaces.inSearch(rows), !AppPlaces.keyboardShown(rows), now() - askedAt < 1.8 {
            try? await Task.sleep(nanoseconds: 250_000_000)
            shown = await homeRows(top: 0.02)
        }
        if let rows = shown, !AppPlaces.inSearch(rows), !AppPlaces.keyboardShown(rows) {
            DebugLog.write("open \(name): Cmd+Space brought no Search; the pill or a pull down")
            if let pill = AppPlaces.searchPill(in: rows) {
                try await pointer.tap(pill.x, pill.y)
            } else {
                try await pointer.swipe(0.5, 0.3, 0.5, 0.55, hold: false)
            }
            try? await Task.sleep(nanoseconds: 550_000_000)
        }

        try stopIfBlind(name)  // 267: nothing typed into what is not seen
        // 254: try ordered Spotlight queries (e.g. ["Twitter", "X"] for X; primary + English fallback for others).
        // Scan FULL Spotlight screen (bottom: 0.98) so hardware-keyboard bottom search bar ("X — 打开") is NEVER cropped off!
        let queries = AppNames.spotlightQueries(name)
        for (qIdx, typed) in queries.enumerated() {
            if typed != name { DebugLog.write("open \(name): searching for \(typed) (try \(qIdx + 1)/\(queries.count))") }
            // Short 1-3 letter ASCII queries (e.g. "X", "JD", "QQ") get hijacked by Chinese Pinyin IME when typed via
            // raw hardware HID; use LanAgentKeyboard first for short/Chinese queries, hardware typeQuick for >=4-char ASCII.
            var usedBoardTyping = false
            if AppNames.plainLetters(typed) && typed.count >= 4 {
                try await pointer.key("cmd+a")
                try await pointer.key("backspace")
                try await pointer.typeQuick(typed)
                usedBoardTyping = true
            } else {
                if await showLanAgentKeyboard() {
                    try await pointer.key("cmd+a")
                    try await pointer.key("backspace")
                    if !(await keyboardBridge.type(typed, enter: false, within: 3.5)) {
                        if AppNames.plainLetters(typed) {
                            try await pointer.typeQuick(typed)
                            usedBoardTyping = true
                        } else if qIdx + 1 == queries.count {
                            DebugLog.write("open \(name): Search did not take the name")
                            return .unusable
                        } else {
                            continue
                        }
                    }
                } else if AppNames.plainLetters(typed) {
                    try await pointer.key("cmd+a")
                    try await pointer.key("backspace")
                    try await pointer.typeQuick(typed)
                    usedBoardTyping = true
                } else {
                    DebugLog.write("open \(name): Search did not take the name")
                    return .unusable
                }
            }

            try? await Task.sleep(nanoseconds: 450_000_000)
            var rows: [[CandidatePicker.Piece]] = []
            if let frame = await freshFrame() { rows = await CandidatePicker.rowsOffMain(in: frame, top: 0.02, bottom: 0.98) }
            let waitBudget = qIdx == 0 ? 3.5 : 2.5
            let waitedFrom = now()
            while !AppPlaces.returnOpens(rows),
                  AppPlaces.searchResult(name, in: rows) == nil,
                  AppPlaces.topHitAppSpot(in: rows) == nil,
                  now() - waitedFrom < waitBudget {
                try? await Task.sleep(nanoseconds: 250_000_000)
                if let frame = await freshFrame() { rows = await CandidatePicker.rowsOffMain(in: frame, top: 0.02, bottom: 0.98) }
            }
            if now() - waitedFrom >= 0.4 { DebugLog.write(String(format: "open %@: Search's results looked for %.1f s more", name, now() - waitedFrom)) }

            try stopIfBlind(name)
            var usedReturn = false, tappedTop = false
            if let spot = AppPlaces.topRowIcon(name, in: rows) {  // 267: its icon in the first row, before any Return
                try await pointer.tap(spot.x, spot.y)
                tappedTop = true
                DebugLog.write("open \(name): tapped its icon in Search's first row (\(typed))")
            } else if AppPlaces.returnOpens(rows) {
                if !usedBoardTyping && keyboardBridge.onScreen() {
                    if await !keyboardBridge.type("", enter: true, within: 1.5) { try await pointer.key("enter") }
                } else {
                    try await pointer.key("enter")
                }
                usedReturn = true
                DebugLog.write("open \(name): Return, Search says it opens (\(typed))")
            } else if let spot = AppPlaces.searchResult(name, in: rows) {
                try await pointer.tap(spot.x, spot.y)
                DebugLog.write("open \(name): tapped its Search result (\(typed))")
            } else if let topHit = AppPlaces.topHitAppSpot(in: rows) {
                try await pointer.tap(topHit.x, topHit.y)
                DebugLog.write("open \(name): tapped Top Hit card under 最佳搜索结果 (\(typed))")
            } else {
                DebugLog.write("open \(name): no Search match for \(typed)")
                continue
            }

            try? await Task.sleep(nanoseconds: 550_000_000)
            var looked = await homeRows(top: 0.02)
            // 267 (Pilot 257 on the owner's iPhone 12-24 and 12-25: WeChat's 「打開」 shown in Search's field, Return, and
            // Search still there; the pointer then went for the name under the icon, and opening WeChat took 26 to 33 s.
            // Measured 12-27 over the cable: the first Return after the words does nothing, the second opens it): the
            // icon missed or Return passed over, Return while Search still says that it opens the app, twice in all
            var returns = usedReturn ? 1 : 0
            while usedReturn || tappedTop, returns < 2, let shown = looked, Self.returnAgain(shown) {
                DebugLog.write("open \(name): Search still there; Return")
                try await pointer.key("enter")
                returns += 1
                try? await Task.sleep(nanoseconds: 700_000_000)
                looked = await homeRows(top: 0.02)
            }
            if let after = looked, AppPlaces.inSearch(after) || AppPlaces.looksLikeHome(after) {
                if usedReturn, AppPlaces.inSearch(after),
                   let spot = AppPlaces.searchResult(name, in: after) ?? AppPlaces.searchResult(name, in: rows) ?? AppPlaces.topHitAppSpot(in: after) ?? AppPlaces.topHitAppSpot(in: rows) {
                    DebugLog.write("open \(name): Return did not open it; tapping Search result directly")
                    try await pointer.tap(spot.x, spot.y)
                    try? await Task.sleep(nanoseconds: 550_000_000)
                    if let afterTap = await homeRows(top: 0.02), AppPlaces.inSearch(afterTap) || AppPlaces.looksLikeHome(afterTap) {
                        DebugLog.write("open \(name): Search still up after tapping \(typed)")
                        continue
                    }
                } else {
                    DebugLog.write("open \(name): Search still up after opening \(typed)")
                    continue
                }
            }
            await feed.settled(quiet: 0.45, least: 0.15, most: 2.5)
            return .opened
        }
        DebugLog.write("open \(name): not in Search's results after \(queries)")
        return .absent
    }

    /// 267: whether Return is pressed once more: Search is still in front and its field still says that Return opens the app.
    static func returnAgain(_ rows: [[CandidatePicker.Piece]]) -> Bool { AppPlaces.inSearch(rows) && AppPlaces.returnOpens(rows) }

    /// 267: an app is not opened by a picture that is no longer the screen (VideoFeed.blind).
    private func stopIfBlind(_ name: String) throws {
        guard feed.blind else { return }
        DebugLog.write("open \(name): the system has sent no picture for over \(Int(VideoFeed.blindAfter)) s; stopped, nothing typed or clicked")
        throw DeviceError(message: "手机暂时没有送来画面（可能有系统弹窗），先停手，没有继续点")
    }

    private func homeRows(top: Double = 0.07) async -> [[CandidatePicker.Piece]]? {
        guard let frame = await freshFrame() else { return nil }
        return await CandidatePicker.rowsOffMain(in: frame, top: top, bottom: 1)
    }
}
