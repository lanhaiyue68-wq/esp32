import Foundation

/// 268 (大藍 267, 12-28, twice in one day over the server): a ten-day forecast names each weekday twice at its ends. Asked on a
/// Monday for tomorrow, it told the second 週二 (11°–13°, 60 %; tomorrow was 14°–20°, none); asked for today, the 55 % of the
/// next 週一. Which date each row is, is worked out here and said beside the page's text; a note or an answer about one day that
/// holds another row's figures is refused, with the right row's.
@MainActor enum ForecastDays {
    struct Row: Equatable { var label: String; var offset: Int; var y: Double; var low: Int?; var high: Int?; var rain: Int? }

    private static let week = ["日", "一", "二", "三", "四", "五", "六"]
    private static func all(_ pattern: String, _ text: String, _ group: Int = 0) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: group)) }
    }
    private static func weekday(_ d: Date, _ cal: Calendar) -> Int { cal.component(.weekday, from: d) - 1 }

    /// The rows of a forecast on this page, top first, each with how many days after today it is; [] when the page has none,
    /// or when it cannot be told for sure.
    static func rows(_ page: [[CandidatePicker.Piece]], today: Date, calendar cal: Calendar = .current) -> [Row] {
        let pieces = page.flatMap { $0 }
        let now = weekday(today, cal)
        var found: [(day: Int?, label: String, box: CGRect)] = []
        for p in pieces where p.box.midX < 0.32 {
            let t = AppNames.hans(p.text).filter { !$0.isWhitespace }
            if t.hasPrefix("今天") { found.append((nil, "今天", p.box)); continue }
            guard let w = all("^(?:周|星期)([日天一二三四五六])", t, 1).first, let n = week.firstIndex(of: w == "天" ? "日" : w) else { continue }
            found.append((n, "周" + week[n], p.box))
        }
        found.sort { $0.box.midY < $1.box.midY }
        guard found.count >= 4, let x = found.first?.box.minX, found.allSatisfy({ abs($0.box.minX - x) < 0.06 }) else { return [] }
        // the days follow one another; else it is no such list (a week's timetable, a page of chats)
        for (a, b) in zip(found, found.dropFirst()) where ((b.day ?? now) - (a.day ?? now) + 7) % 7 != 1 { return [] }
        let first: Int
        if let at = found.firstIndex(where: { $0.day == nil }) {
            first = -at
        } else {  // scrolled down, 「今天」 above the page: today's own row never bears its weekday's name
            let after = ((found[0].day ?? now) - now + 7) % 7
            first = after == 0 ? 7 : after
        }
        guard first >= -1, first + found.count <= 11 else { return [] }
        return found.enumerated().map { i, f in
            let band = pieces.filter { $0.box.midX > f.box.maxX - 0.01 && abs($0.box.midY - f.box.midY) < 0.026 }.sorted { $0.box.midX < $1.box.midX }
            let text = band.map(\.text).joined(separator: " ")
            let degrees = all("(-?\\d{1,2})\\s*[°º˚]", text, 1).compactMap { Int($0) }
            return Row(label: f.label, offset: first + i, y: Double(f.box.midY), low: degrees.count > 1 ? degrees.first : nil,
                       high: degrees.count > 1 ? degrees.last : nil, rain: all("(\\d{1,3})\\s*[%％]", text, 1).first.flatMap { Int($0) })
        }
    }

    static func date(_ offset: Int, today: Date, calendar cal: Calendar = .current) -> String {
        let d = cal.date(byAdding: .day, value: offset, to: today) ?? today
        return "\(cal.component(.month, from: d))月\(cal.component(.day, from: d))日 周\(week[weekday(d, cal)])"
    }

    /// One day's own page of iOS Weather (天氣狀況: a week's strip, the date in full, then the day's figures large).
    struct Day: Equatable { var offset: Int; var high: Int; var low: Int; var shown: String }

    private static func plain(_ text: String) -> String {
        var t = AppNames.hans(text).filter { !$0.isWhitespace }
        for dash in ["−", "–", "—", "－", "﹣"] { t = t.replacingOccurrences(of: dash, with: "-") }
        return t
    }

    /// 272 (大藍 271, 12-28 16:14 and 16:19, both times it was asked): the page of 12月30日 says 「3°-6°」, the high and beside it
    /// the low of minus six. The model took the minus for "to" and told 最高 6° 最低 3°; the next page's 「-5°-12°」 it noted the
    /// wrong way round. The phone's own text recognition had both right every time (14 looks of 14). nil: no such page, or
    /// its figures cannot be told for sure.
    static func dayPage(_ page: [[CandidatePicker.Piece]], today: Date, calendar cal: Calendar = .current) -> Day? {
        let pieces = page.flatMap { $0 }
        for p in pieces where p.box.midY < 0.4 {
            let t = plain(p.text)
            guard t.range(of: "^\\d{4}年\\d{1,2}月\\d{1,2}日(?:周|星期)", options: .regularExpression) != nil else { continue }
            let n = all("\\d+", t).compactMap { Int($0) }
            guard n.count >= 3, let date = cal.date(from: DateComponents(year: n[0], month: n[1], day: n[2])),
                  let offset = cal.dateComponents([.day], from: cal.startOfDay(for: today), to: cal.startOfDay(for: date)).day,
                  (0...10).contains(offset) else { continue }
            for q in pieces where q.box.midX < 0.45 && q.box.midY > p.box.midY + 0.02 && q.box.midY < p.box.midY + 0.13 {
                let s = plain(q.text)
                let pair = "(-?\\d{1,2})[°º˚](-?\\d{1,2})[°º˚]"
                if s.range(of: "^" + pair + "$", options: .regularExpression) != nil,
                   let high = all(pair, s, 1).first.flatMap({ Int($0) }), let low = all(pair, s, 2).first.flatMap({ Int($0) }), high >= low {
                    return Day(offset: offset, high: high, low: low, shown: q.text)
                }
                if let high = labelled("最高", s), let low = labelled("最低", s), high >= low {
                    return Day(offset: offset, high: high, low: low, shown: q.text)
                }
            }
        }
        return nil
    }

    /// The degrees said right after a word: 「最低气温 -5°」 -> -5.
    private static func labelled(_ word: String, _ text: String) -> Int? {
        all(word + "[^\\d\\-最°º˚]{0,8}(-?\\d{1,2})(?:[°º˚]|度)", text, 1).first.flatMap { Int($0) }
    }

    /// The days a text speaks of, as days after today.
    private static func days(in t: String, today: Date, _ cal: Calendar) -> Set<Int> {
        var asked = Set<Int>()
        for (word, n) in [("今天", 0), ("今日", 0), ("明天", 1)] where t.contains(word) { asked.insert(n) }
        if t.replacingOccurrences(of: "大后天", with: "").contains("后天") { asked.insert(2) }
        for i in 0..<11 {
            let d = cal.date(byAdding: .day, value: i, to: today) ?? today
            let m = cal.component(.month, from: d), n = cal.component(.day, from: d)
            // 12月30日, and as the model writes it in its notes (272): 12/30, 2026-12-30
            if t.range(of: "(?<!\\d)0?\(m)(?:月0?\(n)日|[/-]0?\(n)(?![\\d°º˚度%％/-]))", options: .regularExpression) != nil { asked.insert(i) }
        }
        return asked
    }

    /// Why a text about the day whose own page this is cannot stand: its high or low is not the page's.
    private static func dayMismatch(_ text: String, _ day: Day, today: Date, _ cal: Calendar) -> String? {
        let t = plain(text).replacingOccurrences(of: "零下", with: "-")
        guard days(in: AppNames.hans(text), today: today, cal) == [day.offset] else { return nil }
        // 「最高/最低：3°/-6°」: which is which is not said beside the figures
        let apart = t.range(of: "最高[^\\d\\-]{0,6}最低|最低[^\\d\\-]{0,6}最高", options: .regularExpression) == nil
        let high = apart ? labelled("最高", t) : nil, low = apart ? labelled("最低", t) : nil
        let wrong: Bool
        if high != nil || low != nil {
            wrong = (high ?? day.high) != day.high || (low ?? day.low) != day.low
        } else {
            let said = Set(all("(-?\\d{1,2})(?:[°º˚]|度)", t, 1).compactMap { Int($0) })
            wrong = said.count >= 2 && !(said.contains(day.high) && said.contains(day.low))
        }
        guard wrong else { return nil }
        return "Refused: this is the page of \(date(day.offset, today: today, calendar: cal)) and it says “\(day.shown)”: high \(day.high)°, low \(day.low)°. "
            + "The high stands first, the low after it; a “-” before a number is its minus sign, not “to”. Give those two."
    }

    /// Said beside the page's text.
    static func note(_ page: [[CandidatePicker.Piece]], today: Date, calendar cal: Calendar = .current) -> String? {
        let list = rows(page, today: today, calendar: cal)
        if list.isEmpty, let d = dayPage(page, today: today, calendar: cal) {  // 272
            return "This is the page of \(date(d.offset, today: today, calendar: cal)): “\(d.shown)” means high \(d.high)°, low \(d.low)° "
                + "(a “-” before a number is its minus sign, not “to”)."
        }
        guard !list.isEmpty else { return nil }
        let days = list.map { r -> String in
            let name = [0: ", today", 1: ", tomorrow", 2: ", the day after tomorrow"][r.offset] ?? (r.offset >= 7 ? ", NEXT week" : "")
            return "“\(r.label)” at y \(Int((r.y * 1000).rounded())) = \(date(r.offset, today: today, calendar: cal))\(name)"
        }
        return "The dates of this forecast's rows, worked out from today (\(date(0, today: today, calendar: cal))): " + days.joined(separator: "; ")
            + ". A weekday's name can stand here twice: the lower one is next week's. Take a day's figures from its own row only"
            + (list.contains { $0.offset == 0 } ? "." : "; today's row is above, scroll up for it.")
    }

    /// Whether a text gives a day's weather at all (cheap: before the page is read for it).
    static func speaks(_ text: String) -> Bool {
        let t = AppNames.hans(text)
        return t.range(of: "[°º˚％%度]", options: .regularExpression) != nil
            && t.range(of: "今天|今日|明天|后天|\\d{1,2}月\\d{1,2}日|\\d{1,2}[/-]\\d{1,2}(?![\\d°º˚度%％])", options: .regularExpression) != nil
    }

    /// Why a text about one day cannot stand: its figures are another row's. nil: they are its own, or it cannot be told.
    static func mismatch(_ text: String, rows page: [[CandidatePicker.Piece]], today: Date, calendar cal: Calendar = .current) -> String? {
        let list = rows(page, today: today, calendar: cal)
        if list.isEmpty, let d = dayPage(page, today: today, calendar: cal) { return dayMismatch(text, d, today: today, cal) }  // 272
        guard !list.isEmpty else { return nil }
        let t = AppNames.hans(text)
        let asked = days(in: t, today: today, cal)
        guard asked.count == 1, let day = asked.first else { return nil }  // two days in one text: not told apart here
        let own = list.first { $0.offset == day }
        let rain = Set(all("(\\d{1,3})\\s*[%％]", t, 1).compactMap { Int($0) })
        let degrees = Set(all("(-?\\d{1,2})\\s*(?:[°º˚]|度)", t, 1).compactMap { Int($0) })
        func told(_ r: Row) -> Bool {
            guard let low = r.low, let high = r.high else { return false }
            return degrees.contains(low) && degrees.contains(high)
        }
        let others = list.filter { $0.offset != day }
        var wrong: Row?
        if let p = rain.first(where: { $0 > 0 && $0 != own?.rain }) { wrong = others.last { $0.rain == p } }
        if wrong == nil, degrees.count >= 2, own.map({ told($0) }) != true { wrong = others.last { told($0) } }
        guard let w = wrong else { return nil }
        let when = date(day, today: today, calendar: cal)
        var right = "The row of \(when) is not on this page: scroll up to it and read its figures there."
        if let r = own {
            let figures = r.low == nil ? "read its figures there" : "\(r.low ?? 0)° to \(r.high ?? 0)°"
            let wet = r.rain == nil ? ", no chance of rain shown" : ", rain \(r.rain ?? 0)%"
            right = "The row of \(when) is “\(r.label)” at y \(Int((r.y * 1000).rounded())): " + figures + wet + "."
        }
        return "Refused: these figures are the row “\(w.label)” of \(date(w.offset, today: today, calendar: cal)), not \(["today", "tomorrow"].indices.contains(day) ? ["today", "tomorrow"][day] : "that day"). " + right + " Give that row's."
    }
}
