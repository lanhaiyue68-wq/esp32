import Foundation

/// Touch-like gestures on the phone, built from relative mouse moves. Port of phone.py.
///
/// The pointer is relative, so the app tracks where it is (in mouse units) and moves from there; every few
/// gestures it slams it into the top-left corner (`home`) again to cancel drift. Coordinates are fractions of
/// the screen (0..1, origin top-left), so they work for any frame size.
@MainActor final class Pointer: ObservableObject {
    /// 167: an iPad's screen is ~8x the mouse units of an iPhone's (3900 x 5270 measured on the customer's iPad 9, 11-25,
    /// against ~445 x 620): distances given in units are scaled so they land as far across the screen as on an iPhone.
    /// 166's calibration probed 75 units from the corner: on the iPad that was the status bar's clock, which opens
    /// Notification Center, so no probe click ever reached the calibration screen.
    static var padScale: Int { CommandChannel.onPad() ? 8 : 1 }
    static var calibrationMove: Int { 200 * padScale }  // mouse units moved diagonally for a manual (one point) calibration
    static var calibrationStops: [Int] { [150, 350].map { $0 * padScale } }  // automatic calibration finds the pointer here
    static let rehomeEvery = 10             // gestures between re-homing
    static let hold = 0.25                  // s to rest before lifting, so iOS adds no momentum
    static let tapGap = 0.15                // s to stay still after a click, so iOS sees a finished tap
    static var nudge: Int { CommandChannel.onPad() ? 60 : 12 }  // units the pointer is wiggled by to find it on screen
    static let aimTolerance = 0.008         // screen fraction; a bigger miss is corrected before pressing
    static let maxMiss = 0.06               // bigger misses are still corrected, but not learned from; they mark the calibration stale
    static let aimPasses = 3                // closed loop: look, correct, look again, at most this many corrections
    static let edge = 0.05                  // screen fraction; a pointer this close to the border, past its target, was stopped by it
    private static let gestureEdgeInset = 0.025 // visible pointer centre can remain inside the border during a system edge gesture
    static let edgeAlongTolerance = 0.03    // screen fraction; how far along the border a system swipe may start from its spot

    struct Span: Codable, Equatable { var w: Int, h: Int }
    private struct Saved: Codable {
        var w: Int, h: Int, seen: [String: [[Double]]]?, quality: Double?, aspect: Double?, stale: Bool?
        var maps: [String: ProbeMap]? = nil
        var motionVersion: Int? = nil
        var requiresFeedback: Bool? = nil
        var borderLift: Double? = nil
    }
    static let calibrationTolerance = 0.015
    private var maps: [String: ProbeMap]?
    private var provisional = false
    private var backup: Saved?
    private var requiresFeedback = false

    let device: HIDDevice
    weak var screen: ScreenSource?
    private let file: URL
    @Published private(set) var span: Span? {  // mouse units needed to cross the full screen width / height
        didSet { Self.shareSpan(span) }
    }

    /// The iPad home (CommandChannel) clamps its tracked position to the calibrated screen size.
    static func shareSpan(_ span: Span?) {
        guard let span, span.w > 100, span.h > 100 else { return }
        CommandChannel.padSpan = (span.w, span.h)
    }

    /// 162 (iPad): the pointer's height on screen (0 top … 1 bottom) from two frames around a 60-unit wiggle, when the
    /// iPad home does not know where it is. Not in the status bar (Vision skips it): from there it moves 600 down first
    /// (a push that far past the bottom is harmless). nil without a live screen. Not behind oneAtATime: it runs inside
    /// a gesture's home.
    /// 174 (user 11-25: "不要让它走上边、左边和下面…尽量叫它走右边，也不要走右上角"): an iPad's home is the middle of the
    /// screen, found by looking, never a corner (pushes past the top, the left and the bottom brought in Notification
    /// Center, Stage Manager's recent apps and the Dock). Find the arrow (a nudge sideways, Vision.arrows), move to the
    /// middle, look again, up to three times; where it was last seen is the home (padHomeSpot). Not seen: down a little
    /// and look again (177: never a push past an edge). Returns why it failed (nil: home).
    func padHome(toMiddle: Bool = false) async -> String? {
        guard CommandChannel.onPad(), let screen, screen.live else { return "iPad 上 Echo 收不到画面：请确认「共享整个屏幕」开着" }
        CommandChannel.padPos = nil
        var spot = await padSpot(nudge: Self.padSpotNudge)
        if spot == nil { spot = await padSpot(nudge: -Self.padSpotNudge) }
        // 177 (user 11-25: "右上角、右下角都不要有"): 176 pushed right when the arrow was not seen; it sat in the status
        // bar (not looked at: the clock changes there), and the push took it along the top into the top-right corner.
        // Unseen, it now goes down a little (a status-bar arrow comes out under it), at most three times, no edge pushed.
        // 183 (Echo 182 overnight, 11-26: three times down took the pointer to 0.986, on the bottom edge): down, then
        // up twice as far, then down again, so the tries end where they began.
        // 251 (12-11, Echo 250: pointer pinned at y=0.00 in status bar; 8% slow push only reached y=0.02, still inside
        // Vision's y<0.03 blind band, then step 2 pushed it right back to y=0.00): use 22% so step 1 escapes the status
        // bar cleanly (and step 2 escapes the bottom Dock) while still ending where it began if unseen.
        for step in 1...3 where spot == nil {
            let units = CommandChannel.padSpan.h * 22 / 100 * (step == 2 ? -2 : 1)
            log("ipad home: arrow not seen; \(step == 2 ? "up" : "down") a little (\(step))")
            _ = try? await device.send("move 0 \(units)")  // place unknown: slow (padPush)
            spot = await padSpot(nudge: Self.padSpotNudge)
            if spot == nil { spot = await padSpot(nudge: -Self.padSpotNudge) }
        }
        guard var p = spot else {
            log("ipad home: arrow not seen")
            return "画面里找不到游标箭头（晃动游标也没看到变化）：请把 Echo 留在最前面再校准一次"
        }
        // 175 (174 on the iPad, 11-25: "arrow lost on the way to the middle", twice): the span kept from the last
        // calibration was 173's, measured at 20 counts a report, twice the units a screen of today's pace, so the move
        // went twice as far, out of the window looked in. The first move goes half way; what it really moved sets the
        // units a screen (kept as padSpan); the arrow is looked for on the whole screen, the tip away from where it was.
        var w = Double(CommandChannel.padSpan.w), h = Double(CommandChannel.padSpan.h)
        // 180 (user 11-25: no detours): an ordinary home takes the arrow where it is seen; only calibration brings it to
        // the middle (and learns the units a screen on the way).
        for pass in 0..<(toMiddle ? 4 : 0) {
            let ex = 0.5 - Double(p.x), ey = 0.5 - Double(p.y)
            if abs(ex) <= 0.015 && abs(ey) <= 0.015 { break }
            let k = pass == 0 ? 0.5 : 1.0
            let ux = Int(ex * k * w), uy = Int(ey * k * h)
            // 185 (Echo 184, 11-26, 辅助触控 on and the pointer ~3.5 times as fast: this place was in the span learned
            // here, the edge gate's span the old one; the gate took "-574 -803" for a move past the edge and sent
            // "-829 -1164", then "-2266 -3007", a push into the top-left corner, and the span learned from it was wrong
            // (752 x 1002), so every probe after it was too): the gate gets this same span with this place.
            CommandChannel.padSpan = (Int(w), Int(h))
            CommandChannel.padPos = (Int(Double(p.x) * w), Int(Double(p.y) * h))
            CommandChannel.padUnseenUnits = 0  // 188: just seen there
            let before = screen.frame, sent = now()
            guard (try? await device.send("move \(ux) \(uy)")) != nil, let before,
                  let after = await stopped(since: sent, on: screen, wait: 0.9),
                  // 184 (C15a): the red arrow or 辅助触控's disk in the frame itself first
                  let seen = Vision.seenPointer(after, near: CGPoint(x: 0.5, y: 0.5), window: 0.6)
                    ?? Self.movedArrow(Vision.arrows(before, after, near: CGPoint(x: 0.5, y: 0.5), window: 0.6), from: p) else {
                log("ipad home: arrow lost on the way to the middle")
                return "游标往屏幕中间移动时跟丢了箭头：请再按一次校准"
            }
            let mx = Double(seen.x - p.x), my = Double(seen.y - p.y)
            // 185: a move that ended by an edge may have been stopped there: not a measure of the units a screen.
            let stoppedX = seen.x < 0.03 || seen.x > 0.97, stoppedY = seen.y < 0.04 || seen.y > 0.96
            if CommandChannel.padPlanOn {
                // 260: with the planned moves on a unit is a share of the screen (the span cancels out of what is sent):
                // how far off the move was is the table's to take, not the span's
                if let plan = CommandChannel.padPlanned, plan.sends == CommandChannel.padSends,
                   let f = PadPlan.homeSpeed(predicted: plan.predicted,
                                             observed: (mx * PadPlan.width, my * PadPlan.width / CommandChannel.padAspect),
                                             stopped: (stoppedX, stoppedY)) {
                    PadPlan.startFrom(f, step: plan.step)
                    log(String(format: "ipad home: the pointer went %.2f of what was reckoned at step %ld; the speed table now %.2f at 27 counts, %.2f at 59",
                               f, plan.step, PadPlan.gain(27, PadPlan.learner.table), PadPlan.gain(59, PadPlan.learner.table)))
                }
            } else {
                w = Self.padSpanSeen(w, units: ux, moved: mx, stopped: stoppedX)
                h = Self.padSpanSeen(h, units: uy, moved: my, stopped: stoppedY)
            }
            log(String(format: "ipad home: move %d %d went %.3f %.3f; a screen ~%.0f x %.0f units", ux, uy, mx, my, w, h))
            p = seen
        }
        // 260 (Echo 258, 12-17: the arrow at 0.988, the right edge, was taken for the middle; the first probe went off the
        // left edge and calibration said the clicks do not reach the screen): by an edge is not home
        if toMiddle, Self.padByEdge(p) {
            log(String(format: "ipad home: the arrow at (%.3f, %.3f), by an edge still; not the middle", Double(p.x), Double(p.y)))
            CommandChannel.padPos = nil
            return "游标没能移到屏幕中间，停在了边上：请再按一次校准"
        }
        log(String(format: "ipad home: the arrow at (%.3f, %.3f); a screen ~%.0f x %.0f units", Double(p.x), Double(p.y), w, h))
        CommandChannel.padSpan = (Int(w), Int(h))
        CommandChannel.padPos = (Int(Double(p.x) * w), Int(Double(p.y) * h))
        CommandChannel.padUnseenUnits = 0  // 188: just seen there
        Self.padHomeSpot = p
        return nil
    }

    /// 185: the units a screen a move of `units` that went `moved` of it says (one step at most three times off `span`).
    /// 260: stopped by an edge it would have gone further: the screen is at most that many units, which is taken when it
    /// is fewer (Echo 258, 12-17: every move ended on an edge, so a span four times too big was never put right and the
    /// pointer went from side to side).
    static func padSpanSeen(_ span: Double, units: Int, moved: Double, stopped: Bool) -> Double {
        guard abs(units) >= 40, abs(moved) >= 0.02 else { return span }
        let said = min(max(Double(units) / moved, span / 3), span * 3)
        return stopped ? min(span, said) : said
    }
    /// 260: within a tenth of the screen of an edge.
    static func padByEdge(_ p: CGPoint) -> Bool { p.x < 0.1 || p.x > 0.9 || p.y < 0.1 || p.y > 0.9 }

    /// 175: after a move, the arrow's new spot among the tips seen: the one away from where it was (`from`); a single tip
    /// (the old spot not seen, or the two overlapping) is taken as it is.
    static func movedArrow(_ tips: [CGPoint], from: CGPoint) -> CGPoint? {
        if tips.count == 1 { return tips[0] }
        return tips.filter { hypot($0.x - from.x, $0.y - from.y) > 0.012 }
            .max { hypot($0.x - from.x, $0.y - from.y) < hypot($1.x - from.x, $1.y - from.y) }
    }

    /// 180: calibration's home brings the arrow to the middle (TouchCalibration sets it around its first home).
    static var padHomeToMiddle = false

    /// Where an iPad's home left the arrow (screen fractions); nil before one.
    static var padHomeSpot: CGPoint?

    /// 174: where home leaves the pointer, in this pointer's units: an iPad's seen spot, elsewhere the corner.
    private func homeUnits() -> (Int, Int) {
        guard CommandChannel.onPad(), let p = Self.padHomeSpot else { return (0, 0) }
        return (dx(Double(p.x)), dy(Double(p.y)))
    }

    /// 226 (225 on the iPad 12-04 03:55Z, the tracking speed at its fastest: 「画面里找不到游标箭头」 with the pointer in
    /// view — the 60-unit nudge moved it under 0.004, or not at all, so the real pointer was taken for the screen's own
    /// red; measured that hour, a move of a place unknown went 60: nothing (the hidden pointer not even shown), 120:
    /// 0.004, 200: 0.0125–0.0135, 300: 0.026 of the screen): the nudge that shows what moves.
    /// 251 (12-11, Echo 250: after PadPlan raised its table ×1.86, 200 units at slow step 15 moved <0.004 and padSpot
    /// rejected the real red cursor as "stayed put"): bump to 350 so a slow nudge always clears samePlace (0.004).
    /// 260: those 350 were on a span of 5854 units; on an iPad with a span of its own (1750 before a calibration) they
    /// went 0.14 of the screen, out of the window looked in: the same share of whatever span is in use.
    static var padSpotNudge: Int { max(60, CommandChannel.padSpan.w * 6 / 100) }
    /// 260: the red spot is gone from where it was and one is seen further along the way of the nudge: the pointer, gone
    /// further than the window looked in (a speed drawn up), not the screen's own.
    static func wentWithNudge(_ red: CGPoint, _ seen: CGPoint, nudge: Int) -> Bool {
        abs(Double(seen.y - red.y)) < 0.02 && Double(seen.x - red.x) * (nudge > 0 ? 1 : -1) >= 0.004
    }
    /// 227: a hop the pointer is seen to go with: 0.02 of the screen or more on either axis.
    static func hoverMoveIsOne(_ units: (Int, Int), span: (w: Int, h: Int)) -> Bool {
        guard span.w > 0, span.h > 0 else { return false }
        return max(abs(Double(units.0)) / Double(span.w), abs(Double(units.1)) / Double(span.h)) >= 0.02
    }
    /// The arrow's spot: nudge it sideways and back, and compare the frames.
    private func padSpot(nudge: Int) async -> CGPoint? {
        guard let screen, screen.live else { return nil }
        await screen.settled(quiet: 0.2, least: 0.3, most: 1.5)
        // 184: the red pointer seen in the frame at rest. 225 (Echo 224 12-04 03:11Z, an article's cover of red-ringed
        // icons: one at (0.277, 0.194) taken for the pointer here, every correction after went from it and the real
        // pointer was pushed into the screen's left edge — the two windows shrank, then it went up and down along the
        // edge): a red spot is the pointer only when it goes with the nudge; one that stays put is the screen's own
        let red = screen.frame.flatMap { Vision.seenPointer($0) }.flatMap { isStaticRed($0) ? nil : $0 }
        // 226: a red spot seen: the nudge away from its nearer side (the bigger nudge pushes no edge)
        let n = red.map { Double($0.x) > 0.5 ? -abs(nudge) : abs(nudge) } ?? nudge
        let before = screen.frame, sent = now()
        guard (try? await device.send("move \(n) 0")) != nil else { return nil }
        var after = await screen.fresh(since: sent, timeout: 1.0)
        if after != nil {
            await screen.settled(quiet: 0.15, least: 0.1, most: 0.6)
            after = screen.frame
        }
        _ = try? await device.send("move \(-n) 0")
        guard let before, let after else { return nil }
        if let red {
            if let went = Vision.seenPointer(after, near: red, window: 0.06) {
                if !Self.samePlace(went, red) { return red }
            } else if let far = Vision.seenPointer(after), Self.wentWithNudge(red, far, nudge: n) {
                return red  // 260
            }
            noteStaticRed(red, "it stayed put through a nudge")
        }
        return Self.arrowBefore(before, after, near: CGPoint(x: 0.5, y: 0.5), nudge: n, window: 0.5)
    }

    /// 225: red spots that stayed put while the pointer moved — the screen's own, not looked at as the pointer for two
    /// minutes; and the last red spot taken for the pointer, with where the pointer was reckoned then.
    private var staticReds: [(at: CGPoint, until: Double)] = []
    private var lastRed: (at: CGPoint, pos: (Int, Int))?
    static func samePlace(_ a: CGPoint, _ b: CGPoint) -> Bool { hypot(Double(a.x - b.x), Double(a.y - b.y)) < 0.004 }
    /// 225: a red spot seen at the same place after the pointer was reckoned to have moved 0.02 of the screen or more.
    static func stayedPut(_ a: CGPoint, _ b: CGPoint, from p0: (Int, Int), to p1: (Int, Int), span: (w: Int, h: Int)) -> Bool {
        guard span.w > 0, span.h > 0 else { return false }
        let moved = hypot(Double(p1.0 - p0.0) / Double(span.w), Double(p1.1 - p0.1) / Double(span.h))
        return moved >= 0.02 && samePlace(a, b)
    }
    private func isStaticRed(_ p: CGPoint) -> Bool {
        let t = now()
        staticReds.removeAll { $0.until < t }
        return staticReds.contains { hypot(Double($0.at.x - p.x), Double($0.at.y - p.y)) < 0.006 }
    }
    private func noteStaticRed(_ p: CGPoint, _ why: String) {
        staticReds.append((p, now() + 120))
        lastRed = nil
        log(String(format: "pointer: the red spot at (%.3f, %.3f) is the screen's own (%@); looked for by what moves", Double(p.x), Double(p.y), why))
    }
    /// 225: a red spot seen at rest, taken for the pointer unless it is the screen's own (known so, or seen where the
    /// last one was though the pointer has been moved since).
    private func trustedRed(_ red: CGPoint) -> CGPoint? {
        if isStaticRed(red) { return nil }
        if let last = lastRed, let p = pos, Self.stayedPut(last.at, red, from: last.pos, to: p, span: CommandChannel.padSpan) {
            noteStaticRed(red, "the pointer was moved, it was not")
            return nil
        }
        lastRed = pos.map { (red, $0) }
        return red
    }

    /// 202 (CommandChannel.padAfterNudge): after an idle nudge, the red pointer looked for near where it is reckoned and,
    /// seen, taken as where it is — only while no command has been sent since the look began. Not seen: as before.
    func padSeeAfterNudge() async {
        guard CommandChannel.onPad(), let screen, screen.live, let pos = CommandChannel.padPos else { return }
        let sends = CommandChannel.padSends
        await screen.settled(quiet: 0.15, least: 0.2, most: 0.8)
        let s = CommandChannel.padSpan
        let near = CGPoint(x: Double(pos.x) / Double(max(1, s.w)), y: Double(pos.y) / Double(max(1, s.h)))
        // 203: only near where it is reckoned (a nudge drifts it a few px; a red thing farther off is not it)
        // 203: a screen much in red (a red wallpaper) is not looked at for it — a patch of it near would be taken
        guard let frame = screen.frame, Vision.redCover(frame) < 0.03, let seen = Vision.seenPointer(frame, near: near, window: 0.08),
              !isStaticRed(seen), CommandChannel.padSends == sends else { return }  // 225: not the screen's own red
        if hypot(Double(seen.x - near.x), Double(seen.y - near.y)) > 0.004 {
            log(String(format: "idle nudge: pointer seen at (%.3f, %.3f), reckoned at (%.3f, %.3f); taken as seen",
                       seen.x, seen.y, near.x, near.y))
        }
        Self.syncPad(seen)
    }

    func padFindY() async -> Double? {
        func wiggle() async -> Double? {
            guard let screen, screen.live else { return nil }
            await screen.settled(quiet: 0.2, least: 0.3, most: 1.5)
            if let frame = screen.frame, let seen = Vision.seenPointer(frame) { return Double(seen.y) }  // 184 (C15a)
            let before = screen.frame, sent = now()
            guard (try? await device.send("move 60 0")) != nil else { return nil }
            var after = await screen.fresh(since: sent, timeout: 1.0)
            if after != nil {
                await screen.settled(quiet: 0.15, least: 0.1, most: 0.6)
                after = screen.frame
            }
            _ = try? await device.send("move -60 0")
            guard let before, let after else { return nil }
            let shift = 60 / Double(max(1, CommandChannel.padSpan.w))
            // 174: the arrow (Vision.arrow); either of its two spots has the height
            if let tip = Vision.arrows(before, after, near: CGPoint(x: 0.5, y: 0.5), window: 0.5).first { return Double(tip.y) }
            return Vision.pointer(before, after, near: CGPoint(x: 0.5, y: 0.5), shift: shift, reach: CGPoint(x: 0.5, y: 0.5)).map { Double($0.y) }
        }
        if let y = await wiggle() { return y }
        guard (try? await device.send("move 0 600")) != nil else { return nil }
        return await wiggle()
    }
    private var pos: (Int, Int)?  // pointer position in mouse units; nil = unknown
    private var moves = 0
    private var lastClick: LastClick?  // the last tap's spot, for clicking again in place
    private var hops = 0  // nearby taps since the pointer was last homed
    private var strokeCommand: Bool?  // does the firmware take `stroke` (v16+)? nil until the first drawing tries it
    // A run of drawing strokes (circle/path) re-homes to the corner only at its start, then continues from the tracked
    // position: no trip to the top-left between every stroke. Any tap or other gesture ends the run (clears drawChain),
    // so the next drawing starts clean again. unitsSinceDrawHome bounds the drift that builds across a long run: once
    // the strokes have moved more than the budget, the next one re-homes.
    private var drawChain = false
    private var unitsSinceDrawHome = 0
    private var link = 0  // device.links when the pointer was last homed
    /// where the pointer really landed (seen on screen) for the fraction we aimed at, per axis; a line fit
    /// through them corrects every later move, so taps get better as the agent works
    private(set) var seen: [String: [(Double, Double)]] = ["x": [], "y": []]

    // 187 (user 11-26: "不論你點什么，都一次性點好…每次點目標地方的時候，都是會在中間停頓一下"): on an iPad every tap
    // stopped short and was corrected (6 of 6 test taps on blank spots, 11-26 23:42 首爾). Its moves went by the touch
    // probe's map (ProbeMap: two rough knots from the corner, `hop` read from the corner's inset), which lost ~0.05 of
    // every hop across (0.513 asked, 0.459 gone; a hop of -0.084 went +0.011) and the span was 5 % long. The iPad's
    // pointer is linear (measured the same day with 辅助触控 on: 5.83 units a frame pixel every way and length, ±1.5 %),
    // so a move goes from where the pointer was last seen (CommandChannel.padPos) straight to the target in the span's
    // units, times a gain per axis learned from where hops arrived. With PadCurve's bow made good, 10 such hops landed
    // within 8 px but two long ones (17 px): inside the target, clicked with no stop.
    static let padGainKey = "padGainV1"  // 222: kept by the board's channel (CommandChannel.padGainKept), which sends every move by it
    /// Where the last iPad move began (screen fraction) and the units it was sent: what its arrival teaches the gain.
    private var padHopFrom: (from: CGPoint, units: (Int, Int))?
    /// 223: the same move as it was planned (PadPlan): its step and where it was reckoned to go, px.
    private var padHopPlanned: (step: Int, predicted: (x: Double, y: Double), ended: Double)?
    /// 223 (215: the arrival's place was often read with the pointer still under way, and a gain taught by such reads
    /// went 0.94–1.00 in a morning): a planned move teaches the table only from a frame captured this long after the
    /// board said its last report went — the pointer at rest there. An earlier frame still serves the correction.
    static let restAfterEnd = 0.05
    /// When the frame the screen holds now was captured (when it was published, for a source that does not say).
    static func capturedAt(_ s: ScreenSource) -> Double { s.capturedAt > 0 ? s.capturedAt : s.updated }

    /// The gain per axis for this span (1 until hops were seen; a new calibration's span starts over).
    func padGain(for s: (w: Int, h: Int)) -> (x: Double, y: Double) {
        guard let g = CommandChannel.padGainKept, g.w == s.w, g.h == s.h else { return (1, 1) }
        return (g.x, g.y)
    }
    private func keepPadGain(_ g: (x: Double, y: Double), _ s: (w: Int, h: Int)) {
        CommandChannel.padGainKept = (g.x, g.y, s.w, s.h)
        UserDefaults.standard.set([g.x, g.y, Double(s.w), Double(s.h)], forKey: Self.padGainKey)
    }

