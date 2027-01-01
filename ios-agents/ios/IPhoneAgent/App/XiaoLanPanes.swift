import UIKit

/// 172 (user 11-25: "我要的是個微和企微都要守候…而且還是要同時兩個都守候"): on the iPad 小藍 watches WeChat and WeCom
/// side by side (iPadOS windowed apps, two tiles), the whole screen shared, both looked at on every pass.
///
/// Which side holds which app, and how wide each is, is read off every frame (user: "不是說每次都固定個人微信就是左邊";
/// "有時候可能左邊寬一些…中間都會有個縫"): the two windows are split at the gap between them, where the wallpaper shows,
/// and each window is told by its tab bar (WeChat: 通讯录 + 发现; WeCom: 工作台, or 邮件 + 文档). A window then reads like
/// a phone screen: everything here works on the window's own picture (its fractions 0–1), and taps are mapped back.
/// Measured on the customer's iPad 9 (11-25, 960 x 1280 frames): the gap 0.494–0.503 wide, the windows from the top to
/// 0.898 (the Dock below); the list title band ~0.058 of the window, row titles from 0.18–0.21 across, the red mark on
/// the avatar's top-right corner ~0.03–0.04 left of and ~0.01 above the title's middle.
/// 230: when what Echo's own page shows (an order line's state, its orders waiting, the watch's words, the count read)
/// last changed — its redraw is Echo's, not a hand's (XiaoLanPanes.ownChange).
enum EchoPage {
    static var changedAt = 0.0
    static func changed() { changedAt = Date().timeIntervalSince1970 }
}

@MainActor enum XiaoLanPanes {
    /// 251 (owner 12-11): consecutive back-click pointer failures; at 2 the pointer is looked for anew (274: PadPlan's table is kept).
    static var backFailStreak = 0

    /// Whether the field is emptied (cmd+a, backspace, 0.6 s) before the text is typed. Not quoted: emptied, unless the
    /// send follows my line just sent to this chat (246: its return emptied it). Quoted: only a WeCom field holding its
    /// 「@name」 (198, 193 N74: elsewhere the backspace would take the quote off).
    nonisolated static func clearsField(quoted: Bool, followOn: Bool, wework: Bool, atInField: Bool, weComGroup: Bool) -> Bool {
        quoted ? wework && (atInField || weComGroup) : !followOn
    }

    typealias Piece = CandidatePicker.Piece
    enum View: Equatable { case list, chat(String), unknown }

