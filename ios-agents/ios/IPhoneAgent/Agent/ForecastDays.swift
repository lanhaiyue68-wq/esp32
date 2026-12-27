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

    /// Said beside the page's text.
    static func note(_ page: [[CandidatePicker.Piece]], today: Date, calendar cal: Calendar = .current) -> String? {
        let list = rows(page, today: today, calendar: cal)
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
        return t.range(of: "[°º˚％%度]", options: .regularExpression) != nil && t.range(of: "今天|今日|明天|后天|\\d{1,2}月\\d{1,2}日", options: .regularExpression) != nil
    }

    /// Why a text about one day cannot stand: its figures are another row's. nil: they are its own, or it cannot be told.
    static func mismatch(_ text: String, rows page: [[CandidatePicker.Piece]], today: Date, calendar cal: Calendar = .current) -> String? {
        let list = rows(page, today: today, calendar: cal)
        guard !list.isEmpty else { return nil }
        let t = AppNames.hans(text)
        var asked = Set<Int>()
        for (word, n) in [("今天", 0), ("今日", 0), ("明天", 1)] where t.contains(word) { asked.insert(n) }
        if t.replacingOccurrences(of: "大后天", with: "").contains("后天") { asked.insert(2) }
        for i in 0..<11 { if t.contains(date(i, today: today, calendar: cal).components(separatedBy: " ")[0]) { asked.insert(i) } }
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