    /// 187: one axis's gain after a hop of `units` was seen to move `moved` (screen fraction). Only long moves teach
    /// (short ones go by padShort's table), and a sighting far from what the gain expects (another thing seen, a start
    /// that was wrong) teaches nothing.
    static func learnedPadGain(_ g: Double, units: Int, span: Int, moved: Double) -> Double {
        guard abs(units) >= 400, abs(moved) >= 0.08, span > 0 else { return g }
        let fresh = Double(units) / (Double(span) * moved)
        guard fresh > 0, (0.8...1.25).contains(fresh / g) else { return g }
        // 188 (B43): one hop moves the gain by 0.02 at most (187: one hop from a wrong start took y from 1.007 to 0.954)
        return min(1.15, max(0.85, min(g + 0.02, max(g - 0.02, 0.6 * g + 0.4 * fresh))))
    }

    /// 215 (Echo 214, 12-02: the gain was taught 128 times that morning and went 0.936–0.999 across and 0.954–1.027
    /// down — each arrival's place read once 0.2 s passed with no new frame, often with the pointer still under way —
    /// while 32 moves sent from outside with one gain, the morning's middle one (0.967 / 0.990), landed alike; with the
    /// gain 2–3 % off a long move rests 0.02 from a back arrow, and 25 of WeChat's 33 backs took a second move): what
    /// one hop says of the gain (nil: nothing, as learnedPadGain's guards), kept with what the hops before it said; the
    /// gain is their middle one, so a place read under way no longer moves it.
    static func padGainSample(_ g: Double, units: Int, span: Int, moved: Double) -> Double? {
        guard abs(units) >= 400, abs(moved) >= 0.08, span > 0 else { return nil }
        let fresh = Double(units) / (Double(span) * moved)
        guard fresh > 0, (0.8...1.25).contains(fresh / g) else { return nil }
        // 221: no longer held to 0.85–1.15 — after a re-fit (padGainRefit) the gain may be anywhere in padGainRange
        return min(padGainRange.upperBound, max(padGainRange.lowerBound, fresh))
    }

    /// 221 (220 on the owner's iPad, 12-03 16:24–19:00: its 跟踪速度 — 设置 › 通用 › 触控板与鼠标 — changed, how far is
    /// not known: moves went 50 % too far, then 12 %, then 11–13 % short, then 26–28 % too far as the owner tried notch
    /// after notch, and the gain learned nothing past ±25 % — every such hop thrown away as 「not the pointer」 — so the
    /// pointer missed by a quarter of the screen till the speed came within 25 % of the old. The owner: 「這個自主學習要
    /// 加到程式裡面…不可能在這一個設備上用，要考慮到以後多設備」): a hop's gain outside padGainSample's window but
    /// within half and twice the one kept, its start seen and its arrival seen — far, kept apart (padGainRefit decides).
    // 222 (12-03 20:40, 跟踪速度 at its fastest: across learned on 221, down left 3.4 times too much): a quarter to four
    // times — down re-fits from its own short moves (they stay on the screen though four times too long)
    static let padGainRange = 0.2...4.0
    static let padGainFarLeast = 0.25, padGainFarMost = 4.0
    static func padGainFar(_ g: Double, units: Int, span: Int, moved: Double) -> Double? {
        guard abs(units) >= 400, abs(moved) >= 0.08, span > 0 else { return nil }
        let fresh = Double(units) / (Double(span) * moved)
        // 222 (12-03 20:20: down kept at 1.134 while the speed had gone 2.2 times faster — every hop down said 0.45 of it,
        // under half, so not even far, and never re-fit): a third to three times the gain kept. A thing taken for the
        // pointer says something else each time, so three that agree within 8 % (padGainRefit) are still the pointer's
        guard fresh > 0, !(0.8...1.25).contains(fresh / g), (padGainFarLeast...padGainFarMost).contains(fresh / g),
              padGainRange.contains(fresh) else { return nil }
        return fresh
    }

    /// 221: the last far hops (padGainFar) that agree — three in a row, the same side of the gain kept, within 8 % of
    /// each other — say the pointer's speed changed (a new tracking speed, another iPad): the gain is theirs at once,
    /// their middle one. One far hop, or far hops that scatter (another red thing taken for the pointer, a start read
    /// wrong), change nothing. nil: no re-fit.
    static let padGainAgree = 3
    /// 222 (221 on the owner's iPad, 12-03 20:00: one notch's hops said the gain 24 %, 27 %, 24 %, 26 % off — some inside
    /// the ±25 % window, some outside — and each inside one cleared the far ones: the re-fit came at the eighth hop, not
    /// the third): what the last hops said, inside the window or out (padGainSeen), three that agree and stand more than
    /// 12 % from the gain kept — a change of speed, not the noise of a place read under way.
    static let padGainMoved = 0.12
    static func padGainRefit(_ far: [Double], kept g: Double) -> Double? {
        let last = Array(far.suffix(padGainAgree))
        guard last.count == padGainAgree, let lo = last.min(), let hi = last.max(), hi / lo <= 1.08 else { return nil }
        guard last.allSatisfy({ $0 > g }) || last.allSatisfy({ $0 < g }) else { return nil }
        let middle = last.sorted()[last.count / 2]
        guard abs(middle / g - 1) > padGainMoved else { return nil }
        return middle
    }

    /// 222: what one hop says of the gain, inside padGainSample's window or out, within half and twice the one kept.
    static func padGainSeen(_ g: Double, units: Int, span: Int, moved: Double) -> Double? {
        padGainSample(g, units: units, span: span, moved: moved) ?? padGainFar(g, units: units, span: span, moved: moved)
    }

    /// 222 (221 on the owner's iPad, 12-03 19:55–20:10: its 跟踪速度 drawn faster a segment at a time and the moves made
    /// across only — the gain across re-fit three times, 1.105 → 0.862 → 0.679 → 0.514; down it stayed 1.134, twice as
    /// much as wanted, and the first move down went off the screen's foot, unseen, learning nothing. One 跟踪速度 drives
    /// the pointer both ways — measured 11-25, 5.83 units a frame pixel every way — so): an axis re-fit takes the other
    /// with it by the same ratio, unless that one re-fit too.
    /// 222, before it was built (found reading it over, 12-03 21:40 — the gains 221 left on the owner's iPad are 0.514
    /// across, learned, and 1.134 down, never learned: with the speed back where it was, across re-fits to 1.105 and
    /// took down to 2.44; down then re-fits to 1.134 and took across back to 0.514; and so on for good, every other
    /// re-fit sending one axis twice too far):
    /// - gains kept that are not alike (one more than a quarter over the other — the screen's two ways never differ
    ///   so) are not carried on by their ratio: the other axis takes the re-fit one's own gain;
    /// - an axis taken along (`taken`), re-fitting by hops of its own before any bore it out, is putting that right:
    ///   the other axis stays as it is.
    static func padGainBoth(kept g: (x: Double, y: Double), refit: (x: Double?, y: Double?),
                            taken: (x: Bool, y: Bool) = (false, false)) -> (x: Double, y: Double)? {
        func held(_ v: Double) -> Double { min(padGainRange.upperBound, max(padGainRange.lowerBound, v)) }
        let alike = g.x > 0 && (0.8...1.25).contains(g.y / g.x)
        switch refit {
        case (nil, nil): return nil
        case (let rx?, let ry?): return (rx, ry)
        case (let rx?, nil): return (rx, taken.x ? g.y : held(alike ? g.y * rx / g.x : rx))
        case (nil, let ry?): return (taken.y ? g.x : held(alike ? g.x * ry / g.y : ry), ry)
        }
    }
    /// 222: which axis stands taken along after a re-fit (till a hop of its own bears it out: padGainSample).
    static func padGainTakenAfter(refit: (x: Double?, y: Double?), taken: (x: Bool, y: Bool)) -> (x: Bool, y: Bool) {
        switch refit {
        case (nil, nil): return taken
        case (_?, _?): return (false, false)
        case (_?, nil): return (false, taken.x ? taken.y : true)
        case (nil, _?): return (taken.y ? taken.x : true, false)
        }
    }
    static let padGainKeep = 15
    static let padGainLeast = 5
    static func padGainMiddle(_ said: [Double], kept g: Double) -> Double {
        guard said.count >= padGainLeast else { return g }
        let s = said.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }
    private var padGainSaid: (x: [Double], y: [Double], w: Int, h: Int) = ([], [], 0, 0)
    private var padGainFarSaid: (x: [Double], y: [Double]) = ([], [])  // 221
    private var padGainTaken = (x: false, y: false)  // 222: taken along by the other's re-fit, not yet borne out

    /// 215 (measured 12-02 on the iPad: moves from rest to the back arrows' aims through the gate every move passes,
    /// one gain; the eight of 2,700–3,800 units down the screen rested within 0.007 of the aim, the eight of 5,900–6,500
    /// 0.008–0.021 short of it, and across the screen 3,500–3,800 units 0.006–0.018 short; sent a little longer the long
    /// ones rested within 0.008 of it): a long move falls short of what its units say — a little more past padLongFrom,
    /// padLongMost at the most. padLongLess: the units as the gain alone gave them (what a hop teaches the gain).
    static let padLongFrom = 3000.0
    static let padLongPer = 0.000004
    static let padLongMost = 0.015
    static func padLong(_ units: Double) -> Double {
        units * (1 + min(padLongMost, padLongPer * max(0, abs(units) - padLongFrom)))
    }
    static func padLongLess(_ sent: Int) -> Int {
        var u = Double(sent)
        for _ in 0..<3 { u = Double(sent) / (1 + min(padLongMost, padLongPer * max(0, abs(u) - padLongFrom))) }
        return Int(u.rounded())
    }

    /// 187: the units of an iPad move from where the pointer was last seen to (x, y); nil when that is not known
    /// (lost, a new board link, not an iPad): the old way then.
    func padHop(to x: Double, _ y: Double) -> (Int, Int)? {
        guard CommandChannel.onPad(), pos != nil, link == device.links, let p = CommandChannel.padPos else { return nil }
        let s = CommandChannel.padSpan
        guard s.w > 0, s.h > 0 else { return nil }
        let g = padGain(for: s)
        // 215: a long move a little longer (padLong, reckoned in the counts that leave).
        // 222: asked in the span's units — the board's channel multiplies by the gain as the move leaves, as it does
        // every other move's (CommandChannel.padGained); the counts that leave are the same as before
        return (Int((Self.padLong((x * Double(s.w) - Double(p.x)) * g.x) / g.x).rounded()),
                Int((Self.padLong((y * Double(s.h) - Double(p.y)) * g.y) / g.y).rounded()))
    }

    /// 219 (measured on the owner's iPad 12-03 — docs/test-2026-12-03-218.md: the board streams a move at its pace, 60
    /// counts every 30 ms along the curve, and says ok when the last has gone. Idle, five moves across the screen took
    /// 0.93 to 0.97 of that time and landed within 0.02. With 腾讯视频 just opened over the screen the same kind of move
    /// took 1.27 and 1.46 of it — the iPad taking the reports late and in bunches — and went 11 to 29 in 100 too far:
    /// the Dock's icon was missed off the screen's foot. Small commands' answers were no slower then, so nothing but a
    /// move's own time tells): a move's time against its pace. Kept and logged when a fifth over, for the look that
    /// follows (a pointer not found is drawn back and looked for: AppModel.panePulledBackOnto) and for what is
    /// learned from the next days' logs; no move is made differently for it.
    static func paceRatio(units: (Int, Int), seconds: Double, step: Int, paceMs: Int) -> Double? {
        let path = Double(units.0 * units.0 + units.1 * units.1).squareRoot()
        // eight reports or more: a short move's time is mostly its question and answer
        guard step > 0, paceMs > 0, path >= Double(step) * 8 else { return nil }
        return seconds * 1000 / (path / Double(step) * Double(paceMs))
    }
    private(set) static var lastPace: (ratio: Double, at: Double)?
    private func notePace(units: (Int, Int), seconds: Double) {
        guard let r = Self.paceRatio(units: units, seconds: seconds, step: CommandChannel.padStep, paceMs: CommandChannel.padPaceMs) else { return }
        Self.lastPace = (r, Date().timeIntervalSince1970)
        if r >= 1.2 {
            log(String(format: "ipad move: %ld, %ld counts took %.0f ms, %.2f of its pace — the iPad is taking the pointer's moves late; this one may rest past its target",
                       units.0, units.1, seconds * 1000, r))
        }
    }

    /// 187: an iPad move straight to (x, y) (PadCurve curves it); false when its start is not known.
    private func padMove(_ x: Double, _ y: Double) async throws -> Bool {
        guard let units = padHop(to: x, y), let p = CommandChannel.padPos else { return false }
        let s = CommandChannel.padSpan
        // 222: the counts that leave the board (what a hop's arrival teaches the gain by, and its pace)
        let g = padGain(for: s)
        let counts = (Int((Double(units.0) * g.x).rounded()), Int((Double(units.1) * g.y).rounded()))
        // 188 (B43): only a hop from where the pointer was just seen teaches the gain
        let reckoned = CommandChannel.padUnseenUnits
        if reckoned <= CommandChannel.padFreshUnits {
            padHopFrom = (CGPoint(x: Double(p.x) / Double(s.w), y: Double(p.y) / Double(s.h)), counts)
        } else {
            padHopFrom = nil
            log("ipad gain: this hop starts where the pointer was reckoned, not seen (\(min(reckoned, 999_999)) units since); it teaches nothing")
        }
        pos = nil  // unknown until the move succeeds
        let began = Date().timeIntervalSince1970
        try await device.send("move \(units.0) \(units.1)")
        if let p = CommandChannel.padPlanned, p.sends == CommandChannel.padSends {
            // 223: it went planned: what its arrival teaches is PadPlan's (its time is its reports', not its length's)
            if padHopFrom == nil { padHopPlanned = nil } else { padHopPlanned = (p.step, p.predicted, p.ended) }
        } else {
            padHopPlanned = nil
            notePace(units: counts, seconds: Date().timeIntervalSince1970 - began)  // 219
        }
        CommandChannel.padPos = (Int((x * Double(s.w)).rounded()), Int((y * Double(s.h)).rounded()))
        (pos, moves) = ((dx(x), dy(y)), moves + 1)
        return true
    }

    @Published private(set) var quality: Double?  // pointer error at the last check, fraction of the screen
    private(set) var aspect: Double? {  // frame width / height when calibrated
        didSet { Self.shareAspect(aspect) }
    }
    /// 223: PadPlan reckons a move in px of the screen's picture; down the screen that takes its width over its height.
    static func shareAspect(_ a: Double?) {
        if let a, a > 0.3, a < 3 { CommandChannel.padAspect = a }
    }
    /// An aimed tap missed by more than maxMiss or hit the border: the span no longer fits this phone (log25: saved
    /// 494 x 1110, real ~445 x 620). Every tap aims until the next calibration clears it.
    @Published private(set) var stale = false
    private var baseStale = false
    /// 289 (owner 01-02: 「為什麼老是校不準」; the iPad's log: three days, each calibration done ten seconds after Echo was
    /// opened, each good to 0.7 % — the app compares the screen's shape before there is a window to ask, gets an
    /// iPhone's, and the button asked for a calibration at every launch): the calibration itself was found wrong, by a tap
    /// that landed far off or a calibration whose clicks did. What the button asks; `stale` still rules unseen clicks.
    var worn: Bool { baseStale }
    var log: (String) -> Void = { print($0) }
    /// The device screen's width / height (iPhone or iPad), stored with a calibration.
    var screenAspect: () -> Double = { 9 / 19.5 } {
        didSet { checkAspectStaleness() }
    }

    private func checkAspectStaleness() {
        if let sa = aspect, abs(sa - screenAspect()) > 0.03 {
            stale = true
        } else {
            stale = baseStale
        }
    }
    /// Last-resort pointer finder on a frame (the vision model), when the pixel diff finds nothing.
    var locate: ((Data) async -> CGPoint?)?
    /// Finds the pointer for an aim instead of wiggling it on the mirrored screen (tests).
    var finder: ((Double, Double) async throws -> CGPoint?)?
    /// A look at the next frame for `resting` (tests); nil: the iPad's own (padNewerLook), and none on an iPhone.
    var newerLook: ((Double, Double) async -> (newer: Bool, at: CGPoint?))?