    /// 268: where a window stood when its back arrow last took 小藍 to the list; kept over a restart. A click that did not
    /// is done over from there, not a second time on the same spot.
    enum BackSpot {
        static let key = "backWorkedAtV1"
        static func worked(_ r: CGRect, side: Int, in d: UserDefaults = .standard) {
            var all = d.dictionary(forKey: key) as? [String: [Double]] ?? [:]
            let v = [Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)]
            if all["\(side)"] != v { all["\(side)"] = v; d.set(all, forKey: key) }
        }
        /// nil: never seen to work, or it is the spot just clicked (within 0.015 both ways), or the windows were moved
        /// since (their gap is elsewhere: a window stands where it stood while the gap does).
        static func instead(of r: CGRect, side: Int, in d: UserDefaults = .standard) -> CGRect? {
            guard let v = (d.dictionary(forKey: key) as? [String: [Double]])?["\(side)"], v.count == 4 else { return nil }
            let good = CGRect(x: v[0], y: v[1], width: v[2], height: v[3])
            guard abs(good.maxX - r.maxX) <= 0.01 else { return nil }
            return abs(good.minX - r.minX) > 0.015 || abs(good.minY - r.minY) > 0.015 ? good : nil
        }
    }

    // MARK: Windows

    /// The windows on the screen, left to right (fractions of the frame): two when a gap splits it, else the whole.
    static func windows(_ px: WatchOCR.Pixels) -> [CGRect] {
        let w = px.w, h = px.h
        guard w > 40, h > 40 else { return [CGRect(x: 0, y: 0, width: 1, height: 1)] }
        if !placesAsked { placesAsked = true; if lastGap == nil { recallPlaces(w: w, h: h) } }  // 288
        func luma(_ x: Int, _ y: Int) -> Int {
            let i = (y * w + x) * 4
            return (Int(px.bytes[i]) * 3 + Int(px.bytes[i + 1]) * 6 + Int(px.bytes[i + 2])) / 10
        }
        // A window's side edge: a sharp change at the same column all the way down (text and avatars never are).
        let ys = stride(from: 0.12, through: 0.85, by: 0.01).map { Int($0 * Double(h)) }
        func edge(_ x: Int) -> Double {
            Double(ys.filter { abs(luma(x, $0) - luma(x - 1, $0)) >= 30 }.count) / Double(ys.count)
        }
        // 268: and through its title bar (0.054–0.076 down), where no bubble and no picture of the page is
        let bar = stride(from: 0.054, through: 0.076, by: 0.0037).map { Int($0 * Double(h)) }
        func through(_ x: Int) -> Bool { bar.filter { abs(luma(x, $0) - luma(x - 1, $0)) >= 30 }.count * 10 >= bar.count * 6 }
        let lo = Int(0.12 * Double(w)), hi = Int(0.88 * Double(w))
        let scored = (lo..<hi).map { (x: $0, s: edge($0)) }.filter { $0.s >= 0.7 }
        // The gap: two such edges close together (the wallpaper between them, 0.3–4% of the width).
        var best: (a: Int, b: Int, s: Double)?
        // 268: two edges that go on through the title bars are the windows' own; only with none such, the others as before
        // (a long bubble's right side and its window's, 65 px apart, scored as the gap when no gap had been found yet)
        let whole = scored.filter { through($0.x) }
        let edges = whole.contains(where: { e in whole.contains { $0.x - e.x >= max(6, w * 6 / 1000) && $0.x - e.x <= w / 10 } }) ? whole : scored
        for e in edges {
            // 181 (user 11-25: "寬度他可能會自由調整…有時候左邊寬一些，有時候右邊寬一些"): the owner drags the windows;
            // the gap is wherever it is and may be wider than 180's 4% (now up to 10%).
            // 218 (Echo 217, 12-02 18:10 and 18:17, WeChat's album opened for a picture, three orders of three: the album
            // had grown a last row half empty, black against the dark wallpaper, so the windows' own gap scored 1.85 and
            // the two sides of ONE cell line, 3 px apart at 0.124–0.126, 1.92 — more than 212's 0.05 over — and WeChat's
            // window was cut at its first column again, 「＋面板的「照片」没打开相册」; on 1,168 frames kept from this iPad
            // every gap between the windows was 12 px wide, 9 px on 11-25): the wallpaper between two windows is 6 px
            // wide at least; the two sides of a thin line are no gap
            for f in edges where f.x - e.x >= max(6, w * 6 / 1000) && f.x - e.x <= w / 10 {
                let s = e.s + f.s
                if best == nil || s > best!.s { best = (e.x, f.x, s) }
            }
        }
        // 188 night (Echo 188, 11-27 06:58: WeCom on Douyin's web page, a video's still against its left edge, which read
        // sharp on 62% of the rows, under 0.7: no gap, one window; "a window is gone after the back arrow; watch stopped",
        // WeCom left on the page, and every order after found no window): the gap last found, one of its edges still
        // sharp nearly all the way and the other on 40% of the rows, is the gap still (it moves only when dragged)
        if best == nil, let last = lastGap, last.w == w, last.h == h, last.a >= 1, last.b < w {
            let (ea, eb) = (edge(last.a), edge(last.b))
            // 218 (Echo 217, 12-02 20:39 and 20:50, the two windows over Echo's own: WeCom's viewer opened on a photo that
            // fills the window edge to edge — grey tiles by a grey page showing through the gap, WeCom's edge sharp on
            // 36% of the rows (4% for a dark photo) — so no gap and 「one window」: the picture 「not opened」, two more
            // 「已经不在窗口里」, every reply 「屏幕上没有企业微信的窗口」, and the viewer left open for good; on that
            // evening's frames 92 of 770 had no pair, every one with the other window's edge at 0.99): the gap last
            // found with ONE of its edges still sharp all the way is the gap still — a window does not move while the
            // one beside it stands where it stood
            if max(ea, eb) >= 0.9 { best = (last.a, last.b, ea + eb) }
        }
        // 219 (218 on the iPad, 12-03 08:53: the two windows drawn 38 px down over Echo's pale page — WeChat's white list
        // by the pale page in the gap, no edge sharp on seven rows in ten, and none kept that one edge held up: one
        // window, by the edges): the gap by the windows' own controls (controlsAcross) — one at the screen's left, one
        // more to its right at the same height; the right window begins 49 px left of its middle dot, the gap as wide
        // as the last one found (13 px never found). On 12-03's 2,939 frames: 2,103 with two controls, the right
        // window's left at 470 or 471 px each time — where its edge was whenever its edge was found.
        if best == nil {
            let k = Double(w) / 960
            let all = controlsAcross(px)
            let left = all.filter { $0.x - 49 * k <= 0.2 * Double(w) }
            let right = all.filter { $0.x - 49 * k >= 0.25 * Double(w) && $0.x - 49 * k <= 0.8 * Double(w) }
            if left.count == 1, right.count == 1, abs(left[0].y - right[0].y) <= 0.08 * Double(h) {
                let b = Int((right[0].x - 49 * k).rounded())
                let kept = lastGap.map { $0.w == w && $0.h == h ? $0.b - $0.a : 0 } ?? 0
                let wide = kept >= max(6, w * 6 / 1000) && kept <= w / 10 ? kept : Int((13 * k).rounded())
                best = (b - wide, b, 0)
            }
        }
        // 212 (Echo 211 11-30 07:31, WeChat's album opened for a picture: a screen of the same blue test copies, the thin
        // dark lines between its cells sharp all the way down, 0.95 as the windows' own edges; the first of the equal
        // pairs, a cell line at 0.242, taken for the gap — WeChat's window cut to its left half, 原图 and 发送 in the other,
        // 「＋面板的「照片」没打开相册」, then 「Echo in front」 every 12 s with the album left open): the gap moves only when
        // dragged — the one last found, its edges still sharp and scoring nearly as well, is kept
        if let found = best, let last = lastGap, last.w == w, last.h == h, last.a >= 1, last.b < w,
           abs(found.a - last.a) > 3 || abs(found.b - last.b) > 3 {
            let (ea, eb) = (edge(last.a), edge(last.b))
            if ea >= 0.7, eb >= 0.7, ea + eb >= found.s - 0.05 { best = (last.a, last.b, ea + eb) }
        }
        guard let gap = best else { return [CGRect(x: 0, y: 0, width: 1, height: 1)] }
        lastGap = (w, h, gap.a, gap.b)
        // 181: a window moved in from the screen's side has an outer edge too; the wallpaper outside it is no part of
        // it (its taps are fractions of the window). Each window stays at least a fifth of the screen wide.
        // 268 (267 on the iPad, 12-28 05:35 Taipei: a long answer of ours, one green bubble down the whole chat; its left
        // side, sharp all the way from 0.12 to 0.85, was taken for the window's: WeChat's window began at 0.061, the back
        // arrow was looked for at 0.090 and clicked three times beside it, the chat scrolled up by the title): a window's
        // side goes on up through its title bar, a bubble's ends under it
        func side(_ x: Int) -> Bool { edge(x) >= 0.7 && through(x) }
        let outerLeft = (1..<max(1, gap.a - w / 5)).first { side($0) } ?? 0
        let outerRight = stride(from: w - 1, to: min(w - 1, gap.b + w / 5), by: -1).first { side($0) } ?? w
        let (l0, l1) = (Double(outerLeft) / Double(w), Double(gap.a) / Double(w))
        let (r0, r1) = (Double(gap.b) / Double(w), Double(outerRight) / Double(w))
        let (lt, rt) = (windowTop(px, from: outerLeft, to: gap.a), windowTop(px, from: gap.b, to: outerRight))
        return [CGRect(x: l0, y: lt, width: l1 - l0, height: windowBottom(px, luma, from: outerLeft, to: gap.a) - lt),
                CGRect(x: r0, y: rt, width: r1 - r0, height: windowBottom(px, luma, from: gap.b, to: outerRight) - rt)]
    }

    /// 218 (user 12-02: 「可以單開企微或者單開個微」; the owner's iPad 17:00–17:35, docs/fullscreen-layout-2026-12-02.md):
    /// WeCom alone and full screen is two columns — its list on white to 0.395 of the screen across, the chat (or nothing)
    /// on grey from there. Where the columns meet (a fraction of the screen): the column between 0.30 and 0.50 across
    /// where white turns 8 to 30 darker on four rows in five between 0.10 and 0.70 down (a keyboard under them or not);
    /// nil: no such column — WeChat full screen, an album or a sheet over the whole screen, two windows side by side on
    /// the wallpaper (their edges are sharper). On the frames kept that day: 0.394 on WeCom's 23 full screens.
    static func columns(_ px: WatchOCR.Pixels) -> Double? {
        let w = px.w, h = px.h
        guard w > 40, h > 40 else { return nil }
        func luma(_ x: Int, _ y: Int) -> Int {
            let i = (y * w + x) * 4
            return (Int(px.bytes[i]) * 3 + Int(px.bytes[i + 1]) * 6 + Int(px.bytes[i + 2])) / 10
        }
        let ys = (0..<61).map { Int((0.10 + 0.01 * Double($0)) * Double(h)) }
        var best: (x: Int, n: Int)?
        for x in Int(0.30 * Double(w))..<Int(0.50 * Double(w)) {
            let n = ys.filter { y in
                let white = luma(x - 2, y), step = white - luma(x + 1, y)
                return white >= 240 && step >= 8 && step <= 30
            }.count
            if n * 5 >= ys.count * 4, n > (best?.n ?? 0) { best = (x, n) }
        }
        return best.map { Double($0.x) / Double(w) }
    }

    /// 218 (Echo 217, 12-02 17:42: the two windows called back by 开始守候 lay 38 px lower than in the morning, the Home
    /// Screen's wallpaper over them — tops at 0.030, titles at 0.082; every spot here is a fraction of a window taken to
    /// begin at the screen's top, so a back arrow's click would have gone by the window's own buttons, and the watch
    /// was turned off by hand): where a window begins (a fraction of the screen). Light on the screen's first rows
    /// nearly all the way across: the screen's top. Else the first row within 0.08 of the top where the wallpaper turns
    /// into window (light, no colour) and stays window for the title bar's height, on seven columns in ten — the status
    /// bar's letters are on a few columns only. Neither (a dark page open: an album, a picture): the top last measured
    /// at that place; never measured, the screen's top as before. On 1,115 frames kept from this iPad: 0 for 2,200
    /// windows, 38 and 39 px for the two lowered ones, none for 28 dark pages.
    private struct KeptTop { var w: Int; var h: Int; var from: Int; var to: Int; var top: Double; var byDots = false; var at = 0.0 }
    private static var keptTops: [KeptTop] = []
    /// 219: for tests — what was measured on one frame is not carried to the next.
    static func forgetTops() { keptTops = [] }
    static func forgetGap() { lastGap = nil }
    static func forgetBottoms() { keptBottoms = [] }

    /// 288: the gap and the two bottoms last measured were lost with every restart of Echo, and the first thing it then
    /// sees may be a picture left open: WeCom's made the two windows one, WeChat's window ended at the picture's foot
    /// (0.752 for 0.892), and the picture was told for none. Where the two stood when their back arrows last worked
    /// (BackSpot, kept over a restart) is where they are first taken to stand; what is seen goes before it, as ever.
    private static var placesAsked = false
    static func recallPlaces(w: Int, h: Int, in d: UserDefaults = .standard) {
        guard let all = d.dictionary(forKey: BackSpot.key) as? [String: [Double]],
              let l = all["0"], let r = all["1"], l.count == 4, r.count == 4 else { return }
        func px(_ x: Double) -> Int { Int((x * Double(w)).rounded()) }
        let a = px(l[0] + l[2]), b = px(r[0])
        // not the two windows side by side as one pair stood: one app over the whole screen, or moved in between
        guard a >= w / 5, b <= w - w / 5, b - a >= 6, b - a <= w / 10 else { return }
        lastGap = (w, h, a, b)
        for (from, to, bottom) in [(px(l[0]), a, l[1] + l[3]), (b, px(r[0] + r[2]), r[1] + r[3])] where bottom > 0.8 && bottom < 1 {
            keptBottoms.append(KeptBottom(w: w, h: h, from: from, to: to, bottom: bottom))
        }
    }

    /// 219: every window's control on the frame — its three dots (see controlDots; a grey dot is no darker than 110:
    /// a chat's own 「•••」 at its top right is black) — wherever the window begins: each one's middle dot, in pixels.
    static func controlsAcross(_ px: WatchOCR.Pixels) -> [(x: Double, y: Double)] {
        let w = px.w, h = px.h
        guard w >= 400, h >= 400 else { return [] }
        let k = Double(w) / 960
        typealias RGB = (r: Int, g: Int, b: Int)
        func rgb(_ x: Int, _ y: Int) -> RGB {
            let i = (y * w + x) * 4
            return (Int(px.bytes[i]), Int(px.bytes[i + 1]), Int(px.bytes[i + 2]))
        }
        func lum(_ p: RGB) -> Int { (p.r * 3 + p.g * 6 + p.b) / 10 }
        func sat(_ p: RGB) -> Int { max(p.r, p.g, p.b) - min(p.r, p.g, p.b) }
        let wide = Int((3 * k).rounded())...Int((10 * k).rounded())
        func row(_ y: Int) -> [(mid: Double, colour: Bool)] {
            var out: [(mid: Double, colour: Bool)] = []
            for colour in [true, false] {
                var runs: [(a: Int, b: Int)] = []
                var start: Int?
                for x in Int(18 * k)..<(w - 1) {
                    let p = rgb(x, y)
                    let d = colour ? sat(p) >= 60 : (sat(p) < 45 && lum(p) >= 110 && lum(p) <= 190)
                    if d, start == nil { start = x }
                    if !d, let s = start { runs.append((s, x - 1)); start = nil }
                }
                if let s = start { runs.append((s, w - 2)) }
                runs = runs.filter { wide.contains($0.b - $0.a + 1) }
                guard runs.count >= 3 else { continue }
                for i in 0..<(runs.count - 2) {
                    let c = (0...2).map { Double(runs[i + $0].a + runs[i + $0].b) / 2 }
                    let d1 = c[1] - c[0], d2 = c[2] - c[1]
                    guard d1 >= 9 * k, d1 <= 15 * k, d2 >= 9 * k, d2 <= 15 * k, abs(d1 - d2) <= 2.5 * k else { continue }
                    let between = [rgb(Int((c[0] + c[1]) / 2), y), rgb(Int((c[1] + c[2]) / 2), y)]
                    var ok = false
                    if colour {
                        let a = rgb(Int(c[0]), y), b = rgb(Int(c[1]), y), g = rgb(Int(c[2]), y)
                        ok = a.r > a.g + 40 && a.r > a.b + 40 && b.r > 150 && b.g > 130 && b.b < min(b.r, b.g) - 40
                            && g.g > g.r + 30 && g.g > g.b + 30 && between.allSatisfy { sat($0) <= 50 }
                    } else {
                        let lightest = c.map { lum(rgb(Int($0), y)) }.max() ?? 255
                        ok = between.allSatisfy { sat($0) < 45 && lum($0) >= lightest + 25 }
                    }
                    if ok, !out.contains(where: { abs($0.mid - c[1]) < 3 * k }) { out.append((c[1], colour)) }
                }
            }
            return out
        }
        struct Run { var first: Int; var last: Int; var mid: Double; var colour: Bool }
        var open: [Run] = [], done: [Run] = []
        for y in 3..<Int(0.12 * Double(h)) {
            var next: [Run] = []
            var used = Set<Int>()
            for f in row(y) {
                if let i = open.indices.first(where: { i in
                    !used.contains(i) && open[i].last == y - 1 && abs(open[i].mid - f.mid) <= 1.5 * k && open[i].colour == f.colour
                }) {
                    used.insert(i)
                    var r = open[i]
                    r.last = y
                    next.append(r)
                } else {
                    next.append(Run(first: y, last: y, mid: f.mid, colour: f.colour))
                }
            }
            done += open.indices.filter { !used.contains($0) }.map { open[$0] }
            open = next
        }
        done += open
        let high = 3...max(3, Int((10 * Double(h) / 1280).rounded()))
        return done.filter { high.contains($0.last - $0.first + 1) }.map { (x: $0.mid, y: Double($0.first + $0.last) / 2) }
    }

    /// 219 (218 on the iPad, 12-03 08:52–08:55: the watch started from Echo's page, Echo's pale page behind the two
    /// windows; the owner drew them 38 px down. 「Light on the screen's first rows: the screen's top」 — but the light was
    /// Echo's page: tops at 0, WeCom's back arrow clicked six times over its window, WeChat's at the place of the
    /// window's own control — its three dots opened under the pointer into close / minimise / full screen, the next
    /// click closed WeChat and the watch stopped): a window's top by what is the window's own, whatever lies behind it —
    /// the three dots of its control at its top left: red, yellow, green on the active window, grey on the other, each
    /// some 7 px across, 12 apart, the middle one 49 px from the window's left and 19.5 under its top (measured on
    /// 5,900 windows of 12-03's frames and the fixtures: 0 for 4,280, 38 for 135 while they lay lower, none found for
    /// 1,450 — a notice over the top, a picture or a call's page, the control opened — and 9 others, single frames of
    /// a window on its way). The middle dot's place in the frame's pixels; nil: not seen.
    static func controlDots(_ px: WatchOCR.Pixels, from: Int) -> (x: Double, y: Double)? {
        let w = px.w, h = px.h
        guard w >= 400, h >= 400, from >= 0 else { return nil }
        let k = Double(w) / 960
        let x0 = from + Int(18 * k), x1 = min(w, from + Int(100 * k))
        guard x1 - x0 > 30 else { return nil }
        typealias RGB = (r: Int, g: Int, b: Int)
        func rgb(_ x: Int, _ y: Int) -> RGB {
            let i = (y * w + x) * 4
            return (Int(px.bytes[i]), Int(px.bytes[i + 1]), Int(px.bytes[i + 2]))
        }
        func lum(_ p: RGB) -> Int { (p.r * 3 + p.g * 6 + p.b) / 10 }
        func sat(_ p: RGB) -> Int { max(p.r, p.g, p.b) - min(p.r, p.g, p.b) }
        // on a row: three runs of dot pixels, each 3 to 10 px, their middles 9 to 15 px apart and evenly
        func triples(_ y: Int, _ dot: (RGB) -> Bool) -> [[Double]] {
            var runs: [(a: Int, b: Int)] = []
            var start: Int?
            for x in x0..<x1 {
                let d = dot(rgb(x, y))
                if d, start == nil { start = x }
                if !d, let s = start { runs.append((s, x - 1)); start = nil }
            }
            if let s = start { runs.append((s, x1 - 1)) }
            let wide = Int((3 * k).rounded())...Int((10 * k).rounded())
            runs = runs.filter { wide.contains($0.b - $0.a + 1) }
            var out: [[Double]] = []
            guard runs.count >= 3 else { return out }
            for i in 0..<(runs.count - 2) {
                let c = (0...2).map { Double(runs[i + $0].a + runs[i + $0].b) / 2 }
                let d1 = c[1] - c[0], d2 = c[2] - c[1]
                if d1 >= 9 * k, d1 <= 15 * k, d2 >= 9 * k, d2 <= 15 * k, abs(d1 - d2) <= 2.5 * k { out.append(c) }
            }
            return out
        }
        var rows: [(y: Int, mid: Double, colour: Bool)] = []
        for y in 3..<Int(0.12 * Double(h)) {
            var found: (mid: Double, colour: Bool)?
            // the active window's: red, yellow, green, on a pill of any shade
            for c in triples(y, { sat($0) >= 60 }) {
                let a = rgb(Int(c[0]), y), b = rgb(Int(c[1]), y), g = rgb(Int(c[2]), y)
                let between = [rgb(Int((c[0] + c[1]) / 2), y), rgb(Int((c[1] + c[2]) / 2), y)]
                if a.r > a.g + 40, a.r > a.b + 40, b.r > 150, b.g > 130, b.b < min(b.r, b.g) - 40, g.g > g.r + 30, g.g > g.b + 30,
                   between.allSatisfy({ sat($0) <= 50 }) {
                    found = (c[1], true)
                    break
                }
            }
            if found == nil {
                // the other window's: grey dots on a light pill
                for c in triples(y, { sat($0) < 45 && lum($0) <= 190 }) {
                    let lightest = c.map { lum(rgb(Int($0), y)) }.max() ?? 255
                    let between = [rgb(Int((c[0] + c[1]) / 2), y), rgb(Int((c[1] + c[2]) / 2), y)]
                    if between.allSatisfy({ sat($0) < 45 && lum($0) >= lightest + 25 }) {
                        found = (c[1], false)
                        break
                    }
                }
            }
            if let f = found { rows.append((y, f.mid, f.colour)) }
        }
        // three to ten rows one after another with the dots at the same place (letters are higher), the middle dot 49 px
        // from the window's left
        let high = 3...max(3, Int((10 * Double(h) / 1280).rounded()))
        func good(_ r: [(y: Int, mid: Double, colour: Bool)]) -> Bool {
            guard high.contains(r.count), let f = r.first else { return false }
            return abs(f.mid - Double(from) - 49 * k) <= 4 * k
        }
        var run: [(y: Int, mid: Double, colour: Bool)] = []
        for r in rows {
            if let l = run.last, r.y == l.y + 1, abs(r.mid - l.mid) <= 1.5 * k, r.colour == l.colour {
                run.append(r)
                continue
            }
            if good(run) { break }
            run = [r]
        }
        guard good(run), let f = run.first, let l = run.last else { return nil }
        return (f.mid, Double(f.y + l.y) / 2)
    }

    /// 219: the move that draws a pointer not found back into view from `p`: 0.15 of the screen toward the screen's
    /// middle (straight up from the middle itself) — away from any edge, never along one.
    static func pullBack(from p: CGPoint) -> CGPoint {
        let dx = 0.5 - Double(p.x), dy = 0.5 - Double(p.y)
        let d = (dx * dx + dy * dy).squareRoot()
        guard d > 0.02 else { return CGPoint(x: 0, y: -0.15) }
        return CGPoint(x: 0.15 * dx / d, y: 0.15 * dy / d)
    }

    /// 219: `p` (the screen's fractions) is on a window's own control — its three dots, and where they open into close /
    /// minimise / full screen under the pointer: never a place to click or to rest the pointer on.
    static func onWindowControl(_ p: CGPoint, _ px: WatchOCR.Pixels) -> Bool {
        let w = Double(px.w), h = Double(px.h)
        for r in windows(px) {
            guard let d = controlDots(px, from: Int((Double(r.minX) * w).rounded())) else { continue }
            let dx = Double(p.x) * w - d.x, dy = Double(p.y) * h - d.y
            if dx >= -40 * w / 960, dx <= 80 * w / 960, abs(dy) <= 22 * h / 1280 { return true }
        }
        return false
    }
    static func windowTop(_ px: WatchOCR.Pixels, from: Int, to: Int) -> Double {
        let w = px.w, h = px.h, span = to - from
        guard span > 20, h > 200, from >= 0, to <= w else { return 0 }
        let xs = stride(from: from + span / 10, to: to - span / 10, by: max(1, span / 40)).map { $0 }
        guard xs.count >= 8 else { return 0 }
        let need = (xs.count * 7 + 9) / 10
        func window(_ x: Int, _ y: Int) -> Bool {
            let i = (y * w + x) * 4
            let r = Int(px.bytes[i]), g = Int(px.bytes[i + 1]), b = Int(px.bytes[i + 2])
            return max(r, g, b) - min(r, g, b) < 40 && (r * 3 + g * 6 + b) / 10 >= 170
        }
        func share(_ y: Int) -> Int { xs.filter { window($0, y) }.count }
        func same(_ k: KeptTop) -> Bool { k.w == w && k.h == h && abs(k.from - from) <= 6 && abs(k.to - to) <= 6 }
        func keep(_ top: Double, byDots: Bool = false) -> Double {
            keptTops.removeAll { same($0) }
            keptTops = Array((keptTops + [KeptTop(w: w, h: h, from: from, to: to, top: top, byDots: byDots,
                                                  at: Date().timeIntervalSince1970)]).suffix(8))
            return top
        }
        // 219: the window's own control first (controlDots), whatever is behind the window; not seen (a notice over the
        // top, a picture's or a call's page, the control opened), the top its dots gave here within ten minutes
        if let dots = controlDots(px, from: from) {
            let top = dots.y - 19.5 * Double(h) / 1280
            return keep(top < 3 ? 0 : top / Double(h), byDots: true)
        }
        if let k = keptTops.last(where: { same($0) && $0.byDots && Date().timeIntervalSince1970 - $0.at < 600 }) { return k.top }
        if (0..<4).allSatisfy({ share($0) >= need }) { return keep(0) }
        let limit = Int(0.08 * Double(h)), run = max(8, h / 32)
        for y in 2..<limit where share(y) >= need && share(y - 2) <= xs.count - need {
            if stride(from: y, to: min(h, y + run), by: 4).allSatisfy({ share($0) >= need }) { return keep(Double(y) / Double(h)) }
        }
        return keptTops.last { same($0) }?.top ?? 0
    }

    /// 183: a window's bottom measured for sure (the wallpaper or the Dock right under its edge), by where the window is.
    private struct KeptBottom { var w: Int; var h: Int; var from: Int; var to: Int; var bottom: Double }
    private static var keptBottoms: [KeptBottom] = []
    /// 188 night: the gap between the windows last found (frame size, its two edge columns).
    private static var lastGap: (w: Int, h: Int, a: Int, b: Int)?

    /// Where a window ends above the Dock: a row from 0.75 down that changes sharply nearly all the way across, with the
    /// wallpaper or the Dock (coloured or dark, unlike any window) just under it.
    /// 183 (Echo 182 overnight, 11-26: a chat open with its keyboard down ended at 0.829, the bottom of a wide green
    /// bubble, so its input bar was cut off: "微信里没找到输入框" for every second line sent in a row, and the 按住 说话
    /// bar never switched back): an edge with more window under it is no bottom. With none seen (a keyboard over the
    /// bottom), the last bottom measured for sure at that place; never measured, the first sharp row (as before).
    private static func windowBottom(_ px: WatchOCR.Pixels, _ luma: (Int, Int) -> Int, from: Int, to: Int) -> Double {
        let w = px.w, h = px.h, span = to - from
        guard span > 20 else { return 1 }
        let xs = stride(from: from + span / 10, to: to - span / 10, by: max(1, span / 60)).map { $0 }
        let under = max(3, Int(0.008 * Double(h)))
        func notWindow(_ x: Int, _ y: Int) -> Bool {
            let i = (y * w + x) * 4
            let r = Int(px.bytes[i]), g = Int(px.bytes[i + 1]), b = Int(px.bytes[i + 2])
            return max(r, g, b) - min(r, g, b) >= 40 || (r * 3 + g * 6 + b) / 10 < 170
        }
        func keep(_ bottom: Double) {
            keptBottoms.removeAll { $0.w == w && $0.h == h && abs($0.from - from) <= 6 && abs($0.to - to) <= 6 }
            keptBottoms = Array((keptBottoms + [KeptBottom(w: w, h: h, from: from, to: to, bottom: bottom)]).suffix(8))
        }
        // 188 night (B24 again, Echo 188, 11-27 04:56: Echo's own window open behind the two, its light panel right under
        // their bottoms, so no bottom "for sure" was found after the launch; the first sharp row, 0.788 (a time label over
        // my newest line), was taken: every WeChat send's line was cut off the window's picture, 4 looks in vain and the
        // list's preview, ~8 s a send): the window's side edge by the gap, sharp from the top down, stops at its rounded
        // corner whatever is under it (measured: 0.866–0.884, the corner ~0.03). From 0.86 down it is the bottom (a
        // keyboard's top is higher: 0.744 小藍's, its side edge stops at 0.766).
        var side: Double?
        let column = from > w / 3 ? from : to
        if column >= 1, column < w {
            var yy = Int(0.5 * Double(h)), miss = 0
            var last: Int?
            while yy < h {
                if abs(luma(column, yy) - luma(column - 1, yy)) >= 30 {
                    last = yy
                    miss = 0
                } else {
                    miss += 1
                    if miss >= 12 { break }
                }
                yy += 1
            }
            if let s = last.map({ min(1, Double($0) / Double(h) + 0.03) }), (0.86...0.97).contains(s) { side = s }
        }
        var y = Int(0.75 * Double(h)), first: Int?
        while y < h - under {
            let sharp = xs.filter { abs(luma($0, y) - luma($0, y - 1)) >= 30 }.count
            if Double(sharp) >= 0.7 * Double(xs.count) {
                if first == nil { first = y }
                // 188 night (Echo 188, 11-27 08:39–08:57: the server's wide green replies — coloured, as the Dock is —
                // under a sharp row at 0.76 made it the bottom, my newest line cut at the picture's edge, 4 sends
                // "not sent"): a row well above where the side edge goes on is inside the window
                let inside = side.map { $0 - Double(y) / Double(h) > 0.03 } ?? false
                if !inside, Double(xs.filter { notWindow($0, y + under) }.count) >= 0.7 * Double(xs.count) {
                    let bottom = Double(y) / Double(h)
                    // 218 (CI 12-02 on the frame Echo kept at 18:10, WeChat's album open: its own dark foot — 预览 原图
                    // 发送 on dark grey — taken for what lies under the window, the window cut at 0.85 and its foot's
                    // words out of its picture, 「＋面板的「照片」没打开相册」 again once the gap was right): a bottom found
                    // higher than the one measured at this place before, with no colour under it — a dark page's own
                    // foot, not the wallpaper or the Dock — is the window's inside; the one measured before stands
                    func coloured(_ x: Int, _ y: Int) -> Bool {
                        let i = (y * w + x) * 4
                        let r = Int(px.bytes[i]), g = Int(px.bytes[i + 1]), b = Int(px.bytes[i + 2])
                        return max(r, g, b) - min(r, g, b) >= 40
                    }
                    // 268 (its own CI on that same frame, the left edge measured 2 px further out: a line between two rows of
                    // the album's cells at 0.754, colour under 0.51 of it, made the bottom): what lies outside — the
                    // wallpaper's, the Dock's colour — still begins where the window ended before and not above it: the
                    // window is as high as it was, and this line is inside it
                    func stands(_ at: Double) -> Bool {
                        let y0 = Int((at * Double(h)).rounded())
                        guard y0 - under > 0, y0 + under < h else { return false }
                        return Double(xs.filter { coloured($0, y0 - under) }.count) <= 0.3 * Double(xs.count)
                            && Double(xs.filter { coloured($0, y0 + under) }.count) >= 0.7 * Double(xs.count)
                    }
                    if let kept = keptBottoms.last(where: { $0.w == w && $0.h == h && abs($0.from - from) <= 6 && abs($0.to - to) <= 6 }),
                       kept.bottom - bottom > 0.015,
                       Double(xs.filter { coloured($0, y + under) }.count) < 0.5 * Double(xs.count) || stands(kept.bottom) {
                        return kept.bottom
                    }
                    keep(bottom)
                    return bottom
                }
            }
            y += 1
        }
        if let side {
            keep(side)
            return side
        }
        if let kept = keptBottoms.last(where: { $0.w == w && $0.h == h && abs($0.from - from) <= 6 && abs($0.to - to) <= 6 }) {
            return kept.bottom
        }
        return first.map { Double($0) / Double(h) } ?? 1
    }

    /// One window's picture, as its own frame.
    static func crop(_ jpeg: Data, _ r: CGRect) -> Data? {
        guard let image = UIImage(data: jpeg)?.cgImage else { return nil }
        let rect = pixelRect(r, w: image.width, h: image.height)
        guard !rect.isEmpty, let part = image.cropping(to: rect) else { return nil }
        return UIImage(cgImage: part).jpegData(compressionQuality: 0.92)
    }

    /// 242 (Echo 241 on the iPad, 12-10 05:53: a picture in a private chat was a mini-program's card; its click opened the
    /// mini-program as a half-height sheet over WeChat's chat — no title, no back arrow, its own ⌂ at its top left — and
    /// the back arrow's spot was clicked three times, then once every ten seconds; the owner: 「這種情況下你要點那個半屏
    /// 里面的…兩個圓圈，一個圓圈里面一個點，就在右上角那里」): a mini-program's close — a dot in a ring, ⊙ — at the top right
    /// of a window's picture (`px`, cut from a frame `frameWidth` px wide), its middle in the window's fractions; nil when
    /// there is none. Measured on that frame (960 × 1280): the dot r 0–2 px (luma 21–34), white r 4–6 (236–255), the ring
    /// r 8–9 (19–43), white again r 11–16 (248–255); on 656 frames of both apps' lists, chats and pages and the 92 kept
    /// for tests, none (WeCom's chat has a larger ring at its top right: not taken).
    static func miniClose(_ px: WatchOCR.Pixels, frameWidth: Double) -> CGPoint? {
        let w = px.w, h = px.h, k = frameWidth / 960
        func luma(_ x: Double, _ y: Double) -> Int? {
            let xi = Int(x.rounded()), yi = Int(y.rounded())
            guard xi >= 0, xi < w, yi >= 0, yi < h else { return nil }
            let i = (yi * w + xi) * 4
            return (Int(px.bytes[i]) * 3 + Int(px.bytes[i + 1]) * 6 + Int(px.bytes[i + 2])) / 10
        }
        func ink(_ v: Int?) -> Bool { v.map { $0 <= 110 } ?? false }
        func ground(_ v: Int?) -> Bool { v.map { $0 >= 170 } ?? false }
        let around = (0..<16).map { (cos(Double($0) * .pi / 8), sin(Double($0) * .pi / 8)) }
        func ring(_ r: Double, _ x: Double, _ y: Double, _ ok: (Int?) -> Bool) -> Int {
            around.filter { ok(luma(x + r * k * $0.0, y + r * k * $0.1)) }.count
        }
        var hits: [(x: Double, y: Double)] = []
        for yi in Int(0.02 * Double(h))..<Int(0.35 * Double(h)) {
            if let first = hits.first, Double(yi) > first.y + 6 * k { break }
            for xi in Int(0.6 * Double(w))..<w {
                let x = Double(xi), y = Double(yi)
                guard let c = luma(x, y), c < 128, let g = luma(x + 5 * k, y), g - c >= 120 else { continue }
                guard (-1...1).allSatisfy({ dx in (-1...1).allSatisfy { dy in ink(luma(x + Double(dx), y + Double(dy))) } }) else { continue }
                guard ring(5, x, y, ground) >= 15, ring(13, x, y, ground) >= 15 else { continue }
                guard around.filter({ ink(luma(x + 8 * k * $0.0, y + 8 * k * $0.1)) || ink(luma(x + 9 * k * $0.0, y + 9 * k * $0.1)) }).count >= 14 else { continue }
                hits.append((x, y))
            }
        }
        guard !hits.isEmpty else { return nil }
        let n = Double(hits.count)
        return CGPoint(x: hits.map(\.x).reduce(0, +) / n / Double(w), y: hits.map(\.y).reduce(0, +) / n / Double(h))
    }

    /// The pixels `r` (fractions of a frame `w` by `h`) takes in, as crop cuts them.
    static func pixelRect(_ r: CGRect, w: Int, h: Int) -> CGRect {
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        return CGRect(x: r.minX * full.width, y: r.minY * full.height, width: r.width * full.width,
                      height: r.height * full.height).integral.intersection(full)
    }

    // MARK: The other window's shadow

    /// 241 (Echo 240 on the iPad, 12-09 23:13 首爾, the night's wave, 企微测试群): of two windows side by side the one in
    /// front darkens the other along the edge they share — 0.85 of its light left at the edge, 0.90 at 30 px, 0.95 at
    /// 70 px, all of it from 190 px (of a 960-wide frame), the same all the way down and on either window: measured on
    /// 39 pairs of frames a moment apart, the same picture once under the shadow and once clear (198's 「split's
    /// shadow」, 214's 「247 down to 243」 are the same one). WeChat in front, WeCom's left is under it — the others'
    /// avatars, their names, where their white bubbles begin: the white read 243–244 where 247 tells a bubble of theirs
    /// (WatchOCR.kind), so every line of a message was a grey note, a message five lines tall 「a picture」 by 211's
    /// rule, clicked, 「not opened」, 11 s with the model, and reported twice — as a picture, then, the pointer left on
    /// it, as words with a part missing; a shorter one is no message at all till WeCom comes to the front.
    /// The light left by distance from the edge, every 10 px of a 960-wide frame.
    static let shadowLights: [Double] = [0.848, 0.864, 0.878, 0.895, 0.907, 0.923, 0.934, 0.945, 0.953, 0.964,
                                         0.972, 0.978, 0.982, 0.988, 0.990, 0.994, 0.996, 0.996, 0.996, 1.0]
    static let shadowReach = 190.0
    static func shadowLight(at d: Double) -> Double {
        guard d >= 0, d < shadowReach else { return 1 }
        let i = Int(d / 10)
        let part = d / 10 - Double(i)
        return shadowLights[i] + (shadowLights[i + 1] - shadowLights[i]) * part
    }

    /// 241: of two windows side by side, the one under the other's shadow — 0 the left one (along its right edge), 1
    /// the right one (along its left edge). Nil: neither is told, or both (a frame caught as they change places), or
    /// there are not two; the windows are then read as they are, as before 241.
    static func shadowedWindow(_ px: WatchOCR.Pixels, _ rects: [CGRect]) -> Int? {
        guard rects.count == 2 else { return nil }
        let left = shadowAlong(px, rects[0], innerLeft: false)
        let right = shadowAlong(px, rects[1], innerLeft: true)
        if left == right { return nil }
        return left ? 0 : 1
    }

    /// 241: the shadow lies along this window's inner edge (`innerLeft`: its left one). Row by row, every 4 px from
    /// 0.1 to 0.8 down the window, where both its margins are a bright grey or white (a chat's or a list's own
    /// background): the inner one, 2 px in, has 0.84–0.87 of the outer one's light and is 2–5 lighter 10 px in — the
    /// middle of forty rows or more. On 10,878 windows of 5,442 frames kept from 12-09 and the days before: 0.85–0.86
    /// and 3 lighter on every window under a shadow (5,425 of them), 1.00 on the others; the seventy between — windows
    /// caught as they change places, a page with a margin of its own — are left as they are.
    static func shadowAlong(_ px: WatchOCR.Pixels, _ r: CGRect, innerLeft: Bool) -> Bool {
        let w = px.w, h = px.h
        let k = max(1, Int((Double(w) / 960).rounded()))
        let x0 = Int((Double(r.minX) * Double(w)).rounded())
        let x1 = Int((Double(r.maxX) * Double(w)).rounded()) - 1
        let y0 = Int(Double(r.minY) * Double(h))
        let tall = Int(Double(r.height) * Double(h))
        guard x0 >= 0, x1 < w, x1 - x0 > 60 * k, y0 >= 0, tall > 100 else { return false }
        let inner = innerLeft ? x0 : x1, outer = innerLeft ? x1 : x0, step = innerLeft ? 1 : -1
        func light(_ x: Int, _ y: Int) -> (l: Int, plain: Bool) {
            let i = (y * w + x) * 4
            let r = Int(px.bytes[i]), g = Int(px.bytes[i + 1]), b = Int(px.bytes[i + 2])
            return ((r * 299 + g * 587 + b * 114) / 1000, max(r, g, b) - min(r, g, b) <= 12)
        }
        var ratios: [Double] = [], gains: [Int] = []
        for y in stride(from: y0 + tall / 10, to: min(h, y0 + tall * 8 / 10), by: 4 * k) {
            let a = light(inner + 2 * k * step, y), b = light(outer - 2 * k * step, y)
            guard a.plain, b.plain, a.l >= 100, b.l >= 100 else { continue }
            ratios.append(Double(a.l) / Double(b.l))
            gains.append(light(inner + 10 * k * step, y).l - a.l)
        }
        guard ratios.count >= 40 else { return false }
        ratios.sort()
        gains.sort()
        let ratio = ratios[ratios.count / 2], gain = gains[gains.count / 2]
        return ratio >= 0.84 && ratio <= 0.87 && gain >= 2 && gain <= 5
    }

    /// 241: one window's picture as crop cuts it, the other window's shadow taken off its inner edge: every pixel
    /// within shadowReach of that edge as light as it is without the shadow (shadowLight). What reads the window after
    /// — its words, its bubbles' colours, its pictures — sees it as it is when it is the one in front. On the night's
    /// frame (12-09 23:13:27) the five-line message reads as the frame six seconds later, WeCom in front, does: five
    /// lines on a bubble of theirs, no picture.
    static func cropUnshadowed(_ px: WatchOCR.Pixels, _ r: CGRect, innerLeft: Bool) -> Data? {
        let rect = pixelRect(r, w: px.w, h: px.h)
        let x0 = Int(rect.minX), y0 = Int(rect.minY), cw = Int(rect.width), ch = Int(rect.height)
        guard cw > 10, ch > 10, x0 >= 0, y0 >= 0, x0 + cw <= px.w, y0 + ch <= px.h else { return nil }
        var out = [UInt8](repeating: 255, count: cw * ch * 4)
        for y in 0..<ch {
            let from = ((y0 + y) * px.w + x0) * 4
            out.replaceSubrange((y * cw * 4)..<((y + 1) * cw * 4), with: px.bytes[from..<(from + cw * 4)])
        }
        let k = Double(px.w) / 960
        // the window's own first column on that side (crop's pixels may take in one more)
        let first = Int((Double(r.minX) * Double(px.w)).rounded())
        let last = Int((Double(r.maxX) * Double(px.w)).rounded()) - 1
        let edge = innerLeft ? first : last
        let reach = Int((shadowReach * k).rounded(.up))
        out.withUnsafeMutableBufferPointer { p in
            for d in 0..<reach {
                let x = (innerLeft ? edge + d : edge - d) - x0
                guard x >= 0, x < cw else { continue }
                let light = shadowLight(at: Double(d) / k)
                guard light < 1 else { continue }
                let table: [UInt8] = (0..<256).map { v in UInt8(min(255.0, (Double(v) / light).rounded())) }
                for y in 0..<ch {
                    let i = (y * cw + x) * 4
                    p[i] = table[Int(p[i])]
                    p[i + 1] = table[Int(p[i + 1])]
                    p[i + 2] = table[Int(p[i + 2])]
                }
            }
        }
        return jpeg(out, cw, ch)
    }

    /// RGBA pixels, top row first, as a JPEG like crop's.
    static func jpeg(_ bytes: [UInt8], _ w: Int, _ h: Int) -> Data? {
        guard bytes.count == w * h * 4, let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.92)
    }

    /// 192 (N46): a part of a picture, made `scale` times larger, on white (small words read better that way).
    static func cropLarger(_ jpeg: Data, _ r: CGRect, scale: CGFloat = 4) -> Data? {
        guard let part = crop(jpeg, r), let image = UIImage(data: part) else { return nil }
        let size = CGSize(width: image.size.width * scale + 40, height: image.size.height * scale + 40)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let large = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            image.draw(in: CGRect(x: 20, y: 20, width: image.size.width * scale, height: image.size.height * scale))
        }
        return large.jpegData(compressionQuality: 0.92)
    }

    /// 193 (lead model): several pictures as one, for a model that takes one picture a call (Codex): two columns, left
    /// to right then down, in order, each as wide as a column; at most four (the first, then spread evenly).
    static func grid(_ jpegs: [Data], width: CGFloat = 900) -> Data? {
        var images = jpegs.compactMap { UIImage(data: $0) }
        guard !images.isEmpty else { return nil }
        if images.count == 1 { return jpegs.first }
        if images.count > 4 {
            let n = images.count
            images = [0, n / 3, 2 * n / 3, n - 1].map { images[$0] }
        }
        let cols = 2, rows = (images.count + 1) / 2
        let cellW = width / CGFloat(cols)
        let cellH = images.map { cellW * $0.size.height / max(1, $0.size.width) }.max() ?? cellW
        let size = CGSize(width: width, height: cellH * CGFloat(rows))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let out = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            for (i, im) in images.enumerated() {
                let h = cellW * im.size.height / max(1, im.size.width)
                im.draw(in: CGRect(x: CGFloat(i % cols) * cellW, y: CGFloat(i / cols) * cellH, width: cellW, height: h))
            }
        }
        return out.jpegData(compressionQuality: 0.8)
    }

    /// 193 (N65): the screen sharing silent long enough to be checked (a pointer nudge every 25 s and every click send a
    /// frame; a still screen sends idle notes).
    static func shareQuiet(_ seconds: Double) -> Bool { seconds > 20 }

    /// 195 (N79): the screen sharing gone (iOS said so) long enough to tell the owner: over 20 s (a restart of the
    /// sharing by hand takes ~10 s).
    static func shareGoneSay(_ seconds: Double) -> Bool { seconds > 20 }

    /// 224: a hand's pause is judged by the screen's picture keeping still; with no picture (the sharing gone) it cannot
    /// be, and waits for nothing: the sharing's own steps (the owner told, Echo sharing again) go on meanwhile.
    static func handPauseJudged(picture: Bool) -> Bool { picture }

    /// 230 (Echo 228 on the iPad, 12-05 08:01Z: the owner clicked out of WeChat onto Echo's own page while both order
    /// lines were down; its 「連線中…」 and 「連不上：请求超时。」, redrawn every few seconds, changed the picture and began the
    /// 30 s again each time — 11 minutes paused with no hand): a change within 2 s of an action of Echo's, or, Echo's
    /// page on screen, of a change of what that page shows (EchoPage), is Echo's own, no hand's.
    static func ownChange(now: Double, actedAt: Double, pageChangedAt: Double, pageShown: Bool) -> Bool {
        now - actedAt < 2 || (pageShown && now - pageChangedAt < 2)
    }

    /// 224 (user 12-04: 「同意，點橫幅」): where Echo clicks its own banner to come to the front. The iPad 9's banners come
    /// down across the top middle (12-02 21:46, another app's: x 0.156–0.844, y 0.009–0.082; a two-line one ends near
    /// 0.066), so (0.35, 0.04) is on any of them; with none there it is the left window's title bar, empty between its
    /// name (~0.24) and its ⊕ (~0.44), the window's own ••• (x < 0.08) far off.
    static let reshareBanner = CGPoint(x: 0.35, y: 0.04)

    /// 224 (Echo 223 on the iPad, 12-04 00:58Z, twenty orders at once: WeCom's field 0.847–0.884 of the screen, its middle
    /// taken at 0.8525 — every such tap of that run, and on 12-03 too — so a first stop in the upper half of the ±0.010
    /// clicked over the field, no keyboard came twice, one message not sent): the field's middle measured on the whole
    /// screen's picture — the white run through `y` (or within 0.012 of it) at the columns `xs`, 0.02–0.06 tall. Nil:
    /// no such run there, the middle found before stands.
    static func fieldMiddle(_ px: WatchOCR.Pixels, xs: [Double], y: Double) -> Double? {
        func white(_ y: Double) -> Bool {
            xs.allSatisfy { x in
                let (r, g, b) = px.rgb(x, y)
                return r >= 250 && g >= 250 && b >= 250
            }
        }
        guard let start = [0, 0.004, -0.004, 0.008, -0.008, 0.012, -0.012].map({ y + $0 }).first(where: white) else { return nil }
        let step = 1 / Double(px.h)
        var top = start, bottom = start
        while top - step > start - 0.06, white(top - step) { top -= step }
        while bottom + step < start + 0.06, white(bottom + step) { bottom += step }
        guard (0.02...0.06).contains(bottom - top) else { return nil }
        return (top + bottom) / 2
    }

    /// 195 (N70b): two looks show the same chat (its title's name), as a click left it; a page told nothing of is none.
    static func sameChat(_ a: View, _ b: View) -> Bool {
        guard case .chat(let x) = a, case .chat(let y) = b else { return false }
        return WatchChatOpen.sameChat(WatchOCR.titled(x).name, listName: WatchOCR.titled(y).name)
    }

    /// 193 (N58, Echo 192 18:24: the owner typing, WeChat's title read 「对方正在输入…」 and the Douyin link's job filed
    /// under that name; the server knew no such chat): a chat title that only says the other side is typing or talking.
    static func typingTitle(_ title: String) -> Bool {
        let t = title.filter { !$0.isWhitespace }
        return ["正在输入", "正在輸入", "正在讲话", "正在講話", "正在说话", "正在說話"].contains { t.contains($0) }
    }

    /// 218 (Echo 217, 12-02 20:06, ten orders to each side, one a second, both chats left open: WeChat's first went;
    /// WeCom's next took the keyboard to its own window and put it down after its send — and WeChat's input bar stayed
    /// where the keyboard had held it, 0.80 down the window, a blank panel under it to the window's foot, no keyboard on
    /// the screen: 「a "field" at 0.799 with no keyboard up is not the bar's; not clicked」, nine orders of nine not sent):
    /// the bar held up the window. Under the field found there is nothing but the bar's own blank panel down to the
    /// window's foot — no words read in it, and lighter than a chat's grey (247 against 237 on the frame kept; the
    /// window's right fifth, where the other window's shadow falls, is not looked at). A white bubble or a file's card
    /// half way up a chat has the chat's grey, or more lines, under it.
    static func barHeldUp(_ rows: [[Piece]], _ px: WatchOCR.Pixels, field: CGPoint) -> Bool {
        let under = Double(field.y) + 0.045
        guard Double(field.y) >= 0.5, under < 0.93 else { return false }
        if rows.joined().contains(where: { Double($0.box.midY) > under - 0.01 && Double($0.box.midY) < 0.985 }) { return false }
        for y in stride(from: under, through: 0.96, by: 0.02) {
            for x in [0.15, 0.3, 0.45, 0.6] {
                let (r, g, b) = px.rgb(x, y)
                if max(r, g, b) - min(r, g, b) > 12 || (r * 3 + g * 6 + b) / 10 < 242 { return false }
            }
        }
        return true
    }

    /// 218 (user 12-02 22:00: 「一和二這兩個呢就是不管，你也不要點，不要問…就默認在那裡放著，等它結束」; the two calls
    /// made for it that night, 21:31 and 21:32, the frames kept): a call coming in on a window — WeChat's dark card over
    /// its top (「主人 / 邀请你语音通话」, 隐藏 and the red and green buttons, over the title and the back arrow),
    /// WeCom's whole window (the caller, 「邀请你语音通话」, the two buttons at its foot). Told by those words; while one
    /// shows, nothing on that window is read or clicked.
    static let callWords = ["邀请你语音通话", "邀请你视频通话", "邀請你語音通話", "邀請你視訊通話", "邀請你視頻通話",
                            "邀请你进行语音通话", "邀请你进行视频通话", "邀请你加入语音通话", "邀请你加入视频通话"]
    static func incomingCall(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            return callWords.contains { t.contains($0) }
        }
    }

    /// 218 (user 12-02: 「單開個微」; measured that day full screen: WeChat alone is one column the whole screen wide —
    /// its rows' names at 0.105 across, not 0.21, its bubbles up to 0.44 of the screen wide, my avatars at 0.95 — and
    /// 217 clicked there by half a screen's places): a window of WeChat's wider than 0.62 of the screen is one this
    /// build does not read or click; the owner is told to make it half the screen. (WeCom alone is read by its two
    /// columns, `columns`.)
    static func tooWide(_ r: CGRect, app: XiaoLanOrders.App?) -> Bool { app == .wechat && Double(r.width) > 0.62 }

    /// 265: which of a relaunched 小藍's tries to share (AppModel.paneShareSeen) say in the log that Echo is not in
    /// front: the first, then one in ten (a night in the background is a line every ten minutes, not every one).
    static func shareSeenSays(_ n: Int) -> Bool { n == 1 || n % 10 == 0 }

    /// 218 (user 12-02: one app alone, full screen; other iPads): a spot written as a fraction of the windows Echo was
    /// made on — two side by side on the customer's iPad, each 0.494 of the screen across and 0.898 down — as a fraction
    /// of this window. A button sits a fixed distance from the nearer edge whatever the window's size (measured 12-02:
    /// the back arrow 26 px from the left in half a screen and in a whole one; ＋ 29–35 px from the right): the nearer
    /// edge's distance is kept. A window about that size (within 0.06 across, 0.05 down) is left exactly as it is.
    static let madeOn = (w: 0.494, h: 0.898)
    static func fitted(_ p: CGPoint, to r: CGRect) -> CGPoint {
        func fit(_ v: Double, made: Double, now: Double, within: Double) -> Double {
            guard now > 0.05, abs(now - made) > within else { return v }
            let k = made / now
            return v < 0.5 ? v * k : 1 - (1 - v) * k
        }
        return CGPoint(x: fit(Double(p.x), made: madeOn.w, now: Double(r.width), within: 0.06),
                       y: fit(Double(p.y), made: madeOn.h, now: Double(r.height), within: 0.05))
    }

    /// A point in a window (its fractions) on the whole screen.
    static func onScreen(_ p: CGPoint, in r: CGRect) -> CGPoint {
        CGPoint(x: r.minX + p.x * r.width, y: r.minY + p.y * r.height)
    }

    /// 208 review (measured on the iPad 11-29 22:5x, WeChat's 「更多」 — a line of text 0.020 of the screen tall — clicked 15
    /// times at heights from 0.020 over its middle to 0.006 under it: the pointer seen from 0.018 to 0.003 over the
    /// line's middle, opened, nine of nine; seen 0.002 to 0.010 under it, nothing, six of six. WeCom's 「未设置群名」 the
    /// same (seen 0.013 over to 0.001 under: opened; 0.006 under: not). The click lands about 0.009 of the screen under
    /// where the pointer's tip is seen): how far over a line of text's middle a click on it is aimed.
    /// 209: none — every iPad click now lands where it is asked (Pointer.padClickOffset, measured 11-29 23:2x); lifted
    /// here as well, a line's click would go over it.
    static let textLift = 0.0

    /// 208: where to aim (window fractions) so the click lands on a line of text whose middle `p` is.
    static func onText(_ p: CGPoint, in r: CGRect) -> CGPoint {
        CGPoint(x: Double(p.x), y: Double(p.y) - textLift / max(Double(r.height), 0.3))
    }

    // MARK: What a window shows

    /// The app in a window, by its tab bar (shown on the chat list only).
    /// 213 (Echo 212 on the iPad, 11-30 16:26, the owner away: 「栏1726请到工作台看一下审批」 sent to WeChat's 主人 — the
    /// chat's last line, in the window's bottom band — and the chat read as WeCom's list: 「the new line not read on
    /// the screen (… read list)」, then 「wework: 主人」 logged for WeChat's window): a piece of the tab bar is its
    /// tabs' labels and little else (a count, a dot, one stray character); a line that says 工作台, or 邮件 and 文档,
    /// in a sentence is a message.
    static func tabPiece(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace && !$0.isNumber && !"+•·・●○◎".contains($0) }
        var rest = t
        for label in tabLabels.sorted(by: { $0.count > $1.count }) { rest = rest.replacingOccurrences(of: label, with: "") }
        return rest.count < t.count && rest.count <= 1
    }

    static func app(_ rows: [[Piece]]) -> XiaoLanOrders.App? {
        let bar = rows.joined().filter { $0.box.midY > 0.85 && tabPiece($0.text) }.map(\.text).joined()
        if bar.contains("工作台") || (bar.contains("邮件") && bar.contains("文档")) || (bar.contains("郵件") && bar.contains("文檔")) {
            return .wework
        }
        if (bar.contains("通讯录") || bar.contains("通訊錄")) && (bar.contains("发现") || bar.contains("發現")) { return .wechat }
        // 181 (Echo 180, 11-25, after the owner changed the windows' widths): WeChat's tab bar was not read in its window,
        // its list title 微信 was; the window was nobody's, so nothing was sent there and its red marks were left.
        return listApp(WatchOCR.titled(titleLine(rows)).name)
    }

    /// 181 (user 11-25: "它兩邊不論怎么多寬，它自由的寬度都可以看到"): a chat list told without reading a word: the chosen
    /// tab at the bottom left is WeChat's green or WeCom's blue. Measured on the customer's iPad at four widths (11-25):
    /// WeChat 41–54 green samples and no blue, WeCom 28–30 blue and no green.
    static func tabApp(_ px: WatchOCR.Pixels) -> XiaoLanOrders.App? {
        var green = 0, blue = 0
        for fy in stride(from: 0.90, through: 0.995, by: 0.005) {
            for fx in stride(from: 0.02, through: 0.35, by: 0.005) {
                let (r, g, b) = px.rgb(fx, fy)
                if g > 150 && r < 90 && b < 150 && g - r > 80 { green += 1 }
                if b > 190 && r < 110 && b - r > 100 && g < 190 { blue += 1 }
            }
        }
        if green >= 12 && blue <= 3 { return .wechat }
        if blue >= 12 && green <= 3 { return .wework }
        return nil
    }

    /// 213 (Echo 212 on the iPad, 11-30 16:33–16:36, the owner away: both windows left on 通讯录 — a hand's, or a search
    /// run from there — stayed there for good, 「a window shows 通讯录, no chat of WeChat or WeCom; left alone」, WeCom's
    /// taken for its chat list with its contacts for rows; nothing new would ever be seen): a window on another tab of
    /// its bar — the bar read (two of its pieces, its first tab's label among them at the left), the title no chat
    /// list's, and the first tab not in its app's colour (measured that day: WeChat's chosen first tab 56 green points,
    /// WeCom's 34 blue, either on 通讯录 none). Where to click to go back: the first tab (window fractions); nil
    /// otherwise.
    static func otherTab(_ rows: [[Piece]], _ px: WatchOCR.Pixels) -> CGPoint? {
        guard let app = app(rows), listApp(WatchOCR.titled(titleLine(rows)).name) == nil else { return nil }
        let pieces = rows.joined().filter { Double($0.box.midY) > 0.85 && tabPiece($0.text) }
        let firsts = app == .wechat ? ["微信", "徽信"] : ["消息"]
        guard pieces.count >= 2,
              let label = pieces.first(where: { p in Double(p.box.midX) < 0.3 && firsts.contains { p.text.contains($0) } }) else { return nil }
        let upto = app == .wechat ? 0.23 : 0.18
        var hits = 0
        for fy in stride(from: 0.90, through: 0.995, by: 0.005) {
            for fx in stride(from: 0.02, through: upto, by: 0.005) {
                let (r, g, b) = px.rgb(fx, fy)
                if (g > 150 && r < 90 && b < 150 && g - r > 80) || (b > 190 && r < 110 && b - r > 100 && g < 190) { hits += 1 }
            }
        }
        guard hits <= 3 else { return nil }
        return CGPoint(x: Double(label.box.midX), y: Double(label.box.midY) - 0.014)
    }

    /// 181: the app whose chat list carries this title (WeChat's 微信, WeCom's 消息).
    static func listApp(_ title: String) -> XiaoLanOrders.App? {
        switch title {
        case "微信", "WeChat", "Chats": return .wechat
        case "消息", "Messages": return .wework
        default: return nil
        }
    }

    /// The first line in a window's title band: WeCom puts "外部群 | 群主: …" under a group's name (0.071 vs 0.050).
    /// 183 (Echo 182 overnight, 11-26, n=95: WeCom was in 企微测试群 and still sent back to its list): its group line
    /// ("外部群 | 群主: 范兆磊") is never the title, even when the name above it was not read.
    static func titleLine(_ rows: [[Piece]]) -> String {
        let lines = rows.map { $0.filter { (0.035...0.09).contains($0.box.midY) && (0.18...0.82).contains($0.box.midX) } }
            .filter { !$0.isEmpty }
            .filter { row in
                let t = row.map(\.text).joined().filter { !$0.isWhitespace }
                // 198 (B4, Echo 197 11-28 05:24: Echo's own notice 「「主人」：微信里没找到输入框。请看一下这个聊天…」 over
                // WeChat's top was read as a chat's title and given a history): Echo's notices are no title
                if XiaoLanPanes.ownNotice(t) || Notifier.ownText(t) { return false }  // 245: its later lines too
                return !(t.contains("群主") || t.hasPrefix("外部群") || t.hasPrefix("内部群") || t.hasPrefix("內部群"))
            }
            .sorted { ($0.map(\.box.midY).min() ?? 1) < ($1.map(\.box.midY).min() ?? 1) }
        return (lines.first ?? []).sorted { $0.box.minX < $1.box.minX }.map(\.text).joined()
            .trimmingCharacters(in: .whitespaces)
    }

    /// 198 (B4): a line of Echo's own notices (their titles 「小蓝有一条回复没发出去」 「小蓝的屏幕共享停了」 「小蓝看不到…」
    /// 「小蓝只看到一个 App」; their bodies 「「chat」：why…」).
    /// 199 (Echo 198 11-28 18:36: 「用手机微信扫码登录」 over WeChat's window): an app's log-in page by its QR code.
    static func loggedOut(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            return ["扫码登录", "掃碼登錄", "扫码登陆", "扫一扫登录", "掃一掃登錄"].contains { t.contains($0) }
        }
    }

    static func ownNotice(_ text: String) -> Bool {
        let t = text.filter { !$0.isWhitespace }
        if ["小蓝有", "小蓝的", "小蓝看", "小蓝只", "小藍有", "小藍的", "小藍看", "小藍只"].contains(where: { t.hasPrefix($0) }) { return true }
        return t.hasPrefix("「") && (t.contains("」：") || t.contains("」:"))
    }

    /// 198 (user 11-28: 「下次遇到這個場景要麽能進去，要麽拉下來」): the unread count a list's title shows (「微信 (1)」),
    /// nil for none or for a chat's title (「测试群(6)」 is its head count).
    static func titleUnread(_ rows: [[Piece]]) -> Int? {
        let title = titleLine(rows)
        let told = WatchOCR.titled(title)
        guard told.group, listTitles.contains(told.name),
              let open = title.lastIndex(where: { $0 == "(" || $0 == "（" }) else { return nil }
        return Int(title[title.index(after: open)...].filter(\.isNumber))
    }

    /// 181: what a window's bottom band reads (its tab bar on a list), for the log when its app is not told.
    static func bottomText(_ rows: [[Piece]]) -> String {
        rows.joined().filter { $0.box.midY > 0.85 }.map(\.text).joined(separator: " ")
    }

    /// The chat list (its tab bar), a chat (its centred title, no tab bar), or neither.
    static func view(_ rows: [[Piece]]) -> View {
        if app(rows) != nil {
            // 219 (218 on the iPad, 12-03 09:17–09:50: WeCom made full screen and half again kept its tab bar — 消息 邮件
            // 文档 工作台 通讯录 — under its chats; every chat there was 「list」: a line sent and on the screen was 「企业
            // 微信里没有发出去」, a chat opened was 「没有打开群」, 29 of the soak's 52 WeCom orders failed till WeCom was
            // closed and opened again): a title that is no list's, with WeCom's quick bar over the tabs, is that chat
            let title = titleLine(rows)
            if !title.isEmpty, !listTitles.contains(WatchOCR.titled(title).name), weworkBar(rows) { return .chat(title) }
            return .list
        }
        if cancelButton(rows) != nil { return .unknown }  // searching: the field's words are no chat's title
        let title = titleLine(rows)
        // 180 (Echo 178, 11-25): with 小藍's keyboard up the tab bar is covered, and the WeChat list was read as a chat
        // called 微信 (every row reported as a message), WeCom's as one called 消息. Their titles say they are lists.
        if listTitles.contains(WatchOCR.titled(title).name) { return .list }
        return title.isEmpty ? .unknown : .chat(title)
    }

    /// 183: a window's app told by the window alone (its tab bar or list title, WeCom's quick bar, the chosen tab's colour).
    static func toldApp(_ rows: [[Piece]], crop: Data) -> XiaoLanOrders.App? {
        if let a = app(rows) { return a }
        if weworkBar(rows, crop: crop) { return .wework }  // 213: not on a chat of WeChat's grey
        guard view(rows) == .list, let px = WatchOCR.Pixels(crop) else { return nil }
        return tabApp(px)
    }

    /// 180: a chat's app by what only WeCom's chats show: the quick bar over the input (企业名片, 快捷回复, 发起收款).
    static func chatApp(_ rows: [[Piece]]) -> XiaoLanOrders.App { weworkBar(rows) ? .wework : .wechat }

    /// 213 (Echo 212, 11-30 15:32, the owner away: both windows left in 主人 with the keyboard up, WeCom's with a quote
    /// bar over its input — its quick bar gone under it — as the watch started: neither window's app was told, the
    /// order failed 「屏幕上没有企业微信的窗口」; a second later WeCom's chat, no bar read, was taken for WeChat's and
    /// WeChat's for WeCom's — the two swapped (WeCom's back arrow clicked in WeChat's window) until a list was read):
    /// a WeCom chat told by its grey too, where its bar is not read.
    static func chatApp(_ rows: [[Piece]], crop: Data) -> XiaoLanOrders.App {
        let grey = WatchOCR.Pixels(crop).flatMap { chatGrey($0) }
        return grey == .wework || (weworkBar(rows) && grey != .wechat) ? .wework : .wechat
    }

    /// 213: WeCom's chat by its grey, bluish (236, 237, 241) where WeChat's is flat (237, 237, 237) — the strips
    /// `chatBackground` reads; five or more of their points the chat's grey, four in five of those 3 or more bluer than
    /// red. Over 4,400 frames recorded on the iPad (11-28 to 11-30: lists, chats, pages, pictures, both windows)
    /// WeChat's window never read so; a window that does not read so is not thereby WeChat's.
    static func weworkGrey(_ px: WatchOCR.Pixels) -> Bool { chatGrey(px) == .wework }

    /// 213: whose chat a window's grey is — WeCom's (above), or WeChat's: four in five of those points no bluer than
    /// red by more than 1. Neither: nil (another page, a chat mid-slide, a screen whose greys read otherwise). On the
    /// same frames WeCom's window read as WeChat's once in 1,423 chats (a chat sliding out over its list).
    static func chatGrey(_ px: WatchOCR.Pixels) -> XiaoLanOrders.App? {
        var tints: [Int] = []
        for x in [0.015, 0.03, 0.985] {
            for y in stride(from: 0.3, through: 0.7, by: 0.05) {
                let (r, g, b) = px.rgb(x, y)
                guard (230...240).contains(r), (230...240).contains(g), (230...244).contains(b), b - r <= 6 else { continue }
                tints.append(b - r)
            }
        }
        guard tints.count >= 5 else { return nil }
        if tints.filter({ $0 >= 3 }).count * 5 >= tints.count * 4 { return .wework }
        if tints.filter({ $0 <= 1 }).count * 5 >= tints.count * 4 { return .wechat }
        return nil
    }

    /// 213 (the kernel's 「发送前核对 · 渠道与目标」, the channel): the window a message for `app` is about to be typed into
    /// is a chat of the other app's — WeCom's grey when the message is WeChat's; WeChat's grey and no quick bar read
    /// when it is WeCom's.
    static func otherAppsChat(_ app: XiaoLanOrders.App, grey: XiaoLanOrders.App?, bar: Bool) -> Bool {
        app == .wechat ? grey == .wework : (grey == .wechat && !bar)
    }

    /// 182 (Echo 181, 11-26: WeCom left in 企微测试群, a title WeChat has too, was nobody's window: "no chat of WeChat or
    /// WeCom; left alone", its list and the owner's private message never looked at): WeCom's quick bar over the input
    /// tells its chats wherever they are.
    /// 192 (B26): a window of Echo's own — two of its pages' titles or rows read in it.
    static let echoWords: Set<String> = ["微信守候", "守候設定", "打開微信", "打開企業微信", "開發板與畫面", "指令記錄", "工具箱",
                                         "進階設定", "開始守候", "停止守候", "Echo",
                                         // as OCR may read them (simplified)
                                         "守候设定", "打开微信", "打开企业微信", "开发板与画面", "指令记录", "进阶设定", "开始守候"]
    static func echoWindow(_ rows: [[Piece]]) -> Bool {
        rows.joined().filter { echoWords.contains($0.text.filter { !$0.isWhitespace }) }.count >= 2
    }

    /// 213 (found reading the code with the owner away, 11-30): any piece holding one of the bar's words was the bar —
    /// a line of a WeChat chat that says 「客户转账」 or 「企业名片」 in a sentence made WeChat's window WeCom's. A
    /// button of the bar reads as its word and an icon's misread at most (「山企业名片」, 「¥发起收款」, 「时服务总结」),
    /// or two of its words run into one piece; a longer line is a message.
    static func weworkBar(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            let words = WatchOCR.quickBarWords.filter { t.contains($0) }
            return words.count >= 2 || words.contains { t.count <= $0.count + 2 }
        }
    }

    /// 213: the quick bar read in a window that is not a chat of WeChat's grey (a line of a WeChat chat that is just
    /// 「企业名片」 reads as a button of the bar).
    static func weworkBar(_ rows: [[Piece]], crop: Data) -> Bool {
        weworkBar(rows) && (WatchOCR.Pixels(crop).map { chatGrey($0) != .wechat } ?? true)
    }

    /// 213: what tells one window's app, for `tell`: its own signs' telling (tab bar, list title, WeCom's quick bar, the
    /// chosen tab's colour) and — looked at only when those tell nothing — whether it shows a chat's grey, whether
    /// that grey is WeCom's, whether it is Echo's own window.
    struct SideSign {
        var side: Int
        var told: XiaoLanOrders.App?
        var chat = false, blue = false, echo = false
    }

    /// 213: each side's app after a look at the windows — 181's rules and two more — with nothing read here: `paneTell`
    /// reads the signs and keeps the result.
    /// - A window told by its own signs is that app's (181).
    /// - One not told and nobody's yet whose grey is WeCom's chat's is WeCom's, unless another window is (213).
    /// - Of two windows, one told or known: the other, showing a chat's grey and nobody's yet (or held to be the same
    ///   app), is the other app's (181).
    /// - Still nobody's, of two windows, not Echo's own: the app that side held when both were last told by their own
    ///   signs (`hint`, kept between watches) — unless the other window is that app's, or the window is a chat of the
    ///   other app's grey. (Echo 212, 11-30 16:06 and 16:18: WeCom left on a file's preview, WeChat on 聊天详情, as the
    ///   watch started were nobody's for good: 「no chat of WeChat or WeCom; left alone」, 「屏幕上没有…的窗口」.)
    /// `by`: the sides the two 213 rules told now ("grey", "hint"), for the log.
    static func tell(_ signs: [SideSign], known: [Int: XiaoLanOrders.App], hint: [Int: XiaoLanOrders.App])
        -> (apps: [Int: XiaoLanOrders.App], by: [Int: String]) {
        var apps = known
        var by: [Int: String] = [:]
        for (i, s) in signs.enumerated() where s.told == nil && apps[s.side] == nil && s.blue {
            let taken = signs.indices.contains { $0 != i && (signs[$0].told ?? apps[signs[$0].side]) == .wework }
            if !taken {
                apps[s.side] = .wework
                by[s.side] = "grey"
            }
        }
        for (i, s) in signs.enumerated() {
            if let a = s.told {
                apps[s.side] = a
                continue
            }
            guard signs.count == 2 else { continue }
            let beside = signs[1 - i]
            if let o = beside.told ?? apps[beside.side], apps[s.side] == nil || apps[s.side] == o, s.chat {
                apps[s.side] = o == .wework ? .wechat : .wework
            }
            if apps[s.side] == nil, s.side != 2, !s.echo, let h = hint[s.side], (beside.told ?? apps[beside.side]) != h,
               !(h == .wework && s.chat && !s.blue), !(h == .wechat && s.blue) {
                apps[s.side] = h
                by[s.side] = "hint"
            }
        }
        return (apps, by)
    }

    /// 213: which app each side held when both windows were last told by their own signs, kept between watches.
    static let sidesKey = "paneSidesV1"
    static func savedSides(_ store: UserDefaults = .standard) -> [Int: XiaoLanOrders.App] {
        var sides: [Int: XiaoLanOrders.App] = [:]
        for (k, v) in store.dictionary(forKey: sidesKey) ?? [:] {
            if let side = Int(k), let name = v as? String, let app = XiaoLanOrders.App(rawValue: name) { sides[side] = app }
        }
        return sides
    }
    static func saveSides(_ sides: [Int: XiaoLanOrders.App], _ store: UserDefaults = .standard) {
        var raw: [String: String] = [:]
        for (side, app) in sides { raw[String(side)] = app.rawValue }
        store.set(raw, forKey: sidesKey)
    }

    /// 182 (Echo 181, 11-26: a chat left on its 按住 说话 bar, the white button taken for the input field: "小蓝输入法没有
    /// 打出字"): the voice bar's button reads 按住 说话; the switch back to typing is the round button at the bar's left.
    /// WeCom's typing field reads 发消息或按住…, which does not start with 按住.
    static func voiceToggle(_ rows: [[Piece]]) -> CGPoint? {
        rows.joined().first { p in
            let t = p.text.filter { !$0.isWhitespace }
            return p.box.midY > 0.55 && (t.hasPrefix("按住说") || t.hasPrefix("按住說") || t.hasPrefix("按住讲") || t.hasPrefix("按住講"))
        }.map { CGPoint(x: 0.055, y: $0.box.midY) }
    }

    /// 213 (Echo 212 11-30 15:41): WeCom's side drawer over its list — the owner's name, 「我的名片」, the enterprises to
    /// switch between, 「高级功能」, 「创建/加入企业」, 「设置」 (read on the iPad: 「我的名片」 at 0.157, 「创建/加入企业」 by its
    /// foot): 「我的名片」 with either of the foot's two.
    /// 222: the spot that closes WeCom's drawer (the strip of its list by the window's right edge) kept clear of
    /// 辅助触控's button when that sits by it: under the button, or over it when the window ends too soon below.
    static func drawerClose(_ spot: CGPoint, clearOf button: CGPoint?, in r: CGRect) -> CGPoint {
        guard let b = button, abs(b.x - spot.x) < 0.09, abs(b.y - spot.y) < 0.09 else { return spot }
        let under = b.y + 0.11, over = b.y - 0.11
        return CGPoint(x: spot.x, y: under <= r.maxY - 0.12 ? under : max(over, r.minY + 0.12))
    }

    static func weworkDrawer(_ rows: [[Piece]]) -> Bool {
        let t = rows.joined().map { $0.text.filter { !$0.isWhitespace } }
        guard t.contains(where: { $0.contains("我的名片") }) else { return false }
        return t.contains { $0.contains("高级功能") || $0.contains("高級功能") || $0.contains("加入企业") || $0.contains("加入企業") }
    }

    /// 182 (user 11-26: "點聊天空白處收鍵盤"; Esc did not put 小藍's keyboard down, and it covered the other window's
    /// tab bar): a spot of bare chat background above the input bar, clear across the middle (no bubble, no time line;
    /// avatars stay outside 0.15–0.85), lowest first. Nil when there is none.
    /// 183 (Echo 182 overnight, 11-26: the tap went on a time line, "11月26日 星期四 04:08", and the keyboard stayed up;
    /// its grey strokes fell between the 0.035 samples): every second pixel across, over a band 0.012 above and below.
    static func blankSpot(_ px: WatchOCR.Pixels, above bottom: Double) -> CGPoint? {
        let stepX = max(2.0 / Double(px.w), 0.002), stepY = max(2.0 / Double(px.h), 0.002)
        func bare(_ y: Double) -> Bool {
            stride(from: 0.15, through: 0.85, by: stepX).allSatisfy { x in
                let (r, g, b) = px.rgb(x, y)
                return (225...244).contains(r) && (225...244).contains(g) && (225...247).contains(b)
                    && max(r, g, b) - min(r, g, b) <= 8
            }
        }
        var y = bottom - 0.03
        while y > 0.15 {
            if stride(from: y - 0.012, through: y + 0.012, by: stepY).allSatisfy(bare) { return CGPoint(x: 0.5, y: y) }
            y -= 0.006
        }
        return nil
    }

    /// 183: the top of a window where a click goes only on a pointer seen there (its title bar: the back arrow, 取消,
    /// WeChat's ＋; the ••• and close above them).
    /// 184 (Echo 183, 11-26: the band to 0.12 took in the lists' search box, 0.10, and no search ever ran): the title bar
    /// only (0.08).
    static let topBand = 0.08

    /// 183 (Echo 182 overnight, 11-26: a second 取消 after a search, clicked unseen, hit WeChat's ＋ on the list behind
    /// it, and its menu stayed open for three minutes): the ＋ menu, by two of its rows.
    static let plusMenuWords = ["发起群聊", "發起群聊", "添加朋友", "加好友", "扫一扫", "掃一掃", "收付款", "加入企业", "添加客户"]
    /// 213 (the owner away, 11-30; the same fault as the quick bar's and the tab bar's that day): two of its words
    /// anywhere in a window were the menu — a chat with 「你扫一扫添加朋友就行」 in it was a window with its ＋ menu
    /// open, clicked to close it every 2 s and never read. The menu's rows are its words and an icon's misread at most
    /// (「•发起群聊」, 「2+添加朋友」, 「日扫一扫」), in the window's right part under its title bar (on the iPad
    /// 11-30: 0.74–0.80 across, 0.11–0.42 down).
    static func plusMenu(_ rows: [[Piece]]) -> Bool {
        let texts = rows.joined().filter { Double($0.box.midX) > 0.55 && Double($0.box.midY) < 0.5 }
            .map { $0.text.filter { !$0.isWhitespace } }
        return Set(plusMenuWords.filter { w in texts.contains { $0.contains(w) && $0.count <= w.count + 2 } }).count >= 2
    }
    /// Where a click closes that menu and does nothing else: the title bar's bare left part (the list has no button there).
    /// 213 (Echo 212, 11-30 16:08–16:11, the owner away: WeChat's ＋ menu open over a full list — a back click meant
    /// for WeCom's arrow had gone to WeChat's ＋ — was clicked there, seen on the spot, 50 times, every 2 s, and stayed
    /// open; WeChat's orders failed 「微信的＋菜单没有关掉」): a click on the title bar does not close it. Kept for
    /// the tests that name it; `menuCloseAt(_:)` is where the click goes.
    static let menuCloseSpot = CGPoint(x: 0.25, y: 0.058)
    /// 213: where a click does close it, the menu open: the search box's left end, under the title bar (the menu's
    /// own cover takes the click: the search does not open). On the iPad 11-30: WeChat's closed by a click at (0.100,
    /// 0.097) of the screen, WeCom's at (0.600, 0.097) — 0.205 across each window, the box 0.110 down it; the box's own
    /// 「搜索」 gives its height when read.
    static func menuCloseAt(_ rows: [[Piece]]) -> CGPoint {
        let box = rows.joined().first { p in
            (0.085...0.16).contains(Double(p.box.midY)) && ["搜索", "搜尋", "Search"].contains { p.text.contains($0) }
        }
        return CGPoint(x: 0.205, y: box.map { Double($0.box.midY) } ?? 0.110)
    }

    /// 183 (user 11-25: "所有紅點都要消失…行业资讯也要點掉"; logs 11-26: its mark stayed all night): the marked rows that
    /// are no one's chat (news, team, tools). Opened after any chat's, read into the notices, never reported.
    /// 238: `service`, a row whose name is drawn in WeChat's service-account blue (`serviceName`), is no chat either.
    static func systemMarked(_ rows: [[Piece]], red: (CGRect) -> Double,
                             service: (CGRect) -> Bool = { _ in false }) -> [(name: String, at: CGPoint)] {
        entries(rows).filter { (notChats.contains($0.name) || service($0.box)) && red(badgeArea($0.box)) >= WatchChatOpen.badgeShare }
            .sorted { $0.box.midY < $1.box.midY }
            .map { (name: $0.name, at: CGPoint(x: 0.5, y: $0.box.midY)) }
    }

    /// 183 (Echo 182, 11-26: 简体拼音 over the chat, its white keys taken for the input field, a key typed; its letters
    /// reported as 测试群's messages): the top of a system keyboard's keys in a window (window fractions), nil when none.
    static func keyboardTop(_ rows: [[Piece]]) -> Double? {
        let lowRows = rows.filter { ($0.map(\.box.minY).min() ?? 0) >= 0.45 }
        let low = lowRows.joined()
        // a key: one Latin letter, with the digit or sign printed over it on 简体拼音 ("1 q", "%z")
        let letters = low.filter { p in
            p.text.count <= 3 && p.text.filter { $0.isASCII && $0.isLetter }.count == 1
        }
        let words = low.filter { CandidatePicker.keyboardWords.contains($0.text.trimmingCharacters(in: .whitespaces)) }
        // 186 (B27, Echo 185, 11-26: 简体拼音 left on its 123 page by the owner — no letters on it — was not seen as a
        // keyboard): a row of six or more one-digit keys is one too (a chat's lines of one digit are on rows of their own).
        let digitRows = lowRows.filter { row in
            row.filter { p in p.text.count <= 3 && p.text.filter(\.isNumber).count == 1 && !p.text.contains(where: \.isLetter) }.count >= 6
        }
        guard letters.count >= 6 || !digitRows.isEmpty || CandidatePicker.keyboardUp(rows: lowRows) else { return nil }
        return (letters + words + Array(digitRows.joined())).map { Double($0.box.minY) }.min()
    }

    /// 186 (B25, Echo 185, 11-26: the bar's 发起收款 was clicked for the field): the bottom of WeCom's quick bar (企业名片
    /// / 发起收款 / 快捷回复 / 推荐客服) in a window, nil when none of it is read.
    static func quickBarBottom(_ rows: [[Piece]]) -> Double? {
        rows.joined().filter { p in WatchOCR.quickBarWords.contains { p.text.contains($0) } }.map { Double($0.box.maxY) }.max()
    }

    /// 186 (user 11-26: a WeCom group is WeCom's to answer): a chat title read with WeCom's logo after it, as an
    /// external group shows on WeChat's side ("企微测试群（7）Q").
    /// 188: a row of WeChat's list whose name has WeCom's logo after it (OCR 「企微测试群Q」, 11-27): a WeCom group.
    static func weComGroupRow(_ rows: [[Piece]], name: String) -> Bool {
        rows.joined().contains { p in
            let raw = WatchChatOpen.withoutTime(p.text.filter { !$0.isWhitespace })
            guard let last = raw.last, weComLogoGlyphs.contains(last) else { return false }
            return WatchOCR.withoutIconTail(raw) != raw && listName(p.text) == name
        }
    }

    /// 248 (12-11, Echo 247: CHIME_GROUP_EXAMPLE（92）A — a muted personal group whose grey mute bell OCR reads as 「A」 —
    /// was treated as a WeCom group and never reported): after the head count, a WeCom group carries WeCom's round logo
    /// (read as Q/O/0/9/◎/の…), whereas a bare mute bell (A/△/🔔…) is a personal group's.
    static let weComLogoGlyphs: Set<Character> = Set("QqＱOoＯ0０9◎○〇の@")

    static func weComGroupTitle(_ title: String) -> Bool {
        let t = title.trimmingCharacters(in: .whitespaces)
        guard WatchOCR.titled(t).group,
              let r = t.range(of: #"[（(]\d+[)）]([^()（）\p{Han}]{1,3})$"#, options: .regularExpression),
              let close = t[r].firstIndex(where: { $0 == ")" || $0 == "）" }) else { return false }
        let tail = t[t.index(after: close)..<r.upperBound]
        return tail.contains { weComLogoGlyphs.contains($0) }
    }

    /// 250 (owner 12-11: 「如果右邊企微沒有的群，左邊個微加的企微的群就正常處理，如果右邊和左邊同時有的企業微信群，那就右邊爲主」):
    /// whether a WeCom-logo group seen on WeChat's side actually exists on the right-side WeCom pane (seen on WeCom's
    /// chat list, currently open in WeCom, or ever opened in WeCom history).
    @MainActor static func isSharedWeComGroup(_ name: String, weworkSeen: Set<String>, historyKeys: [String]) -> Bool {
        if weworkSeen.contains(where: { WatchChatOpen.sameChat($0, listName: name) }) { return true }
        for k in historyKeys where k.hasPrefix("wework|") {
            let other = String(k.dropFirst("wework|".count))
            if WatchChatOpen.sameChat(other, listName: name) { return true }
        }
        return false
    }

    /// 180: a chat of WeChat or WeCom by its background down the window's left margin: WeChat (237, 237, 237), WeCom
    /// (236, 237, 241), measured 11-25; the Settings app's grouped background (242, 242, 247) or white is neither.
    static func chatBackground(_ px: WatchOCR.Pixels) -> Bool {
        let ys = Array(stride(from: 0.3, through: 0.7, by: 0.05))
        // 198 (B18, Echo 197 11-28 16:18: WeCom's window from 0.500 of the screen, its 0.015 strip on the split's shadow
        // (202, 203, 207) — its chat's grey (236, 237, 241) further in — and 企微测试群 told no chat, left alone): three
        // strips, the left edge, a little in, and the right edge; any one of them the chat's grey is enough
        return [0.015, 0.03, 0.985].contains { x in
            let hits = ys.filter { y in
                let (r, g, b) = px.rgb(x, y)
                return (230...240).contains(r) && (230...240).contains(g) && (230...244).contains(b) && b - r <= 6
            }.count
            return hits * 2 > ys.count
        }
    }

    /// The chat lists' own titles (WeChat's carries the unread count: 微信(3)).
    static let listTitles: Set<String> = ["微信", "消息", "WeChat", "Chats", "Messages"]

    /// 210: the chat lists' tab labels (WeChat's and WeCom's), as read.
    static let tabLabels: Set<String> = ["微信", "徽信", "通讯录", "通訊錄", "发现", "發現", "我", "消息", "邮件", "郵件", "文档", "文檔",
                                         "工作台", "日程", "会议", "會議"]
    /// 210: words along a window's foot (under 0.935 of it) that are none of the tab bar's — a page's own bar (an
    /// article's 「+关注」 and its counts): no list's tab bar there.
    static func footWordsNoTabs(_ rows: [[Piece]]) -> Bool {
        rows.joined().contains { p in
            let t = p.text.filter { !$0.isWhitespace }
            // a tab's unread count (「12」, 「99+」) is the tab bar's own
            return Double(p.box.midY) > 0.935 && t.count >= 2 && !tabLabels.contains(t) && t.contains { !$0.isNumber && $0 != "+" }
        }
    }

    /// Where to tap to type: the white field at the bottom of a chat window, found from the bottom up (WeCom's row of
    /// buttons above it, 企业名片 / 快捷回复, is grey-white and left alone). Three columns, two of them white: the hint
    /// text (轻触说话转文字, 发消息或按住…) and WeChat's microphone cover one at most. Tapped left of the middle, on the
    /// hint, clear of the microphone.
    /// 183: `above`, a system keyboard's top: its white keys are no field (the field sits over the keyboard).
    /// 184 (Echo 183, 11-26: 简体拼音 up, its keys not read as a keyboard, a white key clicked for the field): the field's
    /// white sits under the input bar's light grey (~246); a key's under the keyboard's grey (~226): a white band with no
    /// light bar right over it is a key, and the field is looked for higher up.
    static func inputField(_ px: WatchOCR.Pixels, above: Double = 1) -> CGPoint? {
        let xs = [0.135, 0.50, 0.66]
        func white(_ y: Double) -> Bool {
            xs.filter { x in
                let (r, g, b) = px.rgb(x, y)
                return r >= 250 && g >= 250 && b >= 250
            }.count >= 2
        }
        // 187 (B23, Echo 186, 11-26: 「【第三方测试】185引用」, a white bubble on the chat's 237, passed for the field and was
        // clicked twice; measured that day: WeChat's input bar 245–246 and chat 237, WeCom's bar 246 and chat 237): the
        // light bar over the field is 242 or more, so a bubble on the chat's grey is no field.
        // 189 (N36, Echo 189, 11-27 12:58 首爾: WeChat's bar showed only ~7 px of its 246 over the field, so 0.008 up
        // (9 px of that window) was the chat's 237: the field was refused and the white bubble over it, 「帮我查一下啊…」,
        // taken and clicked; no keyboard came, four replies not sent): looked at 0.005 up, past a bubble's soft edge
        // (1–2 px) and inside the bar's thin top
        // 214 (Echo 213 on the iPad, 12-01 00:15 and 01:23: WeChat's chat scrolled up — a back's click that missed, the
        // quote's search — one of my green bubbles showing through the top of the bar, the strip over the field
        // (234, 247, 229), under 242: the field at the bottom refused, a file's white card half way up taken — 「微信的
        // 输入框没找准（找到的在聊天中间）」 — or nothing — 「微信里没找到输入框」 — and a reply not sent four times of
        // four): for the band at the window's bottom, where the bar rests with no keyboard up, a strip tinted by what
        // is under the bar is the bar's too — one colour 243 or more, none under 222; the chat's grey is 237 on all
        // three and a keyboard's 226–231. Over 26,500 windows of recorded frames 35 chats' fields are found so (27 a
        // card half way up before, 8 none), no chat's answer is another.
        func barOver(_ y: Double, tinted: Bool) -> Bool {
            xs.filter { x in
                let (r, g, b) = px.rgb(x, max(0, y - 0.005))
                if (r * 3 + g * 6 + b) / 10 >= 242 { return true }
                return tinted && max(r, g, b) >= 243 && min(r, g, b) >= 222
            }.count >= 2
        }
        let step = 1 / Double(px.h)
        var y = min(1, above) - step, bottom: Double?
        while y > 0.3 {  // 180: with the keyboard up the field sits right over it, half way up the window
            if white(y) {
                if bottom == nil { bottom = y }
            } else if let b = bottom {
                if b - y >= 0.015 && barOver(y, tinted: b >= 0.93) { return CGPoint(x: 0.30, y: (b + y) / 2) }
                bottom = nil
            }
            y -= step
        }
        return nil
    }

    /// 213 (Echo 212 on the iPad, 11-30 15:46, the owner away: a quote bar left under WeChat's field — a quote that
    /// stopped half way, or a hand's; WeChat keeps it with the chat's draft — and the next plain message went out
    /// quoting that old line): the ✕ of a quote bar under the field (window fractions); nil: no bar there. The bar is a
    /// flat grey box (234) about as wide as the field, right under it on the input bar's ground (246), the ground again
    /// at its sides and under it, its ✕ a darker disc by its right end. Measured on the iPad: the field 0.6438–0.6875
    /// of the screen, the box 0.693–0.738, its ✕ at (0.3375, 0.716). Over 11,388 recorded frames (11-28 to 11-30) it
    /// is found where a bar is (125 frames) and nowhere else; WeCom's bar sits over its field and is not this one.
    static func quoteBarClose(_ px: WatchOCR.Pixels, above: Double = 1) -> CGPoint? {
        guard let field = inputField(px, above: above) else { return nil }
        let w = px.w, h = px.h
        func at(_ x: Int, _ y: Int) -> (Int, Int, Int) { px.rgb((Double(x) + 0.5) / Double(w), (Double(y) + 0.5) / Double(h)) }
        func luma(_ p: (Int, Int, Int)) -> Int { (p.0 * 3 + p.1 * 6 + p.2) / 10 }
        func white(_ p: (Int, Int, Int)) -> Bool { p.0 >= 250 && p.1 >= 250 && p.2 >= 250 }
        func flat(_ p: (Int, Int, Int)) -> Bool { (224...241).contains(p.0) && abs(p.0 - p.1) <= 3 && abs(p.1 - p.2) <= 3 }
        let xm = Int(0.30 * Double(w))
        var y = Int(Double(field.y) * Double(h))
        while y < h - 4, white(at(xm, y)) { y += 1 }  // down the field to its bottom
        var ground = 0
        while y < h - 4, luma(at(xm, y)) >= 242, !white(at(xm, y)) { y += 1; ground += 1 }
        guard ground >= 1, Double(ground) <= 0.016 * Double(h) else { return nil }
        let top = y, row = top + 3  // the box's top padding, over its words
        guard row < h, flat(at(xm, row)) else { return nil }
        var xl = xm, xr = xm
        while xl > 2, flat(at(xl - 1, row)) { xl -= 1 }
        while xr < w - 3, flat(at(xr + 1, row)) { xr += 1 }
        guard Double(xr - xl) >= 0.45 * Double(w), Double(xr - xl) <= 0.80 * Double(w),
              luma(at(max(0, xl - 4), row)) >= 242, luma(at(min(w - 1, xr + 4), row)) >= 242 else { return nil }
        var bottom = top
        while bottom < h - 1, flat(at(xl + 4, bottom + 1)) { bottom += 1 }  // down its left padding
        guard Double(bottom - top) >= 0.018 * Double(h), Double(bottom - top) <= 0.085 * Double(h),
              bottom + 3 >= h || luma(at(xl + 4, bottom + 3)) >= 242 else { return nil }
        let mid = (top + bottom) / 2
        let from = xr - Int(0.10 * Double(w)), to = xr - Int(0.02 * Double(w))
        guard from < to else { return nil }
        let dark = (from..<to).filter { (140...215).contains(luma(at($0, mid))) }
        guard dark.count >= 6, let a = dark.first, let b = dark.last, b - a <= 26 else { return nil }
        return CGPoint(x: (Double(a + b) / 2 + 0.5) / Double(w), y: (Double(mid) + 0.5) / Double(h))
    }

    /// 205 (user 11-29: 「起點隨機，弧度隨機，長度隨機，只有終點是對的」; every drag set off from one fixed spot — reading a
    /// page down, thirty times from the window's middle): a drag's two ends (window fractions) as they go this time —
    /// both moved together by up to ±0.06 across and ±0.03 down, the drag up to a twelfth longer or shorter, kept
    /// inside the window (0.08–0.92 across, 0.12–0.9 down). Its curve is the pointer's own (PadCurve).
    static func dragEnds(_ a: CGPoint, _ b: CGPoint,
                         random: (ClosedRange<Double>) -> Double = { Double.random(in: $0) }) -> (a: CGPoint, b: CGPoint) {
        func inside(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: min(max(x, 0.08), 0.92), y: min(max(y, 0.12), 0.9)) }
        let start = inside(Double(a.x) + random(-0.06...0.06), Double(a.y) + random(-0.03...0.03))
        let k = random(0.92...1.08)
        let end = inside(Double(start.x) + Double(b.x - a.x) * k, Double(start.y) + Double(b.y - a.y) * k)
        return (start, end)
    }

    /// List entries that are no one's chat (WeChat's, and WeCom's own news, team and tools).
    static let notChats: Set<String> = WatchChatOpen.notChats.union(
        ["行业资讯", "行業資訊", "企业微信团队", "企業微信團隊", "企业微信", "通知", "审批", "審批", "打卡", "日程", "会议", "會議",
         "微盘", "微盤", "邮件", "郵件", "汇报", "匯報", "公告", "待办", "待辦"])

    /// A list title as a chat's name: no time read with it, no WeCom tag after it ("外部", "@微信").
    static func listName(_ text: String) -> String {
        var t = WatchOCR.withoutIconTail(WatchChatOpen.withoutTime(text.filter { !$0.isWhitespace }))
        for tag in ["外部", "@微信", "＠微信"] where t.hasSuffix(tag) && t.count > tag.count { t = String(t.dropLast(tag.count)) }
        return t
    }

    /// 184: a list's lines of text (titles and previews), each joined across its pieces.
    static func listBody(_ rows: [[Piece]]) -> [(text: String, box: CGRect)] {
        rows.compactMap { row -> (text: String, box: CGRect)? in
            // 198 (Echo 197 11-28 05:17: WeChat's list scrolled past its search bar, 测试群's title at 0.104 and its mark
            // never seen; the title bar's 「微信 (1)」 sits at ~0.053): from 0.085 down
            let pieces = row.filter {
                (0.12...0.62).contains($0.box.minX) && (0.085...0.92).contains($0.box.midY)
                    && !($0.box.minX < 0.20 && markNumber($0.text) != nil)
            }
            guard !pieces.isEmpty else { return nil }
            return (pieces.map(\.text).joined(), pieces.reduce(CGRect.null) { $0.union($1.box) })
        }
    }

    /// 252 (owner 12-11, 小风's preview 「🌟📕很长很长的名…」 & 某某某某's 「❤️甲乙丙丁…」): Apple Vision OCR skips
    /// leading Unicode emojis/icons, shifting a preview's minX right of its title by 0.05–0.18 (beyond ±0.04), or a
    /// title starting with an emoji slightly right of a plain-text preview. `listBody` already excludes timestamps (>0.62).
    static func previewAligned(previewX: CGFloat, titleX: CGFloat) -> Bool {
        let dx = previewX - titleX
        return dx >= -0.12 && dx <= 0.22
    }

    /// 184 (C12; Echo 183, 11-26: 「OWNER_WECHAT_REMARK: 【第三方测试】群消息1」 on WeChat's list, but in the group iPad WeChat
    /// showed no name over the bubble, the sender read as the group's name and the line was dropped): who wrote the
    /// line the row titled `name` previews, nil when it names no one.
    static func previewSender(_ rows: [[Piece]], of name: String) -> String? {
        let body = listBody(rows)
        guard let title = body.first(where: { listName($0.text) == name }),
              let preview = body.filter({ previewAligned(previewX: $0.box.minX, titleX: title.box.minX) && (0.015...0.045).contains($0.box.midY - title.box.midY) })
                .min(by: { $0.box.midY < $1.box.midY }) else { return nil }
        return senderOf(preview.text)
    }

    /// 186 (B24): the preview under the row of `chat` as read, nil when the row is not in view.
    static func previewText(_ rows: [[Piece]], of chat: String) -> String? {
        let body = listBody(rows)
        guard let title = body.first(where: { WatchChatOpen.sameChat(chat, listName: listName($0.text)) }),
              let preview = body.filter({ previewAligned(previewX: $0.box.minX, titleX: title.box.minX) && (0.015...0.045).contains($0.box.midY - title.box.midY) })
                .min(by: { $0.box.midY < $1.box.midY }) else { return nil }
        return preview.text
    }

    /// The writer a list preview names: "OWNER_WECHAT_REMARK: …" / "OWNER_WECHAT_REMARK：…", after any "[2条]" or "[有人@我]"; nil for a
    /// preview with none ("[语音] 2\"", "【模拟服务器】收到：嗨", the owner's own line).
    static func senderOf(_ preview: String) -> String? {
        var t = Substring(preview.trimmingCharacters(in: .whitespaces))
        while t.hasPrefix("["), let close = t.firstIndex(of: "]"), t.distance(from: t.startIndex, to: close) <= 10 {
            t = t[t.index(after: close)...].drop { $0 == " " }
        }
        guard let colon = t.firstIndex(where: { $0 == ":" || $0 == "：" }) else { return nil }
        let who = t[..<colon].trimmingCharacters(in: .whitespaces)
        guard (1...20).contains(who.count), !who.allSatisfy(\.isNumber), !who.contains(where: { "[]【】「」《》\"“”".contains($0) }) else { return nil }
        let name = listName(who)
        return name.isEmpty ? nil : name
    }

    /// The list rows: a title with a smaller preview line just under it.
    static func entries(_ rows: [[Piece]]) -> [(name: String, box: CGRect)] {
        let body = listBody(rows)
        return body.compactMap { t in
            let below = body
                .filter { p in previewAligned(previewX: p.box.minX, titleX: t.box.minX) }
                .map { p in p.box.midY - t.box.midY }
                .filter { d in (0.015...0.045).contains(d) }
                .min()
            guard let below else { return nil }
            // 181 (Echo 180, 11-25: "同事们在看《安克被告…》", 行业资讯's preview, was opened as a chat once the window's
            // scale changed): a line with a title right above it, closer than 1.5 times the line under it, is a preview.
            let hasTitleAbove = body.contains { p in
                previewAligned(previewX: t.box.minX, titleX: p.box.minX)
                    && (0.005...(below * 1.5)).contains(t.box.midY - p.box.midY)
            }
            if hasTitleAbove { return nil }
            let name = listName(t.text)
            return name.isEmpty ? nil : (name: name, box: t.box)
        }
    }

    /// 268 (267 on the iPad, 12-28 05:28 Taipei: the owner's row, its last line 「1」 — one thin digit the reading of the
    /// screen leaves out — was no row at all: 「微信 (1)」 on the title, the mark plain to see on his picture, and the list
    /// pulled down for two minutes): a title in line with the other rows' with nothing read a row's height about it. Only
    /// a row whose mark is plain (its shape, or its number) is taken this way (marked).
    static func loneTitles(_ rows: [[Piece]]) -> [(name: String, box: CGRect)] {
        let body = listBody(rows), known = entries(rows)
        guard known.count >= 2 else { return [] }
        return body.compactMap { t in
            guard !known.contains(where: { $0.box == t.box }), known.contains(where: { abs($0.box.minX - t.box.minX) <= 0.02 }),
                  !body.contains(where: { $0.box != t.box && abs($0.box.midY - t.box.midY) <= 0.05 }) else { return nil }
            let name = listName(t.text)
            return name.isEmpty ? nil : (name: name, box: t.box)
        }
    }

    /// Where a row's red mark sits: the avatar's top-right corner, just left of and above the title.
    static func badgeArea(_ title: CGRect) -> CGRect {
        CGRect(x: title.minX - 0.075, y: title.midY - 0.045, width: 0.07, height: 0.05)
    }

    /// 191 (user 11-27: 「未讀…就是帶那個紅色的小點，一個未讀，兩個未讀…一二三四那種的」): the number on a chat's red mark
    /// (「4」, 「99+」 as 99), read in its badge area; nil for a muted chat's bare dot or a number not read.
    static func markCount(_ rows: [[Piece]], name: String) -> Int? {
        guard let row = (entries(rows) + loneTitles(rows)).first(where: { $0.name == name }) else { return nil }
        let area = badgeArea(row.box).insetBy(dx: -0.01, dy: -0.01)
        for p in rows.joined() where area.contains(CGPoint(x: p.box.midX, y: p.box.midY)) {
            if let n = markNumber(p.text) { return n }
        }
        return nil
    }

    /// 243: a mark's number read in the badge area `area`.
    static func numberOn(_ rows: [[Piece]], _ area: CGRect) -> Bool {
        let around = area.insetBy(dx: -0.01, dy: -0.01)
        return rows.joined().contains { around.contains(CGPoint(x: $0.box.midX, y: $0.box.midY)) && markNumber($0.text) != nil }
    }

    /// A mark's number as read: 「4」, 「99+」 (99); nil for anything else.
    static func markNumber(_ text: String) -> Int? {
        let t = text.filter { !$0.isWhitespace }
        let digits = t.hasSuffix("+") ? String(t.dropLast()) : t
        guard !digits.isEmpty, digits.count <= 3, digits.allSatisfy(\.isASCII), let n = Int(digits), n > 0 else { return nil }
        return n
    }

    /// The chats with a red mark, top first (fractions of the window): the row to tap.
    /// 243: `shape`, when given, the red of the area that is a mark's (Vision.markRedShare): a row's red that is none
    /// (its picture's own) is no mark — unless a number was read on it (a mark on a red picture runs into its red).
    /// 244 (243 on the iPad, 12-10 09:43Z: a friend's mark 「3」 on a picture with a red background, the mark's red run
    /// into the picture's — some of it the mark's own pink-red — no number read; WeChat's title 「微信 (3)」, no row
    /// marked, the list pulled down every 16 s and the friend's lines not read; the owner: 「剛才在沒有更新之前，他還能
    /// 認出來呀」): the title says some are unread and no row in view has a mark's shape: every row with a red corner
    /// counts, as before 243. A picture's own red is then left by 240's bare-mark rule as it was.
    static func marked(_ rows: [[Piece]], red: (CGRect) -> Double,
                       service: (CGRect) -> Bool = { _ in false },
                       shape: ((CGRect) -> Double)? = nil,
                       ignore: (String) -> Bool = { _ in false }) -> [(name: String, at: CGPoint)] {
        let lone = shape.map { s in loneTitles(rows).filter { s(badgeArea($0.box)) >= WatchChatOpen.badgeShare || numberOn(rows, badgeArea($0.box)) } } ?? []  // 268
        let all = entries(rows) + lone
        let reds = all.filter { e in
            !notChats.contains(e.name) && !service(e.box) && !ignore(e.name) && red(badgeArea(e.box)) >= WatchChatOpen.badgeShare
        }
        var picked = reds
        if let shape {
            let shaped = reds.filter { e in
                let area = badgeArea(e.box)
                return shape(area) >= WatchChatOpen.badgeShare || numberOn(rows, area)
            }
            // 253 (owner 12-11, Echo 252 10:37Z: DEMO_COMMUNITY's unread badge made titleUnread=2 while DEMO_COMMUNITY was throttled,
            // leaving shaped empty and triggering 244's fallback onto CONTACT_EXAMPLE's crimson red avatar): NEVER fall back
            // to raw red-avatar `reds` when another chat on screen (e.g. throttled quiet group or blacklisted chat)
            // already accounts for a real coral-shaped badge.
            let anyShapedOnScreen = all.contains { e in
                !notChats.contains(e.name) && !service(e.box)
                    && (shape(badgeArea(e.box)) >= WatchChatOpen.badgeShare || numberOn(rows, badgeArea(e.box)))
            }
            picked = shaped.isEmpty && !anyShapedOnScreen && (titleUnread(rows) ?? 0) > 0 ? reds : shaped
        }
        return picked
            .sorted { $0.box.midY < $1.box.midY }
            .map { (name: $0.name, at: CGPoint(x: 0.5, y: $0.box.midY)) }
    }

    /// 245: how long a WeCom group whose mark WeChat cleared waits before WeChat opens it again for its mark
    static let weComClearAgain = 180.0

    /// 245: whether WeChat opens a WeCom group now to clear its mark (WeCom done with it): no chat of WeChat's own marked,
    /// and not cleared in the last `weComClearAgain` seconds.
    static func weComClearDue(othersMarked: Bool, lastCleared: Double?, now: Double) -> Bool {
        !othersMarked && (lastCleared.map { now - $0 >= weComClearAgain } ?? true)
    }

    /// 239: after the board's cmd+a and backspace, before 小藍's keyboard is given the text (nanoseconds): the keys have
    /// landed by then. The board answers a key before the iPad has acted on it; typed at once, the text took the
    /// selection's place and the backspace then took its last letter (Echo 238, 12-09: 「…收到请忽略」 sent as
    /// 「…收到请忽」). Measured on the iPad that day, a draft in WeChat's field (tools/ipad/measure/key_race.py
    /// --draft): typed as the backspace was answered, 18 of 30 short; ~0.25 s after, 1 of 16; ~0.6 s, 0 of 36.
    static let keysLand: UInt64 = 600_000_000

    /// 240 (Echo 239 on the iPad, 12-09 20:41 首爾, the watch just begun: a group's row opened by 「its red mark, no
    /// number」 14 times in three and a half minutes, nothing new in it any time. The mark was the group's own
    /// picture: of its nine members' faces the top-right one is an orange sunset, 2.1 % of the badge area by
    /// Vision.redShare, the mark's share 2 % — docs/shots-2026-12-09-239/wechat-row-orange-avatar-no-mark.png. Any
    /// chat whose picture is red or orange at its top-right corner is opened so without end.) A bare mark (no number
    /// read) that an unread chat wears goes when the chat is opened. One still on its row at the first look at the
    /// list after its chat was seen open is no unread mark: the row is left with it while its line (the preview)
    /// reads the same, and opened once more `bareMarkAgain` seconds after; `bareMarkTries` such stays in that time
    /// and it is left whatever its line reads (a line the reader gives a letter otherwise each time).
    struct BareMark: Equatable {
        /// When its chat was last seen open by the bare mark, and its row's line on the list then ("" not read).
        var at: Double
        var preview: String
        /// The list was looked at since; the mark was still on the row then.
        var checked = false
        var stayed = false
        /// When it stayed, of the last `bareMarkAgain` seconds.
        var stays: [Double] = []
    }
    static let bareMarkAgain = 600.0
    static let bareMarkTries = 3

    /// The row's chat was seen open, opened by its bare mark.
    static func bareMarkOpened(_ old: BareMark?, preview: String?, now: Double) -> BareMark {
        BareMark(at: now, preview: preview ?? "", stays: (old?.stays ?? []).filter { now - $0 < bareMarkAgain })
    }

    /// The first look at the list since that: `marked`, the mark is on the row still.
    static func bareMarkLooked(_ mark: BareMark, marked: Bool, now: Double) -> BareMark {
        guard !mark.checked else { return mark }
        var m = mark
        m.checked = true
        m.stayed = marked
        if marked { m.stays = m.stays.filter { now - $0 < bareMarkAgain } + [now] }
        return m
    }

    /// Whether a marked row is left with its mark on this pass (`preview`: its line as read now, nil not read).
    static func bareMarkLeft(_ mark: BareMark?, preview: String?, now: Double) -> Bool {
        guard let m = mark, m.checked, m.stayed, now - m.at < bareMarkAgain else { return false }
        if m.stays.filter({ now - $0 < bareMarkAgain }).count >= bareMarkTries { return true }
        guard let preview, !m.preview.isEmpty else { return true }
        return bareMarkSameLine(preview, m.preview)
    }

    /// The same list line, read a letter or two otherwise or not.
    static func bareMarkSameLine(_ a: String, _ b: String) -> Bool {
        let x = XiaoLanSelf.plain(a).lowercased(), y = XiaoLanSelf.plain(b).lowercased()
        if x == y { return true }
        guard min(x.count, y.count) >= 4, abs(x.count - y.count) <= 2 else { return false }
        return XiaoLanMediaFind.likeness(x, y) >= 0.75
    }

    /// 238 (Echo 237 on the iPad, 12-09: K米, a service account, was opened by its red mark as a friend's chat nine
    /// times in two hours — it writes a new line at every visit, so its mark came back each time; its picture card
    /// was clicked for a picture and opened an article's page, the vision model asked, its lines reported, and at
    /// 05:33Z the page's back arrow was not clicked and every order failed. User, 12-02: 「公眾號、服務號、商家…都不
    /// 回」): a list row whose name WeChat draws in its service-account blue. Measured on that day's lists, the
    /// darkest tenth of a name's letters: a chat's name luma 23, blue over red 0; K米, RunningHUB and two more luma
    /// 102–103, blue over red 28–34, blue over green 22–25. `box`: the name's box, window fractions.
    static func serviceName(_ px: WatchOCR.Pixels, _ box: CGRect) -> Bool {
        var ink: [(l: Int, r: Int, g: Int, b: Int)] = []
        let x0 = Double(box.minX), x1 = Double(box.maxX), y0 = Double(box.minY), y1 = Double(box.maxY)
        guard x1 > x0, y1 > y0 else { return false }
        let dx = max((x1 - x0) / 60, 0.5 / Double(px.w)), dy = max((y1 - y0) / 14, 0.5 / Double(px.h))
        for y in stride(from: y0, through: y1, by: dy) {
            for x in stride(from: x0, through: x1, by: dx) {
                let (r, g, b) = px.rgb(x, y)
                let l = (299 * r + 587 * g + 114 * b) / 1000
                if l < 170 { ink.append((l, r, g, b)) }
            }
        }
        guard ink.count >= 12 else { return false }
        ink.sort { $0.l < $1.l }
        let dark = ink.prefix(max(3, ink.count / 10))
        let n = dark.count
        let l = dark.reduce(0) { $0 + $1.l } / n, r = dark.reduce(0) { $0 + $1.r } / n
        let g = dark.reduce(0) { $0 + $1.g } / n, b = dark.reduce(0) { $0 + $1.b } / n
        // a dull slate blue, nothing brighter (an emoji in a name, a picture under a box read wrong)
        return (70...140).contains(l) && (18...50).contains(b - r) && (12...40).contains(b - g)
    }

    /// Back from a chat to the list: the arrow at the window's top-left.
    /// 183 (Echo 182 overnight, 11-26: after a back click the pointer was found at 0.008 of the screen, by its left
    /// edge): the click a little further in, still on the arrow.
    static let back = CGPoint(x: 0.062, y: 0.058)
    /// 181 (Echo 180, 11-25: the left window's back arrow was clicked unseen, then again in place, and the second click
    /// closed WeChat; its ••• and close sit ~50 px above the arrow): where the pointer is found first, on the chat below
    /// the arrow (hovering there does nothing), before the short hop up to the arrow. A second spot if not seen there.
    static let backStages = [CGPoint(x: 0.16, y: 0.14), CGPoint(x: 0.30, y: 0.22)]

    /// 214 (Echo 213, 12-01: two of thirty short hops to the back arrow, clicked unseen, missed and clicked WeChat's top;
    /// user 12-01 「改」): after the short hop the pointer is clicked only when seen on the arrow; not seen, or seen off
    /// it, nothing is clicked this round.
    /// The box is where the arrow is known to take a click, as the pointer is seen (its tip; the click lands
    /// Pointer.padClickOffset right of and under that), about the arrow's own spot on the screen: up and left as far as
    /// the straight way clicks (27 of 27 that night), down and right as far as 205 measured a click still going back
    /// (seen 0.010 under and 0.014 right of the arrow; 0.015 under and 0.032 right did nothing).
    /// Tried on the iPad 12-01 20:10–20:17 before the build (213, the two test chats, this hop sent from outside and
    /// looked at with a copy of Vision.seenPointer): 23 hops, all seen. The hop rests under its aim (up to 0.013) and
    /// right of it (up to 0.020), and the tip told on the pointer's ring wanders ~0.004 along its edge from frame to
    /// frame — the aim ±0.012 × ±0.005, this judgement as first written, took 8 of the 23. This box took 21: clicked,
    /// all 21 went back. The two it left rested over it (starts within 0.02 of the arrow, moves of 26 and 61 units
    /// lengthened as short ones are), where the first box would have clicked, toward the window's own buttons.
    /// 215 (tried on the iPad 12-02, Echo's own tap at a place by each arrow: a click 0.0165 left of WeChat's arrow,
    /// 0.0135 from the screen's edge, and one 0.0185 left of WeCom's went back — the tip 0.028 and 0.030 left of the
    /// arrow; single moves from rest that day rested up to 0.025 left of it): left to 0.028, was 0.0205. Up stays: 202's
    /// (0.015, 0.041) is over it.
    static let hopBox = (left: 0.028, right: 0.014, up: 0.0085, down: 0.010)

    /// 215 (Echo 214, 12-02: the hop's click was aimed at the arrow's very middle, which is the box's upper edge —
    /// clicks go no higher, 202 — so hops that came to rest within 0.002 of their aim were read 0.0005–0.0015 over the
    /// box and not clicked: (0.023, 0.041) twice and (0.013, 0.041) by WeChat's arrow, (0.519, 0.041) by WeCom's): where
    /// the back arrow's click is aimed, the straight tap's and the hop's alike — a little lower and right of the
    /// arrow's middle (202), 0.004 and more inside the box every way.
    static func backClick(_ arrow: CGPoint) -> CGPoint { CGPoint(x: arrow.x + 0.003, y: arrow.y + 0.004) }
    static func hopOnArrow(_ seen: CGPoint?, arrow: CGPoint) -> Bool {
        guard let seen else { return false }
        let dx = Double(seen.x - arrow.x), dy = Double(seen.y - arrow.y), e = 1e-9
        return dx >= -hopBox.left - e && dx <= hopBox.right + e && dy >= -hopBox.up - e && dy <= hopBox.down + e
    }

    // MARK: Delete (174, user 11-25: "苹果设备删除聊天窗口长按删不了，要横滑，有一个红色的删除")

    /// The red 删除 a swipe brought out on the row titled `row` (window fractions): the word read there, or else the
    /// red block at the row's right end (WeChat ~(243, 84, 81), WeCom ~(227, 77, 69); system accounts have none).
    static func deleteButton(_ rows: [[Piece]], row: CGRect, red: (CGRect) -> Double) -> CGPoint? {
        if let p = rows.joined().first(where: { deleteWords.contains($0.text.trimmingCharacters(in: .whitespaces))
            && $0.box.midX > 0.5 && abs($0.box.midY - row.midY) < 0.05 }) {
            return CGPoint(x: p.box.midX, y: p.box.midY)
        }
        let band = CGRect(x: 0.8, y: row.midY - 0.02, width: 0.18, height: 0.04)
        return red(band) >= 0.4 ? CGPoint(x: band.midX, y: band.midY) : nil
    }
    static let deleteWords: Set<String> = ["删除", "刪除", "Delete"]

    /// After the red 删除 (seen 11-25, the user tapping it): WeChat widens the row's red button into
    /// 「清空记录同时不显示聊天」, tapped again to delete; WeCom asks in an alert 「此聊天及其聊天记录将从你所有设备中删除。」
    /// with 取消 | 删除, the row's own buttons still showing dimmed behind it. The confirming button: the widened red one,
    /// or the 删除 on the line of a 取消 to its left (not the row's).
    static func confirmDelete(_ rows: [[Piece]]) -> CGPoint? {
        let pieces = Array(rows.joined())
        if let wide = pieces.first(where: { $0.text.contains("清空记录") || $0.text.contains("不显示聊天") }) {
            return CGPoint(x: wide.box.midX, y: wide.box.midY)
        }
        let cancels = pieces.filter { ["取消", "Cancel"].contains($0.text.trimmingCharacters(in: .whitespaces)) }
        return pieces.first { p in
            deleteWords.contains(p.text.trimmingCharacters(in: .whitespaces))
                && cancels.contains { abs($0.box.midY - p.box.midY) < 0.02 && $0.box.midX < p.box.midX }
        }.map { CGPoint(x: $0.box.midX, y: $0.box.midY) }
    }

    /// No piece on the window reads as `chat`'s name any more (a row still swiped open still shows it).
    /// 187 (B36): a name cut short by the row slid open (「文件传输助」 for 文件传输助手), three characters or more of its
    /// beginning, still counts as the chat.
    static func gone(_ chat: String, _ rows: [[Piece]]) -> Bool {
        let full = chat.filter { !$0.isWhitespace }
        let all = Array(rows.joined())
        // 198 with B36 (CI 46123219449: testCutNameIsNotGone): a row slid open has its name cut by its buttons, no … there
        let buttons: Set<String> = ["删除", "刪除", "删除并清空记录", "刪除並清空記錄", "不显示", "不顯示", "标为未读", "標為未讀",
                                    "标为已读", "標為已讀", "置顶", "置頂", "取消置顶", "取消置頂"]
        func slidOpen(_ p: Piece) -> Bool {
            all.contains { q in
                q != p && abs(Double(q.box.midY) - Double(p.box.midY)) < 0.03 && buttons.contains(q.text.filter { !$0.isWhitespace })
            }
        }
        return !all.contains { p in
            guard (0.1...0.92).contains(p.box.midY) else { return false }
            let n = listName(p.text), raw = p.text.filter { !$0.isWhitespace }
            // 198 (Echo 197 11-28 06:05: 「Echo建群测试2」 deleted from both lists, but 「Echo建群测试」 still on them was taken
            // for it and the order reported failed): a name read with a slip keeps its length, a name cut short ends in …
            if n == full { return true }
            if n.count == full.count, WatchChatOpen.sameChat(chat, listName: n) { return true }
            let cut = raw.contains("…") || raw.contains("...") || slidOpen(p)
            return cut && (WatchChatOpen.sameChat(chat, listName: n) || (n.count >= 3 && n.count < full.count && full.hasPrefix(n)))
        }
    }

    // MARK: Search (173, user 11-25: a chat not in view is found by the list's search box, "這不是兩邊都有嗎")

    /// The list's search box.
    // MARK: 277: still the chat that was opened

    /// 277 (小藍 276 on the iPad, 12-30 06:36Z: 示例甲陪跑学员元群 opened, its title read; the window was back on the list four
    /// seconds later — by hand — and the looks for the field read the window's lower half only: a row of the list, white
    /// between its two lines, passed for the field, its click opened 小丙老师's group, and the words were typed there):
    /// a window's title bar as numbers, its middle where a title is written, to tell on any later picture — in a
    /// millisecond, nothing read — whether it is still that page's.
    static func titleMark(_ px: WatchOCR.Pixels) -> [UInt8] {
        var out: [UInt8] = []
        for row in 0..<16 {
            for column in 0..<100 {
                let (r, g, b) = px.rgb(0.18 + 0.64 * Double(column) / 100, 0.043 + 0.030 * Double(row) / 16)
                out.append(UInt8(max(0, min(255, (r * 3 + g * 6 + b) / 10))))
            }
        }
        return out
    }

    /// The same title: as good as every one of its points alike (another title, a list's, a pointer or a banner over it
    /// changes 3 in 100 or more; then the title is read).
    static func sameTitleMark(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        guard a.count == b.count, !a.isEmpty else { return false }
        return zip(a, b).filter { abs(Int($0) - Int($1)) > 40 }.count * 100 <= a.count
    }

    // MARK: 277: a member mentioned for real, from WeChat's own list

    /// 277 (the owner, 12-30: 「我說艾特，就是要艾特群里面那個人，不是說讓你直接發一個艾特」; walked by hand that day in 测试群,
    /// nothing sent): 「@」 typed in a group brings 「选择提醒的人」 up as a sheet, its search box 0.060 of the window under
    /// that title. nil: no such sheet.
    /// 281 (Echo 280, 12-30 17:48Z, the test group: a member typed in the sheet's search box, its one row there, and the page not
    /// told): `typed`, what was just typed in that box. The page then has no button by its heading; the words typed stand
    /// in the box, and under it 「搜索结果」 with 「多选」 at its right — or nothing at all when nobody is found. Walked by hand
    /// 12-31, window fractions: heading 0.219, box 0.279, 「搜索结果」 0.328, the first name 0.375.
    static func mentionSheet(_ rows: [[Piece]], pixels: WatchOCR.Pixels? = nil, typed: String? = nil) -> (title: Double, search: CGPoint)? {
        let pieces = Array(rows.joined())
        func compact(_ p: Piece) -> String { p.text.filter { !$0.isWhitespace } }
        func spot(_ y: Double, _ search: Double? = nil) -> (Double, CGPoint) {
            (y, CGPoint(x: 0.70, y: search ?? y + 0.060))
        }
        // Vision can split one heading into several observations on the same baseline.
        for p in pieces where compact(p).hasPrefix("选") || compact(p).hasPrefix("選") {
            let y = Double(p.box.midY)
            guard (0.10...0.59).contains(y) else { continue }
            let header = pieces.filter { abs(Double($0.box.midY) - y) < 0.012 }
            let center = header.filter { $0.box.midX > 0.24 && $0.box.midX < 0.76 }.sorted { $0.box.minX < $1.box.minX }
            // 281: the iPad reads the heading 「选择提醒人」, four times of four on 12-31
            guard ["选择提醒的人", "選擇提醒的人", "选择提醒人", "選擇提醒人"].contains(center.map(compact).joined()) else { continue }
            if let typed, mentionSearched(pieces, typed: typed, under: y) { return spot(y) }
            let multi = header.contains { $0.box.midX > 0.78 && ["多选", "多選"].contains(compact($0)) }
            let search = pieces.first { q in
                ["搜索", "搜尋"].contains(compact(q)) && abs(Double(q.box.midY) - y - 0.060) < 0.025 && abs(q.box.midX - 0.5) < 0.22
            }
            if multi || search != nil { return spot(y, search.map { Double($0.box.midY) }) }
        }
        // A dimmed sheet alone may be a chat. Check the disclosure, heading, right button and both
        // sides of the inset search bar. The pointer can hide the magnifier. Never infer a name here.
        guard let px = pixels, let close = sheetClose(px) else { return nil }
        let y = Double(close.y)
        guard (0.15...0.55).contains(y) else { return nil }
        if let typed, mentionSearched(pieces, typed: typed, under: y) { return spot(y) }
        func gray(_ x: Double, _ dy: Double) -> Int {
            let c = px.rgb(x, y + dy)
            return (c.0 + c.1 + c.2) / 3
        }
        func ink(_ left: Double, _ right: Double) -> Bool {
            for x in stride(from: left, through: right, by: 0.004) {
                for dy in stride(from: -0.010, through: 0.010, by: 0.001) where gray(x, dy) < 120 { return true }
            }
            return false
        }
        guard ink(0.055, 0.095), ink(0.38, 0.46), ink(0.54, 0.62), ink(0.86, 0.96) else { return nil }
        for x in [0.08, 0.20, 0.80, 0.92] {
            guard gray(x, 0.022) > 246, gray(x, 0.096) > 246,
                  (215...244).contains(gray(x, 0.052)), (215...244).contains(gray(x, 0.066)) else { return nil }
        }
        return spot(y)
    }

    /// 281: under a heading at `y`, the search box holds `typed`, or the results' own heading is under it.
    private static func mentionSearched(_ pieces: [Piece], typed: String, under y: Double) -> Bool {
        func plain(_ s: String) -> String { s.lowercased().filter { !$0.isWhitespace } }
        let want = plain(typed)
        return !want.isEmpty && pieces.contains { p in
            let t = plain(p.text), dy = Double(p.box.midY) - y, x = Double(p.box.minX)
            return t == want && x < 0.12 && abs(dy - 0.060) < 0.022 || ["搜索结果", "搜尋結果"].contains(t) && x < 0.12 && abs(dy - 0.109) < 0.025
        }
    }

    /// The row of `name` on that sheet: the name shown there, or the 「昵称：」／「群昵称：」 under it. Two rows of one name, or
    /// none: nil — nobody is mentioned by a guess.
    static func mentionRow(_ name: String, _ rows: [[Piece]], under title: Double) -> CGPoint? {
        func plain(_ s: String) -> String { s.lowercased().filter { !$0.isWhitespace && $0 != "\u{2005}" } }
        let want = plain(name)
        guard !want.isEmpty else { return nil }
        let pieces = rows.joined().filter { Double($0.box.midY) > title + 0.085 && Double($0.box.minX) > 0.12 && Double($0.box.minX) < 0.6 }
        let shown = pieces.filter { plain($0.text) == want }
        let called = pieces.filter { p in
            let t = plain(p.text)
            return ["昵称：", "昵称:", "昵稱：", "群昵称：", "群昵称:"].contains { t.hasPrefix($0) && String(t.dropFirst($0.count)) == want }
        }
        if let one = shown.first {
            guard shown.count == 1, called.allSatisfy({ abs($0.box.midY - one.box.midY) < 0.035 }) else { return nil }
            return CGPoint(x: 0.45, y: one.box.midY)
        }
        return called.count == 1 ? CGPoint(x: 0.45, y: max(title + 0.10, called[0].box.midY - 0.015)) : nil
    }

    /// The words to type after the mentions: 「@名字」 written out in them is taken out (it goes in from the list).
    static func withoutMentions(_ text: String, _ names: [String]) -> String {
        var t = text
        for n in names.sorted(by: { $0.count > $1.count }) {
            for at in ["@", "＠"] {
                let token = NSRegularExpression.escapedPattern(for: at + n)
                t = t.replacingOccurrences(of: token + #"(?=$|[\s@＠，。！？、,.!?])\s*"#, with: "", options: .regularExpression)
            }
        }
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        return t  // a picked mention needs no copy of its name typed after it
    }

    static func searchBox(_ rows: [[Piece]]) -> CGPoint? {
        rows.joined().first { p in p.box.midY < 0.25 && ["搜索", "搜尋", "Search"].contains { p.text.contains($0) } }
            .map { CGPoint(x: 0.5, y: $0.box.midY) }
    }

    /// 187 (user 11-27, with a picture of it on the phone: "點那個叉…或者點叉上面那一塊空白，都可以把這個聊天框給它關掉。如果
    /// 是全框的話…你就點返回"; Echo 186, 11-27 00:32 首爾): a WeChat banner clicked opens its chat as a sheet over the chat
    /// that was open, from about a quarter of the window down. The window's own title stays the chat under it (dimmed), so
    /// the sheet's lines were reported as that chat's and three replies typed into the sheet went to the other group.
    /// Measured on the iPad (11-27 00:42): the chat above the sheet dimmed to ~118 from edge to edge, the sheet's header
    /// ~232, its top at 0.253 of the window, its ✕ at (0.077, 0.285); a chat, a chat under a keyboard, a list and a search
    /// (nine frames) have no such edge. Where its ✕ is, nil when there is no sheet.
    static func sheetClose(_ px: WatchOCR.Pixels) -> CGPoint? {
        func lum(_ x: Double, _ y: Double) -> Double { let c = px.rgb(x, y); return Double(c.0 + c.1 + c.2) / 3 }
        // 216 (Echo 215, 12-02 12:23 and 12:25: two of WeCom's messages not sent, 「另一个聊天浮在…上面」 with no sheet
        // there. Frames kept from outside that hour: a chat just opened from its list — the row clicked greyed (163)
        // from edge to edge, the chat's page sliding in over it, the pointer's grey disk on the window's middle — is
        // dim at 0.02, 0.5 and 0.98 across with white under it; 9 of 845 frames said "a sheet"): dim at five places
        // across, and 0.06 and 0.12 over that as well — the chat under a sheet is dimmed all the way up its window, a
        // greyed row is a tenth of the window tall.
        func dimAt(_ y: Double) -> Bool { [0.02, 0.25, 0.5, 0.75, 0.98].allSatisfy { lum($0, y) < 170 } }
        func dim(_ y: Double) -> Bool { dimAt(y) && dimAt(y - 0.06) && dimAt(y - 0.12) }
        func light(_ y: Double) -> Bool { [0.05, 0.95].allSatisfy { lum($0, y) > 200 } }
        var y = 0.15
        while y < 0.85 {
            if dim(y), light(y + 0.03) {
                var top = y
                while top < y + 0.03, lum(0.5, top) < 170 { top += 0.002 }
                return CGPoint(x: 0.077, y: top + 0.032)
            }
            y += 0.005
        }
        return nil
    }

    /// 236 (user 12-08: 「彈出窗…點到那個彈窗…把主人那個給他點掉了，我只能再重新發…該回回嘛，半屏就半屏的回」; Echo 235,
    /// 12-08 09:09Z: the back's click fell on the owner's banner twice, each sheet closed by its ✕ unread, the chat's red
    /// mark gone with the sheet's opening, two of the owner's messages never answered): the chat a sheet shows is named
    /// in its header, on the ✕'s line, between the ✕ and the buttons at its right (echo216-sheet-wechat-1: 「企微测试群
    /// (7)」 across the window's middle, the ✕ at 0.077, a square at 0.83, ⤢ at 0.932). nil with no words there across
    /// the middle: no chat's sheet to go by.
    static func sheetTitle(_ rows: [[Piece]], close: CGPoint) -> String? {
        let onLine = rows.joined().filter { abs(Double($0.box.midY) - Double(close.y)) < 0.018 }
        let line = onLine.filter { Double($0.box.minX) > 0.12 && Double($0.box.maxX) < 0.82 }.sorted { $0.box.minX < $1.box.minX }
        // words at the header's ends (「取消」, 「完成」) are another kind of sheet's: a chat's has only its two marks there
        let ends = onLine.filter { !(Double($0.box.minX) > 0.12 && Double($0.box.maxX) < 0.82) }
        guard !ends.contains(where: { $0.text.trimmingCharacters(in: .whitespaces).count >= 2 }),
              line.contains(where: { abs(Double($0.box.midX) - 0.5) < 0.2 }) else { return nil }
        let text = line.map(\.text).joined().trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }

    /// 236: the sheet's ⤢ (its chat made the window's whole page), on the ✕'s line at the window's right
    /// (echo216-sheet-wechat-1: 0.932 across). Clicked on the iPad 12-08 17:41 首爾 (echo235-sheet-owner, at 0.929):
    /// OWNER_WECHAT_REMARK's sheet over 测试群 became a chat's page like any other — its title, a back arrow, its field — and
    /// that page's back went straight to the list.
    /// nil unless the header shows both marks — the ✕ at its left and the ⤢ at its right, black strokes (2–27) on the
    /// light header (237) in the three real sheets kept — so a page that only looks like a sheet is never clicked at
    /// its right edge (聊天信息's switches sit there; Echo 235 12-08 09:14Z took something over that page for a sheet).
    static func sheetExpand(_ px: WatchOCR.Pixels, close: CGPoint) -> CGPoint? {
        func stroke(_ x: Double) -> Bool {
            var dy = -0.010
            while dy <= 0.0101 {
                var dx = -0.022
                while dx <= 0.0221 {
                    let c = px.rgb(x + dx, Double(close.y) + dy)
                    if Double(c.0 + c.1 + c.2) / 3 < 80 { return true }
                    dx += 0.004
                }
                dy += 0.002
            }
            return false
        }
        return stroke(0.077) && stroke(0.932) ? CGPoint(x: 0.932, y: close.y) : nil
    }

    /// 202 (Echo 201 11-28 22:13: WeCom's 「此消息删除后将无法撤回 / 删除消息 / 撤回消息 / 取消」 — a long-press menu's 删除 hit by
    /// the next click — taken for another chat's sheet and its 「✕」 spot clicked a dozen times, on the line over 删除消息):
    /// a sheet of choices asking to delete, recall, clear, quit or dissolve: its 取消 (the lowest), nil for any other.
    static func actionSheetCancel(_ rows: [[Piece]]) -> CGPoint? {
        let ps = rows.joined()
        guard let cancel = ps.filter({ ["取消", "Cancel"].contains($0.text.trimmingCharacters(in: .whitespaces)) && Double($0.box.midY) > 0.45 })
            .max(by: { $0.box.midY < $1.box.midY }) else { return nil }
        let asks = ["删除", "撤回", "清空", "退出", "解散", "举报", "投诉", "移除"]
        guard ps.contains(where: { p in
            Double(p.box.midY) > 0.4 && p.box.midY < cancel.box.midY && asks.contains { p.text.contains($0) }
        }) else { return nil }
        return CGPoint(x: cancel.box.midX, y: cancel.box.midY)
    }

    /// Searching: the 取消 by the search field at the top (no chat has it there).
    static func cancelButton(_ rows: [[Piece]]) -> CGPoint? {
        let top = rows.joined().filter { $0.box.midY < 0.13 }
        if let p = top.first(where: { ["取消", "Cancel"].contains($0.text.trimmingCharacters(in: .whitespaces)) }) {
            return CGPoint(x: p.box.midX, y: p.box.midY)
        }
        // 188 (B37 again, Echo 187, 11-27: WeCom's search for a group not there read its 取消 as 「•取消」, the field's ⊗
        // joined to it: not found, so the search was left open and, its window not told as WeCom's, wxwork:// was
        // opened every 11 s): 取消 ending a short piece counts, and the click goes to the 取消 part, not the ⊗.
        for p in top {
            let t = p.text.trimmingCharacters(in: .whitespaces)
            let word = t.hasSuffix("取消") && t.count <= 4 ? 2 : t.hasSuffix("Cancel") && t.count <= 8 ? 6 : 0
            if word > 0 {
                return CGPoint(x: p.box.maxX - p.box.width * Double(word) / Double(t.count) / 2, y: p.box.midY)
            }
        }
        // 245 (Echo 243, 12-10 06:11Z: WeChat searched a 14-character name, not found; the field full of it was read as one
        // piece with its ⊗ and 取消, 「Q或发送键变成换行），已汁x取消」 — no 取消, so the page was taken for a chat of that
        // title, its 取消 never clicked, and every back went to the arrow spot: WeChat stayed on the search page eight
        // minutes, eight orders given up, 「微信没有回到会话列表」): a longer piece ending in 取消 at the window's right edge
        // counts too (a chat's title is centred, well short of it); the click goes to 取消's centre, one wide character in
        // from the piece's right end, the narrow characters (Q, x, digits) taken as half wide.
        for p in top where Double(p.box.maxX) > 0.85 && Double(p.box.midY) < 0.09 {  // the title bar's row, no line of a chat
            let t = p.text.trimmingCharacters(in: .whitespaces)
            guard t.count > 4, t.hasSuffix("取消") else { continue }
            let units = t.reduce(0.0) { $0 + ($1.isASCII ? 0.55 : 1) }
            return CGPoint(x: p.box.maxX - p.box.width / units, y: p.box.midY)
        }
        return nil
    }

    /// The result row named `chat` under the search field, topmost first.
    static func searchResult(_ chat: String, _ rows: [[Piece]]) -> CGPoint? {
        // 187 (Echo 186, 11-27 00:10 首爾: WeCom searched 不存在的群187, found nothing, and took 小藍's own bar under it,
        // "小藍 已填入：不存在的群187", for the row; clicked it twice and left the search open): nothing at or under a
        // keyboard (小藍's bar, or a system one) is a result.
        let bar = rows.joined().filter { p in ["已填入", "输入法", "輸入法"].contains { p.text.contains($0) } }
            .map { Double($0.box.minY) }.min()
        // 246 (Echo 246, 12-11 00:26Z: WeChat's search for 测试群 showed it on top, 「测试群（5）」 under 最常使用, and the watch
        // said 「搜不到」 five times — the head count made the names differ; the owner: 「誰告訴你搜不到！」): a group's head
        // count is no part of its name. And WeChat's 搜索网络结果 rows (「Q测试群」, the magnifier read as a Q) and 聊天记录
        // rows are no chat: nothing at or under their headers is a result.
        let sections = rows.joined().filter { p in
            let t = p.text.filter { !$0.isWhitespace }
            return ["网络结果", "網絡結果", "网路结果", "網路結果", "搜一搜"].contains { t.contains($0) }
                || ["聊天记录", "聊天記錄"].contains(t)
        }.map { Double($0.box.minY) }.min()
        let floor = min(bar ?? 0.9, keyboardTop(rows) ?? 0.9, sections ?? 0.9, 0.9)
        return rows.map { row in row.filter { $0.box.minX < 0.75 } }
            .compactMap { row -> (text: String, box: CGRect)? in
                guard !row.isEmpty else { return nil }
                return (WatchOCR.titled(listName(row.map(\.text).joined())).name, row.reduce(CGRect.null) { $0.union($1.box) })
            }
            .filter { Double($0.box.midY) >= 0.12 && Double($0.box.maxY) < floor && WatchChatOpen.sameChat(chat, listName: $0.text) }
            .min { $0.box.midY < $1.box.midY }
            .map { CGPoint(x: 0.5, y: $0.box.midY) }
    }

    /// 251 (owner 12-11: 「别让他太频繁，稍微让他学习一下」): non-chime-in groups batch quiet learning every 3 minutes
    /// instead of jumping in and out every 10 seconds, while private chats, chime-in groups, and any 「@我」 mention
    /// still open immediately.
    nonisolated static let quietGroupLearnCooldown: Double = 180
    /// 286 (owner 12-31, the desktop's WeChat away: 「我看他的消息，他怎么都沒有及時點掉呢」; three hours' log: 51 of 110 openings put
    /// off by those three minutes, half a minute short of three on the middle one, and of the marks of eight and more, 48
    /// lines, 19 read — the rest had left the window by then; and: 「桌機不在的時候，就像之前一樣正常工作」): with nobody else reading, no
    /// wait at all, as before 251.
    nonisolated static let quietGroupAloneCooldown: Double = 0
    static func quietCooldown(desktopReads: Bool) -> Double { desktopReads ? quietGroupLearnCooldown : quietGroupAloneCooldown }

    static func previewMentionsMe(_ preview: String?) -> Bool {
        guard let p = preview, !p.isEmpty else { return false }
        return p.contains("@我") || p.contains("＠我")
    }

    static func shouldThrottleQuietGroup(
        isGroup: Bool,
        isChimeIn: Bool,
        preview: String?,
        lastReadAt: Double?,
        now: Double,
        cooldown: Double = quietGroupLearnCooldown
    ) -> Bool {
        guard isGroup, !isChimeIn else { return false }
        if previewMentionsMe(preview) { return false }
        guard let last = lastReadAt else { return false }
        return now - last < cooldown
    }
}

/// 183 (Echo 182, 11-26: after the reinstall the first look at WeCom's 企微测试群 reported an old line, "监海乐: 你好";
/// what had been read lived in memory only): what was read last in each chat ("wechat|测试群"), kept across launches.
@MainActor enum PaneHistory {
    static let key = "xiaolanPaneHistoryV1"

    static func load() -> [String: [WatchReport.Line]] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [:] }
        return (try? JSONDecoder().decode([String: [WatchReport.Line]].self, from: data)) ?? [:]
    }

    static func save(_ history: [String: [WatchReport.Line]]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(history), forKey: key)
    }

    /// 218 (Echo 217, 12-02 20:38: the watch stopped itself — its back's click had fallen on its own notice — and was
    /// started again 18 s later with WeCom's chat open; a dozen messages that had come in meanwhile were 「open when
    /// watching started」, none answered; the owner: 「來一堆消息的話，要能都收到…點進去的時候，哐哐哐又來消息了」):
    /// when the watch was last running (written every 10 s of it at the most). Started again within five minutes, it
    /// goes on from the lines last read, as if it had not stopped; after longer, what an open chat shows is read
    /// (the owner has seen it) as before.
    static let aliveKey = "xiaolanPaneAliveAtV1"
    static let goesOnWithin = 300.0
    private static var beatAt = 0.0
    static var aliveAt: Double { UserDefaults.standard.double(forKey: aliveKey) }
    static func beat(now: Double = Date().timeIntervalSince1970) {
        guard now - beatAt >= 10 else { return }
        beatAt = now
        UserDefaults.standard.set(now, forKey: aliveKey)
    }
    static func goesOn(aliveAt: Double, now: Double = Date().timeIntervalSince1970) -> Bool {
        aliveAt > 0 && now >= aliveAt && now - aliveAt < goesOnWithin
    }

    /// The new lines of a chat whose history came from an earlier launch. With no overlap (more than a screenful
    /// since, or the lines read differently) nothing is new, but the last line of someone's when a red mark opened it.
    static func newAfterLaunch(_ lines: [WatchReport.Line], history: [WatchReport.Line], fromMark: Bool) -> [WatchReport.Line] {
        let fresh = WatchReport.new(lines, history: history)
        guard !lines.isEmpty, fresh.count == lines.count else { return fresh }
        return fromMark ? Array(lines.filter { !$0.mine }.suffix(1)) : []
    }
}