    init(device: HIDDevice, calibrationFile: URL, screen: ScreenSource? = nil) {
        self.device = device
        self.file = calibrationFile
        self.screen = screen
        if let data = try? Data(contentsOf: calibrationFile), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            span = Span(w: saved.w, h: saved.h)
            Self.shareSpan(span)  // didSet does not run in init
            (quality, aspect, stale) = (saved.quality, saved.aspect, saved.stale ?? false)
            Self.shareAspect(aspect)  // didSet does not run in init
            maps = saved.maps
            requiresFeedback = saved.requiresFeedback ?? false
            if let lift = saved.borderLift { borderLiftY = min(max(lift, -Self.borderLiftLimit), Self.borderLiftLimit) }
            // Older builds certified open-loop movement. Remeasure using endpoint
            // feedback before treating those parameters as validated.
            if saved.motionVersion != ProbeMotion.version { stale = true }
            baseStale = stale
            checkAspectStaleness()
            for axis in ["x", "y"] {
                seen[axis] = (saved.seen?[axis] ?? []).filter { $0.count == 2 }.map { ($0[0], $0[1]) }.suffix(12)
            }
        }
    }

    var calibrated: Bool { span != nil }
    /// Calibrated, not marked stale, and last measured within the calibration tolerance.
    var trusted: Bool { calibrated && !stale && (quality ?? 1) <= Self.calibrationTolerance }

    private func remember(_ axis: String, _ sample: (Double, Double)) {
        seen[axis] = Array((seen[axis, default: []] + [sample]).suffix(12))  // deque(maxlen=12)
    }

    /// Find the pointer on screen at two known distances from the corner and fit the mapping from both.
    /// Returns true when it calibrated itself; otherwise the user taps the pointer (finishCalibration).
    /// `progress` gets 0 (homing), then 1, 2 (each probe).
    func startCalibration(progress: ((Int) -> Void)? = nil) async throws -> Bool {
        CommandChannel.padCalibrating = true  // 184: corners and sides kept clear while calibrating only
        defer { CommandChannel.padCalibrating = false }
        pos = nil
        lastClick = nil
        progress?(0)
        try await device.send("home")
        var found: [(Int, Double, Double)] = []
        for (i, units) in Self.calibrationStops.enumerated() {
            progress?(i + 1)
            let step = units - (found.last?.0 ?? 0)
            try await device.send("move \(step) \(step)")
            guard let screen, screen.live, let p = try await findPointer() else { break }
            found.append((units, p.x, p.y))
        }
        if found.count < 2 {
            log("calibration: pointer not found on screen, waiting for a tap")
            if found.isEmpty {
                try await device.send("home")
                try await device.send("move \(Self.calibrationMove) \(Self.calibrationMove)")
            }
            return false
        }
        let (u1, x1, y1) = found[0], (u2, x2, y2) = found[1]
        let s = Span(w: Int((Double(u2 - u1) / (x2 - x1)).rounded(.toNearestOrEven)), h: Int((Double(u2 - u1) / (y2 - y1)).rounded(.toNearestOrEven)))
        span = s
        requiresFeedback = false
        (quality, aspect, stale) = (nil, screenAspect(), false); baseStale = false
        seen = ["x": [], "y": []]
        for (units, x, y) in found {  // where each stop landed, so moves are corrected for the offset too
            remember("x", (Double(units) / Double(s.w), x))
            remember("y", (Double(units) / Double(s.h), y))
        }
        save()
        log("calibration: span \(s.w) x \(s.h)")
        return true
    }

    /// Wiggle the pointer and find it anywhere on screen (the span may still be unknown).
    private func findPointer() async throws -> CGPoint? {
        guard let screen else { return nil }
        await screen.settled(quiet: 0.2, least: 0.3, most: 1.5)
        // 184 (C15a): an iPad's red arrow or 辅助触控's disk, in the frame itself
        if CommandChannel.onPad(), let frame = screen.frame, let seen = Vision.seenPointer(frame),
           0.03 < seen.x, seen.x < 0.97, 0.03 < seen.y, seen.y < 0.97 { return seen }
        let before = screen.frame, sent = now()
        try await device.send("move \(Self.nudge) 0")
        var after = await screen.fresh(since: sent, timeout: 1.0)
        if after != nil {
            await screen.settled(quiet: 0.15, least: 0.1, most: 0.6)
            after = screen.frame
        }
        try await device.send("move -\(Self.nudge) 0")
        guard let before, let after else { return nil }
        let pixel = CommandChannel.onPad() ? Self.arrowBefore(before, after, near: CGPoint(x: 0.5, y: 0.5), nudge: Self.nudge, window: 0.5)
            : Vision.pointer(before, after, near: CGPoint(x: 0.5, y: 0.5), shift: 0.025, reach: CGPoint(x: 0.5, y: 0.5))
        var found = pixel
        if found == nil { found = await locate?(after) }
        guard let p = found else { return nil }
        if pixel == nil { log(String(format: "calibration: vision model found the pointer at (%.3f, %.3f)", p.x, p.y)) }
        return 0.03 < p.x && p.x < 0.97 && 0.03 < p.y && p.y < 0.97 ? p : nil
    }

    /// x, y: where the pointer ended up after startCalibration() (one point, picked by the user).
    func finishCalibration(x: Double, y: Double) {
        maps = nil
        lastClick = nil
        requiresFeedback = false
        (quality, aspect, stale) = (nil, screenAspect(), false); baseStale = false
        span = Span(w: Int((Double(Self.calibrationMove) / x).rounded(.toNearestOrEven)), h: Int((Double(Self.calibrationMove) / y).rounded(.toNearestOrEven)))
        seen = ["x": [], "y": []]
        save()
    }

    /// Touch-probe result: per-axis lines landed = a * units + b fitted from taps the app caught itself.
    /// The span is 1/a; every probe becomes a landing sample, so `fix` also corrects the offset b.
    @discardableResult func applyProbe(x: ProbeFit.Line, y: ProbeFit.Line, samples: [(ux: Double, uy: Double, fx: Double, fy: Double)], feedback: Bool = false) -> Bool {
        lastClick = nil  // calibration moved the pointer behind the tracked position
        if !provisional { backup = snapshot() }
        provisional = true
        let mx = ProbeMap(samples.map { ($0.ux, $0.fx) }), my = ProbeMap(samples.map { ($0.uy, $0.fy) })
        guard let mx, let my, x.a.isFinite, y.a.isFinite, x.a > 0, y.a > 0 else { discardProbe(); return false }
        guard (1...100_000).contains(1 / x.a), (1...100_000).contains(1 / y.a) else { discardProbe(); return false }
        maps = ["x": mx, "y": my]
        requiresFeedback = feedback
        let s = Span(w: Int((1 / x.a).rounded()), h: Int((1 / y.a).rounded()))
        span = s
        (quality, aspect, stale) = (max(mx.scatter, my.scatter), screenAspect(), false); baseStale = false
        seen = ["x": [], "y": []]
        for p in samples {  // an axis stopped at the border is no landing (logs27: x 0.998 broke the x correction)
            if ProbeFit.usable(p.fx) { remember("x", (p.ux / Double(s.w), p.fx)) }
            if ProbeFit.usable(p.fy) { remember("y", (p.uy / Double(s.h), p.fy)) }
        }
        pos = nil
        log(String(format: "calibration: touch probe span %d x %d, offset %.3f / %.3f, residual %.2f%%",
                   s.w, s.h, x.b, y.b, max(mx.scatter, my.scatter) * 100))
        // 174: the locating moves went slow, the probes fast: where they measured the screen apart, the slow pace's
        // ratio was off by as much (pushes past an edge go slow, scaled by it).
        if CommandChannel.onPad(), let located = CommandChannel.padLocatedSpan {
            CommandChannel.padLocatedSpan = nil
            let old = CommandChannel.padSlowRatio
            if let r = CommandChannel.correctedSlowRatio(old, located: located, probed: (s.w, s.h)) {
                CommandChannel.padSlowRatio = r
                log(String(format: "calibration: slow pace ratio %.2f → %.2f (located %d x %d, probed %d x %d)",
                           old, CommandChannel.padSlowRatio, located.w, located.h, s.w, s.h))
            }
        }
        return true
    }

    /// A measured check (e.g. a probe tap) as the current accuracy.
    @discardableResult func setQuality(_ q: Double) -> Bool {
        // A feedback calibration certifies corrected physical endpoints. The raw
        // map remains an uncertain initial estimate; retain its scatter separately.
        let measured = requiresFeedback ? q : max(q, maps?.values.map(\.scatter).max() ?? 0)
        guard q.isFinite, measured <= Self.calibrationTolerance else { discardProbe(); return false }
        quality = measured
        if provisional {  // 222: a calibration just measured the pointer as it is: the gain learned before it starts over
            CommandChannel.padGainKept = nil
            UserDefaults.standard.removeObject(forKey: Self.padGainKey)
            (padGainSaid, padGainFarSaid, padGainTaken) = (([], [], 0, 0), ([], []), (false, false))
        }
        provisional = false
        backup = nil
        stale = false; baseStale = false
        save()
        return true
    }

    var probeScatter: Double { maps?.values.map(\.scatter).max() ?? 1 }

    /// Failed/missing checks restore the previous parameters and mark them due for remeasurement.
    /// 289: not `worn`, one broken off or whose clicks never came says nothing of the calibration kept: as it was before.
    func discardProbe(worn: Bool = true) {
        lastClick = nil
        let was = provisional ? backup?.stale ?? false : baseStale
        if provisional {
            span = backup.map { Span(w: $0.w, h: $0.h) }
            maps = backup?.maps
            requiresFeedback = backup?.requiresFeedback ?? false
            quality = backup?.quality
            aspect = backup?.aspect
            seen = (backup?.seen ?? [:]).mapValues { $0.map { ($0[0], $0[1]) } }
        }
        (provisional, backup, pos, stale) = (false, nil, nil, true); baseStale = worn || was
        save()
    }

    private func snapshot() -> Saved? {
        guard let span else { return nil }
        return Saved(w: span.w, h: span.h, seen: seen.mapValues { $0.map { [$0.0, $0.1] } }, quality: quality,
                     aspect: aspect, stale: baseStale ? true : nil, maps: maps, motionVersion: ProbeMotion.version,
                     requiresFeedback: requiresFeedback ? true : nil, borderLift: borderLiftY)
    }

    /// Calibration plus the observed landings, so the correction survives a restart.
    private func save() {
        guard !provisional, let saved = snapshot() else { return }
        try? JSONEncoder().encode(saved).write(to: file)
    }

    /// One gesture at a time. Over USB 11-09 the end of a run was going Home when the next command came: one gesture
    /// emptied `pos` while the other waited for the corner, and the next line crashed the app.
    private var gestureBusy = false
    private var gestureWaiters: [CheckedContinuation<Void, Never>] = []
    @TaskLocal private static var insideGesture = false

    @discardableResult
    private func oneAtATime<T>(_ body: () async throws -> T) async throws -> T {
        if Self.insideGesture { return try await body() }
        if gestureBusy { await withCheckedContinuation { gestureWaiters.append($0) } }
        gestureBusy = true
        defer { if gestureWaiters.isEmpty { gestureBusy = false } else { gestureWaiters.removeFirst().resume() } }
        return try await Self.$insideGesture.withValue(true) { try await body() }
    }

    func point(_ x: Double, _ y: Double, aim: Bool = false, rehome: Bool = true, edgeStart: Bool = false) async throws {
        guard calibrated else { throw DeviceError(message: "pointer not calibrated") }
        let border = !edgeStart && viaBorders(x, y)
        viaBorder = border && !belowReach(y)  // the lift learned is the right border's
        if border { try await fromBorder(x, y) }
        else {
            let padMoved = try await padMove(x, y)  // 187: an iPad's move from where the pointer was seen
            if !padMoved { try await moveTo(dx(x), dy(y), rehome: rehome) }
        }
        // Ordinary taps click at the calibrated map without looking for the pointer. On the dark WeChat screens the
        // pixel search found it 6 times in 31 (logs 11-06): every tap wiggled it ~5 times over 4–6 s, often walked it
        // after a misread and lost it, then clicked at this estimate anyway, and all of those taps landed. A tap that
        // changes nothing is aimed next time (missed); precise taps and system edge gestures still look first.
        if aim || (requiresFeedback && edgeStart) { try await self.aim(x, y, edgeStart: edgeStart, required: aim) }
    }

    /// Closed loop: find the real pointer on screen, fix a miss, look again, and learn the error for later moves.
    /// Each correction measures the real scale (mouse units per screen) from how far it moved the pointer, so a stale
    /// span is fixed within a tap instead of overshooting once and clicking there. A pointer stopped by the border
    /// says nothing about the scale: home, move half way, and measure from the corner.
    /// required: a precision tap (send button) corrects a seen pointer and never clicks while it is seen off target.
    /// Unseen, it clicks at the map's estimate only while the calibration is trusted (not stale, measured within
    /// tolerance): on dark screens the pixel diff rarely sees the pointer, and Claude's 发送 was withheld 17 times in
    /// a row until the run failed (logs 11-06, build87), while every unseen tap at the estimate landed. Otherwise
    /// feedback only improves the map's estimate: icons, wallpaper and photos hide the translucent pointer from the
    /// pixel diff (logs43: every home-screen tap was withheld, so every run failed).
    private func aim(_ x: Double, _ y: Double, edgeStart: Bool = false, required: Bool = false) async throws {
        guard let span else { throw DeviceError(message: "pointer not calibrated") }
        let unseenClicks = !required || trusted
        aimSaw = false
        seenOff = nil
        let hop = hopFromSeen
        hopFromSeen = nil
        guard var found = try await find(x, y) else {
            guard unseenClicks else {
                log(String(format: "aim (%.3f, %.3f): pointer not found", x, y))
                throw DeviceError(message: "Pointer position could not be verified; no click was sent. Keep the current draft and inspect again.")
            }
            log(String(format: "aim (%.3f, %.3f): pointer not found; clicking at the calibrated estimate", x, y))
            return
        }
        // Only a system gesture may start from the visible cursor's border inset.
        // The other axis, ordinary taps and all calibration points stay exact.
        func error(_ found: Double, _ target: Double) -> Double {
            if edgeStart && ((0...0.01).contains(target) && (0...Self.gestureEdgeInset).contains(found)
                || (0.99...1).contains(target) && (1 - Self.gestureEdgeInset...1).contains(found)) { return 0 }
            return target - found
        }
        // A system swipe can start anywhere near its spot along the border: 1% along the home bar is no miss
        // (logs46: the pointer at 0.210 for 0.200 withheld the app switch and the paste hop lost its way).
        // A swipe that does not start on the border is no click: 0.9 % off (0.859 for 0.850, turning a Home Screen page)
        // failed the whole open, and three of those stopped a run over USB 11-09.
        let swipeStart = edgeStart && !(x <= 0.01 || x >= 0.99 || y <= 0.01 || y >= 0.99)
        // 188 (B44, user 11-27 on 187's back arrow: "其實第一下已經到地方了，但是我不知道為什么還微調一下"): the first stop
        // was on the arrow (0.014 for 0.029, 0.035 for 0.029) and was corrected anyway, as aim knew only 0.008. A caller
        // that knows its button's size (aimHalf) has a first stop anywhere on it clicked as it is.
        let loose = aimHalf
        aimHalf = nil
        let tolerance = (x: swipeStart || (edgeStart && (y <= 0.01 || y >= 0.99)) ? Self.edgeAlongTolerance : max(Self.aimTolerance, loose?.x ?? 0),
                         y: swipeStart || (edgeStart && (x <= 0.01 || x >= 0.99)) ? Self.edgeAlongTolerance : max(Self.aimTolerance, loose?.y ?? 0))
        func onTarget(_ p: CGPoint) -> Bool {
            abs(error(Double(p.x), x)) <= tolerance.x && abs(error(Double(p.y), y)) <= tolerance.y
        }
        /// Lost while correcting: the corrections moved it somewhere unseen, so start over from the corner.
        /// 183 (Echo 182 overnight, 11-26: "lost during correction", then the iPad home saw the arrow 0.005 from the
        /// target, yet the back arrow was not clicked, 11–25 s each time): on the iPad, one more look after starting
        /// over; seen on the target, it counts as seen.
        func lost() async throws {
            pos = nil
            guard !unseenClicks else {
                log(String(format: "aim (%.3f, %.3f): pointer lost during correction; clicking at the calibrated estimate", x, y))
                if viaBorders(x, y) { try await fromBorder(x, y) } else { try await moveTo(dx(x), dy(y)) }
                if CommandChannel.onPad(), let p = try await find(x, y), onTarget(p) {
                    log(String(format: "aim (%.3f, %.3f): seen on the target after finding it again (%.3f, %.3f)", x, y, p.x, p.y))
                    aimSaw = true
                }
                return
            }
            throw DeviceError(message: "Pointer was lost during correction; no click was sent.")
        }
        /// 273: off the target, it is looked at until it rests before it is moved (`resting`); on it, as it is.
        func atRest(_ p: CGPoint) async -> CGPoint? {
            if onTarget(p) { return p }
            return await resting(p, x, y)
        }
        guard let rest = await atRest(found) else {
            log(String(format: "aim (%.3f, %.3f): read at (%.3f, %.3f), not seen at rest", x, y, found.x, found.y))
            guard unseenClicks else {
                throw DeviceError(message: "Pointer position could not be verified; no click was sent. Keep the current draft and inspect again.")
            }
            return
        }
        found = rest
        // 185 (B16, Echo 184, 11-26: aiming at WeCom's 取消 (0.96, 0.05) the pointer was seen at 0.929 while the edge
        // gate's tracked place was ~0.99; every move right was cut to nothing): where it is seen is the tracked place.
        Self.syncPad(found)
        let miss = max(abs(error(Double(found.x), x)), abs(error(Double(found.y), y)))
        if !edgeStart && maps == nil && miss <= Self.maxMiss && !pinned(found, x, y) {  // a probe map already contains its measured offsets
            remember("x", (fix(x, "x"), Double(found.x)))
            remember("y", (fix(y, "y"), Double(found.y)))
            save()
        }
        if !requiresFeedback && (miss > Self.maxMiss || pinned(found, x, y)) { markStale(miss, found, x, y) }
        var gain = (w: Double(span.w), h: Double(span.h))
        for _ in 0..<Self.aimPasses {
            let fx = Double(found.x), fy = Double(found.y)
            if onTarget(found) { break }
            if pinned(found, x, y) {
                if maps != nil { try await ProbeMotion.home(device) } else { try await device.send("home") }
                if CommandChannel.onPad() {  // 174: home is the middle, seen: go to the target from there and look
                    let h = homeUnits()
                    try await ProbeMotion.move(device, dx(x) - h.0, dy(y) - h.1)
                    pos = (dx(x), dy(y))
                    guard let read = try await find(x, y), let p = await atRest(read) else { return try await lost() }
                    found = p
                    continue
                }
                let ux = Int((x * gain.w / 2).rounded(.toNearestOrEven)), uy = Int((y * gain.h / 2).rounded(.toNearestOrEven))
                if maps != nil { try await ProbeMotion.move(device, ux, uy) } else { try await device.send("move \(ux) \(uy)") }
                pos = (ux, uy)
                guard let p = try await find(x, y) else { return try await lost() }
                if let g = measured(ux, 0, Double(p.x), x, gain.w) { gain.w = g }
                if let g = measured(uy, 0, Double(p.y), y, gain.h) { gain.h = g }
                found = p
                continue
            }
            // 189 (N12): the caller hops from a stop seen near the target; no correction toward the screen's corner here
            if let hop, abs(error(fx, x)) <= hop, abs(error(fy, y)) <= hop {
                log(String(format: "aim (%.3f, %.3f): seen at (%.3f, %.3f), near it; the caller hops from there", x, y, fx, fy))
                seenOff = found
                return
            }
            let mx = Int((error(fx, x) * gain.w).rounded(.toNearestOrEven)), my = Int((error(fy, y) * gain.h).rounded(.toNearestOrEven))
            // 188 (B44): 187 corrected here without a word, and its log read "straight to the arrow" though it had stopped
            log(String(format: "aim (%.3f, %.3f): seen at (%.3f, %.3f), off by more than (±%.3f, ±%.3f); correcting by %ld, %ld units",
                       x, y, fx, fy, tolerance.x, tolerance.y, mx, my))
            if maps != nil { try await ProbeMotion.move(device, mx, my) } else { try await device.send("move \(mx) \(my)") }
            if let p = pos { pos = (p.0 + mx, p.1 + my) }
            guard let read = try await find(x, y), let p = await atRest(read) else { return try await lost() }
            if abs(mx) >= 20, let g = measured(mx, fx, Double(p.x), x, gain.w) { gain.w = g }
            if abs(my) >= 20, let g = measured(my, fy, Double(p.y), y, gain.h) { gain.h = g }
            found = p
            Self.syncPad(p)  // 185 (B16)
        }
        if Self.forgetsAfterAim(stale: stale, pad: CommandChannel.onPad()) { pos = nil }  // the tracked units used the wrong span: home before the next gesture
        guard onTarget(found) else {
            if swipeStart {
                log(String(format: "aim (%.3f, %.3f): still at (%.3f, %.3f); the swipe starts from there", x, y, found.x, found.y))
                return
            }
            pos = nil
            log(String(format: "aim (%.3f, %.3f): still at (%.3f, %.3f); click withheld", x, y, found.x, found.y))
            throw DeviceError(message: "Pointer is still off target after correction; no click was sent. Keep the current draft and inspect another route.")
        }
        log(String(format: "aim (%.3f, %.3f): verified at (%.3f, %.3f)", x, y, found.x, found.y))
        aimSaw = true
    }

    /// 181: the last aim saw the pointer on its target (not clicked at an estimate). 小藍's back arrow by a window's top
    /// is clicked only by a short hop from a spot where the pointer was seen like this.
    private(set) var aimSaw = false
    /// 189 (N12, Echo 188, 11-27 11:36: aiming at WeChat's back arrow (0.029, 0.044) by the screen's top-left corner, the
    /// first stop was seen at (0.069, 0.122) and corrected toward the corner, where it was lost; the back took ~16 s, the
    /// short hop from a seen spot working every time): a caller that hops from where the pointer is seen sets this, the
    /// hop's longest leg (screen fractions; one aim only). A first stop seen off the target within it is left there,
    /// `seenOff`, for the caller's hop (one curve and one hop, no stop on the way).
    var hopFromSeen: Double?
    var seenOff: CGPoint?

    private func find(_ x: Double, _ y: Double) async throws -> CGPoint? {
        if let finder { return try await finder(x, y) }
        return try await measure(x, y, model: false)
    }

    /// 273 (owner 12-28, watching 小藍: 「又是點了好多次，點不到該點的位置」; Echo 268, that night's log): of 252 aims at WeChat's
    /// back arrow 223 were on it at the first look; the 29 others were all read somewhere between where the move began and
    /// the arrow, 0.22–0.45 s after it ended: the frame was of the pointer under way (they come ~0.25 s apart; what 215
    /// found for the hop). The rest of the way was then sent a second time, and 25 of the 29 went off the screen's edge:
    /// the pointer lost, looked for right and left, the click 12 s later. Seen off the target, it is looked at in newer
    /// frames until two in a row have it in one place (stillVerdict), and only what is missing from there is corrected.
    /// No move is added; one or two frames (0.25–0.5 s), and only when the first look is off. On an iPad only.
    private func resting(_ first: CGPoint, _ x: Double, _ y: Double) async -> CGPoint? {
        if newerLook == nil, !CommandChannel.onPad() { return first }
        var looks: [CGPoint?] = [first]
        while true {
            let next: (newer: Bool, at: CGPoint?)
            if let newerLook { next = await newerLook(x, y) } else { next = await padNewerLook(x, y) }
            if next.newer { looks.append(next.at) }
            switch Self.stillVerdict(looks, ended: !next.newer) {
            case .rest(let at):
                if abs(Double(at.x - first.x)) > Self.stillWithin || abs(Double(at.y - first.y)) > Self.stillWithin {
                    log(String(format: "aim (%.3f, %.3f): read at (%.3f, %.3f) on its way; at rest at (%.3f, %.3f)", x, y, first.x, first.y, at.x, at.y))
                }
                return at
            case .unseen: return nil
            case .more: continue
            }
        }
    }

    /// 275 (Echo 274 on the iPad, 12-28 11:18:52, the screen kept from outside against the log; and the two nights' logs):
    /// an iPad's pointer left alone is not drawn; it is drawn again as it moves, and the first picture with it comes up
    /// to 0.5 s later. The look 0.2 s after the move was at the picture from before it, with no pointer in it: taken for
    /// not seen, nudged right and left, compared with that same picture, and the round given up with the pointer in plain
    /// sight 0.05 from the arrow. Not seen in 13 of 551 aims at the arrow after 3–10 s of rest, 6 of 50 after 10–20 s, 6 of
    /// 13 after more. Not seen, the next pictures are looked at before anything is moved; no move is added.
    func lateLook(_ x: Double, _ y: Double) async -> CGPoint? {
        for _ in 0..<Self.lateLooks {
            let next: (newer: Bool, at: CGPoint?)
            if let newerLook { next = await newerLook(x, y) } else { next = await padNewerLook(x, y) }
            guard next.newer else { return nil }
            if let at = next.at { return at }
        }
        return nil
    }
    static let lateLooks = 2

    private func padNewerLook(_ x: Double, _ y: Double) async -> (newer: Bool, at: CGPoint?) {
        guard let screen, screen.live, await screen.fresh(since: now(), timeout: Self.stillWait) != nil else { return (false, nil) }
        let red = screen.frame.flatMap { Vision.seenPointer($0, near: CGPoint(x: x, y: y), window: 0.5) }
        return (true, red.flatMap { trustedRed($0) })  // 225: not the screen's own red
    }

    /// Stopped by the screen border: near the edge and past the target towards it by more than maxMiss (f, t: found,
    /// target on one axis). Closer than that it is an ordinary miss (logs28: the back arrow at 0.06, found at 0.034).
    private static func stopped(_ f: Double, _ t: Double) -> Bool {
        (f > 1 - edge && f > t + maxMiss) || (f < edge && f < t - maxMiss)
    }

    private func pinned(_ p: CGPoint, _ x: Double, _ y: Double) -> Bool {
        Self.stopped(Double(p.x), x) || Self.stopped(Double(p.y), y)
    }

    /// Mouse units per screen from one move (from -> to), when it went far enough, did not end on the border, and is
    /// within a sane range of the current estimate.
    private func measured(_ units: Int, _ from: Double, _ to: Double, _ target: Double, _ current: Double) -> Double? {
        let moved = to - from
        guard abs(moved) > 0.02, !Self.stopped(to, target) else { return nil }
        let g = Double(units) / moved
        return 0.4 * current < g && g < 2.5 * current ? g : nil
    }

    private func markStale(_ miss: Double, _ found: CGPoint, _ x: Double, _ y: Double) {
        let border = pinned(found, x, y) ? " against the border" : ""
        log(String(format: "aim (%.3f, %.3f): pointer at (%.3f, %.3f)", x, y, Double(found.x), Double(found.y))
            + border + ", calibration marked stale")
        if !baseStale { stale = true; baseStale = true; quality = miss; save() }
    }

    /// 267 (owner 12-28, watching 小藍: 「他這每次點擊為什么這個郵標要跳好幾次才點上」; Echo 264 and 265 on the iPad: after every
    /// back click, seen on the arrow, the next tap first looked for the pointer again — right, left, 1.7 s — and found it
    /// where it had been seen: 17 of 17 on 12-25; 21 looks for 52 clicks on 12-27). On an iPad every calibration counts as
    /// out of date: the app compares the screen's shape as it starts, before there is a window to ask (DeviceScreen), and
    /// gets an iPhone's. An iPad's moves go from where the pointer was seen (padPos), not by that span: its place is kept.
    static func forgetsAfterAim(stale: Bool, pad: Bool) -> Bool { stale && !pad }

    /// Wiggle the pointer and find it on screen, near the target first, then anywhere. model: ask the vision
    /// model when the pixels don't show it (~20 s, rarely right); a tap's aim never waits for that.
    private func measure(_ x: Double, _ y: Double, model: Bool = true) async throws -> CGPoint? {
        guard let screen, let span else { return nil }
        let nudge = x < 0.9 ? Self.nudge : -Self.nudge  // stay clear of the screen edge
        if CommandChannel.onPad() { return try await padMeasure(x, y, nudge: nudge, on: screen) }
        await screen.settled(quiet: 0.15, least: 0.1, most: 0.6)  // pointer at rest
        try await device.send("move \(nudge) 0")
        // A frame captured while the BLE command was in flight can still precede the actual move.
        var after = await screen.fresh(since: now(), timeout: 1.2)
        if after != nil {
            await screen.settled(quiet: 0.1, least: 0.05, most: 0.4)
            after = screen.frame
        }
        try await device.send("move \(-nudge) 0")
        let restored = await screen.fresh(since: now(), timeout: 1.2)
        let shift = Double(nudge) / Double(span.w)
        guard let restored, let after else { return nil }
        // The inverse move need not return to exactly the old point. Locate the pointer where it NOW is,
        // rather than clicking on the assumption that undoing relative mouse units restored it.
        if CommandChannel.onPad() {  // 174: the arrow, where it is in `restored`
            if let p = Self.arrowBefore(restored, after, near: CGPoint(x: x, y: y), nudge: nudge, window: 0.5) { return p }
        } else if let p = Vision.pointer(restored, after, near: CGPoint(x: x, y: y), shift: shift)
            ?? Vision.pointer(restored, after, near: CGPoint(x: 0.5, y: 0.5), shift: shift, reach: CGPoint(x: 0.5, y: 0.5)) {
            return p
        }
        return model ? await locate?(restored) : nil
    }

    /// 183 (Echo 182 overnight, 11-26: aim saw the pointer 23 times in 115 (15–30 % an hour, never better), while the
    /// iPad home's padSpot saw it 74 times in 74; WeChat's back worked 24 % of the time, each miss 1.5–25 s): the frame
    /// compared with the nudged one was the first new frame after the move back, taken before the pointer had come back,
    /// so it often matched the nudged one and nothing moved. As padSpot: the frame before the nudge (the pointer at
    /// rest) against the nudged one at rest; the move back is not waited for.
    /// 184 (Echo 183, 11-26: still 32 %, the nudge at the fast pace, 60 units sent as 126): the nudge at the slow pace,
    /// as the iPad home's (which saw it every time).
    private func padMeasure(_ x: Double, _ y: Double, nudge: Int, on screen: ScreenSource) async throws -> CGPoint? {
        await screen.settled(quiet: 0.2, least: 0.2, most: 1.0)
        // 184 (user 11-26: the pointer made big and red): seen in the frame at rest, no nudge at all.
        if let frame = screen.frame, let seen = Vision.seenPointer(frame, near: CGPoint(x: x, y: y), window: 0.5),
           let red = trustedRed(seen) { return red }  // 225: not the screen's own red
        if let red = await lateLook(x, y) { return red }  // 275
        // 227 (226 on the iPad 12-04 05:04Z, WeChat's 腾讯新闻 under its red header: the red pointer on red was not seen,
        // and the 60-unit slow nudge moved it nothing at the fastest speed — 「pointer not seen there」 at the back arrow,
        // and a short unseen tap opened a news story): the nudge the home's (Pointer.padSpotNudge, measured to move it),
        // away from the target's nearer side
        let n = x > 0.5 ? -Self.padSpotNudge : Self.padSpotNudge
        let before = screen.frame, sent = now()
        try await device.send("move \(n) 0")
        var after = await screen.fresh(since: sent, timeout: 1.0)
        if after != nil {
            await screen.settled(quiet: 0.15, least: 0.1, most: 0.6)
            after = screen.frame
        }
        try await device.send("move \(-n) 0")
        guard let before, let after else { return nil }
        return Self.arrowBefore(before, after, near: CGPoint(x: x, y: y), nudge: n, window: 0.5)
    }

    /// 184: a sideways nudge at the board's slow pace (a test's device: as a move).
    private func nudgeSlowly(_ units: Int) async throws {
        if let channel = device as? CommandChannel { try await channel.padSlowNudge(units) }
        else { try await device.send("move \(units) 0") }
    }

    /// Calibration check without tapping: move to a known point and measure the miss (fraction of the screen).
    /// nil when the pointer could not be found.
    func verify(x: Double = 0.5, y: Double = 0.62) async throws -> Double? {
        try await point(x, y)
        guard let found = try await measure(x, y) else { return nil }
        let error = max(abs(Double(found.x) - x), abs(Double(found.y) - y))
        quality = error
        save()
        return error
    }

    /// How far the learned correction has moved targets away from the plain calibration (fraction of the screen).
    var drift: Double {
        if maps != nil { return 0 }  // the nonlinear map is the calibration, not accumulated drift
        return [0.2, 0.8].flatMap { t in ["x", "y"].map { abs(fix(t, $0) - t) } }.max() ?? 0
    }

    /// Demo data: pretend a calibration with this quality.
    func mockCalibrated(quality: Double) {
        span = span ?? Span(w: 400, h: 860)
        self.quality = quality
    }

    /// The fraction to aim at so the pointer lands on t, from the line through the observed landings.
    func fix(_ t: Double, _ axis: String) -> Double {
        if let map = maps?[axis], let span {
            return Double(map.units(for: t)) / Double(axis == "x" ? span.w : span.h)
        }
        let pts = seen[axis] ?? []
        guard pts.count >= 2 else { return t }
        let n = Double(pts.count)
        let mc = pts.map(\.0).reduce(0, +) / n, mf = pts.map(\.1).reduce(0, +) / n
        let variance = pts.map { pow($0.0 - mc, 2) }.reduce(0, +)
        var a = variance > 1e-4 ? pts.map { ($0.0 - mc) * ($0.1 - mf) }.reduce(0, +) / variance : 1.0  // landed = a*aimed + b
        a = 0.85 < a && a < 1.15 ? a : 1.0
        let b = mf - a * mc
        return abs(b) < 0.1 ? (t - b) / a : t
    }

    private func moveTo(_ tx: Int, _ ty: Int, rehome: Bool = true, positioning: Bool = true) async throws {
        padHopFrom = nil  // 187: only a padMove's arrival teaches the iPad's gain
        if link != device.links {  // new link: a dropped gesture may have left the button down
            try await device.send("release")
            (pos, link) = (nil, device.links)
        }
        // 180 (user 11-25: "从这边到那边要立马过来，而不是中间还要差一个路"): on an iPad, where the arrow is seen and
        // every sighting sets `pos`, a move goes straight from where the pointer is; it looks for it only when lost.
        if pos == nil || (!CommandChannel.onPad() && rehome && (maps != nil || moves >= Self.rehomeEvery)) {
            let homing = now()
            if maps != nil { try await ProbeMotion.home(device) } else { try await device.send("home") }
            (pos, moves, hops) = (homeUnits(), 0, 0)
            await noteCorner(since: homing)
        }
        guard let (x, y) = pos else { throw DeviceError(message: "pointer position lost; no move was sent") }
        pos = nil  // unknown until the move succeeds
        if maps != nil && positioning { try await ProbeMotion.move(device, tx - x, ty - y) }
        else { try await device.send("move \(tx - x) \(ty - y)") }
        (pos, moves) = ((tx, ty), moves + 1)
    }

    /// Right of the farthest calibrated landing the map only extrapolates: logs(12), 267 units meant for 0.899 (the
    /// alarm's ✓) landed at 0.975, the pointer on the dark sheet was not found, and 14 taps there did nothing.
    func beyondReach(_ x: Double) -> Bool {
        guard let mx = maps?["x"] else { return false }
        return x > min(mx.reach + 0.01, Self.farRight)
    }

    /// The map's far end is not good enough even when it reaches there. Over USB 11-09 and 11-10, from the corner to targets
    /// right of 0.7: a median 0.07 short (Meituan's 搜索 at 0.89, clicked at its edge and then on the box's clear button, so the
    /// search never ran), against 0.006 to 0.039 from the right border. The border is an exact reference.
    /// Build 116 over the cloud, 11-10: WeChat's icon at x 0.848, just inside the old 0.85, was missed twice on every open.
    static let farRight = 0.75

    /// The bottom rows (tab bars, Safari's address bar, toolbars) come back from the bottom border the same way. Build 116
    /// over the cloud, 11-10: moves from the corner landed on the bottom border (0.994 for 0.937), the bar's button lit up in
    /// place of the pointer, and Clock's 鬧鐘 tab, Safari's address bar and Notes' toolbar were clicked under, time after time
    /// (three tasks timed out). Over USB the same day, pushed against the bottom and brought back 20, 40 and 60 units, the
    /// pointer stood at 0.97, 0.94 and 0.91: on the tab.
    static let farBottom = 0.9

    func belowReach(_ y: Double) -> Bool { maps?["y"] != nil && y > Self.farBottom }
    /// 174: never on an iPad (its home is the middle, seen; pushes past the bottom bring in the Dock).
    func viaBorders(_ x: Double, _ y: Double) -> Bool { !CommandChannel.onPad() && (beyondReach(x) || belowReach(y)) }

    /// The right border is an exact reference: home, push the pointer against it at the target's row, then come back
    /// the short distance, which the map measured (the same move from the left border lands that far in).
    private func fromBorder(_ x: Double, _ y: Double) async throws {
        guard let mx = maps?["x"], let my = maps?["y"] else { return try await moveTo(dx(x), dy(y)) }
        if link != device.links {  // new link: a dropped gesture may have left the button down
            try await device.send("release")
            (pos, link) = (nil, device.links)
        }
        let homing = now()
        try await ProbeMotion.home(device)
        pos = nil
        await noteCorner(since: homing)
        let right = beyondReach(x), bottom = belowReach(y)
        let back = right ? mx.units(for: 1 - x) : 0
        // 168: on an iPad a push far past the bottom goes to the Home Screen (and past the right edge opens Slide Over):
        // from the corner it goes only padMargin past the border (tested harmless), not 1.5 screens.
        let pad = CommandChannel.onPad()
        if right {
            // y last: after the 400+ unit push it landed 0.027 low (live test 11-08, the alarm's ✓), against 0.012 after an
            // ordinary move; after the short way back it follows a move like the calibrated ones.
            let push = pad ? mx.units(for: 1) + CommandChannel.padMargin : max(mx.units(for: 1) * 3 / 2, 400)
            try await ProbeMotion.move(device, push, 0)
            try await Task.sleep(nanoseconds: 150_000_000)
            try await ProbeMotion.move(device, -back, 0)
            try await Task.sleep(nanoseconds: 150_000_000)
        } else {
            try await ProbeMotion.move(device, dx(x), 0)
        }
        if bottom {
            let up = my.units(for: 1 - y)
            let push = pad ? my.units(for: 1) + CommandChannel.padMargin : max(my.units(for: 1) * 3 / 2, 600)
            try await ProbeMotion.move(device, 0, push)
            try await Task.sleep(nanoseconds: 150_000_000)
            try await ProbeMotion.move(device, 0, -up)
            log(String(format: "point (%.3f, %.3f): a bottom row; from the bottom border, %ld units up", x, y, up))
        } else {
            try await ProbeMotion.move(device, 0, dy(y - borderLiftY))
        }
        (pos, moves, hops) = ((dx(x), dy(y)), 1, 0)  // where it lands, the lift taken off
        if right { log(String(format: "point (%.3f, %.3f): past the calibrated %.3f; from the right border, %ld units back", x, y, mx.reach, back)) }
    }

    /// Let go of the button and re-home the pointer, whatever state a gesture left.
    func reset() async throws {
        pos = nil
        lastClick = nil
        drawChain = false
        unitsSinceDrawHome = 0
        try await device.send("release")
        if maps != nil { try await ProbeMotion.home(device) } else { try await device.send("home") }
        (pos, moves) = (homeUnits(), 0)
    }

    /// 169 (iPad calibration): the pointer rests where a probe's click was caught, `ux, uy` units from the corner; the
    /// next taps hop on from there instead of going back to the corner.
    func restAt(ux: Int, uy: Int, x: Double, y: Double) {
        Self.syncPad(CGPoint(x: x, y: y))  // 176
        pos = (ux, uy)
        lastClick = LastClick(x: x, y: y, ux: ux, uy: uy, link: device.links, time: Date().timeIntervalSince1970)
        hops = 0
    }

    /// Calibration check: the pointer still rests where its real click landed; move it by the measured miss
    /// (screen fractions) and click there, without re-homing.
    func clickBy(_ ex: Double, _ ey: Double) async throws {
        try await moveBy(ex, ey)
        try await device.send("click")
        try await Task.sleep(nanoseconds: UInt64(Self.tapGap * 1e9))
    }

    /// 214 (Echo 213, 12-01 00:30–02:10: thirty short hops to the back arrow clicked unseen, two missed — WeChat's top
    /// clicked, its chat scrolled to the top; twenty-seven clicks seen on the arrow, none missed; user 12-01 「改」):
    /// clickBy's move alone, the same move; the click is left to a look at where it rests (seenAtRest).
    func moveBy(_ ex: Double, _ ey: Double) async throws {
        guard let span else { throw DeviceError(message: "pointer not calibrated") }
        let mx = Int((ex * Double(span.w)).rounded(.toNearestOrEven)), my = Int((ey * Double(span.h)).rounded(.toNearestOrEven))
        if maps != nil { try await ProbeMotion.move(device, mx, my) } else { try await device.send("move \(mx) \(my)") }
        if let p = pos { pos = (p.0 + mx, p.1 + my) }
    }

    /// 274: where the pointer was last seen (screen fractions; an iPad's), and what a short hop from there, seen at rest at
    /// `at`, teaches the pace table. Stopped by the screen's edge it went at least that far: only "too far" counts then.
    var padPlace: CGPoint? {
        let s = CommandChannel.padSpan
        guard CommandChannel.onPad(), let p = CommandChannel.padPos, s.w > 0, s.h > 0 else { return nil }
        return CGPoint(x: Double(p.x) / Double(s.w), y: Double(p.y) / Double(s.h))
    }
    func hopTaught(from start: CGPoint, to at: CGPoint) {
        guard CommandChannel.onPad(), let p = CommandChannel.padPlanned, p.sends == CommandChannel.padSends else { return }
        let went = (x: Double(at.x - start.x) * PadPlan.width, y: Double(at.y - start.y) * PadPlan.width / CommandChannel.padAspect)
        guard Self.hopCounts(predicted: p.predicted, went: went, at: at) else { return }
        if let said = PadPlan.learnHop(step: p.step, predicted: p.predicted, observed: went) { log("ipad plan: " + said) }
    }
    /// 290: a planned move that ended by the screen's edge: what it teaches of the pointer's speed, and what the corrections
    /// after it are multiplied by; nil when it says nothing.
    private func edgeTaught(_ step: Int, _ predicted: (x: Double, y: Double), from start: CGPoint, to at: CGPoint) -> Double? {
        let went = (x: Double(at.x - start.x) * PadPlan.width, y: Double(at.y - start.y) * PadPlan.width / CommandChannel.padAspect)
        guard let word = PadPlan.edgeWord(predicted: predicted, observed: went,
                                          stopped: (at.x <= 0.03 || at.x >= 0.97, at.y <= 0.04 || at.y >= 0.96)) else { return nil }
        if let said = PadPlan.learnAtEdge(step: step, word: word) {
            log("ipad plan: " + said)
            return 1
        }
        let scale = PadPlan.correctionScale(word.ratio)
        if scale != 1 {
            log(String(format: "ipad plan: stopped by the edge, this move went %@%.2f of what was reckoned; its corrections ×%.2f", word.least ? "at least " : "", word.ratio, scale))
        }
        return scale
    }
    static func hopCounts(predicted p: (x: Double, y: Double), went o: (x: Double, y: Double), at: CGPoint) -> Bool {
        guard at.x < 0.01 || at.x > 0.99 || at.y < 0.01 || at.y > 0.99 else { return true }
        return o.x * p.x + o.y * p.y > p.x * p.x + p.y * p.y
    }

    /// 214: the red pointer looked for where it rests near (x, y), in the frame at rest only — no nudge, nothing moved
    /// for the look (~0.2 s for the frame to settle); nil when it is not seen.
    func seenAtRest(_ x: Double, _ y: Double) async -> CGPoint? {
        guard let screen, screen.live else { return nil }
        await screen.settled(quiet: 0.15, least: 0.2, most: 0.8)
        guard let frame = screen.frame else { return nil }
        return Vision.seenPointer(frame, near: CGPoint(x: x, y: y), window: 0.08)
    }

    /// 215 (Echo 214, 12-02 10:42:55, WeCom's back, the screen's frames kept from outside against the log: the first
    /// stop was read at (0.452, 0.031) with the pointer under way — the next frame, 0.2 s on, had it at rest at
    /// (0.527, 0.045), on the arrow — and the hop from the place read took it 0.065 past; by WeChat's arrow, at the
    /// screen's left, such hops ended at its edge or off it: 6 of 16 not clicked that morning, four backs 10–35 s late.
    /// The frames come ~0.25 s apart and settled's coarse look does not see a pointer move, so its quiet says nothing
    /// of the pointer): the pointer at one place in two frames in a row is at rest — that place; nil when it is not
    /// seen at rest. No nudge, nothing moved for the look; a frame more (~0.25 s) than seenAtRest. Where it rests is
    /// the tracked place (185).
    func seenStill(_ x: Double, _ y: Double, window: Double = 0.08) async -> CGPoint? {
        guard let screen, screen.live else { return nil }
        let near = CGPoint(x: x, y: y)
        await screen.settled(quiet: 0.15, least: 0.2, most: 0.8)
        var looks = [screen.frame.flatMap { Vision.seenPointer($0, near: near, window: window) }]
        while true {
            // no newer frame in time: nothing on the screen moves, the last look stands
            let newer = await screen.fresh(since: now(), timeout: Self.stillWait) != nil
            if newer { looks.append(screen.frame.flatMap { Vision.seenPointer($0, near: near, window: window) }) }
            switch Self.stillVerdict(looks, ended: !newer) {
            case .rest(let at):
                Self.syncPad(at)
                return at
            case .unseen: return nil
            case .more: continue
            }
        }
    }

    enum StillVerdict: Equatable { case rest(CGPoint), unseen, more }
    static let stillLooks = 4
    static let stillWait = 0.5
    /// The red ring's tip wanders ~0.004 from one frame to the next where it rests; under way it goes far more.
    static let stillWithin = 0.006

    /// 215: what the looks so far say (each from a newer frame than the one before; ended: no newer frame came in
    /// time). The last two at one place: at rest there. The last two both without it: not seen. No newer frame: the
    /// last look stands. Under way through stillLooks frames more: no place to take.
    static func stillVerdict(_ looks: [CGPoint?], ended: Bool) -> StillVerdict {
        let n = looks.count
        if n >= 2 {
            if let a = looks[n - 2], let b = looks[n - 1] {
                if abs(Double(a.x - b.x)) <= stillWithin && abs(Double(a.y - b.y)) <= stillWithin { return .rest(b) }
            } else if looks[n - 2] == nil && looks[n - 1] == nil {
                return .unseen
            }
        }
        if ended {
            if let last = looks.last, let at = last { return .rest(at) }
            return .unseen
        }
        return n > stillLooks ? .unseen : .more
    }

    /// 184: where the pointer is now, looked for around (x, y) (on an iPad by a slow nudge); nil when it is not seen.
    func lookFor(_ x: Double, _ y: Double) async throws -> CGPoint? { try await find(x, y) }

    /// 183: a click where the pointer rests, just seen on its target by an aim (小藍's clicks by a window's top).
    func clickInPlace() async throws {
        try await device.send("click")
        try await Task.sleep(nanoseconds: UInt64(Self.tapGap * 1e9))
    }

    /// A tap starts from the corner, except a tap again on the spot just clicked: the pointer still rests where that
    /// click landed, so it clicks again without moving (logs(9) 11-08: five globe-key taps each went back to the
    /// corner first, ~3 s apiece). aim: find the pointer and correct it first, and never click unseen; an aimed tap
    /// always moves, since it follows a tap that changed nothing.
    func tap(_ x: Double, _ y: Double, aim: Bool = false) async throws { try await oneAtATime { try await tapNow(x, y, aim: aim) } }
    /// 267: one click on the iPhone with nothing to look at (no sharing yet): from the corner, across, then down, in the
    /// board's units. The same three commands end on the same spot each time (ShareAgain).
    func clickUnseen(_ x: Int, _ y: Int) async throws {
        try await oneAtATime {
            guard !CommandChannel.onPad() else { throw DeviceError(message: "the iPhone's way only") }
            pos = nil
            try await device.send("home")
            try await device.send("move \(x) 0")
            try await device.send("move 0 \(y)")
            try await Task.sleep(nanoseconds: 400_000_000)
            try await device.send("click")
        }
    }

    /// 221 (12-03 18:16 on 220: the sharing gone, the click on the system's 「共享整个屏幕」 refused — 「iPad 上 Echo 收不到画面」
    /// — for a tap with the pointer's place unknown goes home first, which wants the screen; 218's sharing that starts
    /// again by itself could never have clicked): with no picture, a click only where the pointer is reckoned — one move
    /// from where it was last seen (`padHop`), then the click; its place not known, nothing (the user's one leave to
    /// click unseen is the sharing's own re-start: AppModel.paneReshare). Never homes, never pushes an edge.
    func reckonedTap(_ x: Double, _ y: Double) async throws {
        try await oneAtATime {
            guard let units = padHop(to: x, y) else {
                throw DeviceError(message: "不知道游标在哪里，没有画面时不点")
            }
            let s = CommandChannel.padSpan
            try await device.send("move \(units.0) \(units.1)")
            CommandChannel.padPos = (Int((x * Double(s.w)).rounded()), Int((y * Double(s.h)).rounded()))
            pos = (dx(x), dy(y))
            try await device.send("click")
            try await Task.sleep(nanoseconds: UInt64(Self.tapGap * 1e9))
            log(String(format: "reckoned tap (%.3f, %.3f): %ld, %ld units from where the pointer was last seen, clicked with no picture", x, y, units.0, units.1))
        }
    }
    /// 265: how far down (units) a pointer of which Echo's window tells nothing is drawn once before it is given up — as
    /// the home draws its unseen arrow out of the status bar (251: 22% of the screen's height). Only when its place is
    /// not known (a relaunch, a new link) or is reckoned within the top 0.06 of the screen; nil otherwise — a pointer
    /// reckoned elsewhere stays put, for the click by reckoning that follows goes from there.
    static func hoverDrawDown(place: (x: Int, y: Int)?, span: (w: Int, h: Int)) -> Int? {
        guard span.h > 0 else { return nil }
        if let p = place, Double(p.y) >= 0.06 * Double(span.h) { return nil }
        return span.h * 22 / 100
    }

    /// 225: the pointer brought onto (x, y) by what Echo's own window says of it (PointerHover), with no picture: the move
    /// from where it was last seen or reckoned, then up to four corrections by its hover, till within `within`. True: it
    /// rests there (its place kept as seen); false: not over Echo's window, or not brought within — nothing clicked here.
    func hoverAlign(_ x: Double, _ y: Double, within: Double = 0.006) async -> Bool {
        guard CommandChannel.onPad(), PointerHover.install() else { return false }
        log("hover align: " + PointerHover.describe())  // 227
        do {
            return try await oneAtATime {
                let s = CommandChannel.padSpan
                guard s.w > 0, s.h > 0 else { return false }
                var moved = Date().timeIntervalSince1970
                // 227 (226 on the iPad 12-04 04:50Z and after: the pointer reckoned on the target already, 「move 0 0」
                // was sent, nothing moved and the window told nothing — measured 05:02Z, a real move and it told at
                // once): the move there only when it is one (0.02 of the screen or more); else, or the place not known,
                // a nudge the pointer goes with (Pointer.padSpotNudge), away from the target's nearer side
                let nudge = x > 0.5 ? -Self.padSpotNudge : Self.padSpotNudge
                if let units = padHop(to: x, y), Self.hoverMoveIsOne(units, span: s) {
                    try await device.send("move \(units.0) \(units.1)")
                } else {
                    try await device.send("move \(nudge) 0")
                }
                var nudgedAgain = false
                var drawnDown: Int?  // 265
                var corrected = 0
                for _ in 0..<8 {
                    try await Task.sleep(nanoseconds: 450_000_000)
                    guard let h = PointerHover.since(moved) else {
                        // 227 (226, 04:49:24Z: brought to the front by its banner, the window told nothing 0.5 s on): once
                        // more, a nudge and a longer wait
                        if !nudgedAgain {
                            nudgedAgain = true
                            log(String(format: "hover align (%.3f, %.3f): Echo's window told nothing yet; a nudge, and looked again", x, y))
                            try await Task.sleep(nanoseconds: 400_000_000)
                            moved = Date().timeIntervalSince1970
                            try await device.send("move \(nudge) 0")
                            continue
                        }
                        // 265 (264 on the iPad, 12-19 04:37Z–04:41Z, Echo in front and full screen: the pointer lay along
                        // the screen's top, 0.006 down, where the watch's last back arrow and a night of idle nudges
                        // had left it — the system's band, of which a window is told nothing; two nudges sideways told
                        // nothing, twice; moved down out of the band by hand, the window told it at once, 0.033 down,
                        // and one correction brought it on): its place not known, or known to be in that band, it is
                        // drawn down once as the home's own unseen arrow is (251: 22% of the screen), and looked at again
                        if drawnDown == nil, let down = Self.hoverDrawDown(place: CommandChannel.padPos, span: s) {
                            drawnDown = down
                            log(String(format: "hover align (%.3f, %.3f): Echo's window told nothing; drawn down out of the top's band, and looked again", x, y))
                            try await Task.sleep(nanoseconds: 300_000_000)
                            moved = Date().timeIntervalSince1970
                            try await device.send("move 0 \(down)")
                            continue
                        }
                        if let down = drawnDown { _ = try? await device.send("move 0 \(-down)") }  // it ends where it began
                        log(String(format: "hover align (%.3f, %.3f): Echo's window told nothing of the pointer (not over it?); ", x, y)
                            + PointerHover.describe())  // 227
                        return false
                    }
                    let ex = x - Double(h.x), ey = y - Double(h.y)
                    Self.syncPad(h)
                    pos = (dx(Double(h.x)), dy(Double(h.y)))
                    if abs(ex) <= within, abs(ey) <= within {
                        log(String(format: "hover align (%.3f, %.3f): the pointer at (%.3f, %.3f) by Echo's window after %ld correction(s)", x, y, Double(h.x), Double(h.y), corrected))
                        return true
                    }
                    guard corrected < 5 else { break }
                    corrected += 1
                    let ux = abs(ex) > within ? Self.fineUnits(ex, perUnit: 1 / Double(s.w)) : 0
                    let uy = abs(ey) > within ? Self.fineUnits(ey, perUnit: 1 / Double(s.h)) : 0
                    log(String(format: "hover align (%.3f, %.3f): the pointer at (%.3f, %.3f) by Echo's window; correcting by %ld, %ld units", x, y, Double(h.x), Double(h.y), ux, uy))
                    moved = Date().timeIntervalSince1970
                    try await device.send("move \(ux) \(uy)")
                }
                log(String(format: "hover align (%.3f, %.3f): not brought within %.3f", x, y, within))
                return false
            }
        } catch {
            log("hover align: \(error.localizedDescription)")
            return false
        }
    }
    private func tapNow(_ x: Double, _ y: Double, aim: Bool) async throws {
        let (x, y) = Self.padAim(x, y)  // 209: on the iPad, where to aim so the click lands on (x, y)
        let seenOnly = self.seenOnly && CommandChannel.onPad()  // 218
        // 227 (226, 12-04 05:05Z: a test channel tap not seen after a short move clicked anyway — 218's withhold is for
        // long unseen moves only — and opened a news story in 腾讯新闻): strict, no unseen click at any distance
        // 230 (Echo 229 on the iPad, 12-05 08:57Z, the hell round: the pointer seen at (0.225, 0.231), then a hop of some
        // 5,300 units down to WeChat's field, not seen there — clicked anyway: the units were counted as the tap began, 0
        // just after a sighting. The click fell on Echo's own page under the windows, Echo came over WeChat and two orders
        // failed): the units since the pointer was last seen are read at the check, this move's own included
        let strict = self.seenStrict
        func unseenUnits() -> Int { strict ? Int.max : CommandChannel.padUnseenUnits }
        defer { targetHalf = nil; tightHalf = nil; self.seenOnly = false; self.seenStrict = false }  // for one tap only
        if aim { targetHalf = nil }  // an aimed tap (after one that changed nothing) lands on the spot
        drawChain = false  // a tap ends a drawing run: its drift must not carry into the next stroke
        if y < Self.bannerBand { try await swipeAwayStuckBanner() }  // D116
        var before = screen?.frame, began = now()  // the screen before the move: where the pointer arrives is what changes
        defer { lastSpot = CGPoint(x: x, y: y) }
        if !aim, let last = lastClick, let p = pos, Self.clickAgain(last, x, y, units: p, link: device.links, at: Date().timeIntervalSince1970) {
            if clicksInPlace < Self.clicksInPlaceLimit {
                clicksInPlace += 1
                log(String(format: "tap (%.3f, %.3f): same spot as the last click; clicking again without moving", x, y))
                try await clearOfBanners(y)
                let clickedAt = now()
                try await device.send("click")
                lastClick?.time = Date().timeIntervalSince1970
                try await Task.sleep(nanoseconds: UInt64(Self.tapGap * 1e9))
                try await answerIfAsked(x, y, clickedAt: clickedAt, before: before)
                return
            }
            // Over USB 11-09: seven clicks here on Safari's address bar did nothing; the pointer lay at the bottom border.
            log(String(format: "tap (%.3f, %.3f): clicked here %ld times again; from the corner this time", x, y, clicksInPlace))
            (lastClick, pos) = (nil, nil)
        }
        clicksInPlace = 0
        // D102, user 11-17 ("每次这个光标都要从左上角重新去点"): 139's runs, 440 taps: 298 went back to the corner first
        // (median 4.9 s from the first move to the click, against 2.8 s for a hop), 170 of them for a target in the top
        // band. A hop now goes there too, but near the top it clicks only where the pointer is seen on the target:
        // unseen or off there (the reason the top band went from the corner: a hop's estimate is the worse one), it goes
        // from the corner after all, and clicks as before. The status bar's clock (a click there stops the sharing)
        // stays from the corner.
        // D151, user 11-19 ("必须走曲线，而且是随机曲线，起点不固定，弧度也是随机，长度也随机，只有终点固定对了就行"): 145's
        // regression, 603 taps: 338 still went back to the corner first, 198 of them for the right side (x > 0.75, the
        // right border) and 110 for the bottom rows (the bottom border). Those hop from where the pointer rests too, and
        // like the top band click only where the pointer is seen on the target; unseen or off there, they go by the
        // border after all, as before (hopNeedsCorner).
        if !aim, !stale, !Self.nearClock(x, y), let last = lastClick, let p = pos, hops < Self.nearbyHops,
           Self.canHop(last, units: p, link: device.links, at: Date().timeIntervalSince1970) {
            // User 11-08: go straight to the next spot from where the pointer rests (the board still curves the
            // move), not back to the top-left corner first. A re-home every few hops keeps the error from adding up;
            // an aimed tap (after one that changed nothing) always starts from the corner.
            // 180: one move, no stop short (176's 85%); the look corrects, the gate keeps it off the edges.
            lastClick = nil
            if try await padMove(x, y) {  // 187: an iPad's hop from where the pointer was seen, not by the probe map
                hops += 1
            } else {
                let (ux, uy) = hopUnits(from: last, to: x, y, units: p)
                pos = nil
                if maps != nil { try await ProbeMotion.move(device, ux, uy) } else { try await device.send("move \(ux) \(uy)") }
                (pos, hops, moves) = ((p.0 + ux, p.1 + uy), hops + 1, moves + 1)
            }
            log(String(format: "tap (%.3f, %.3f): hop %ld from (%.3f, %.3f)", x, y, hops, last.x, last.y))
            // 126 over the cloud 11-12 (g6): Taobao's 购物车 at (0.300, 0.916) was seen at (0.472, 0.953), "too far to
            // trust", and clicked there six times: on 加入购物车, five more in the cart. Seen off target, the wiggle
            // search finds the pointer and corrects it before the click (2-4 s, only then).
            startedOver = false
            let arrival = try await arrive(x, y, before: before, began: began)
            if Self.hopNeedsCorner(y: y, border: viaBorders(x, y), arrival: arrival, startedOver: startedOver,
                                   pad: CommandChannel.onPad()) {
                log(String(format: "tap (%.3f, %.3f): hop %ld not seen on the target near the top or a border; from the corner after all", x, y, hops))
                (before, began) = (screen?.frame, now())
            } else {
                if !Self.clicksUnseen(arrival, seenOnly: seenOnly, pad: true, unseenUnits: unseenUnits()) { try withholdUnseen(x, y) }  // 218, 227, 230
                if arrival == .offTarget {
                    try await self.aim(x, y)
                    if seenOnly, !aimSaw { try withholdUnseen(x, y) }  // 218
                }
                // D102: a hop seen on the target starts the next from a known spot; only hops not seen add up.
                if arrival == .onTarget { hops = 0 }
                try await clearOfBanners(y)
                let clickedAt = now()
                try await device.send("click")
                if let q = pos { lastClick = LastClick(x: x, y: y, ux: q.0, uy: q.1, link: device.links, time: Date().timeIntervalSince1970) }
                try await Task.sleep(nanoseconds: UInt64(Self.tapGap * 1e9))
                try await answerIfAsked(x, y, clickedAt: clickedAt, before: before)
                return
            }
        }
        lastClick = nil
        // 184 (Echo 183, 11-26: an order's first tap found the pointer again first, 3–5 s every time, once 12.5 s: no hop
        // after the watch's back click or after 120 s): on an iPad every move tracks the pointer (padPos) and every
        // sighting corrects it, so a tap goes straight from where it is and its arrival looks; only an iPhone's tap
        // starts from the corner.
        if !CommandChannel.onPad() { pos = nil }
        // Going back near where the pointer rests, the frame before the move already shows it there: it comes back to
        // the same wrong spot, nothing changes and the eye sees nothing (over USB 11-09: Clock's icon tapped 15 times,
        // always the same miss). The frame to compare against is then the one with the pointer in the corner.
        cornerLook = lastSpot.map { hypot($0.x - x, $0.y - y) < Self.restsNear } ?? false
        cornerFrame = nil
        defer { cornerLook = false }
        try await point(x, y, aim: false)
        if let corner = cornerFrame { (before, began) = (corner.data, corner.at) }
        if aim {
            // a precise tap: the arrival check first; the older wiggle search only if it did not see the pointer there
            if try await arrive(x, y, before: before, began: began) != .onTarget { try await self.aim(x, y, required: true) }
        } else {
            // 126 over the cloud 11-12 (g6): Taobao's 购物车 at (0.300, 0.916) was seen at (0.472, 0.953), "too far to
            // trust", and clicked there six times: on 加入购物车, five more in the cart. Seen off target, the wiggle
            // search finds the pointer and corrects it before the click (2-4 s, only then).
            let arrival = try await arrive(x, y, before: before, began: began)
            if !Self.clicksUnseen(arrival, seenOnly: seenOnly, pad: true, unseenUnits: unseenUnits()) { try withholdUnseen(x, y) }  // 218, 227, 230
            if arrival == .offTarget {
                try await self.aim(x, y)
                if seenOnly, !aimSaw { try withholdUnseen(x, y) }  // 218
            }
        }
        if viaBorder, let first = firstSeen { learnBorderLift(missedBy: Double(first.y) - y) }
        try await clearOfBanners(y)
        let clickedAt = now()
        try await device.send("click")
        if let p = pos { lastClick = LastClick(x: x, y: y, ux: p.0, uy: p.1, link: device.links, time: Date().timeIntervalSince1970) }
        try await Task.sleep(nanoseconds: UInt64(Self.tapGap * 1e9))
        try await answerIfAsked(x, y, clickedAt: clickedAt, before: before)
    }

    /// Where the pointer was first seen after the last move (nil: not seen).
    private var firstSeen: CGPoint?
    /// Whether the last move came back from the right border.
    private var viaBorder = false
    /// How far below the target a move back from the right border lands, learned from where it is seen. Over USB 11-09 and 11-10
    /// all 16 such landings seen were 0.029 to 0.042 low (0.027 on 11-08), against a median 0.004 from the corner: a button at
    /// the top right is 0.05 tall, so the half of them nobody sees clicked under it.
    /// 128 over the cloud 11-13 (g1): it started at 0 on every app launch and the Home Screen never shows the pointer, so
    /// nothing was learned there: WeChat (0.848, 0.722) and Calculator (0.846, 0.488) in the right column were missed 5 times
    /// at lift 0 and 0.016 (59.5 s and 25.6 s to open), never at 0.037-0.041. It starts at the usual bias and is saved.
    private(set) var borderLiftY = Pointer.borderLiftStart

    /// 129 over the cloud 11-13 (g1): from 0.035, landings read -0.009, -0.035, -0.073 and +0.057 off took it to -0.023 in
    /// three steps, and Calculator and Meituan in the right column were each missed twice (28 s and 29 s to open). The bias
    /// is a steady one (0.03-0.05 low every time over USB): a reading 0.05 off is another thing taken for the pointer, and
    /// each reading moves it a quarter of the way.
    func learnBorderLift(missedBy error: Double) {
        guard abs(error) < Self.borderMisreading else { return }  // too far to be the same pointer
        borderLiftY = min(max(borderLiftY + error / 4, -Self.borderLiftLimit), Self.borderLiftLimit)
        log(String(format: "border landing %.3f off in y; lift now %.3f", error, borderLiftY))
        save()
    }

    static let borderLiftStart = 0.035

    static let borderMisreading = 0.05
    static let borderLiftLimit = 0.06

    private var clicksInPlace = 0
    static let clicksInPlaceLimit = 2

    /// Thin bars sit at the top, and the corner is close to them. Landings over USB 11-08 and 11-09 with targets above this
    /// line: a hop was off by more than 0.02 in y 45 % of the time (p90 0.065; x 0.102), from the corner 30 % (0.034; x 0.029),
    /// and on the left half never (0.012). A hop meant for Taobao's search bar opened the channel whose icon is under it.
    static let topBand = 0.2

    /// The clock at the top left is red while the screen is shared, and a click on it asks "stop sharing the screen with
    /// Lan Agent?". User 11-09: Cancel, never Stop. While that is up nothing is captured and nothing says so. Over USB 11-09:
    /// frames stopped at once and stayed away (16 s and counting, sharing still "on"), no frame shows the question, and a tap
    /// here with nothing to look at brought them back in 1.6 s. Cancel spans x 0.11-0.48, y 0.52-0.58; Stop is past the middle.
    static let cancelSharing = (x: 0.29, y: 0.555)

    static func nearClock(_ x: Double, _ y: Double) -> Bool { x < 0.4 && y < 0.12 }

    /// Frames still come for a moment after the click that asks: the last one 0.2 to 0.4 s later over USB 11-09, and build 112
    /// took that one for "not asked" and left the question up, frames stopped for 35 s until something else tapped Cancel.
    static let lastFrameAfterAsking = 0.8

    /// After a click near the clock (the back button is right under it): frames go on coming, unless it asked.
    private func answerIfAsked(_ x: Double, _ y: Double, clickedAt: Double, before: Data? = nil) async throws {
        guard Self.nearClock(x, y), let screen, screen.live else { return }
        let settled = clickedAt + Self.lastFrameAfterAsking
        if let fresh = await screen.fresh(since: settled, timeout: max(0, settled - now()) + 2) {
            // B6, 122 on the phone 11-11: in Settings › Keyboard frames went on coming, the whole screen darker, and
            // the back button, Home and the next app did nothing: the question was up, its dimming captured, itself not.
            if let before, Vision.dimmed(before, fresh) {
                log("the screen dimmed after a click near the clock: the question whether to stop sharing; tapping Cancel")
                _ = try await tapCancelSharing()
            }
            return
        }
        // A click that changed nothing shows nothing new either; a small move must.
        let nudged = now()
        if maps != nil {
            try await ProbeMotion.move(device, 8, 0)
            try await ProbeMotion.move(device, -8, 0)
        } else {
            try await device.send("move 8 0")
            try await device.send("move -8 0")
        }
        if await screen.fresh(since: nudged, timeout: 1.5) != nil { return }
        _ = try await tapCancelSharing()
    }

    /// Whether frames came back. For whoever finds them stopped and knows nothing of a click near the clock.
    func answerSharingQuestion() async throws -> Bool { try await oneAtATime { try await tapCancelSharing() } }

    private func tapCancelSharing() async throws -> Bool {
        for attempt in 1...2 {
            log("frames stopped: tapping Cancel on the question whether to stop sharing the screen (try \(attempt))")
            (lastClick, pos) = (nil, nil)  // from the corner: where the pointer really is may be how this came up
            let tapped = now()
            try await tapNow(Self.cancelSharing.x, Self.cancelSharing.y, aim: false)
            if let screen, await screen.fresh(since: tapped, timeout: 2) != nil {
                log("frames are back")
                return true
            }
        }
        log("frames did not come back after tapping Cancel")
        return false
    }

    /// Back where the estimate said, after moves made for something that was not the pointer. Going back the way it came only
    /// works if nothing stopped it. Over USB 11-09 three corrections went 260 units up from 100 under the top edge, the 260
    /// back left it 160 too low, on another card, and every hop after that carried the error: Taobao Live, the order list, an
    /// order. The corner is the one place it can be sent to for sure.
    private func startOver(_ x: Double, _ y: Double) async throws {
        pos = nil
        startedOver = true
        if viaBorders(x, y) { try await fromBorder(x, y) } else { try await moveTo(dx(x), dy(y)) }
    }

    /// Told to go one way and seen going the other: what was seen is not the pointer (over USB 11-09: told up, seen from
    /// (0.301, 0.175) to (0.179, 0.265), and the next two "corrections" of 112 units went against the top edge).
    static func wentAgainst(from a: CGPoint, to b: CGPoint, units ux: Int, _ uy: Int) -> Bool {
        let (mx, my) = (Double(b.x - a.x), Double(b.y - a.y))
        return hypot(mx, my) > jumpLimit / 2 && mx * Double(ux) + my * Double(uy) < 0
    }

    /// Where the last tap aimed: about where the pointer rests.
    private var lastSpot: CGPoint?
    private var cornerLook = false
    /// D102: the arrival check went back to the corner and came again (a hop's landing is then not what is checked).
    private var startedOver = false
    private var cornerFrame: (data: Data, at: Double)?
    /// A target this close to where the pointer rests (a landing can be 9 % off) needs the look from the corner.
    static let restsNear = 0.12

    /// The pointer has just gone to the corner: keep the frame that shows it there, if this tap needs it.
    private func noteCorner(since began: Double) async {
        guard cornerLook, let screen else { return }
        let shown = await stopped(since: began, on: screen, wait: 0.5) ?? screen.frame
        cornerFrame = shown.map { (data: $0, at: now()) }
    }

    enum Arrival { case onTarget, unseen, offTarget }
    /// What the last tap's arrival check saw (nil: the tap clicked again in place, no move to check).
    var lastArrival: Arrival?

    /// Closed loop for every tap (user 11-08: make it tap right, not patch by patch). Open-loop moves land 3–7 % off
    /// (curved moves through iOS's pointer acceleration; the calibration's own note: one command scatters up to 5 %):
    /// the live test's ✓ at (0.895, 0.108) was reached at (0.890, 0.135), a hop meant for 0.395 at 0.461. The pointer
    /// is found where it arrived (Vision.arrival: the frame before the move against the first frame after it), a miss
    /// is corrected by a short move (short moves are near linear) and looked at once more. Unseen (the screen itself
    /// changed there), the click goes at the estimate as before.
    @discardableResult
    /// 174: where the pointer arrived: an iPad's is an arrow (Vision.arrow), an iPhone's a disk (Vision.arrival).
    /// 176: where the arrow was seen is where the board's tracked place (CommandChannel.padPos) is: the two kept apart
    /// let a hop's split at an edge go wrong (175: the check meant for 0.82 went to 0.98, by the Dock).
    /// 176: within a fifth of the screen of the top, the left or the bottom (the right edge brings nothing in).
    static func nearGuardedEdge(_ x: Double, _ y: Double) -> Bool { x < 0.2 || y < 0.2 || y > 0.8 }

    static func syncPad(_ seen: CGPoint) {
        guard CommandChannel.onPad() else { return }
        CommandChannel.padPos = (Int(Double(seen.x) * Double(CommandChannel.padSpan.w)), Int(Double(seen.y) * Double(CommandChannel.padSpan.h)))
        CommandChannel.padUnseenUnits = 0  // 188: just seen there
    }

    /// 184: on an iPad the red pointer (指针控制 › 颜色) is found in the frame itself first; the change between frames after.
    static func sighting(_ before: Data, _ after: Data, near: CGPoint) -> CGPoint? {
        guard CommandChannel.onPad() else { return Vision.arrival(before, after, near: near) }
        // 203: a red patch that did not move is the screen's own (a red wallpaper, an icon); then the change between frames
        return Vision.movedPointer(before, after, near: near, window: 0.5) ?? Vision.arrow(before, after, near: near, top: padTopMask)
    }

    /// 184: the band at an iPad's top where the pointer is not looked for: its status bar (~3 %), not an iPhone's 6 %,
    /// which hid every window's title bar (back arrow, 取消, ＋ at ~0.05).
    static let padTopMask = 0.03

    /// 174: where an iPad's arrow was before a sideways nudge of `nudge` units: of two tips on one row the one on the
    /// side it came from; one tip (the spots overlapped) is that spot; otherwise the tip nearest `near`.
    /// 184 (Echo 183, 11-26: the iPad home found "the arrow" at WeCom's blinking text cursor, (0.569, 0.666), time after
    /// time; the tracked place went wrong and every move after it was cut short at an edge that was not there): on an
    /// iPad only a pair of tips counts, the spot left and the spot reached, as far apart as the nudge and along it; a
    /// lone patch that changed (a cursor blinking) is no pointer.
    static func arrowBefore(_ before: Data, _ after: Data, near: CGPoint, nudge: Int, window: Double = 0.25) -> CGPoint? {
        guard CommandChannel.onPad() else { return pickBefore(Vision.arrows(before, after, near: near, window: window), near: near, nudge: nudge) }
        let tips = Vision.arrows(before, after, near: near, window: window, top: padTopMask)
        return pickNudged(tips, nudge: nudge, span: Double(CommandChannel.padSpan.w))
    }

    /// 184: of the tips, the one a nudge of `nudge` units left (screen `span` units wide): its partner on the same row,
    /// the way the nudge went, 0.3–3 times as far as asked. Nil without such a pair.
    static func pickNudged(_ tips: [CGPoint], nudge: Int, span: Double) -> CGPoint? {
        guard span > 0, nudge != 0 else { return nil }
        let expected = Double(abs(nudge)) / span
        var best: (p: CGPoint, off: Double)?
        for a in tips {
            for b in tips where b != a {
                let along = Double(b.x - a.x) * (nudge > 0 ? 1 : -1)
                guard abs(Double(b.y - a.y)) < 0.02, along >= 0.3 * expected, along <= 3 * expected else { continue }
                let off = abs(along - expected)
                if best == nil || off < best!.off { best = (a, off) }
            }
        }
        return best?.p
    }
    static func pickBefore(_ tips: [CGPoint], near: CGPoint, nudge: Int) -> CGPoint? {
        if tips.count == 1 { return tips[0] }
        for a in tips {
            for b in tips where b != a && abs(b.y - a.y) < 0.02 && abs(b.x - a.x) < 0.1 {
                // a is where it was when b lies the way the nudge went
                if (nudge > 0 && b.x > a.x) || (nudge < 0 && b.x < a.x) { return a }
            }
        }
        return tips.min { hypot($0.x - near.x, $0.y - near.y) < hypot($1.x - near.x, $1.y - near.y) }
    }

    func arrive(_ x: Double, _ y: Double, before: Data?, began: Double) async throws -> Arrival {
        let seen = try await look(x, y, before: before, began: began)
        lastArrival = seen
        return seen
    }

    /// Accuracy test 11-08 (sharing on, real touches): where the eye saw the pointer it was right to 0.1-0.2 %, but
    /// 9 of 20 taps never looked and the corrections did not land. Three causes, measured there:
    /// - Direct capture publishes only on change, at most every 0.25 s. The frame of the pointer stopping often came
    ///   in before the move command answered, and the wait for a "new" frame began after the answer: none came.
    ///   The wait now begins when the move began, then lets one publish period pass so the last change is in.
    /// - The board sends 4 units as one count and keeps the rest for the next move, and one count moves the pointer
    ///   3-7 pt: corrections of 2-5 units often sent nothing, and the one correction was never looked at again.
    ///   Corrections now repeat, looking each time, until each axis is within the tolerance; what a unit really
    ///   moved is learned from what was seen.
    /// - After a correction of a few pixels the old and new disks overlap and their diff shows no disk: every look
    ///   compares against the frame before the whole move, where the pointer was elsewhere.
    private func look(_ x: Double, _ y: Double, before: Data?, began: Double) async throws -> Arrival {
        // Accuracy test 11-08: after a relaunch screen sharing was off, every tap skipped this without a word and
        // 20 spots were blind. No frame is said, every time.
        firstSeen = nil
        let hop = padHopFrom  // 187: this look teaches the gain the move it follows went by
        padHopFrom = nil
        let planned = padHopPlanned  // 223
        padHopPlanned = nil
        guard let screen, let span else { return .unseen }
        guard let before else {
            log(String(format: "arrive (%.3f, %.3f): no screen frame before the move (screen sharing off?); clicking at the estimate", x, y))
            return .unseen
        }
        let target = CGPoint(x: x, y: y)
        guard let first = await stopped(since: began, on: screen, wait: 0.9, onto: target) else {
            log(String(format: "arrive (%.3f, %.3f): no frame after the move; clicking at the estimate", x, y))
            return .unseen
        }
        let firstAt = Self.capturedAt(screen)  // 223: when the frame looked at was captured
        guard var seen = Self.sighting(before, first, near: target) else {
            log(String(format: "arrive (%.3f, %.3f): pointer not seen; clicking at the estimate", x, y))
            return .unseen
        }
        firstSeen = seen
        var correctionScale = 1.0  // 224: PadPlan.correctionScale
        if let hop, let planned, CommandChannel.onPad() {
            // 223: a planned move seen where it stopped (not against an edge, where it may have been held; in a frame
            // captured after the move ended) teaches PadPlan's table — every move, with no computer by
            if firstAt < planned.ended + Self.restAfterEnd {
                // 224: said as after the end (223 wrote "-46 ms before" for one 46 ms after, under restAfterEnd)
                log(String(format: "ipad plan: the frame looked at was captured %.0f ms after the move ended (under %.0f); it teaches nothing",
                           (firstAt - planned.ended) * 1000, Self.restAfterEnd * 1000))
            } else if seen.x > 0.03, seen.x < 0.97, seen.y > 0.04, seen.y < 0.96 {
                let h = PadPlan.width / CommandChannel.padAspect
                let went = (x: (Double(seen.x) - Double(hop.from.x)) * PadPlan.width, y: (Double(seen.y) - Double(hop.from.y)) * h)
                let table = PadPlan.learner.table
                if let said = PadPlan.learn(step: planned.step, predicted: planned.predicted, observed: went) { log("ipad plan: " + said) }
                // 290: the table just put right needs no scale of its own
                correctionScale = PadPlan.learner.table != table ? 1 : PadPlan.correctionScale(PadPlan.along(predicted: planned.predicted, observed: went))
                if correctionScale != 1 {
                    log(String(format: "ipad plan: this move went %.2f of what was reckoned; its corrections ×%.2f", 1 / correctionScale, correctionScale))
                }
            } else {
                correctionScale = edgeTaught(planned.step, planned.predicted, from: hop.from, to: seen) ?? 1  // 290
            }
        } else if let hop, CommandChannel.onPad(), !CommandChannel.padPlanOn {  // 187
            let s = CommandChannel.padSpan, g = padGain(for: s)
            // 215: what this hop says is kept with the hops before it; the gain is their middle one (padGainMiddle)
            if padGainSaid.w != s.w || padGainSaid.h != s.h { (padGainSaid, padGainFarSaid) = (([], [], s.w, s.h), ([], [])) }
            let ux = Self.padLongLess(hop.units.0), uy = Self.padLongLess(hop.units.1)
            let mx = Double(seen.x) - Double(hop.from.x), my = Double(seen.y) - Double(hop.from.y)
            if let fx = Self.padGainSample(g.x, units: ux, span: s.w, moved: mx) {
                padGainSaid.x = Array((padGainSaid.x + [fx]).suffix(Self.padGainKeep))
                padGainTaken.x = false  // 222: borne out by a hop of its own
            }
            if let fy = Self.padGainSample(g.y, units: uy, span: s.h, moved: my) {
                padGainSaid.y = Array((padGainSaid.y + [fy]).suffix(Self.padGainKeep))
                padGainTaken.y = false
            }
            // 222: every hop's word, inside the window or out, for the re-fit (padGainRefit wants three that agree)
            if let sx = Self.padGainSeen(g.x, units: ux, span: s.w, moved: mx) {
                padGainFarSaid.x = Array((padGainFarSaid.x + [sx]).suffix(Self.padGainAgree))
            }
            if let sy = Self.padGainSeen(g.y, units: uy, span: s.h, moved: my) {
                padGainFarSaid.y = Array((padGainFarSaid.y + [sy]).suffix(Self.padGainAgree))
            }
            var learned = (x: Self.padGainMiddle(padGainSaid.x, kept: g.x), y: Self.padGainMiddle(padGainSaid.y, kept: g.y))
            // 221: three hops that agree, well off the gain: the pointer's speed changed — the gain re-fit at once;
            // 222: the other axis with it by the same ratio (one 跟踪速度 drives both), its window starting over
            let refit = (x: Self.padGainRefit(padGainFarSaid.x, kept: g.x), y: Self.padGainRefit(padGainFarSaid.y, kept: g.y))
            if let both = Self.padGainBoth(kept: g, refit: refit, taken: padGainTaken) {
                let after = Self.padGainTakenAfter(refit: refit, taken: padGainTaken)
                log(String(format: "ipad gain re-fit: %.3f / %.3f → %.3f / %.3f (three hops agreed %@%@; the pointer's speed changed)",
                           g.x, g.y, both.x, both.y, refit.x != nil && refit.y != nil ? "both ways" : (refit.x != nil ? "across" : "down"),
                           after.x || after.y ? ", the other way taken along" : ""))
                learned = both
                // the re-fit axis starts over from its three hops; one taken along starts over empty; one left as it is keeps its own
                if refit.x != nil { (padGainSaid.x, padGainFarSaid.x) = (padGainFarSaid.x, []) } else if after.x { (padGainSaid.x, padGainFarSaid.x) = ([], []) }
                if refit.y != nil { (padGainSaid.y, padGainFarSaid.y) = (padGainFarSaid.y, []) } else if after.y { (padGainSaid.y, padGainFarSaid.y) = ([], []) }
                padGainTaken = after
                // 222 (measured 12-03, docs/pointer-self-learning.md): well faster than when calibrated, iPadOS speeds a
                // long move up far more than a short one, and no one gain fits both — first landings turn coarse
                if both.x < 0.6 || both.y < 0.6 {
                    log("ipad gain: the pointer is much faster than when it was calibrated; first landings will be coarse — 跟踪速度 back to the middle (设置 › 通用 › 触控板与鼠标), or calibrate again at this speed")
                }
            }
            if learned != g {
                keepPadGain(learned, s)
                log(String(format: "ipad gain %.3f / %.3f (was %.3f / %.3f)", learned.x, learned.y, g.x, g.y))
            }
        }
        Self.syncPad(seen)  // 176
        if CommandChannel.onPad() { pos = (dx(Double(seen.x)), dy(Double(seen.y))) }  // 180: where it really is
        var corrections = 0, unmoved = 0
        while true {
            let ex = x - Double(seen.x), ey = y - Double(seen.y)
            let tol = (x: min(Self.arrivalTolerance, tightHalf?.x ?? 1), y: min(Self.arrivalTolerance, tightHalf?.y ?? 1))  // 205
            let offX = abs(ex) > tol.x, offY = abs(ey) > tol.y
            if !offX && !offY {
                log(String(format: "arrive (%.3f, %.3f): seen at (%.3f, %.3f) after %ld correction(s)", x, y, seen.x, seen.y, corrections))
                return .onTarget
            }
            // Test build 11-12: 476 taps on the phone, 95% corrected at 2.0 s each, though 88% of first stops were already
            // inside a target the size of an input box. Inside the target's own bounds is close enough.
            if tightHalf == nil, let half = targetHalf, abs(ex) <= half.x, abs(ey) <= half.y {
                log(String(format: "arrive (%.3f, %.3f): seen at (%.3f, %.3f), inside the target (±%.3f, ±%.3f): no correction",
                           x, y, seen.x, seen.y, half.x, half.y))
                return .onTarget
            }
            // 176 (175 on the iPad, 11-25: a check seen at (0.946, 0.980) for (0.880, 0.820) was "too far to trust", clicked at
            // the estimate on the bottom edge and missed): an iPad's arrow is found by itself, so it is corrected from farther.
            Self.syncPad(seen)
            guard max(abs(ex), abs(ey)) <= (CommandChannel.onPad() ? 0.6 : 0.15) else {
                log(String(format: "arrive (%.3f, %.3f): seen at (%.3f, %.3f), too far to trust; clicking at the estimate", x, y, seen.x, seen.y))
                return .offTarget
            }
            guard corrections < Self.maxCorrections else {
                log(String(format: "arrive (%.3f, %.3f): seen at (%.3f, %.3f), still off after %ld corrections", x, y, seen.x, seen.y, corrections))
                return .offTarget
            }
            // 222: the least a correction asks is one count as it leaves the board — more units when the gain is under 1
            let gained = CommandChannel.onPad() ? CommandChannel.padGainNow : (x: 1.0, y: 1.0)
            var ux = offX ? Self.fineUnits(ex, perUnit: fineX ?? 1 / Double(span.w), least: Self.leastUnits(gained.x)) : 0
            var uy = offY ? Self.fineUnits(ey, perUnit: fineY ?? 1 / Double(span.h), least: Self.leastUnits(gained.y)) : 0
            if correctionScale != 1 {  // 224: as far as the move before it went, not as the table says
                func scaled(_ u: Int, _ least: Int) -> Int {
                    guard u != 0 else { return 0 }
                    return max(abs(Int((Double(u) * correctionScale).rounded())), least) * (u < 0 ? -1 : 1)
                }
                (ux, uy) = (scaled(ux, Self.leastUnits(gained.x)), scaled(uy, Self.leastUnits(gained.y)))
            }
            log(String(format: "arrive (%.3f, %.3f): seen at (%.3f, %.3f); correcting by %ld, %ld units", x, y, seen.x, seen.y, ux, uy))
            corrections += 1
            let moved = now()
            if maps != nil { try await ProbeMotion.move(device, ux, uy) } else { try await device.send("move \(ux) \(uy)") }
            if let p = pos { pos = (p.0 + ux, p.1 + uy) }
            // Nothing on screen changed: the board held the counts back (it keeps a remainder); the same again sends them.
            guard let after = await stopped(since: moved, on: screen, wait: 0.6) else { continue }
            let afterAt = Self.capturedAt(screen)  // 223
            guard let next = Self.sighting(before, after, near: target) else {
                log(String(format: "arrive (%.3f, %.3f): pointer not seen after a correction; clicking at the estimate", x, y))
                return .unseen
            }
            // What was seen jumped far past the move: a key lighting up, not the pointer (over USB 11-09: (0.368, 0.544), then
            // after 4 units (0.361, 0.424) on Calculator's AC, and the next "correction" of 83 units pressed the wrong key).
            let commanded = hypot(Double(ux) * (fineX ?? 1 / Double(span.w)), Double(uy) * (fineY ?? 1 / Double(span.h)))
            if Double(hypot(next.x - seen.x, next.y - seen.y)) > max(Self.jumpLimit, 3 * commanded)
                || Self.wentAgainst(from: seen, to: next, units: ux, uy) {
                log(String(format: "arrive (%.3f, %.3f): what was seen jumped to (%.3f, %.3f); not the pointer, starting over from the corner", x, y, next.x, next.y))
                try await startOver(x, y)
                return .unseen
            }
            // What was seen does not follow the moves: it is not the pointer, and the moves only pulled the real one away.
            unmoved = hypot(next.x - seen.x, next.y - seen.y) < 0.002 ? unmoved + 1 : 0
            if unmoved >= 2 {
                log(String(format: "arrive (%.3f, %.3f): what was seen at (%.3f, %.3f) does not move; starting over from the corner", x, y, next.x, next.y))
                try await startOver(x, y)
                return .unseen
            }
            // 223: a correction that went planned teaches the table too (PadPlan takes only moves of 20 px or more)
            if CommandChannel.onPad(), let p = CommandChannel.padPlanned, p.sends == CommandChannel.padSends,
               afterAt >= p.ended + Self.restAfterEnd {
                let table = PadPlan.learner.table
                if next.x > 0.03, next.x < 0.97, next.y > 0.04, next.y < 0.96 {
                    let went = (x: Double(next.x - seen.x) * PadPlan.width, y: Double(next.y - seen.y) * PadPlan.width / CommandChannel.padAspect)
                    if let said = PadPlan.learn(step: p.step, predicted: p.predicted, observed: went) { log("ipad plan: " + said) }
                } else if let scale = edgeTaught(p.step, p.predicted, from: seen, to: next) {
                    correctionScale = scale
                }
                if PadPlan.learner.table != table { correctionScale = 1 }  // 290: put right, no scale on top of it
            }
            if ux != 0 { fineX = Self.learned(fineX ?? 1 / Double(span.w), moved: Double(next.x - seen.x), units: ux) }
            if uy != 0 { fineY = Self.learned(fineY ?? 1 / Double(span.h), moved: Double(next.y - seen.y), units: uy) }
            seen = next
            Self.syncPad(seen)  // 187: the place the next hop starts from is where it was last seen
            if CommandChannel.onPad() { pos = (dx(Double(seen.x)), dy(Double(seen.y))) }  // 180
        }
    }

    /// The newest frame once the pointer has stopped after a move that began at `began`: something captured since
    /// then, and then one publish period with nothing newer, so the last change is in. nil: nothing changed.
    /// `onto` (283): what the move was for.
    private func stopped(since began: Double, on screen: ScreenSource, wait: Double, onto: CGPoint? = nil) async -> Data? {
        guard await screen.fresh(since: began, timeout: wait) != nil else { return nil }
        let answered = now(), cap = answered + 0.8
        var looked = -1.0
        while now() < cap, now() - max(answered, screen.updated) < Self.publishQuiet {
            // 282 (owner 12-31: 「點擊速度能不能變快一點…在保證不出錯的情況下」; two days' log, 934 clicks that landed at once:
            // 0.69 s of each one's 1.30 went from the move's end to here): the system itself says when nothing on the
            // screen changes any more. Said for `stillFor` after the move's end and after the last picture, which was
            // taken since the move began: the pointer rests, and the picture is of it. Not said: waited as before.
            // 283: and only with the pointer seen in that picture on what the move was for (an iPad's is drawn late after
            // a rest, 275): seen anywhere else, or not at all, it is waited for as before.
            if let onto, Self.restsNow(stillAt: screen.stillAt, captured: Self.capturedAt(screen), began: began, answered: answered),
               looked != Self.capturedAt(screen) {
                looked = Self.capturedAt(screen)
                let half = targetHalf ?? (x: Self.arrivalTolerance, y: Self.arrivalTolerance)
                if let f = screen.frame, let p = Vision.seenPointer(f, near: onto, window: 0.12), !isStaticRed(p),
                   abs(Double(p.x - onto.x)) <= half.x, abs(Double(p.y - onto.y)) <= half.y { break }
            }
            if Task.isCancelled { break }
            try? await Task.sleep(nanoseconds: 30_000_000)
        }
        return screen.frame
    }

    /// Units for a correction of `error` (screen fraction): at least one board count (4 units), so it always sends one.
    static func fineUnits(_ error: Double, perUnit: Double, least: Int = Pointer.unitsPerCount) -> Int {
        let units = Int((error / max(perUnit, 1e-6)).rounded())
        return abs(units) >= least ? units : (error < 0 ? -least : least)
    }
    /// 222: the units that make one board count once multiplied by the gain (4 at a gain of 1 or more).
    static func leastUnits(_ gain: Double) -> Int {
        max(unitsPerCount, Int((Double(unitsPerCount) / max(gain, 0.05)).rounded(.up)))
    }

    /// Screen fraction per unit a short correction really moved, blended into the estimate (a move the board held
    /// back, one too small to measure, or one the wrong way teaches nothing).
    static func learned(_ estimate: Double, moved: Double, units: Int) -> Double {
        let measured = moved / Double(units)
        guard abs(moved) >= 0.002, measured > 0 else { return estimate }
        return min(max(0.5 * estimate + 0.5 * measured, estimate / 3), estimate * 3)
    }

    /// Screen fraction per unit of short corrections, learned from what the eye saw (nil: from the span).
    private(set) var fineX: Double?, fineY: Double?

    /// A tap within this of its target needs no correction (fraction of the screen; a WeChat list row is ~0.09 high).
    static let arrivalTolerance = 0.008
    /// Half the width and height (0-1) of what the next tap is for, when known: a first stop inside it is clicked as it is.
    var targetHalf: (x: Double, y: Double)?
    /// 188 (B44): the same for an aimed click (aim: true), used once: a back arrow's first stop anywhere on it is clicked.
    var aimHalf: (x: Double, y: Double)?
    /// 205 (Echo 205 11-29 17:40, WeCom's new group: 「未设置群名」 clicked 0.007 under its middle — inside the usual 0.008 —
    /// took no click, twice, as at 204's 0.006; the clicks that opened it were 0.004 off at most): the next tap lands
    /// within this of its spot (each way), corrected till it does; for that one tap only.
    var tightHalf: (x: Double, y: Double)?
    func aimTightly(_ halfX: Double, _ halfY: Double) { tightHalf = (max(halfX, 0.002), max(halfY, 0.002)) }
    /// 218 (Echo 217, 12-02 18:22, twenty orders at once: the move to WeCom's field left the pointer 0.10 under it, on
    /// the Dock, whose red wallpaper takes the red pointer in — 「pointer not seen; clicking at the estimate」, clicked
    /// twice there; the next tap, reckoned from that place, fell on the Dock's Messages, which opened over both windows,
    /// and seventeen orders found no window): the next tap, on an iPad, is clicked only where the pointer was seen
    /// after its move; not seen, nothing is clicked and the tap throws. For that one tap only.
    /// A move of a few units (300 or fewer since the pointer was last seen, ~0.05 of the screen: the two places overlap
    /// and the eye may tell no move) is clicked as before — it cannot have gone far; that day's was 5,660.
    var seenOnly = false
    /// 227: with seenOnly, no unseen click at any distance (the test channel's taps).
    var seenStrict = false
    static let seenOnlyOver = 300
    static let unseenWithheld = "没看到游标停在要点的地方，没有点"
    static func clicksUnseen(_ arrival: Arrival, seenOnly: Bool, pad: Bool, unseenUnits: Int) -> Bool {
        !(pad && seenOnly && arrival == .unseen && unseenUnits > seenOnlyOver)
    }
    private func withholdUnseen(_ x: Double, _ y: Double) throws -> Never {
        lastClick = nil
        log(String(format: "tap (%.3f, %.3f): the pointer not seen there; nothing clicked", x, y))
        throw DeviceError(message: Self.unseenWithheld)
    }
    func aimLoosely(_ halfX: Double, _ halfY: Double) {
        guard UserDefaults.standard.object(forKey: "tapTargetToleranceV1") as? Bool ?? true else { return }
        targetHalf = (min(max(halfX, 0), 0.2), min(max(halfY, 0), 0.035))
    }
    static let maxCorrections = 3
    static let jumpLimit = 0.04       // a reading that moved more than this, and over 3 times the correction, is not the pointer
    static let leftMargin = 0.03      // a swipe from here presses no button (measured in Settings and on the Home Screen, 11-09)
    static let unitsPerCount = 4      // the board's BLE_MOVE_DIV: 4 app units make one HID count over Bluetooth
    static let stillFor = 0.08
    static func restsNow(stillAt: Double, captured: Double, began: Double, answered: Double) -> Bool {
        captured > began && stillAt - max(captured, answered) >= stillFor
    }
    static let publishQuiet = 0.35    // direct capture publishes at most every 0.25 s; one period and the encode

    /// Press and hold at a spot, then let go: the globe key shows its keyboard menu only on a long press (a click
    /// switches nothing visible, user 11-08). Like tap, the spot just clicked is held again without moving.
    func longPress(_ x: Double, _ y: Double, seconds: Double = 0.8) async throws { try await oneAtATime { try await longPressNow(x, y, seconds: seconds) } }
    /// D18: `whileHeld` runs 0.6 s after the press, before the release (Weather's day chart shows an hour's value under
    /// the finger only while it is down).
    func longPress(_ x: Double, _ y: Double, seconds: Double, whileHeld: @escaping @MainActor () async -> Void) async throws {
        try await oneAtATime { try await longPressNow(x, y, seconds: seconds, whileHeld: whileHeld) }
    }
    private func longPressNow(_ x: Double, _ y: Double, seconds: Double, whileHeld: (@MainActor () async -> Void)? = nil) async throws {
        let (x, y) = Self.padAim(x, y)  // 209
        let seenOnly = self.seenOnly && CommandChannel.onPad()  // 251 (same Dock/under-window guard as 218/230 tapNow)
        let strict = self.seenStrict
        func unseenUnits() -> Int { strict ? Int.max : CommandChannel.padUnseenUnits }
        defer { targetHalf = nil; tightHalf = nil; self.seenOnly = false; self.seenStrict = false }
        drawChain = false
        if let last = lastClick, let p = pos, Self.clickAgain(last, x, y, units: p, link: device.links, at: Date().timeIntervalSince1970) {
            log(String(format: "long press (%.3f, %.3f): same spot as the last click; holding without moving", x, y))
        } else {
            // build105 live 11-08: the globe key was held 9 of 11 times without its menu coming up: a long press went
            // to the blind estimate (bottom row: 1-4 % off, the key 10 % x 5 %), then held the same spot again.
            let before = screen?.frame, began = now()
            lastClick = nil
            // 196 (speed; Echo 195 11-28: every quoted reply's long press found the pointer again first, ~0.7 s, though
            // on an iPad every move tracks it and its arrival is looked at, as a tap's (184)): only an iPhone's starts over
            if !CommandChannel.onPad() { pos = nil }
            try await point(x, y)
            // 126 over the cloud 11-12 (g6): Taobao's 购物车 at (0.300, 0.916) was seen at (0.472, 0.953), "too far to
            // trust", and clicked there six times: on 加入购物车, five more in the cart. Seen off target, the wiggle
            // search finds the pointer and corrects it before the click (2-4 s, only then).
            let arrival = try await arrive(x, y, before: before, began: began)
            if !Self.clicksUnseen(arrival, seenOnly: seenOnly, pad: true, unseenUnits: unseenUnits()) { try withholdUnseen(x, y) }  // 251
            if arrival == .offTarget {
                try await self.aim(x, y)
                if seenOnly, !aimSaw { try withholdUnseen(x, y) }  // 251
            }
        }
        try await device.send("press")
        do {
            if let whileHeld {
                let settle = min(0.6, seconds)
                try await Task.sleep(nanoseconds: UInt64(settle * 1e9))
                await whileHeld()
                if seconds > settle { try await Task.sleep(nanoseconds: UInt64((seconds - settle) * 1e9)) }
            } else {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1e9))
            }
        } catch {
            _ = try? await device.send("release")
            throw error
        }
        try await device.send("release")
        if let p = pos { lastClick = LastClick(x: x, y: y, ux: p.0, uy: p.1, link: device.links, time: Date().timeIntervalSince1970) }
        try await Task.sleep(nanoseconds: UInt64(Self.tapGap * 1e9))
    }

    static let nearbyHops = 6      // hops not seen on the target before one re-homes again

    /// D103, user 11-17: a message's banner slides in at the top while another app is used ("不在微信的时候如果微信突然
    /// 来了消息，这时候会有误触点进去的情况"), and a click meant for a search bar or a back arrow under it opens the
    /// message's app instead, often on another chat. A click near the top waits (up to 6 s; a banner goes up by itself in
    /// about 5) while one is over it, looked at in the frame just before the click. Text there that does not go in 6 s
    /// is the app's own, and is not waited for again.
    static let bannerBand = 0.16
    static let bannerWait = 6.0
    private var notBanners: Set<String> = []
    private var swipedBanners: Set<String> = []

    /// The banner over the top of these rows ("title|body"), unless it was found to be part of the screen.
    /// 142's z6: 4 waits of 6 s each, none a banner: Notes' search results and Taobao's and Pinduoduo's product titles
    /// over their subtitles look like one, and their text read a little differently each time. A real banner's title
    /// row has its time at the right ("现在", "2分钟前"): no time there, no banner.
    static func bannerKey(_ rows: [[CandidatePicker.Piece]], notBanners: Set<String>) -> String? {
        guard bannerTimeShown(rows), let banner = WatchReport.banner(rows: rows) else { return nil }
        let key = banner.title + "|" + banner.body
        return notBanners.contains(key) ? nil : key
    }

    /// A banner's time at the right of its title row: "现在", "刚刚", "2分钟前", "now", "2m ago".
    static func bannerTimeShown(_ rows: [[CandidatePicker.Piece]]) -> Bool { rows.joined().contains(where: isBannerTime) }
    static func isBannerTime(_ piece: CandidatePicker.Piece) -> Bool {
        piece.box.minX >= 0.72 && piece.box.midY <= bannerBand
            && piece.text.filter({ !$0.isWhitespace }).lowercased().range(
                of: #"^(现在|現在|刚刚|剛剛|now|\d{1,2}(分钟|分鐘|秒|小时|小時|m|min|s|h)(前|ago)?)$"#,
                options: .regularExpression) != nil
    }

    /// D116: where to press to swipe a banner up: on its body, just under the title row that holds its time.
    static func bannerSwipeStart(_ rows: [[CandidatePicker.Piece]]) -> Double? {
        rows.joined().first(where: isBannerTime).map { min(bannerBand - 0.01, Double($0.box.midY) + 0.035) }
    }

    /// D116, q143n on 143 (n12): a 10001 SMS banner ("1分鐘前") stayed over WeChat's title for minutes; after 6 s it was
    /// taken for the screen's own, and the taps meant for the back arrow under it went to the status bar. A real banner
    /// (its time shown) still there after the wait is swiped up once, before the pointer goes to the target: a swipe at
    /// click time would leave the pointer at the swipe's end.
    private func swipeAwayStuckBanner() async throws {
        guard let screen else { return }
        let started = now()
        var rows: [[CandidatePicker.Piece]] = [], seen: String?
        repeat {
            guard let frame = screen.frame else { return }
            rows = await CandidatePicker.rowsOffMain(in: frame, top: 0, bottom: Self.bannerBand)
            guard let key = Self.bannerKey(rows, notBanners: notBanners) else {
                if seen != nil { log(String(format: "tap: the banner went up after %.1f s", now() - started)) }
                return
            }
            if seen == nil { log("tap: a notification banner over the top (\(key.prefix(40))); waiting for it to go") }
            seen = key
            try await Task.sleep(nanoseconds: 500_000_000)
        } while now() - started < Self.bannerWait
        guard let key = seen, !swipedBanners.contains(key), let from = Self.bannerSwipeStart(rows) else { return }
        swipedBanners.insert(key)
        log("tap: the banner is still there after 6 s; swiping it up")
        try await dragNow([CGPoint(x: 0.5, y: from), CGPoint(x: 0.5, y: max(0.01, from - 0.1))], hold: false, quick: true)
        (lastClick, pos) = (nil, nil)  // the pointer is at the top now: the tap goes from the corner
        try await Task.sleep(nanoseconds: 800_000_000)
        guard let frame = screen.frame else { return }
        let after = await CandidatePicker.rowsOffMain(in: frame, top: 0, bottom: Self.bannerBand)
        if Self.bannerKey(after, notBanners: notBanners) != nil {
            notBanners.insert(key)
            log("tap: the banner did not go when swiped: the screen's own")
        } else {
            log("tap: the banner went up when swiped")
        }
    }

    private func clearOfBanners(_ y: Double) async throws {
        guard y < Self.bannerBand, let screen else { return }
        let started = now()
        var seen: String?
        while now() - started < Self.bannerWait {
            guard let frame = screen.frame else { return }
            let rows = await CandidatePicker.rowsOffMain(in: frame, top: 0, bottom: Self.bannerBand)
            guard let key = Self.bannerKey(rows, notBanners: notBanners) else {
                if seen != nil { log(String(format: "tap: the banner went up after %.1f s; clicking", now() - started)) }
                return
            }
            if seen == nil { log("tap: a notification banner over the top (\(key.prefix(40))); waiting for it to go before clicking") }
            seen = key
            try await Task.sleep(nanoseconds: 500_000_000)
        }
        if let seen {
            notBanners.insert(seen)
            log("tap: what looked like a banner is still there after 6 s: the screen's own; clicking")
        }
    }

    /// D102: a hop into the top band clicks only where the pointer was seen on the target; otherwise the tap goes from
    /// the corner after all (not when the arrival check itself already started over from there).
    /// D151: a hop to a target the border path is for (the right side, the bottom rows) likewise.
    /// 174: never on an iPad (v36 boards' round reports): its hops landed within 0.3-1.3% and its homes 1.8-3.9% off (11-25).
    static func hopNeedsCorner(y: Double, border: Bool = false, arrival: Arrival, startedOver: Bool, pad: Bool = false) -> Bool {
        !pad && (y < topBand || border) && arrival != .onTarget && !startedOver
    }
    static let hopWindow = 120.0   // seconds; after longer, start from the corner

    /// The pointer still rests where the last click put it: nothing moved it since and the link is the same.
    static func canHop(_ last: LastClick, units: (Int, Int), link: Int, at now: Double) -> Bool {
        units == (last.ux, last.uy) && link == last.link && now - last.time >= 0 && now - last.time <= hopWindow
    }

    /// Mouse units from the last click's spot to (x, y): the measured probe maps' hop for that distance, or the
    /// calibrated span (linear) without them.
    func hopUnits(from last: LastClick, to x: Double, _ y: Double, units p: (Int, Int)) -> (Int, Int) {
        if let mx = maps?["x"], let my = maps?["y"] { return (mx.hop(x - last.x), my.hop(y - last.y)) }
        return (dx(x) - p.0, dy(y) - p.1)
    }

    struct LastClick: Equatable {
        var x: Double, y: Double, ux: Int, uy: Int, link: Int, time: Double
        var swiped = false  // D108: where a swipe ended, not a click: a tap there moves and looks, never clicks in place
    }
    static let sameSpot = 0.004       // screen fraction: model coordinates on a 0-1000 grid repeat exactly
    static let clickAgainWindow = 60.0  // seconds; after longer the user may have touched or moved things

    /// Click again in place only when nothing has moved the pointer since the last click (its tracked position is
    /// unchanged and the board link is the same) and the target is that same spot.
    static func clickAgain(_ last: LastClick, _ x: Double, _ y: Double, units: (Int, Int), link: Int, at now: Double) -> Bool {
        !last.swiped && abs(last.x - x) <= sameSpot && abs(last.y - y) <= sameSpot && units == (last.ux, last.uy)
            && link == last.link && now - last.time >= 0 && now - last.time <= clickAgainWindow
    }

    /// 174 (user 11-25: 苹果上长按删不了会话，要横滑出红色“删除”): bring out the buttons under a list row. WeChat's come
    /// with a drag left (press, one move, release, no pause between them); WeCom's are the system's swipe actions, which
    /// a pointer's drag only taps (it opened the chat twice, 11-25) and a sideways scroll over the row brings out.
    /// `room`: how far left the drag may go (screen fraction), so it stays inside its window.
    /// 182 (Echo 181, 11-26: the back arrow not reached for minutes, "pointer not seen below the arrow" each 8 s): the
    /// position kept is wrong when the pointer is not seen where it should be. Forgotten, the next move finds it first
    /// (on an iPad by looking for the arrow) and goes from there.
    func forgetPosition() { pos = nil }

    /// 182 (Echo 181, 11-26, 290 three times: the drag went from where the pointer was thought to be and opened the
    /// row above or below; the check on the named row then found no 删除 and nothing was deleted): the pointer is first
    /// seen on the row, as a tap's is; not seen there, nothing is dragged.
    /// 203: `rightward` drags the other way (the ＋ panel back to its first page, XiaoLanGroups.paneTurnPanel).
    /// 204: `most`, the longest drag (a fraction of the screen); the ＋ panel's page needs more than half its width.
    /// 205 (user 11-29: 「除了左滑出刪除不變，翻頁也要用貝塞爾曲綫」): `curve` drags along one Bezier curve — the button down,
    /// the curve every move is made of (PadCurve.stroke, sent as it is: a `move` with the button down goes straight,
    /// CommandChannel.padCurved), the button up; the row's quick flick below (186) stays as it is. A drag of that length
    /// and pace turned WeCom's ＋ panel by hand 11-29 15:29 (0.914 → 0.62 across; that one went straight).
    func revealRowActions(_ x: Double, _ y: Double, room: Double, scroll: Bool, rightward: Bool = false, most: Double = 0.16,
                          curve: Bool = false) async throws {
        try await oneAtATime {
            // 209 (Echo 208 11-29 20:50, WeCom's ＋ panel: its page turn aimed at, the pointer seen 0.036, 0.035, 0.019 and
            // 0.008 off after three corrections, 「still off target」, no drag — and no file sent): a page turned anywhere
            // on the panel is pressed where the pointer is seen within 0.03 of its spot; a row's slide stays within 0.008
            // (a row is 0.05 tall: further off is the next row's)
            if curve { aimHalf = Self.dragStartHalf }
            try await point(x, y, aim: true, rehome: pos == nil)
            guard aimSaw else { throw DeviceError(message: "没看到游标停在那一行上，没有滑") }
            lastClick = nil
            if scroll {
                for _ in 0..<14 { try await device.send("scroll 0 -4") }
                return
            }
            guard let span else { throw DeviceError(message: "pointer not calibrated") }
            if curve {
                let far = max(1, Int((min(max(room, 0.02), most) * Double(span.w)).rounded()))
                let by = (x: rightward ? far : -far, y: 0)
                // 206 (Echo 206 11-29 18:10: 「pointer position lost; nothing dragged」); 207 (Echo 207 18:35: the place kept
                // after the aim made the drag's end fall off the screen, 「the drag would leave the screen」): from the spot
                // the pointer was just seen on — the one aimed at; a curve that cannot be fitted there goes as a curve all
                // the same (PadCurve.strokeAnywhere: its bow its own, its place not needed)
                let from = (dx(x), dy(y))
                guard let stroke = PadCurve.stroke(from: (x: from.0, y: from.1), by: by, span: (w: span.w, h: span.h))
                        ?? PadCurve.strokeAnywhere(by: by, span: (w: span.w, h: span.h)) else {
                    throw DeviceError(message: "no drag to make")
                }
                log(String(format: "panel drag from (%.3f, %.3f) by %ld units, a curve", x, y, by.x))
                try await pressToDrag()  // 219
                do { try await device.send(stroke) } catch {
                    pos = nil
                    _ = try? await device.send("release")
                    throw error
                }
                try await device.send("release")
                pos = (from.0 + by.x, from.1)
                return
            }
            // 186 (B31, Echo 185, 11-26: a press, then a paced straight move of 0.2 of the screen: WeChat opened 腾讯新闻
            // instead of sliding its row, and 删除 was clicked on the page; the user: "按住那一瞬間就往左滑", by hand on
            // the board the same day: pace 12, press, at once an eased arc of 8 steps, release, nothing moved after it —
            // 不再关注 / 不显示 / 删除 came out): the press and the stroke go out back to back, quick, then up at once.
            let units = max(1, Int((min(max(room, 0.02), most) * Double(span.w)).rounded()))
            let steps = Self.rowSwipeSteps(units).map { rightward ? (dx: -$0.dx, dy: $0.dy) : $0 }
            _ = try? await device.send("pace 12")
            do { try await pressToDrag() } catch {  // 219
                _ = try? await device.send("pace 30")
                throw error
            }
            do { try await device.send("stroke " + steps.map { "\($0.dx) \($0.dy)" }.joined(separator: " ")) } catch {
                _ = try? await device.send("release")
                _ = try? await device.send("pace 30")
                throw error
            }
            try await device.send("release")
            _ = try? await device.send("pace 30")
            if let p = pos { pos = (p.0 + steps.reduce(0) { $0 + $1.dx }, p.1 + steps.reduce(0) { $0 + $1.dy }) }
        }
    }

    /// 186 (B31): a left stroke of `total` units as a hand makes it: 8 steps, quick then slowing, a slight arc, each
    /// step a little off (`jitter` scales a step, `wobble` nudges it up or down).
    static func rowSwipeSteps(_ total: Int, jitter: () -> Double = { Double.random(in: 0.92...1.08) },
                              wobble: () -> Int = { Int.random(in: -1...1) }) -> [(dx: Int, dy: Int)] {
        let shares = [0.10, 0.17, 0.20, 0.18, 0.14, 0.10, 0.07, 0.04]
        let arc = [1, 2, 2, 1, 0, -1, -1, -1]
        return zip(shares, arc).map { share, lift in
            (dx: -max(1, Int((Double(total) * share * jitter()).rounded())), dy: lift + wobble())
        }
    }

    func swipe(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, hold: Bool = true) async throws {
        try await drag([CGPoint(x: x1, y: y1), CGPoint(x: x2, y: y2)], hold: hold)
    }

    /// D109, user 11-18 ("上滑抖音时就正常划一下就行，你这个滑动感觉是按着慢慢走的滑动"): a model's swipe is pressed and
    /// walked slowly, then held, so lists and pickers stop exactly there (134: one jump never moved Weather's hourly
    /// strip). A feed of one video a screen turns by a quick stroke: a few quick moves and up at once.
    func flick(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) async throws {
        try await oneAtATime { try await dragNow([CGPoint(x: x1, y: y1), CGPoint(x: x2, y: y2)], hold: false, quick: true) }
    }

    static let flickSteps = 4

    /// D108: a swipe goes straight from where the pointer rests, and leaves it resting at its end, when both ends are
    /// well inside the screen (an edge's own gestures need the edge, reached from the corner as before).
    /// 143's single sentences: all 16 swipes still went to the corner, for a list is scrolled from the margin (AgentLoop's
    /// safeSwipe: x 40) and the margin counted as an edge. Up and down at a side margin is no edge gesture (the back
    /// gesture goes sideways): only sideways swipes keep away from the sides.
    /// 208: an iPad drag that starts inside the screen (not a system edge gesture, not a drawing, not the quick flick)
    /// is pressed only once the pointer is seen on its start.
    /// 209 (measured on the iPad 11-29 23:2x, the user: 「把沒做的也都做了」): where a click lands, from where the pointer is
    /// seen — right of it and under it, the same 10 pixels or so of the frame each way. Under: WeChat's list clicked by
    /// the line between two chats (0.2109), the pointer seen 0.0079 and 0.0089 over it opened the chat above, seen
    /// 0.0059, 0.0049 and 0.0019 over it the one below. Right: WeChat's tab bar by the line between 通讯录 and 发现
    /// (0.2438, its four equal tabs), seen 0.0128 and more left of it 通讯录, seen 0.0108 left and less 发现. Before,
    /// 「更多」, 「引用」 and a quote bar's ✕ clicked on their middle took nothing (208, 11-29); aimed so, every click
    /// lands where it is asked.
    static let padClickOffset = (x: 0.0115, y: 0.0075)
    /// 209: the correction can be turned off from the computer (test channel /tapoffset) should a place need it.
    static var padOffsetOn: Bool { UserDefaults.standard.object(forKey: "padClickOffsetV1") as? Bool ?? true }

    /// 209: where to aim (screen fractions) so that an iPad's click lands on (x, y): the pointer seen that much over and
    /// left of it; kept off the screen's edges. The phone's clicks are as they were.
    static func padAim(_ x: Double, _ y: Double, pad: Bool, on: Bool) -> (Double, Double) {
        guard pad, on else { return (x, y) }
        return (min(max(x - padClickOffset.x, 0.02), 0.98), min(max(y - padClickOffset.y, 0.02), 0.98))
    }
    /// 209: this device's (a default argument may not call the main actor's onPad: the build failed so).
    static func padAim(_ x: Double, _ y: Double) -> (Double, Double) {
        padAim(x, y, pad: CommandChannel.onPad(), on: padOffsetOn)
    }
    static func padAim(_ p: CGPoint) -> CGPoint {
        let (x, y) = padAim(Double(p.x), Double(p.y))
        return CGPoint(x: x, y: y)
    }

    /// 209: how far from a drag's start (screen fraction, each way) the pointer may be seen and the drag pressed there.
    static let dragStartHalf = (x: 0.03, y: 0.03)

    static func seenBeforeDrag(_ start: CGPoint, drawing: Bool, quick: Bool, pad: Bool) -> Bool {
        pad && !drawing && !quick && (0.04...0.96).contains(Double(start.x)) && (0.04...0.96).contains(Double(start.y))
    }

    static func swipeHops(from a: CGPoint, to b: CGPoint) -> Bool {
        let xs: ClosedRange<Double> = abs(Double(b.x - a.x)) < 0.1 ? 0.03...0.97 : 0.08...0.92
        return [a, b].allSatisfy { xs.contains(Double($0.x)) && (0.12...0.9).contains(Double($0.y)) }
    }

    /// Press at the first point, move through the rest, release: one continuous stroke. hold rests at the end
    /// first, so lists and pickers stop exactly there; system gestures (home, back) need the flick.
    /// 219: seconds a 「press」 may take to go before a drag (a button down half a second with no move is a long press).
    static let slowPress = 0.3
    static func pressTooSlow(_ seconds: Double) -> Bool { seconds > slowPress }
    /// 219: the button down for a drag; a 「press」 that took too long to go is let up at once and the drag not made.
    private func pressToDrag() async throws {
        let pressed = Date().timeIntervalSince1970
        try await device.send("press")
        let took = Date().timeIntervalSince1970 - pressed
        if Self.pressTooSlow(took) {
            _ = try? await device.send("release")
            log(String(format: "drag: 「press」 took %.2f s to go; let up at once, nothing dragged (no long press made)", took))
            throw DeviceError(message: String(format: "按住送得太慢（%.2f 秒），已放开，没有拖", took))
        }
    }

    func drag(_ points: [CGPoint], hold: Bool = true) async throws { try await oneAtATime { try await dragNow(points, hold: hold) } }
    private func dragNow(_ points: [CGPoint], hold: Bool, quick: Bool = false) async throws {
        guard points.count >= 2, points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else {
            throw DeviceError(message: "drag needs at least two finite points")
        }
        guard calibrated else { throw DeviceError(message: "pointer not calibrated") }
        let drawing = points.count > 2
        // Re-home before a drawing stroke only when the run is starting (the first stroke after a tap or other
        // gesture) or when it has drifted past the budget; otherwise keep the tracked position and move straight to
        // the new start, so the pointer does not visit the corner between every stroke. A re-home at the run's start
        // still clears the error carried in from earlier taps that used to shift the circle ~75 units.
        let budget = span.map { 3 * max($0.w, $0.h) } ?? 800
        let startFromHome = !drawing || !drawChain || unitsSinceDrawHome > budget
        if drawing {
            if startFromHome { pos = nil; unitsSinceDrawHome = 0 }
            drawChain = true
        } else {
            drawChain = false
        }
        let previous = startFromHome ? (0, 0) : (pos ?? (0, 0))
        let travel = hypot(Double(dx(Double(points[0].x)) - previous.0), Double(dy(Double(points[0].y)) - previous.1))
        // D108, user 11-18 ("现在我看他还是从左上角出发啊"): on 142, every swipe went to the corner first, and the tap
        // after it too. A swipe inside the screen starts straight from where the pointer rests (its start needs no
        // aim: a list moves wherever it is pressed).
        let start = CGPoint(x: Double(points[0].x), y: Double(points[0].y))
        if Self.seenBeforeDrag(start, drawing: drawing, quick: quick, pad: CommandChannel.onPad()) {
            // 208 (Echo 207 11-29 20:2x, a long article read by 24 drags, each started at the estimate alone: the thumb's
            // bow and the estimate's error added up till the pointer sat on the screen's left edge, and the last drags
            // pressed on WeChat's window corner and made the window smaller; the owner: 「記住這個錯誤」): on the iPad
            // a drag inside the screen is pressed only where the pointer is seen on its start — aimed at, every time;
            // not seen there, nothing is dragged
            // 209 (Echo 208 11-29 20:50): what keeps a window's corner from being pressed is the pointer SEEN by the start,
            // not landed within 0.008 of it — corrections that do not settle there stop a page's scroll for nothing
            aimHalf = Self.dragStartHalf
            try await point(start.x, start.y, aim: true, rehome: startFromHome)
            guard aimSaw else {
                pos = nil
                throw DeviceError(message: "the pointer was not seen on the drag's start; nothing dragged")
            }
            pos = (dx(Double(start.x)), dy(Double(start.y)))
            lastClick = nil
            log(String(format: "drag from (%.3f, %.3f): the pointer seen there first", start.x, start.y))
        } else if !drawing, hold || quick, Self.swipeHops(from: start, to: points[points.count - 1]), !viaBorders(start.x, start.y),
           let last = lastClick, let p = pos, hops < Self.swipeHopLimit(startY: Double(start.y)),
           Self.canHop(last, units: p, link: device.links, at: Date().timeIntervalSince1970) {
            let (ux, uy) = hopUnits(from: last, to: start.x, start.y, units: p)
            lastClick = nil
            pos = nil
            if maps != nil { try await ProbeMotion.move(device, ux, uy) } else { try await device.send("move \(ux) \(uy)") }
            (pos, hops, moves) = ((p.0 + ux, p.1 + uy), hops + 1, moves + 1)
            log(String(format: "swipe from (%.3f, %.3f): straight from where the pointer rests", start.x, start.y))
        } else {
            try await point(start.x, start.y, rehome: startFromHome, edgeStart: !hold && !drawing && !quick)
        }
        var strokedLine = false  // D167: a 2-point line went in one stroke
        var thumbEnd: CGPoint?  // 174: where an iPad thumb swipe really ended (screen fractions)
        // With the position unknown the next move would go home first: never with the button down.
        if pos == nil { try await moveTo(dx(Double(points[0].x)), dy(Double(points[0].y)), rehome: true) }
        // 219 (218 on the iPad, 12-03 07:53, an article read down: 「press → ok (764 ms)」 — under 0.2 s every other time
        // that morning — the button was down that long before the pointer moved, WeChat took it for a long press and
        // chose the words under it, and the drag that followed drew the chosen words off: the page took no click after,
        // a finger's neither, till the owner swiped it away from the screen's left edge. The wheel and the keys were
        // tried in its place and move nothing on this iPad — docs/test-2026-12-03-218.md): a 「press」 that took too
        // long to go is let up at once and nothing is dragged; the caller reads on from what it has.
        try await pressToDrag()
        do {
            if points.count > 2, strokeCommand != false, let start = pos {
                var (x, y) = start
                // The whole stroke in one command: the board streams it at the calibration's pace. Segment by segment,
                // each short last report and round trip made iOS accelerate less and a circle came out ~10% small.
                var deltas: [String] = []
                for p in points.dropFirst() {
                    let (tx, ty) = (dx(Double(p.x)), dy(Double(p.y)))
                    deltas.append("\(tx - x) \(ty - y)")
                    (x, y) = (tx, ty)
                }
                do {
                    try await device.send("stroke " + deltas.joined(separator: " "))
                    (pos, strokeCommand) = ((x, y), true)
                } catch let e as DeviceError where e.message.contains("unknown command") {
                    strokeCommand = false  // older firmware: move point by point below
                }
            }
            // A list scrolls by the stroke only when it goes slowly. 134 over the cloud 11-15 (y2, y4): a sideways swipe
            // went as one jump (press, move -194, release) and Weather's hourly strip never moved, ten swipes in a row.
            // A swipe the model asks for (hold) goes slowly either way (a paging view still turns past half its width);
            // the quick flick is for the page turns the app makes itself (hold false: the Home Screen's pages).
            // D110, user 11-18 ("现在滑动设定也是不流畅"): a swipe went as ~20 "move 0 -19", each a 0.13-0.2 s round trip:
            // the pointer jerked along for ~3.5 s. The whole line goes in one stroke instead, streamed by the board at the
            // calibration's pace (as a drawing is); a swipe then rests before lifting as before, a flick lifts at once.
            // Firmware without stroke: the walk as before.
            var stroked = false
            // Up and down only: 134's sideways jump never moved Weather's hourly strip, so sideways keeps the walk.
            let upDown = abs(Double(points[1].y - points[0].y)) >= abs(Double(points[1].x - points[0].x))
            // 201 (user 11-28: every step a Bezier curve): on the iPad a sideways drag goes as a thumb's curve too (it was a
            // walk of straight moves, kept for 134's iPhone Weather strip that one jump never moved)
            // 231 (user 12-05, 大藍 scrolling 测试群: 「你這個滑動為什么是一條直線滑動？為什么不是貝塞爾曲線？」「改，放進 231」):
            // the phone's swipes go as the iPad's do — a thumb's curve, up and down and sideways (sideways walks it at the
            // walk's pace, as 134's Weather strip needs) — not one straight stroke
            // 231 hotfix (user 12-05, round 10: 大藍 「一直在左滑不出去」 at the App Library, 37 times in an hour, 0 on 230;
            // 「APP資料庫那裡，你都是用最左邊…往右滑」): the phone's let-go swipe (the App Library's way back to the pages,
            // the Home Screen's page turns) went as a move's bow (PadCurve.stroke), whose first piece rose 45° (29 right,
            // 27 up), and the App Library, a page that scrolls up and down, took it as a scroll. On the phone it goes as
            // the thumb's curve too: off the way it is asked, bending only toward its end
            if points.count == 2, hold || quick || !CommandChannel.onPad(), strokeCommand != false, let from = pos {
                var to = (dx(Double(points[1].x)), dy(Double(points[1].y)))
                let asked = to
                var deltas = Self.strokeDeltas(from: from, to: to, step: Self.swipeStrokeStep)
                // 174: on an iPad a swipe goes as a thumb's, bending toward its own side (PadCurve.thumbEnd).
                // 231: the phone's too; its lists are swiped at the left margin (AgentLoop's safeSwipe, x 40), where a bend
                // to the left has no room, so there it bends the other way (turnWhenNoRoom)
                if let s = span,
                   let e = PadCurve.thumbEnd(from: (Double(points[0].x), Double(points[0].y)),
                                             to: (Double(points[1].x), Double(points[1].y)), span: (s.w, s.h),
                                             turnWhenNoRoom: !CommandChannel.onPad(), phone: !CommandChannel.onPad()) {
                    let bent = (dx(e.x), dy(e.y))
                    // 231 hotfix: the phone's at 230's pace (one piece a 200 units), the iPad's as it was
                    deltas = PadCurve.thumbPieces(from: from, toward: to, end: bent,
                                                  step: CommandChannel.onPad() ? Self.swipeStrokeStep / 2 : Self.swipeStrokeStep)
                    log(String(format: "swipe (%.3f, %.3f) → (%.3f, %.3f): a thumb's, ending at (%.3f, %.3f)",
                               Double(points[0].x), Double(points[0].y), Double(points[1].x), Double(points[1].y), e.x, e.y))
                    (to, thumbEnd) = (bent, CGPoint(x: e.x, y: e.y))
                }
                if hold, !quick, !upDown, thumbEnd != nil {  // 231: the phone's sideways drag too
                    // 202 (Echo 201 11-28 20:44: the ＋ panel's sideways drag went as one stroke in 0.29 s and the panel never
                    // turned to its page 2; the old walk, 20 units a move at ~0.12 s each, turned it): a sideways drag walks
                    // along its thumb's curve at the walk's pace — the path a Bezier curve, the pace a hand's
                    for d in PadCurve.thumbPieces(from: from, toward: asked, end: to, step: Self.swipeStep,
                                                  walk: !CommandChannel.onPad()) {  // 231: the phone's at the walk's pace
                        try await device.send("move \(d.0) \(d.1)")
                    }
                    (pos, stroked) = (to, true)
                    strokedLine = true
                    moves += 1
                } else {
                    do {
                        try await device.send("stroke " + deltas.map { "\($0.0) \($0.1)" }.joined(separator: " "))
                        (pos, strokeCommand, stroked) = (to, true, true)
                        strokedLine = true
                        moves += 1
                    } catch let e as DeviceError where e.message.contains("unknown command") {
                        strokeCommand = false
                    }
                }
            }
            if stroked {
                // the line went in one stroke
            } else if points.count == 2 && quick {
                try await quickMove(to: dx(Double(points[1].x)), dy(Double(points[1].y)))
            } else if points.count == 2 && hold {
                try await pacedMove(to: dx(Double(points[1].x)), dy(Double(points[1].y)))
            } else if points.count == 2, CommandChannel.onPad(), let from = pos, let s = span,  // 231 hotfix: the phone's go above
                      let curved = PadCurve.stroke(from: (x: from.0, y: from.1),
                                                   by: (x: dx(Double(points[1].x)) - from.0, y: dy(Double(points[1].y)) - from.1),
                                                   span: (w: s.w, h: s.h)) {
                // 205 (user 11-28 and 11-29: every step a Bezier curve; found 11-29: a drag let go at once — a wide page
                // read sideways, WeChat's player dragged down, a chat taken to its bottom — went as one straight `move`,
                // the button down, 201's curves being for a held or a quick one): on an iPad its line is the curve
                // every move is made of, at the same pace, ending where it was asked to
                try await device.send(curved)
                pos = (dx(Double(points[1].x)), dy(Double(points[1].y)))
                moves += 1
            } else if strokeCommand != true || points.count <= 2 {
                for p in points.dropFirst() {
                    try await moveTo(dx(Double(p.x)), dy(Double(p.y)), rehome: false, positioning: false)  // preserve the drag trajectory
                }
            }
            if hold { try await Task.sleep(nanoseconds: UInt64(Self.hold * 1e9)) }
        } catch {
            pos = nil; drawChain = false
            _ = try? await device.send("release")
            throw error
        }
        try await device.send("release")
        // A 2-point swipe is not part of a drawing run: re-home before whatever comes next, as before. A drawing
        // stroke keeps its tracked end position so the next stroke continues from it; the path length moved is
        // added to the drift budget, so a long run still re-homes once it has gone far enough.
        if drawing {
            var len = 0.0
            var prev = CGPoint(x: dx(Double(points[0].x)), y: dy(Double(points[0].y)))
            for p in points.dropFirst() {
                let q = CGPoint(x: dx(Double(p.x)), y: dy(Double(p.y)))
                len += hypot(q.x - prev.x, q.y - prev.y)
                prev = q
            }
            unitsSinceDrawHome += Int(len + travel)
        } else if hold || quick, let p = pos, Self.swipeHops(from: start, to: points[points.count - 1]) {
            // D108: the pointer rests where the swipe ended: the next tap or swipe may go straight from there.
            // D167: a held stroke rests short of its end (restsAt): the next hop goes from there.
            let asked = thumbEnd ?? points[points.count - 1]
            let end = strokedLine && hold ? Self.restsAt(from: start, to: asked) : asked
            let q = strokedLine && hold ? (dx(Double(end.x)), dy(Double(end.y))) : p
            pos = q
            lastClick = LastClick(x: Double(end.x), y: Double(end.y), ux: q.0, uy: q.1, link: device.links,
                                  time: Date().timeIntervalSince1970, swiped: true)
        } else {
            pos = nil
        }
    }

    /// A list moves about as far as the finger only when the finger moves slowly. Over USB 11-10 in Weather a 335-unit
    /// stroke in one command (about 0.27 s) threw the page two to three screens on, past the 10-day forecast to the bottom,
    /// where the next swipes changed nothing (25 of 29 in one run); a rest at the end did not stop it. 20 units a command
    /// (the round trip spaces them about 0.12 s) moved it about as far as the stroke, 40 twice as far, 10 the same.
    static let swipeStep = 20

    private func pacedMove(to tx: Int, _ ty: Int) async throws {
        guard let (x, y) = pos else { throw DeviceError(message: "pointer position lost; no move was sent") }
        let (ux, uy) = (tx - x, ty - y)
        let n = max(1, Int((Double(max(abs(ux), abs(uy))) / Double(Self.swipeStep)).rounded(.up)))
        var (sx, sy) = (0, 0)
        for i in 1...n {
            let (nx, ny) = (ux * i / n, uy * i / n)
            try await device.send("move \(nx - sx) \(ny - sy)")
            (sx, sy) = (nx, ny)
            pos = (x + sx, y + sy)
        }
        moves += 1
    }

    static let swipeStrokeStep = 200  // the board paces each segment itself; a stroke takes at most 40

    /// D167, x4 over the cloud 11-19 (148): four swipes up Taobao's results from (0.04, 0.80), each hopping straight
    /// from the last one's end (D108), and the fourth opened the app switcher: the pointer had sunk to the home bar.
    /// 147's x4 (小红书), 148's h2 (Weather) and s sets did the same. Measured over 145-148's logs (328 swipes, then the
    /// next tap's hop and where the pointer was seen): a held stroke moves the pointer about 10 % short of its length
    /// (a hop about 4 %), so each swipe up and hop back down left it ~6 % of the swipe lower. A held stroke now rests
    /// where it really ends, and a swipe low on the screen, where a small miss is the home bar, hops at most twice
    /// before it starts from the corner again.
    static let strokeShortfall = 0.1
    static func restsAt(from a: CGPoint, to b: CGPoint) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * (1 - strokeShortfall), y: a.y + (b.y - a.y) * (1 - strokeShortfall))
    }
    static func swipeHopLimit(startY: Double) -> Int { startY > 0.78 ? 2 : nearbyHops }

    /// D110: a straight line from one point to another as a stroke's moves, each at most `step` units on either axis.
    static func strokeDeltas(from a: (Int, Int), to b: (Int, Int), step: Int) -> [(Int, Int)] {
        let (ux, uy) = (b.0 - a.0, b.1 - a.1)
        let n = max(1, Int((Double(max(abs(ux), abs(uy))) / Double(max(1, step))).rounded(.up)))
        var out: [(Int, Int)] = []
        var (sx, sy) = (0, 0)
        for i in 1...n {
            let (nx, ny) = (ux * i / n, uy * i / n)
            out.append((nx - sx, ny - sy))
            (sx, sy) = (nx, ny)
        }
        return out
    }

    /// D109: a flick's stroke: a few quick moves with no pause between them, so iOS sees a fast finger.
    private func quickMove(to tx: Int, _ ty: Int) async throws {
        guard let (x, y) = pos else { throw DeviceError(message: "pointer position lost; no move was sent") }
        let (ux, uy) = (tx - x, ty - y)
        var (sx, sy) = (0, 0)
        for i in 1...Self.flickSteps {
            let (nx, ny) = (ux * i / Self.flickSteps, uy * i / Self.flickSteps)
            try await device.send("move \(nx - sx) \(ny - sy)")
            (sx, sy) = (nx, ny)
            pos = (x + sx, y + sy)
        }
        moves += 1
    }

    func scroll(_ x: Double, _ y: Double, lines: Int) async throws { try await oneAtATime { try await scrollNow(x, y, lines: lines) } }
    private func scrollNow(_ x: Double, _ y: Double, lines: Int) async throws {
        drawChain = false
        try await point(x, y)
        try await device.send("scroll \(lines) 0")
    }

    /// The board only has US keys. Chinese (simplified or traditional: whichever pinyin keyboard the phone has on)
    /// goes in as toneless pinyin left open for the actor to inspect and select the exact candidate. A run with
    /// Latin letters goes in between two Caps Lock presses, which switch the pinyin keyboard to English and back.
    /// Assumes the phone's keyboard is a pinyin keyboard in Chinese mode, and leaves it that way.
    func type(_ text: String) async throws { try await oneAtATime { try await typeNow(text) } }
    private func typeNow(_ text: String) async throws {
        drawChain = false
        let runs = Self.typingRuns(text)
        // Validate every run before the first side effect; never silently skip an emoji or unsupported script.
        for run in runs {
            if run.kind == .chinese {
                guard !Self.pinyin(run.text).isEmpty else { throw DeviceError(message: "cannot transliterate this Han text") }
            } else { _ = try Self.keyboardChunks(run.text) }
        }
        for (index, run) in runs.enumerated() {
            try Task.checkCancellation()
            switch run.kind {
            case .chinese:
                let phrase = String(run.text.prefix(6))  // picked a candidate at a time (AgentLoop.typeFast)
                try await sendKeyboard(Self.pinyin(phrase))
                try await Task.sleep(nanoseconds: 400_000_000)  // let the candidates come up
                let remaining = String(run.text.dropFirst(phrase.count)) + runs.dropFirst(index + 1).map { $0.text }.joined()
                // Keep the composition open. The model must inspect candidates before choosing/committing.
                throw InputNeedsVerification(expected: phrase, remaining: remaining)
            case .latin:
                try await device.send("key capslock")
                try await Task.sleep(nanoseconds: 300_000_000)
                try await sendKeyboard(run.text)
                try await device.send("key capslock")
                try await Task.sleep(nanoseconds: 300_000_000)
            case .other:
                try await sendKeyboard(run.text)
            }
        }
    }

    /// WeChat watch: each Chinese chunk as pinyin, committed with space (the first candidate), with no look per
    /// chunk; the caller checks the field once. On the full pinyin keyboard this typed a 20-character sentence right
    /// in 3 s, against 15.7 s looking at the candidates (PC harness, 2026-10-25).
    func typeQuick(_ text: String) async throws { try await oneAtATime { try await typeQuickNow(text) } }
    private func typeQuickNow(_ text: String) async throws {
        drawChain = false
        let runs = Self.typingRuns(text)
        for run in runs {
            if run.kind == .chinese {
                guard !Self.pinyin(run.text).isEmpty else { throw DeviceError(message: "cannot transliterate this Han text") }
            } else { _ = try Self.keyboardChunks(run.text) }
        }
        for run in runs {
            try Task.checkCancellation()
            switch run.kind {
            case .chinese:
                for chunk in Self.quickChunks(run.text) {
                    try await sendKeyboard(Self.pinyin(chunk))
                    try await device.send("key space")
                }
            case .latin:
                try await device.send("key capslock")
                try await Task.sleep(nanoseconds: 300_000_000)
                try await sendKeyboard(run.text)
                try await device.send("key capslock")
                try await Task.sleep(nanoseconds: 300_000_000)
            case .other:
                try await sendKeyboard(run.text)
            }
        }
    }

    /// Chinese in chunks of whole words of up to 6 characters (a longer word stays whole), the size the pinyin
    /// keyboard offers as one first candidate.
    static func quickChunks(_ han: String) -> [String] {
        let text = han as NSString, cf = han as CFString
        let tokenizer = CFStringTokenizerCreate(nil, cf, CFRangeMake(0, text.length), kCFStringTokenizerUnitWordBoundary,
                                                Locale(identifier: "zh_CN") as CFLocale)
        var words: [String] = []
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let r = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            words.append(text.substring(with: NSRange(location: r.location, length: r.length)))
        }
        if words.joined() != han { words = han.map(String.init) }  // the tokenizer skipped something: by character
        var chunks: [String] = [], current = ""
        for word in words {
            if !current.isEmpty && current.count + word.count > 6 { chunks.append(current); current = "" }
            current += word
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks
    }

    static func keyboardChunks(_ text: String) throws -> [String] {
        guard text.unicodeScalars.allSatisfy({ (32...126).contains($0.value) || $0 == "\n" || $0 == "\t" }) else {
            throw DeviceError(message: "unsupported keyboard text; use the on-screen keyboard for this character")
        }
        var chunks: [String] = [], chunk = ""
        for ch in text {
            if chunk.utf8.count + ch.utf8.count > 400 { chunks.append(chunk); chunk = "" }
            chunk.append(ch)
        }
        if !chunk.isEmpty { chunks.append(chunk) }
        return chunks
    }

    private func sendKeyboard(_ text: String) async throws {
        for chunk in try Self.keyboardChunks(text) {
            var printable = ""
            for ch in chunk {
                if ch == "\n" || ch == "\t" {
                    if !printable.isEmpty { try await device.send("type \(printable)"); printable = "" }
                    try await device.send(ch == "\n" ? "key enter" : "key tab")
                } else { printable.append(ch) }
            }
            if !printable.isEmpty { try await device.send("type \(printable)") }
        }
    }

    enum TypingRunKind: Equatable { case chinese, latin, other }

    /// Splits text into runs of Chinese characters and of everything else; a non-Chinese run with a Latin letter is
    /// .latin (typed in English mode, so its punctuation stays ASCII), otherwise .other (digits, spaces and
    /// punctuation, which the pinyin keyboard turns into full width). Full-width punctuation is typed as its ASCII key.
    static func typingRuns(_ text: String) -> [(kind: TypingRunKind, text: String)] {
        let keys: [Character: Character] = ["，": ",", "。": ".", "！": "!", "？": "?", "：": ":", "；": ";",
                                            "（": "(", "）": ")", "、": "\\", "“": "\"", "”": "\"", "‘": "'", "’": "'"]
        var runs: [(chinese: Bool, text: String)] = []
        for raw in text {
            let ch = keys[raw] ?? raw
            let chinese = ch.unicodeScalars.contains { Self.isHan($0) }
            if let last = runs.last, last.chinese == chinese { runs[runs.count - 1].text.append(ch) }
            else { runs.append((chinese, String(ch))) }
        }
        return runs.map { run -> (kind: TypingRunKind, text: String) in
            if run.chinese { return (.chinese, run.text) }
            return (run.text.contains { $0.isASCII && $0.isLetter } ? .latin : .other, run.text)
        }
    }

    static func isHan(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x2FA1F: return true
        default: return false
        }
    }

    /// "无边记" -> "wubianji", "绿"/"綠" -> "lv" (the pinyin keyboard's v for ü); traditional characters work too.
    static func pinyin(_ han: String) -> String {
        let latin = han.applyingTransform(.mandarinToLatin, reverse: false) ?? han
        let v = latin.replacingOccurrences(of: "[ǖǘǚǜü]", with: "v", options: .regularExpression)
        let plain = v.applyingTransform(.stripDiacritics, reverse: false) ?? v
        return plain.lowercased().filter { $0.isASCII && $0.isLetter }
    }
    func key(_ combo: String) async throws { try await oneAtATime { drawChain = false; try await device.send("key \(combo)") } }

    /// 204 (Echo 204 11-29 14:26: 「测试群204」, typed by 小藍's keyboard the moment the board's cmd+a and backspace were
    /// sent, was saved as 「测试群20」 — the backspace, later through Bluetooth, took the last character): the field emptied
    /// by the board, then a moment for its keys to land before anything is typed by another way.
    func clearField() async throws {
        try await key("cmd+a")
        try await key("backspace")
        try await Task.sleep(nanoseconds: 400_000_000)
    }
    /// Measured on the phone over USB (11-09). A flick up from an app: the Home Screen. A flick up from the Home Screen or
    /// from Search: the app switcher, and the next flick goes back to where it was (the same page, or Search): it never
    /// goes to the first page. "Home twice" therefore always ended in the app switcher, and whatever came next landed on
    /// a card: opening 备忘录, 美团, even 微信 failed. So the screen decides: on a Home Screen nothing is done, Search is
    /// emptied and tapped away, anything else gets the flick, and the result is looked at.
    func goHome() async throws { _ = try await goHomeRows() }
    /// Home, and the Home Screen's text as read to know it is there (nil when it was not read): opening an app reads
    /// the same page next, 0.6–0.8 s more (build 116).
    @discardableResult func goHomeRows() async throws -> [[CandidatePicker.Piece]]? { try await oneAtATime { try await goHomeNow() } }
    private func goHomeNow() async throws -> [[CandidatePicker.Piece]]? {
        drawChain = false
        guard let screen else { try await flickHome(); return nil }
        // 233 (Gemini review 12-06): the page swipe counts the flicks really sent (a 取消, a keyboard closed or an Esc
        // is none); Esc is sent once, then the screen is looked at anew
        var flicks = 0, escaped = false, emptied = false
        for attempt in 0..<6 {  // D21: two flicks, then a page swipe and a flick in turn
            if attempt == 5 {  // the last swipe's result is looked at, not followed by one more flick
                if let shown = screen.frame {
                    let rows = await CandidatePicker.rowsOffMain(in: shown, top: 0.02, bottom: 1)
                    if AppPlaces.looksLikeHome(rows) { return rows }
                }
                break
            }
            let shown = screen.frame
            var rows: [[CandidatePicker.Piece]] = []
            if let shown { rows = await CandidatePicker.rowsOffMain(in: shown, top: 0.02, bottom: 1) }
            if rows.isEmpty {  // nothing to read: the flick, as without eyes
                if attempt == 0 { try await flickHome() }
                return nil
            }
            if let cancel = AppPlaces.libraryCancel(in: rows) {  // 231 hotfix: its list pulled open; 取消 closes it
                log("home: the App Library's list is open; 取消 first")
                try await tap(Double(cancel.x), Double(cancel.y))
                try await Task.sleep(nanoseconds: 800_000_000)
                continue
            }
            if AppPlaces.inLibrary(rows) {  // past the last page: a flick here only opens the app switcher
                log("home: on the App Library; back to the pages")
                try await swipe(Self.leftMargin, 0.5, 0.85, 0.5, hold: false)
                try await Task.sleep(nanoseconds: 900_000_000)
                continue
            }
            if AppPlaces.looksLikeOpenFolder(rows) {  // user 11-09: an open folder closes with a tap outside it
                log("home: a folder is open; tapping outside it")
                try await tap(0.5, 0.1)
                try await Task.sleep(nanoseconds: 700_000_000)
                continue
            }
            if AppPlaces.looksLikeHome(rows) { return rows }
            if AppPlaces.inSearch(rows) {
                // 124 over the cloud 11-12 (e02): 備忘錄's own search results ("最佳搜尋結果") read as Search. Emptying and
                // tapping away did nothing, five times, twice, with no flick home; the run then said 行事曆 was not on the
                // phone. And with no keyboard up, Cmd+A and Delete could reach a note. Search with its keyboard is emptied
                // once; anything else that reads as Search, or the same again, is left by the flick home.
                if !emptied, AppPlaces.inSpotlight(rows), await keyboardIsUp(rows, shown) {
                    // 233 (大藍 12-06 03:51, the checklist on 233: WeChat opened by Search, the flick home brought Search
                    // back with 「WeChat」 in it, seen at the second look (past attempt 0): Esc, a flick, a page swipe, six
                    // tries and still Search. Measured over USB 03:54–03:55: there the first Esc did nothing, a second
                    // emptied it, a third closed it; Cmd+A, Delete and Esc closed it each time, 2 of 2): emptied, then Esc,
                    // once in a way home, then a new look. No tap away: with the words still in, a result can be there.
                    log("home: Search is open; emptying it, then Esc")
                    emptied = true
                    try await key("cmd+a")
                    try await key("backspace")
                    try await Task.sleep(nanoseconds: 300_000_000)
                    let pressed = now()
                    try await key("esc")
                    try await Task.sleep(nanoseconds: 300_000_000)
                    await screen.afterAction(since: pressed)
                    continue
                } else {
                    // D219, 157 over USB (11-22): six flicks never left Spotlight (its keyboard up), and the run gave up
                    // on 微信 after 31 s; Esc on the board's keyboard left it at once. Esc first, then the flick.
                    // 232 (checklist 12-06 00:40 and 231's 12-05 23:48, both from WeChat opened by Search: after the first
                    // flick a search screen was read; Esc closed it onto the Home Screen, and the flick sent with it, there,
                    // opened the app switcher: 19–21 s and no Home Screen): after Esc the screen is looked at first; the
                    // flick only when it is still not the Home Screen
                    if escaped {
                        log("home: still a search screen after Esc; flicking home")
                        try await flickHome()
                        flicks += 1
                    } else {
                        // 233 (Gemini review): not a cached frame and a flick at once; the next look, on a frame after
                        // the Esc, decides (the Home Screen, the App Library, a folder each have their own way)
                        log("home: a search screen (Search or an app's own); Esc first, then a new look")
                        escaped = true
                        let pressed = now()
                        try await key("esc")
                        try await Task.sleep(nanoseconds: 300_000_000)
                        await screen.afterAction(since: pressed)
                        continue
                    }
                }
            } else if await keyboardIsUp(rows, shown) {
                // With a keyboard up the flick opens the app switcher, and the next flick goes back to the app: four
                // flicks ended a WeChat task nowhere. Measured over USB: a tap in the left margin closes it and touches
                // nothing there (a drag only scrolled the chat); where that does not close it, a drag over the content.
                // 233 (大藍 12-06 03:53: on WeChat's search results the tap at (0.02, 0.3) was on 「测试群 (4)」's row and
                // opened that chat; measured 03:57: a drag over the results closed the keyboard and opened nothing): the
                // drag first; the tap in the left margin only where the drag left it up (a chat: the drag only scrolls)
                log("home: a keyboard is up; closing it first (a drag over the content)")
                try await swipe(0.5, 0.2, 0.5, 0.38, hold: false)
                try await Task.sleep(nanoseconds: 500_000_000)
                var stillUp = false
                if let after = screen.frame { stillUp = await keyboardIsUp(await CandidatePicker.rowsOffMain(in: after, top: 0.02, bottom: 1), after) }
                if stillUp {
                    log("home: the keyboard is still up after the drag; a tap in the left margin")
                    try await tap(0.02, 0.3)
                    try await Task.sleep(nanoseconds: 500_000_000)
                }
                try await flickHome()
                flicks += 1
            } else if flicks >= 2 {  // 233: two flicks really sent (was attempt >= 2, even)
                // D21, 134 over the cloud 11-15 (21:46 on, z4–z6 and the next run): a page swipe went past the first page
                // into the Today View (widgets, no dock, no Search pill). The Home Screen comes back to where it was left,
                // and a flick there never reaches the pages: "no Home Screen seen" 200 times in two hours. Two flicks and
                // still not home: the pages are swiped back toward the first (from the Today View that is page 1; in the
                // app switcher it only moves the cards, and the next flick goes back).
                log("home: two flicks and still no Home Screen (the Today View?); swiping toward the first page")
                try await swipe(0.85, 0.5, 0.15, 0.5, hold: false)
                flicks = 1  // then one flick and a swipe in turn, as before
            } else {
                try await flickHome()
                flicks += 1
            }
            try await Task.sleep(nanoseconds: 800_000_000)
        }
        log("home: no Home Screen seen after six tries")
        return nil
    }

    private func keyboardIsUp(_ rows: [[CandidatePicker.Piece]], _ frame: Data?) async -> Bool {
        if AppPlaces.keyboardShown(rows) { return true }
        guard let frame else { return false }
        return await CandidatePicker.keyboardUpOffMain(in: frame)
    }

    /// Between Search's suggestions and its field, above the keyboard.
    static let searchBlank = CGPoint(x: 0.5, y: 0.42)

    /// The board's consumer-control Home key ("AC Home"), which iOS treats like a keyboard's home key. Boards
    /// without it (older firmware) answer an error: then Cmd+H and the flick up from the home bar (a flick, not
    /// a rest: resting opens the app switcher).
    private func flickHome() async throws {
        // Firmware v14+: the board flicks up from the home bar by itself, press to release with no pause (sent as
        // separate commands, the ~130 ms before `release` read as a rest and opened the app switcher). It moves
        // the pointer, so re-home before the next gesture. Older boards answer an error: fall through.
        if (try? await device.send("flickhome")) != nil { pos = nil; return }
        if (try? await device.send("homescreen")) != nil { return }
        try await key("cmd+h")
        try await Task.sleep(nanoseconds: 350_000_000)
        try await swipe(0.5, 0.995, 0.5, 0.45, hold: false)
    }
    func goBack() async throws { try await oneAtATime { try await goBackNow() } }
    private func goBackNow() async throws {
        try await swipe(0.005, 0.45, 0.6, 0.45, hold: false)
        pos = nil
    }
    /// The swipe right along the home bar: back to the app used before this one (iOS app switching).
    func previousApp() async throws { try await oneAtATime { try await previousAppNow() } }
    private func previousAppNow() async throws {
        // From the very bottom edge: coming down from the top after a re-home, the pointer stopped a little above the
        // home bar and the swipe only slid inside WeChat (logs(15)). An extra move down pins it against the edge.
        drawChain = false
        try await point(0.2, 1)  // looked for once, below, after the move that pins it to the edge
        try await device.send("move 0 80")
        if requiresFeedback { try await aim(0.2, 1, edgeStart: true) }
        try await device.send("press")
        try await device.send("move \(Int(0.65 * Double(span?.w ?? 400))) 0")
        try await device.send("release")
        pos = nil  // the edge clamped the pointer: re-home before the next move
    }

    /// Reverse a previousApp switch along the home bar, returning toward the original target app.
    func nextApp() async throws { try await oneAtATime { try await nextAppNow() } }
    private func nextAppNow() async throws {
        drawChain = false
        defer { pos = nil }
        try await point(0.85, 1)
        try await device.send("move 0 80")
        if requiresFeedback { try await aim(0.85, 1, edgeStart: true) }
        try await device.send("press")
        try await device.send("move \(-Int(0.65 * Double(span?.w ?? 400))) 0")
        try await device.send("release")
    }

    func probeUnits(_ x: Double, _ y: Double) -> (Int, Int) { (dx(x), dy(y)) }
    private func dx(_ x: Double) -> Int {
        maps?["x"]?.units(for: x) ?? Int((min(max(fix(x, "x"), 0), 1) * Double(span?.w ?? 400)).rounded(.toNearestOrEven))
    }
    private func dy(_ y: Double) -> Int {
        maps?["y"]?.units(for: y) ?? Int((min(max(fix(y, "y"), 0), 1) * Double(span?.h ?? 800)).rounded(.toNearestOrEven))
    }
}