/// 181 (user 11-25: "兩個號在一個群里…就相當于是同一個人，就不用回復了"; "發了過后，他應該點開把那個紅點給點掉，而不是
/// 應該回復"): WeChat's and WeCom's own accounts are one person. What one of them says in a group both are in is opened on
/// the other side (its red mark goes) and never reported, so it is never answered. Who that is: the owner's names typed in
/// the watch settings, and any sender whose line is what 小藍 just sent there from the other app (learned, kept).
@MainActor enum XiaoLanSelf {
    struct Sent { var app: XiaoLanOrders.App; var chat: String; var text: String; var at: Double }

    // 189 (N22): V2: names learned before 189 dropped (OWNER_WECHAT_REMARK, a tester, was learned from a reply quoting their words)
    static let learnedKey = "xiaolanSelvesV2"
    // 183 (11-26: a line sent 33 min before came back on a scrolled-up screen and was reported): 4 hours, was 10 min.
    static let sentWindow = 4 * 3600.0  // seconds a sent line is looked for on the other side

    /// 242 (the owner, 12-10: 「我在回消息的時候爲什麽他還會插嘴呢？我們不是設置的是我回消息他不插嘴嗎」 — the kernel leaves
    /// a chat to the owner for five minutes when told the owner wrote there by hand, and 小藍 never told it: its own
    /// account's lines were never reported): a new line of mine that 小藍 did not type is the owner's, typed by hand on
    /// this account (on the phone). Not the owner's: what 小藍 typed in this chat in the last 30 minutes, read as it was
    /// or a little differently; a picture, a file, a card or a voice note (no words of the owner's to learn); a line
    /// that is someone else's words on the window (their quote under my line); anything in a chat where 小藍 did
    /// something other than type in the last three minutes (a forward shows a line of mine never typed).
    static let typedWindow = 1800.0
    static func handTyped(_ text: String, chat: String, app: XiaoLanOrders.App, typed: [Sent], otherOrders: [Sent],
                          theirs: [String], now: Double) -> Bool {
        let p = plain(text)
        // 242: a voice note of mine is the owner's by hand (小藍 never sends one); a picture, a file or a video may be a
        // forward of 小藍's (the other orders, below)
        let media = XiaoLanMediaFind.kind(of: text)
        guard !p.isEmpty, media == nil || WatchReport.isVoice(text) else { return false }
        func here(_ s: Sent) -> Bool { s.app == app && WatchChatOpen.sameChat(chat, listName: s.chat) }
        if otherOrders.contains(where: { here($0) && now - $0.at < 180 }) { return false }
        func alike(_ a: String, _ b: String) -> Bool {
            if a == b { return true }
            let n = min(a.count, b.count)
            if n >= 4, a.contains(b) || b.contains(a) { return true }
            if a.count == b.count, a.count <= 6, zip(a, b).filter({ $0 != $1 }).count <= 1 { return true }
            return n >= 3 && XiaoLanMediaFind.likeness(a, b) >= 0.6
        }
        if typed.contains(where: { here($0) && now - $0.at < typedWindow && alike(p, plain($0.text)) }) { return false }
        return !theirs.contains { q in
            let o = plain(q)
            return o == p || (min(o.count, p.count) >= 4 && (o.contains(p) || p.contains(o)))
        }
    }

    /// 264 (阿纯's chat, 12-18 06:47Z: the answer to a line, written at 06:47:10, was typed at 06:47:44 — the window's
    /// title read 「对方正在输入…」, the list moved — the owner having answered by hand meanwhile; user: 「他為什么回答的
    /// 還是上文，不接下文」): what a reply not sent for this says on 小藍's page.
    static let ownerAnswered = "主人已经自己回了，这句不发"

    /// 264: the lines of the owner's by hand (handTyped) that stand under the line a reply is for. `asked`: that line
    /// as it was reported — a voice note's words, or what was seen in a picture, may follow the line's own text, so a
    /// line of theirs that `asked` starts with is it (「[语音] 4"」 is not 「[语音] 47"」: the next letter no digit).
    /// None when the line is not on the window: the reply goes as before.
    static func ownerAnsweredAfter(asked: String, lines: [WatchReport.Line], chat: String, app: XiaoLanOrders.App,
                                   typed: [Sent], otherOrders: [Sent], now: Double) -> [String] {
        let want = plain(asked)
        guard !want.isEmpty else { return [] }
        func isAsked(_ l: WatchReport.Line) -> Bool {
            let p = plain(l.text)
            guard !l.mine, !p.isEmpty else { return false }
            if p == want { return true }
            if p.count >= 3, want.hasPrefix(p) { return want.dropFirst(p.count).first.map { !$0.isNumber } ?? true }
            guard min(p.count, want.count) >= 4 else { return false }
            return p.hasPrefix(want) || XiaoLanMediaFind.likeness(p, String(want.prefix(p.count))) >= 0.8
        }
        guard let at = lines.lastIndex(where: isAsked) else { return [] }
        let theirs = lines.filter { !$0.mine }.map(\.text)
        return lines[(at + 1)...].filter {
            $0.mine && handTyped($0.text, chat: chat, app: app, typed: typed, otherOrders: otherOrders, theirs: theirs, now: now)
        }.map(\.text)
    }

    /// The names learned so far (newest last, ten at most).
    static var learned: [String] { UserDefaults.standard.stringArray(forKey: learnedKey) ?? [] }

    static func learn(_ name: String) {
        let n = name.filter { !$0.isWhitespace }
        guard !n.isEmpty, !learned.contains(n) else { return }
        UserDefaults.standard.set(Array((learned + [n]).suffix(10)), forKey: learnedKey)
    }

    /// A line's words without spaces and punctuation (【】 and full-width signs too: the reader often gets those wrong),
    /// for matching what was sent with what is read. Letters include Chinese.
    /// 244 (243 on the iPad, 12-10 09:54–09:55, OWNER_WECHAT_REMARK: one picture, words of its own read off its bottom left each
    /// time another way — 「[视频号] DEYKWS」, 「[视频号] OAXNNC」, then 「[图片]」 — never found as the line read before,
    /// so taken for new after each look at it: looked at three times, answered three times; the owner: 「我發個消息，他
    /// 為什麼他給我一下子回三條」): a picture block's line is the same line whatever was read on it — a 视频号 card's
    /// author (XiaoLanMediaFind.withMedia's label) is no words of the line's own.
    static func plain(_ s: String) -> String {
        if s.hasPrefix("[视频号]") || s.hasPrefix("[視頻號]") { return "图片" }
        return String(s.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map { Character($0) })
    }

    /// 184 (Echo 183, 11-26: after a send the keyboard went down, older lines came in above, and the screen no longer
    /// started where the history ended): what follows the history's last line wherever it is on the screen, the line
    /// before it agreeing too when the history has one; nil when it is not there (or too short to tell: 好, 嗯).
    static func afterAnchor(_ lines: [WatchReport.Line], history: [WatchReport.Line]) -> [WatchReport.Line]? {
        guard let last = history.last else { return nil }
        func key(_ l: WatchReport.Line) -> String { plain(l.text) + (l.mine ? "|me" : "") }
        let lastKey = key(last)
        guard plain(last.text).count >= 3 else { return nil }
        for i in stride(from: lines.count - 1, through: 0, by: -1) where key(lines[i]) == lastKey {
            if history.count >= 2, i >= 1, key(lines[i - 1]) != key(history[history.count - 2]) { continue }
            return Array(lines[(i + 1)...])
        }
        return nil
    }

    /// The line read in `chat` on `app` is one 小藍 sent there from the other app within the window.
    /// `whole` (189, N22): only the owner's whole words, six characters or more, count (to learn an account by).
    static func sentByOther(_ text: String, chat: String, app: XiaoLanOrders.App, sent: [Sent], now: Double, whole: Bool = false) -> Bool {
        let t = plain(text)
        guard t.count >= (whole ? 6 : 2) else { return false }
        return sent.contains { s in
            guard s.app != app, now - s.at <= sentWindow,
                  WatchChatOpen.sameChat(chat, listName: s.chat) || WatchChatOpen.sameChat(s.chat, listName: chat) else { return false }
            let p = plain(s.text)
            if whole { return p == t }
            return p == t || (min(p.count, t.count) >= 4 && (p.contains(t) || t.contains(p)))
        }
    }

    /// The sender is the owner: one of `names` (typed or learned), WeCom's "@微信" tag and spaces left out.
    /// 192 (O1): a group the other app has been in too (its history holds a chat of that name), so both accounts are in it.
    static func sharedGroup(_ name: String, app: XiaoLanOrders.App, chats: [String]) -> Bool {
        let other = app == .wechat ? XiaoLanOrders.App.wework : .wechat
        return chats.contains { k in
            let parts = k.split(separator: "|", maxSplits: 1).map(String.init)
            return parts.count == 2 && parts[0] == other.rawValue
                && (WatchChatOpen.sameChat(parts[1], listName: name) || WatchChatOpen.sameChat(name, listName: parts[1]))
        }
    }

    static func isOwner(_ sender: String, names: [String]) -> Bool {
        let s = XiaoLanPanes.listName(sender)
        return !s.isEmpty && names.contains { n in XiaoLanPanes.listName(n) == s || person(n) == person(s) || readAlike(person(n), person(s)) }
    }

    /// 183 (Echo 182 overnight, 11-26: the owner's other account 主人 read as "监海乐", its line reported): letters the
    /// reader has been seen to swap for one another. A name is the owner's when it differs from the owner's in one such
    /// letter only; any other letter is another person (范光磊 is not 范兆磊).
    static let alikeLetters: [Set<Character>] = [["蓝", "监", "篮"], ["藍", "監", "籃"]]
    static func readAlike(_ owner: String, _ read: String) -> Bool {
        let a = Array(owner), b = Array(read)
        guard a.count == b.count, a.count >= 2 else { return false }
        let differ = zip(a, b).filter { pair in pair.0 != pair.1 }
        guard differ.count == 1, let pair = differ.first else { return false }
        return alikeLetters.contains { $0.contains(pair.0) && $0.contains(pair.1) }
    }

    /// 183 (Echo 182 overnight, 11-26: "企业名片", "国企业名片", "企微测试群" as the senders of 24 lines reported): a
    /// sender read as the chat's own name or as a button of WeCom's quick bar is no sender read.
    static func noSender(_ sender: String, chat: String) -> Bool {
        let s = XiaoLanPanes.listName(sender)
        guard !s.isEmpty else { return false }
        if WatchChatOpen.sameChat(s, listName: chat) || WatchChatOpen.sameChat(chat, listName: s) { return true }
        return isButton(s)
    }

    /// 185 (B18): every line's words read in this chat, and in the app's other chats (a window's title taken for the
    /// other's put one chat's lines under another's name).
    static func seenInApp(_ seen: [String: Set<String>], app: String, chat key: String) -> Set<String> {
        var all = seen[key] ?? []
        for (k, v) in seen where k != key && k.hasPrefix(app + "|") { all.formUnion(v) }
        return all
    }

    /// 187 (B38, Echo 186, 11-27 00:19 首爾: WeCom's 企微测试群, no overlap with its history, reported 「【第三万测试】185
    /// 企微群分工」 (方 read as 万) and 「二行当成别人的新消息」 (the end of an older line, its start above the window) as
    /// new): a line of six or more characters was read before when it is part of a line read before, or a line read
    /// before with one character in ten read differently. Digits are never "read differently": 0018 is not 0019.
    /// 189 (N21, Echo 189, 11-27 12:55 首爾; user: 「企微多了一個遠好嗎，這是之前的了」): 企微测试群 opened again for a new
    /// line, nothing on its screen going on from the history; 「還好嗎」, answered at 11:37, misread 「遠好嗎」 this time
    /// (three characters: no misread is forgiven so short) counted as new and was answered again. New lines come at the
    /// bottom: of a screen that does not go on from the history only what follows the last line read before, or mine,
    /// can be new (and not read before itself).
    static func unseen(_ lines: [WatchReport.Line], known: Set<String>) -> [WatchReport.Line] {
        // 203: with no place to go on from, a media line read before by its words still marks where reading ended (an
        // old picture at the bottom is not new again)
        let last = lines.lastIndex { $0.mine || readBefore($0.text, known: known) || (WatchOCR.mediaLine($0.text) && known.contains(plain($0.text))) }
        let after = last.map { Array(lines[($0 + 1)...]) } ?? lines
        return after.filter { !readBefore($0.text, known: known) }
    }

    static func readBefore(_ text: String, known: Set<String>) -> Bool {
        // 203 (Echo 202 11-29 00:37: a new video's 「[视频] 0:03」 the same words as an older one's, taken for read and never
        // reported; any 「[图片]」 after the first the same): a line made for a message with no words is no words of its
        // own — never 「read before」 by them; its place says whether it is new
        if WatchOCR.mediaLine(text) { return false }
        let t = plain(text)
        if known.contains(t) { return true }
        guard t.count >= 6 else { return false }
        let x = Array(t)
        return known.contains { k in
            if k.count > t.count { return k.contains(t) }
            let y = Array(k)
            guard y.count == x.count else { return false }
            let differ = zip(x, y).filter { $0 != $1 }
            return differ.count <= max(1, x.count / 10) && !differ.contains { $0.isNumber || $1.isNumber }
        }
    }

    /// 185 (B8): what my newest line must show for a send to count: the text's last 6 characters (no spaces); the
    /// beginning matched older lines (「【小蓝测试】」, a customer's 「您好，」).
    /// 187 (B40, Echo 186, 11-27: 「…（全形）~ 0024」 read back as 「…（全形）～0024」, the preview's emoji as 「③金」: a send
    /// that went out reported failed): letters and digits only (`plain`), so signs, full-width forms and emoji read any
    /// way still match; a text of fewer than four of them keeps its last six characters as they are.
    static func sendSignature(_ text: String) -> String {
        let p = plain(text)
        return p.count >= 4 ? String(p.suffix(6)) : String(text.filter { !$0.isWhitespace }.suffix(6))
    }
    /// 187 (B40): `read` (a line, a preview) shows the signature of `text`, compared the way the signature was taken.
    /// 188 (B40 again, Echo 187, 11-27: 「【小蓝测试】187 符号~😀 0021」 went out, its preview read 「187符号~G」「0021」 — the
    /// emoji as a letter, as 186 read one as 「③金」 — and the send was reported failed): the signature's runs of letters
    /// and digits may also be found in order with up to two characters between them (an emoji or a sign read as one
    /// or two), never more, so 「…0018」 is still not 「…0018 连发2」.
    static func shows(_ read: String, signature: String, of text: String) -> Bool {
        guard plain(text).count >= 4 else { return read.filter { !$0.isWhitespace }.contains(signature) }
        return plain(read).contains(signature) || showsInOrder(read, tailRuns(text)) || oneMisread(plain(read), signature)
            || oneDropped(plain(read), signature) || closeWhole(read, text) || lastDropped(read, text)
    }

    /// 238 (Echo 237 on the iPad, 12-09 03:54–03:55Z, WeChat and WeCom, three sends of six: 「【同时1甲】各回各的」 went
    /// out and was read 「【同时1甲】各回各」 in the chat and again on the list — its last 的 not read, as 12-05's and
    /// 214's were — and 「没有发出去」 was reported for messages that were there): the whole line read is the whole text
    /// but for its last letter. Never a digit (「…连发1」 is not 「…连发12」), and only a text of six letters and digits
    /// or more: the line is the text whole, not some line's end (oneDropped leaves the last letter out for that).
    static func lastDropped(_ read: String, _ text: String) -> Bool {
        let r = plain(read), t = plain(text)
        guard t.count >= 6, let last = t.last, !last.isNumber else { return false }
        return r == String(t.dropLast())
    }

    /// 12-05 (night run round 5, 测试群: 「【问题5-1】X上OpenAI官方账号最新一条推文是什么时候发的？」 went out and was read
    /// 「【问题5-1】✕上OpenAl官方账号最新一条推文是什么时候发？」 — X as ✕, I as l, the last 的 not read — so its end matched
    /// none of the ways above and the send was reported failed): a text of twelve letters and digits or more, read whole
    /// with all its digits as they are, its length within a tenth, and its beginning and its end each 85 in 100 alike.
    static func closeWhole(_ read: String, _ text: String) -> Bool {
        let r = plain(read), t = plain(text)
        guard t.count >= 12, r.filter(\.isNumber) == t.filter(\.isNumber), abs(r.count - t.count) <= max(2, t.count / 10) else { return false }
        return XiaoLanMediaFind.likeness(r, t) >= 0.85 && XiaoLanMediaFind.likeness(String(r.suffix(40)), String(t.suffix(40))) >= 0.85
    }

    /// 214 (Echo 213 on the iPad, 12-01 00:37, WeCom, twice of two: 「十0136引用第10则的回复」 went out, its quote right,
    /// and was read 「十0136引用第10则回复」 in the chat and again on the list — the 的 not read at all; 「企业微信里没有发
    /// 出去」 reported for a reply that was sent): the six-letter signature found with one of its inner letters not read
    /// — never a digit, never its first or its last (the five left would be any line's end).
    static func oneDropped(_ read: String, _ signature: String) -> Bool {
        let s = Array(signature)
        guard s.count >= 6 else { return false }
        for j in 1..<(s.count - 1) where !s[j].isNumber {
            var t = s
            t.remove(at: j)
            if read.contains(String(t)) { return true }
        }
        return false
    }

    /// 193 (N67, Echo 193 11-27 21:13: 「好的，这个我帮您查一下，稍等～」 went out and showed, read 「…相等～」; reported not
    /// sent, the owner told): the six-letter signature found with one letter read differently — never a digit (…0018 is
    /// not …0019).
    static func oneMisread(_ read: String, _ signature: String) -> Bool {
        let s = Array(signature), r = Array(read)
        guard s.count >= 6, r.count >= s.count else { return false }
        for i in 0...(r.count - s.count) {
            let differ = zip(r[i..<(i + s.count)], s).filter { $0 != $1 }
            if differ.count == 1, !differ.contains(where: { $0.isNumber || $1.isNumber }) { return true }
        }
        return false
    }
    /// 188: the text's last six letters and digits (as `plain` keeps them), split where the text had anything else.
    static func tailRuns(_ text: String) -> [String] {
        var runs: [String] = [], cur = ""
        for s in text.unicodeScalars {
            if CharacterSet.alphanumerics.contains(s) { cur.unicodeScalars.append(s) } else if !cur.isEmpty { runs.append(cur); cur = "" }
        }
        if !cur.isEmpty { runs.append(cur) }
        var out: [String] = [], n = 0
        for r in runs.reversed() where n < 6 {
            let take = min(r.count, 6 - n)
            out.insert(String(r.suffix(take)), at: 0)
            n += take
        }
        return out
    }
    /// 188: `pieces` found in `read` (letters and digits only) one after another, each within `gap` characters of the last.
    static func showsInOrder(_ read: String, _ pieces: [String], gap: Int = 2) -> Bool {
        let r = Array(plain(read)), ps = pieces.map { Array($0) }.filter { !$0.isEmpty }
        guard let first = ps.first, r.count >= first.count else { return false }
        func at(_ i: Int, _ p: [Character]) -> Bool { i + p.count <= r.count && Array(r[i..<(i + p.count)]) == p }
        for start in 0...(r.count - first.count) where at(start, first) {
            var end = start + first.count, found = true
            for p in ps.dropFirst() {
                guard end <= r.count, let s = (end...min(end + gap, r.count)).first(where: { at($0, p) }) else { found = false; break }
                end = s + p.count
            }
            if found { return true }
        }
        return false
    }

    /// 186 (B24): a list preview shows the line just sent: its end, or (cut short with "…") its beginning, at least six
    /// characters of it, after a "sender:" as a group's or WeCom's preview may put first.
    static func previewShowsSent(_ preview: String, _ text: String) -> Bool {
        let body = WatchReport.previewBody(preview), t = text.filter { !$0.isWhitespace }
        guard !body.isEmpty, !t.isEmpty else { return false }
        var heads = [body]
        if let colon = body.firstIndex(where: { $0 == ":" || $0 == "：" }), body.distance(from: body.startIndex, to: colon) <= 20 {
            heads.append(String(body[body.index(after: colon)...]))
        }
        let tail = sendSignature(text)
        // 187 (B32, Echo 186, 11-26: 「…0018」 before 「…0018 连发2」 was taken as the text shown already, and a send that went
        // out was reported failed): the beginning counts only for a preview cut short with "…".
        let trimmed = preview.trimmingCharacters(in: .whitespaces)
        // 12-05 round 7 (12:13, 测试群, twice: 「【夜测7-私信代发1】12:12:57 小蓝代主人发的」 went out and its preview read
        // 「【夜测7-私信代发1】12:12:57小蓝.」, the … read as one dot): a dot or a middle dot the text does not end with is the cut too.
        let dotCut = [".", "·"].contains { trimmed.hasSuffix($0) && !text.trimmingCharacters(in: .whitespaces).hasSuffix($0) }
        let cut = trimmed.hasSuffix("…") || trimmed.hasSuffix("...") || dotCut
        let pt = plain(text)  // 187 (B40): letters and digits on both sides
        return heads.contains { h in
            let ph = plain(h)
            if shows(h, signature: tail, of: text) || (cut && ph.count >= min(6, pt.count) && pt.hasPrefix(ph)) { return true }
            // 212 (Echo 211 11-30 09:58, WeCom: my reply 「这是挪瓦咖啡的订单页面，显示您有…」 on the list read 「…咖啡约订单…」,
            // 「…咖啡钓订单…」, 「…咖啡订单…」 by turns — no beginning of mine by a character, so 「not the last line read」 and
            // the chat opened again every 13 s for minutes): a cut preview of eight characters or more, its pairs of
            // characters nine in ten those of my text's beginning, is that text
            // 12-05 round 7: its digits also those of my text's beginning (「…代发1】12:12:57…」 is not 「…代发2】12:12:57…」,
            // thirteen pairs in fifteen alike as they are)
            let head = String(pt.prefix(ph.count + 2))
            return cut && ph.count >= 8 && head.filter(\.isNumber).hasPrefix(ph.filter(\.isNumber))
                && XiaoLanMediaFind.likeness(ph, head) >= 0.85
        }
    }

    /// 212: two readings of one list line (a character read otherwise, or dropped): ten characters or more, nearly the
    /// same length, nine in ten of their pairs of characters shared. Shorter lines are the same only when equal.
    /// 215: a letter read in the other case (「ECho」 and 「Echo」 of one file's name) is no difference.
    static func sameReading(_ a: String, _ b: String) -> Bool {
        let x = plain(a).lowercased(), y = plain(b).lowercased()
        if x == y { return true }
        guard min(x.count, y.count) >= 10, abs(x.count - y.count) <= 2 else { return false }
        return XiaoLanMediaFind.likeness(x, y) >= 0.85
    }

    /// 215: a list line already opened again for (paneMissedLine): one of the readings opened for is this line's, or
    /// three were opened for with nothing new read since.
    static let missedTries = 3
    static func openedFor(_ body: String, among readings: [String]) -> Bool {
        readings.count >= missedTries || readings.contains { sameReading($0, body) }
    }

    /// 184 (C12): a "sender" that is one of WeCom's quick bar buttons (a line of the bar, not of a person).
    static func isButton(_ sender: String) -> Bool {
        let s = XiaoLanPanes.listName(sender)
        return WatchOCR.quickBarWords.contains { s.contains($0) }
    }

    /// 182 (Echo 181, 11-26: "范兆磊＠某公司" in WeChat, learned as the owner, came back after a restart as a new
    /// sender): a WeCom account seen from WeChat carries "＠company"; the person is the name before it.
    static func person(_ name: String) -> String {
        let s = XiaoLanPanes.listName(name)
        guard let at = s.firstIndex(where: { $0 == "@" || $0 == "＠" }), at > s.startIndex else { return s }
        return String(s[..<at])
    }
}

/// 184 (C15b; user 11-26: the screen left on Settings or on Echo full screen, "不要叫他手動切"): the way back to WeChat
/// and WeCom side by side without pushing an edge (the board's Cmd+H, Cmd+Tab, Esc and a Home key do nothing on this
/// iPad): 辅助触控's floating button (its 轻点一下 set to 主屏幕) shows the home screen and the Dock; WeCom's icon there
/// brings its window back on the right, then WeChat's on the left. Done by hand on the customer's iPad 11-26, 14:50.
/// 287: how the two windows are looked for again when something covers them, with nobody by.
extension XiaoLanPanes {
    /// Three tries 20 s apart, then one every two minutes for as long as it takes (it was three and no more).
    static func recallDue(tries: Int, sinceLast: Double) -> Bool { sinceLast >= (tries < 3 ? 20 : 120) }
    /// How long they must be out of view first: `usual` seconds, 3 when a back arrow of 小藍's own has just lost them.
    static func goneWait(_ usual: Double, since lost: Double) -> Double { (0..<90).contains(lost) ? 3 : usual }
    /// 288 (01-01 08:09, WeChat: a picture opened from a group stayed over the window, six backs clicked where its arrow
    /// would be, then left for good — four hours, the watch on and WeChat never looked at): six tries 10 s apart as
    /// before, then one every ten minutes for as long as it takes.
    nonisolated static func pageBackDue(tries: Int, sinceLast: Double) -> Bool { sinceLast >= (tries < 6 ? 10 : 600) }
    /// From the sixth try on, the server is told that WeChat or WeCom is not in view (AppModel.watchStuck).
    nonisolated static func pageStuck(tries: Int) -> Bool { tries >= 6 }

    /// 288: a picture open over the whole window: black across its top, where a page has its bar, and across its foot. It
    /// has no arrow; a click up there did nothing nine times of ten, one on the picture closed it at once. The window's
    /// left third is not asked (the pointer rests there after a try for the arrow); a call is no picture.
    static func pictureOpen(_ px: WatchOCR.Pixels, _ rows: [[Piece]]) -> Bool {
        guard !incomingCall(rows) else { return false }
        func black(_ ys: ClosedRange<Double>, _ xs: ClosedRange<Double>) -> Bool {
            var all = 0, lit = 0
            for y in stride(from: ys.lowerBound, through: ys.upperBound, by: 0.003) {
                for x in stride(from: xs.lowerBound, through: xs.upperBound, by: 0.005) {
                    let (r, g, b) = px.rgb(x, y)
                    all += 1
                    if max(r, g, b) > 14 { lit += 1 }
                }
            }
            return lit * 500 < all
        }
        return black(0.036...0.06, 0.33...0.97) && black(0.95...0.98, 0.1...0.85)
    }

    /// Where a click closes it: WeChat's anywhere on the picture, WeCom's on the spot measured for it (XiaoLanSpots).
    static func pictureShut(wework: Bool, width: Double) -> CGPoint {
        let measured = wework ? XiaoLanSpots.point(.imageClose, app: .wework, width: width) : nil
        return measured ?? (wework ? CGPoint(x: 0.495, y: 0.22) : CGPoint(x: 0.5, y: 0.45))
    }

    /// The picture is clicked first, then the arrow's place, and so on by turns: a player whose buttons are hidden looks
    /// the same, and its first click only shows them.
    nonisolated static func pictureTurn(last: (picture: Bool, at: Double)?, now: Double) -> Bool {
        guard let last, now - last.at < 120 else { return true }
        return !last.picture
    }
    static var pictureLast: [Int: (picture: Bool, at: Double)] = [:]  // by side

    /// The notice that brings Echo to the front is not sent again within a minute and a half.
    static let noticeAgain = 90.0
    /// Echo in front this soon after its own notice was opened by it, not by a hand.
    static let noticeOpensWithin = 20.0
}

@MainActor enum XiaoLanRecall {
    /// 185 (Echo 184, 11-26: the owner had moved the button from over the Dock's Echo icon to the bottom-right corner;
    /// 184's fixed spot, (0.655, 0.956), would have clicked whatever was there): 辅助触控's button found on the screen,
    /// nil when it is not seen (then nothing is clicked). A rounded square ~88 px across at 960 wide, of one grey (its
    /// translucent fill over a plain page), a lighter grey disk in its middle (~20 levels lighter), its sides 36–58 px
    /// from that middle and alike, by an edge of the screen (iOS keeps it there). Looked for where 小藍 needs it: over an
    /// app's page with the Dock hidden. A Python copy found it within 6 px on three frames (Echo; Settings, the pointer
    /// on the button) and nothing in 150 other frames; over the Dock's icons or a coloured square it is not found (the
    /// Dock is clicked straight away there).
    static func assistiveTouchButton(_ px: WatchOCR.Pixels) -> CGPoint? {
        let w = Double(px.w), h = Double(px.h), k = w / 960
        func look(_ x: Double, _ y: Double) -> (l: Double, c: Int)? {
            guard x >= 0, x < w, y >= 0, y < h else { return nil }
            let (r, g, b) = px.rgb(x / w, y / h)
            return (0.299 * Double(r) + 0.587 * Double(g) + 0.114 * Double(b), max(r, g, b) - min(r, g, b))
        }
        let band = 0.08, step = max(2.0, 4 * k)
        var disk: [(dx: Double, dy: Double)] = []
        for dx in stride(from: -10.0, through: 10, by: 5) {
            for dy in stride(from: -10.0, through: 10, by: 5) where dx * dx + dy * dy <= 100 { disk.append((dx * k, dy * k)) }
        }
        let ring = (0..<16).map { a -> (Double, Double) in
            let t = Double(a) / 16 * 2 * .pi
            return (33 * k * cos(t), 33 * k * sin(t))
        }
        var best: (s: Double, p: CGPoint)?
        for cy in stride(from: 0.03 * h, to: h, by: step) {
            for cx in stride(from: 0.0, to: w, by: step)
            where cx < band * w || cx > (1 - band) * w || cy > (1 - band) * h || cy < band * h {
                let ds = disk.compactMap { look(cx + $0.dx, cy + $0.dy) }
                guard ds.count == disk.count, let dMax = ds.map({ $0.l }).max(), let dMin = ds.map({ $0.l }).min(),
                      ds.allSatisfy({ $0.c <= 30 }), dMax - dMin <= 24 else { continue }
                let bs = ring.compactMap { look(cx + $0.0, cy + $0.1) }
                guard bs.count == ring.count, let bMax = bs.map({ $0.l }).max(), let bMin = bs.map({ $0.l }).min(),
                      bs.allSatisfy({ $0.c <= 30 }), bMax - bMin <= 22 else { continue }
                let ld = ds.map({ $0.l }).reduce(0, +) / Double(ds.count), lb = bs.map({ $0.l }).reduce(0, +) / Double(bs.count)
                guard ld - lb >= 20 else { continue }
                var dist: [Int] = [], edges = 0
                for (ux, uy) in [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)] {
                    var found: (edge: Bool, r: Int)?
                    for r in 36..<58 {
                        guard let v = look(cx + ux * Double(r) * k, cy + uy * Double(r) * k) else { found = (false, r); break }
                        if abs(v.l - lb) > 25 { found = (true, r); break }
                    }
                    guard let f = found else { break }
                    dist.append(f.r)
                    if f.edge { edges += 1 }
                }
                // 218 (Echo 217, 12-02 21:47: 腾讯视频 opened over the whole screen — a back's click on its notice — black all
                // round the button: its dark square on the black shows no edge, 「辅助触控's button not seen」, the apps not
                // brought back, the watch stopped for good): on a dark ground (the ring under 60) a disk 60 or more brighter
                // than it is the button with no edge seen. On the frames kept: found on both black ones (0.946, 0.236/0.242),
                // nothing new on the others.
                let darkGround = lb < 60 && ld - lb >= 60
                guard darkGround || (dist.count == 4 && edges >= 2 && (dist.max() ?? 0) - (dist.min() ?? 99) <= 14) else { continue }
                if best == nil || ld - lb > best!.s { best = (ld - lb, CGPoint(x: cx / w, y: cy / h)) }
            }
        }
        return best?.p
    }

    /// An icon's look around a spot (a box ~56 px at 960 wide): the share of it near white, the share strongly
    /// coloured, and the middle hue of the coloured part.
    static func iconLook(_ px: WatchOCR.Pixels, _ cx: Double, _ cy: Double) -> (white: Double, coloured: Double, hue: Double?) {
        var n = 0, white = 0
        var hues: [Double] = []
        let fx = 1 / 960.0, fy = Double(px.w) / 960 / Double(px.h)
        for dy in stride(from: -28, through: 28, by: 4) {
            for dx in stride(from: -28, through: 28, by: 4) {
                let (r, g, b) = px.rgb(cx + Double(dx) * fx, cy + Double(dy) * fy)
                let mx = max(r, g, b), mn = min(r, g, b)
                n += 1
                if mx > 216 && Double(mx - mn) < 0.12 * Double(mx) { white += 1 }
                if mx > 153 && Double(mx - mn) > 0.6 * Double(mx) { hues.append(Vision.hue(r, g, b)) }
            }
        }
        hues.sort()
        return (Double(white) / Double(n), Double(hues.count) / Double(n), hues.isEmpty ? nil : hues[hues.count / 2])
    }

    /// The Dock's WeChat and WeCom icons (screen fractions), when the Dock shows. Measured 11-26 on the customer's iPad
    /// (960 x 1280, icons ~70 px, their middles at y 0.95): WeChat's green over half the icon, hue 148–149 (Messages'
    /// green is 130); WeCom's icon white for three quarters, its blue (hue ~206) in it (Safari and Mail are blue over
    /// half, Photos many hues). Of the spots that look so along a row, the middle of the longest run (at least 0.02).
    /// A Python copy found them at 0.353 and 0.445 on three frames (by hand: 0.351, 0.443), nothing on an iPhone's.
    /// 218 (the sharing gone, Echo is brought to the front by its own Dock icon, clicked where it was last seen): Echo's
    /// icon in the Dock — dark navy with bright blue disks (measured 12-02 on the owner's Dock: 22 of 49 points navy, 27
    /// bright blue; 天气's is bright blue with no navy, the others neither); nil: not in view.
    static let echoDockKey = "xiaolanEchoDockAtV1"
    static func echoIcon(_ px: WatchOCR.Pixels) -> CGPoint? {
        var best: (n: Int, x: Double, y: Double)?
        for y in [0.945, 0.950, 0.955] {
            for x in stride(from: 0.03, through: 0.97, by: 0.005) {
                var navy = 0, bright = 0
                for dy in -3...3 {
                    for dx in -3...3 {
                        let (r, g, b) = px.rgb(x + Double(dx) * 0.008, y + Double(dy) * 0.006)
                        if b - r >= 25 && (r * 3 + g * 6 + b) / 10 < 90 { navy += 1 }
                        if b >= 180 && b - r >= 60 { bright += 1 }
                    }
                }
                guard navy >= 15, bright >= 10 else { continue }
                if best == nil || navy + bright > best!.n { best = (navy + bright, x, y) }
            }
        }
        return best.map { CGPoint(x: $0.x, y: $0.y) }
    }
    static var echoDockAt: CGPoint? {
        get {
            guard let a = UserDefaults.standard.array(forKey: echoDockKey) as? [Double], a.count == 2 else { return nil }
            return CGPoint(x: a[0], y: a[1])
        }
        set { UserDefaults.standard.set(newValue.map { [Double($0.x), Double($0.y)] }, forKey: echoDockKey) }
    }

    /// 287 (12-31 12:14Z and, the same again on purpose, 19:53Z: the Home Screen, both icons plain in the Dock, WeCom's not
    /// told, nothing clicked). The Dock had grown to eleven icons, each 62 px where they were 70: the box
    /// around WeCom's took in the Dock's pink, and the middle hue of its coloured points was the pink's. One not found is
    /// looked for in a smaller box, by how many of the points are its colour, not by the middle one. On 265 kept frames the
    /// two ways told the same icons at the same places; on the grown Dock this one tells both.
    static func dockIcons(_ px: WatchOCR.Pixels) -> (wechat: CGPoint?, wework: CGPoint?) {
        let a = dockIconsLarge(px)
        if a.wechat != nil, a.wework != nil { return a }
        let b = dockIconsSmall(px)
        return (a.wechat ?? b.wechat, a.wework ?? b.wework)
    }

    static func dockIconsSmall(_ px: WatchOCR.Pixels) -> (wechat: CGPoint?, wework: CGPoint?) {
        var best: [Int: (count: Int, x: Double, y: Double)] = [:]
        let fx = 1 / 960.0, fy = Double(px.w) / 960 / Double(px.h)
        for y in [0.93, 0.94, 0.95, 0.96] {
            var runs: [Int: [Double]] = [0: [], 1: []]
            for x in stride(from: 0.03, through: 0.97, by: 0.005) {
                var n = 0, white = 0, coloured = 0, green = 0, blue = 0
                for dy in stride(from: -22, through: 22, by: 4) {
                    for dx in stride(from: -22, through: 22, by: 4) {
                        let (r, g, b) = px.rgb(x + Double(dx) * fx, y + Double(dy) * fy)
                        let mx = max(r, g, b), mn = min(r, g, b)
                        n += 1
                        if mx > 216 && Double(mx - mn) < 0.12 * Double(mx) { white += 1 }
                        guard mx > 153 && Double(mx - mn) > 0.6 * Double(mx) else { continue }
                        coloured += 1
                        let hue = Vision.hue(r, g, b)
                        if (140...158).contains(hue) { green += 1 }
                        if (195...220).contains(hue) { blue += 1 }
                    }
                }
                if green * 100 >= n * 45 && green * 5 >= coloured * 4 { runs[0]!.append(x) }
                if white * 100 >= n * 55 && blue * 100 >= n * 8 && blue * 5 >= coloured * 3 { runs[1]!.append(x) }
            }
            for (app, xs) in runs { longestRun(xs, app, y, &best) }
        }
        return (best[0].map { CGPoint(x: $0.x, y: $0.y) }, best[1].map { CGPoint(x: $0.x, y: $0.y) })
    }

    /// Of the spots along a row that look so, the longest run's middle, kept when it is longer than the best so far.
    private static func longestRun(_ xs: [Double], _ app: Int, _ y: Double, _ best: inout [Int: (count: Int, x: Double, y: Double)]) {
        guard let first = xs.first else { return }
        var groups: [[Double]] = [[first]]
        for v in xs.dropFirst() {
            if v - groups[groups.count - 1].last! <= 0.011 { groups[groups.count - 1].append(v) } else { groups.append([v]) }
        }
        guard let g = groups.max(by: { $0.count < $1.count }), g.count >= 4 else { return }
        if best[app] == nil || g.count > best[app]!.count { best[app] = (g.count, g.reduce(0, +) / Double(g.count), y) }
    }

    static func dockIconsLarge(_ px: WatchOCR.Pixels) -> (wechat: CGPoint?, wework: CGPoint?) {
        var best: [Int: (count: Int, x: Double, y: Double)] = [:]
        for y in [0.93, 0.94, 0.95, 0.96] {
            var runs: [Int: [Double]] = [0: [], 1: []]
            for x in stride(from: 0.03, through: 0.97, by: 0.005) {
                let l = iconLook(px, x, y)
                guard let hue = l.hue else { continue }
                if l.coloured >= 0.45 && (140...158).contains(hue) { runs[0]!.append(x) }
                if l.white >= 0.6 && l.coloured >= 0.08 && (195...220).contains(hue) { runs[1]!.append(x) }
            }
            for (app, xs) in runs { longestRun(xs, app, y, &best) }
        }
        return (best[0].map { CGPoint(x: $0.x, y: $0.y) }, best[1].map { CGPoint(x: $0.x, y: $0.y) })
    }
}
