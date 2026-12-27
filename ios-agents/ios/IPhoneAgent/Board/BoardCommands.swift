import Foundation
import UIKit

/// The board did not answer in time; the link is still up (a disconnect throws DeviceError instead).
struct BoardTimeout: LocalizedError {
    let command: String
    let seconds: Double
    var errorDescription: String? { String(format: "the board did not answer '%@' within %.0f s", command, seconds) }
}

struct DeviceError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Where command lines go: the BLE link, or a fake board in tests.
@MainActor protocol BoardTransport: AnyObject {
    var isConnected: Bool { get }
    func write(_ line: String) throws
    /// Fire-and-forget: write only if the link can take it right now; false = dropped.
    func writeIfIdle(_ line: String) -> Bool
    /// Bytes one write can carry without a response.
    var maxWrite: Int { get }
    /// Drop the link after a timeout; the transport reconnects on its own (like the old TCP close).
    func dropLink()
}

extension BoardTransport {
    func writeIfIdle(_ line: String) -> Bool { (try? write(line)) != nil }
    var maxWrite: Int { 180 }
}

/// What gestures need from the board (CommandChannel, or a fake in tests).
@MainActor protocol HIDDevice: AnyObject {
    var links: Int { get }
    var connected: Bool { get }
    @discardableResult func send(_ command: String) async throws -> String
    func waitConnected(_ timeout: TimeInterval) async -> Bool
    func abort() async throws
}

extension HIDDevice {
    func abort() async throws { try await send("abort") }
}

/// A FIFO async mutex for main-actor code.
@MainActor final class AsyncLock {
    private var busy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func lock() async {
        if !busy { busy = true; return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func unlock() {
        if waiters.isEmpty { busy = false } else { waiters.removeFirst().resume() }
    }
}

/// Sends the board commands one at a time and matches replies by request id. Port of device.py.
@MainActor final class CommandChannel: HIDDevice {
    weak var transport: BoardTransport?
    private(set) var links = 0  // bumped on every (re)connect, so gestures know to release and re-home
    private let lock = AsyncLock()
    /// The board serves two centrals (this app and a Mac harness) and notifies replies to both: start our ids
    /// far from the harness's small ones, and drop replies to ids we did not send.
    private var nextID = Int.random(in: 100_000...800_000)
    private var logTimes: [Double] = []
    /// "app <command>" lines relayed from the Mac harness.
    var onAppCommand: ((String) -> Void)?
    private var pending: [Int: CheckedContinuation<BoardReply, Error>] = [:]
    private var epoch = 0  // bumped by a stop: what was queued before it never runs
    /// D97, z6 on 139: bumped by a dropped link. The link dropped for 2.5 s (CBError 6) while a ping held the line; the
    /// run's next command, queued behind it, was failed as a stop (CancellationError) and the 48-item run ended as
    /// "任务被停止了" at 10 minutes. A command queued before a dropped link fails as a lost link, which a run gets over.
    private var linkEpoch = 0
    private var stopping = false
    private var last = 0.0, beat = 0.0
    var onTiming: ((String, Double) -> Void)?  // command name, ms

    init(transport: BoardTransport? = nil) { self.transport = transport }

    var connected: Bool { transport?.isConnected ?? false }

    /// The transport (re)connected and subscribed.
    func linkUp() {
        links += 1
        last = now(); beat = last  // fresh link: nothing to keep awake yet
    }

    /// The link dropped: fail everything in flight.
    func linkDown() {
        linkEpoch += 1
        let waiting = pending
        pending = [:]
        waiting.values.forEach { $0.resume(throwing: DeviceError(message: "board disconnected")) }
    }

    func handleReply(_ line: String) {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("app ") {
            onAppCommand?(String(text.dropFirst(4)))  // AppModel acts on it only with Send Logs to Computer on
            return
        }
        if text.hasPrefix("log ") { return }  // our own log lines, relayed to the harness
        guard let reply = BoardReply.parse(line), let c = pending.removeValue(forKey: reply.id) else { return }
        c.resume(returning: reply)
    }

    func waitConnected(_ timeout: TimeInterval) async -> Bool {
        let deadline = now() + timeout
        while !connected && now() < deadline { try? await Task.sleep(nanoseconds: 200_000_000) }
        return connected
    }

    /// Seconds the board may take: replies need up to ~2 s at p99, moves are paced (10 units per 8 ms),
    /// typing is per character.
    nonisolated static func timeout(_ command: String) -> Double {
        let parts = command.split(separator: " ", maxSplits: 1).map(String.init)
        let name = parts.first ?? "", arg = parts.count > 1 ? parts[1] : ""
        switch name {
        case "move": return 5 + Double(arg.split(separator: " ").compactMap { Int($0) }.map(abs).max() ?? 0) / 10 * 0.012
        case "stroke":  // the whole stroke runs on the board: allow for every segment, like a move each
            let v: [Int] = arg.split(separator: " ").compactMap { Int($0) }.map(abs)
            var units = 0  // the longer axis of each segment, summed
            for i in stride(from: 0, to: v.count - 1, by: 2) { units += max(v[i], v[i + 1]) }
            return 5 + Double(units) / 10 * 0.012
        case "type": return 5 + 0.1 * Double(arg.count)
        case "ping": return 8  // an idle check: tolerate a hiccup rather than drop a healthy board
        case "snap": return 15  // a whole GOP over BLE
        case "bench": return 5 + (Double(arg) ?? 0) / 10  // KB at >= 80 kbps
        default: return 5
        }
    }

    /// Called once when a command times out (e.g. video starving control traffic): the app turns the
    /// stream off. The outcome is uncertain: never replay the command automatically.
    var onTimeout: ((String) async -> Void)?

    // MARK: iPad home (162)
    // The firmware's `home` throws the pointer into the top-left corner in six fast reports. On an iPad a push past the
    // top edge pulls Notification Center down, and one past the bottom goes to the Home Screen: 小藍 161's calibration
    // homed, the app was covered and its probe clicks never arrived (11-25). Measured that day on the customer's iPad 9
    // over the test channel (pointer seen in the shared screen): the screen is ~3900 x 5270 app units; pushing left is
    // always harmless; a single paced push 150, 400 or 800 units past the top did nothing, but the fast `home`, a push
    // ~2000 past it, five 700-unit pushes in a row at the top, and 6000 down past the bottom all did. So on an iPad a
    // home pushes left, then up only `padMargin` past the top, from where the pointer is known to be.

    /// App units across the iPad (Pointer sets the calibrated span; these are the measured values before one).
    static var padSpan = (w: 1750, h: 2330)  // the customer's iPad 9 at 60 counts / 30 ms (11-25; 3900 x 5300 at 10 / 20 ms)
    /// 222 (221 on the owner's iPad, 12-03: the gain a hop's arrival teaches — Pointer.padGain — has taken a change of
    /// the iPad's 跟踪速度 since 221, 0.2 to 4, and only the hop went by it. A correction, a draw back, a drag and a swipe
    /// went by the span alone: with the speed at its fastest three times too far — 19:19, the pointer seen 0.35 under
    /// its target, 「correcting by -647, -2780 units」, and it flew to the screen's top. And the hop's own curve was drawn,
    /// and kept clear of the edges, in units already multiplied: on a screen taken for smaller or bigger than it is):
    /// the gain is kept here, and every `move` and `stroke` sent to an iPad goes by it — asked in the span's units, the
    /// screen's own, its counts multiplied as they leave (padGained). A gain of 1: sent as asked, as every build before.
    static let padGainKey = "padGainV1"
    static var padGainKept: (x: Double, y: Double, w: Int, h: Int)? = {
        guard let v = UserDefaults.standard.array(forKey: CommandChannel.padGainKey) as? [Double], v.count == 4 else { return nil }
        return (v[0], v[1], Int(v[2]), Int(v[3]))
    }()
    /// The gain of the span in use (1 / 1 for another span: a new calibration starts over).
    static var padGainNow: (x: Double, y: Double) {
        // a calibration measures the pointer as it is: its moves go as asked
        // 260 (Echo 258 on the owner's iPad, 12-17, three calibrations, none done): the span kept, 5854 x 7626, was measured
        // with the 跟踪速度 slower; since 12-03 it is at its fastest, a screen really ~1409 x 1879 as sent, and every
        // everyday move has gone by PadPlan's table. Sent as asked, calibration's went 4.2 times too far — the nudge that
        // finds the pointer 0.177 of the screen (looked for within 0.06, so the pointer itself was taken for the
        // screen's own red), the way to the middle from one side to the other. With the planned moves on, they are what
        // is calibrated: a calibration moves by the table as every move does (24 such moves that evening landed
        // 0.1–1.2 % off at the first stop).
        guard !padCalibrating || padPlanOn else { return (1, 1) }
        if padPlanOn {  // 223: what PadPlan's table says a long move takes, counts a unit (for the moves it does not plan)
            let g = PadPlan.gain(60, PadPlan.learner.table)
            guard g > 0, padSpan.w > 0, padSpan.h > 0, padAspect > 0 else { return (1, 1) }
            return (4 * PadPlan.width / (Double(padSpan.w) * g), 4 * PadPlan.width / padAspect / (Double(padSpan.h) * g))
        }
        guard let g = padGainKept, g.w == padSpan.w, g.h == padSpan.h, g.x > 0, g.y > 0 else { return (1, 1) }
        return (g.x, g.y)
    }

    // MARK: 223 planned moves (PadPlan)

    /// The planned moves off (the test channel's /padplan): every move then goes as in 222, by the one gain.
    static let padPlanOffKey = "padPlanOffV1"
    static var padPlanOn: Bool { !UserDefaults.standard.bool(forKey: padPlanOffKey) }
    /// The screen's width over its height (Pointer sets it with a calibration's): a move's px down the screen.
    static var padAspect = 0.75
    /// A move of app units as px of the 960 px wide screen PadPlan's gain is in.
    static func padPx(_ d: (x: Int, y: Int)) -> (x: Double, y: Double) {
        (Double(d.x) / Double(max(1, padSpan.w)) * PadPlan.width, Double(d.y) / Double(max(1, padSpan.h)) * PadPlan.width / padAspect)
    }
    /// The last planned move — its step, where it was reckoned to go (px), and the count of commands when it went — for
    /// what its arrival teaches (Pointer's look).
    static var padPlanned: (step: Int, predicted: (x: Double, y: Double), sends: Int, ended: Double)?
    /// After a move far off what was reckoned and until four have landed as reckoned (PadPlan.Learner.unsure), a move
    /// ending within this of a screen's edge is aimed short by `padShortBy`: the look that follows puts it right, and a
    /// table gone wrong (somebody drew the 跟踪速度) cannot throw the pointer into an edge or a corner.
    static let padEdgeBand = 0.12, padShortBy = 0.85
    /// A `move` (app units) from `pos` as a planned stroke; nil: not a move, or no curve fits (it goes the old way).
    static func padPlan(_ command: String, from pos: (x: Int, y: Int),
                        random: (ClosedRange<Double>) -> Double = { Double.random(in: $0) }) -> PadPlan.Plan? {
        let parts = command.split(separator: " ")
        guard parts.count == 3, parts[0] == "move", let dx = Int(parts[1]), let dy = Int(parts[2]), dx != 0 || dy != 0 else { return nil }
        var D = padPx((dx, dy))
        let start = padPx(pos), w = PadPlan.width, h = PadPlan.width / padAspect
        let end = (x: (start.x + D.x) / w, y: (start.y + D.y) / h)
        if PadPlan.learner.unsure, (D.x * D.x + D.y * D.y).squareRoot() > 60,
           end.x < padEdgeBand || end.x > 1 - padEdgeBand || end.y < padEdgeBand || end.y > 1 - padEdgeBand {
            D = (D.x * padShortBy, D.y * padShortBy)
        }
        // the curve stays on the screen (and out of the status bar and the Home bar), or where the pointer already is
        let lo = (x: min(2, start.x), y: min(padTaskSafe.top * h, start.y))
        let hi = (x: max(w - 2, start.x), y: max(padTaskSafe.bottom * h, start.y))
        return PadPlan.plan(D, table: PadPlan.learner.table, random: random, inside: { p in
            let x = start.x + p.x, y = start.y + p.y
            return x >= lo.x && x <= hi.x && y >= lo.y && y <= hi.y
        })
    }
    /// 224 (Echo 223 on the iPad 12-04, an article read in 4 drags and two of its sections never read; measured that
    /// morning on the article, the tracking speed at its fastest — docs/test-2026-12-04-223.md): a held drag at the
    /// board's own step (60 a report: 3–4 reports, 0.25 s) moved the pointer 408 px and the page ~1800 px — four times —
    /// whether it rested 0.25 s or 1 s before the lift; at 30 a report much the same; at 16 a report (1.2 s) the page went
    /// ~1.4 times the pointer, the screens before and after overlapping. A held stroke goes at this step.
    static let padHeldStep = 16
    /// A held `stroke` (a drag, a swipe) made as long as the table says it takes to go as far as asked; nil: not one.
    static func padHeldStroke(_ command: String) -> String? {
        let parts = command.split(separator: " ")
        guard parts.count >= 3, parts.count % 2 == 1, parts[0] == "stroke" else { return nil }
        let v = parts.dropFirst().compactMap { Int($0) }
        guard v.count == parts.count - 1 else { return nil }
        let pieces = stride(from: 0, to: v.count, by: 2).map { PadPlan.Piece(x: v[$0], y: v[$0 + 1]) }
        let sum = pieces.reduce((x: 0, y: 0)) { ($0.x + $1.x, $0.y + $1.y) }
        let px = padPx(sum)
        guard let out = PadPlan.held(pieces, want: (px.x * px.x + px.y * px.y).squareRoot(), table: PadPlan.learner.table, step: padHeldStep) else {
            return nil
        }
        return "stroke " + out.map { "\($0.x) \($0.y)" }.joined(separator: " ")
    }
    /// A `move` or a `stroke` with its units multiplied by the gain. Each piece ends where all the pieces up to it,
    /// multiplied, end — rounded as a whole, so nothing is lost piece by piece. Anything else, or a gain of 1: as it is.
    static func padGained(_ command: String, _ g: (x: Double, y: Double)) -> String {
        guard g.x != 1 || g.y != 1 else { return command }
        let parts = command.split(separator: " ")
        guard let verb = parts.first, verb == "move" || verb == "stroke", parts.count >= 3, parts.count % 2 == 1 else {
            return command
        }
        let v = parts.dropFirst().compactMap { Int($0) }
        guard v.count == parts.count - 1 else { return command }
        var sum = (x: 0, y: 0), sent = (x: 0, y: 0)
        var out: [String] = []
        for i in stride(from: 0, to: v.count, by: 2) {
            sum = (sum.x + v[i], sum.y + v[i + 1])
            let now = (x: Int((Double(sum.x) * g.x).rounded()), y: Int((Double(sum.y) * g.y).rounded()))
            if verb == "move" || now.x != sent.x || now.y != sent.y { out.append("\(now.x - sent.x) \(now.y - sent.y)") }
            sent = now
        }
        return "\(verb) " + (out.isEmpty ? "0 0" : out.joined(separator: " "))
    }
    /// How far past the left and top edges a home pushes: ~5.7% of the screen's height (300 units on the customer's iPad
    /// at its pointer speed of 11-25; 800 there tested harmless), so it stays as small a push if the speed changes.
    static func margin(_ span: (w: Int, h: Int)) -> Int { max(80, span.h * 57 / 1000) }
    static var padMargin: Int { margin(padSpan) }
    /// 171: one pace for every move on an iPad, counts a report (v35 boards; older ones keep their own 10). 170 moved at
    /// 40 and pushed edges at 10: iPadOS speeds a fast pointer up, so a fast count went ~1.5x as far as a slow one, the
    /// slow home stopped short of the corner (fit offset 0.15 / 0.20, 11-25 14:16) and calibration failed at ±7–9%.
    /// Every move at 10, as 168 was (±0.5%). Speed comes from the iPad's own 跟踪速度 (twice as fast, same pace).
    /// `padStepV1` (test channel /padstep) tries another pace on the device.
    /// 174 (user 11-25 on 173's step 10: "还是慢", wanted 170's speed; measured on the customer's iPad 9, 跟踪速度 at its
    /// fastest, v38 boards with `round on`): moves go at 60 counts every 30 ms, where a long move goes as far as it is long
    /// times one gain, a short one starts slower (padShort), and a push past an edge must be slow (padPushParts).
    /// `padStepV2` / `padPaceV1` (test channel /padstep) try another pace on the device.
    static let padStepKey = "padStepV2"
    static let defaultPadStep = 60  // with defaultPadPace 30: as fast as 40 every 20 ms, without its extra jumps
    static var padStep: Int {
        let n = UserDefaults.standard.integer(forKey: padStepKey)
        return n == 0 ? defaultPadStep : min(max(n, 2), 127)
    }
    /// ms between Bluetooth move reports (v37 boards' `pace`; older boards keep 20).
    static let padPaceKey = "padPaceV1"
    static let defaultPadPace = 30
    static var padPaceMs: Int {
        let n = UserDefaults.standard.integer(forKey: padPaceKey)
        return n == 0 ? defaultPadPace : min(max(n, 10), 60)
    }

    /// 174: the slow pace (counts a report) for a push past an edge and for a move from an unknown place: every edge
    /// test of 11-25 was made at 10. Fast, a push left past the edge brought up Stage Manager's recent apps (11-25, at 25
    /// and above: the calibration's clicks landed on it and it failed), up opens Notification Center, down goes Home.
    /// 174: the same speed as 10 counts every 20 ms at any report interval.
    static var padSlowStep: Int { max(2, 10 * padPaceMs / 20) }
    /// How many slow units go as far as one app (fast) unit. Calibration corrects it (correctSlowRatio): its locating
    /// moves go slow, its probes fast, and both measure the screen.
    static let padSlowRatioKey = "padSlowRatioV1"
    static let defaultSlowRatio = 2.35  // 60 counts / 30 ms at ~0.55 px a unit, 10 / 20 ms at 0.2345 (960-wide frames, 11-25)
    static var padSlowRatio: Double {
        get {
            let r = UserDefaults.standard.double(forKey: padSlowRatioKey)
            return r == 0 ? defaultSlowRatio : r
        }
        set { UserDefaults.standard.set(min(max(newValue, 0.8), 4), forKey: padSlowRatioKey) }
    }
    /// The screen as the calibration's (slow) locating moves measured it, in app units; compared with the probes' span.
    static var padLocatedSpan: (w: Int, h: Int)?
    /// After a calibration: a slow ratio that was off measured the screen bigger or smaller than the fast probes did.
    static func correctedSlowRatio(_ ratio: Double, located: (w: Int, h: Int), probed: (w: Int, h: Int)) -> Double? {
        guard probed.w > 0, probed.h > 0 else { return nil }
        let k = (Double(located.w) / Double(probed.w) + Double(located.h) / Double(probed.h)) / 2
        guard (0.5...2).contains(k) else { return nil }  // a locating click that missed: keep the ratio
        return ratio * k
    }

    /// 178 (user 11-25, twice: "不要放角落", "右上角、右下角都不要有"): the one gate every iPad move passes. Where the
    /// pointer's place is known, no move ends in the band along the screen's edges and corners (2% at the sides, 3% at
    /// the top, under the status bar, 4% at the bottom, over the Dock and the Home bar); it stops at the band. So no
    /// feature, calibration or home can take the pointer into an edge or a corner. A move from inside the band out of
    /// it is let through.
    static let padSafe = (left: 0.02, right: 0.98, top: 0.03, bottom: 0.96)
    /// 184 (user 11-26: "校準的時候不能碰四個角…正常做任務的時候是可以的…上面太靠邊會按到那個時間"): outside a
    /// calibration only the status bar (its clock: a click there stops the screen sharing) and the Home bar are kept
    /// clear; a task's button by a side or a corner is reached.
    static let padTaskSafe = (left: 0.0, right: 1.0, top: 0.03, bottom: 0.985)
    /// 184: a calibration is running (Pointer.startCalibration): the corners and sides kept clear (padSafe).
    static var padCalibrating = false
    static func padKeptClear(_ command: String, from pos: (x: Int, y: Int)?, span: (w: Int, h: Int),
                             calibrating: Bool = true) -> String? {
        let parts = command.split(separator: " ")
        guard let p = pos, parts.count == 3, parts[0] == "move", let dx = Int(parts[1]), let dy = Int(parts[2]) else { return nil }
        let w = Double(span.w), h = Double(span.h)
        let safe = calibrating ? padSafe : padTaskSafe
        let tx = min(max(Double(p.x + dx), safe.left * w), safe.right * w)
        let ty = min(max(Double(p.y + dy), safe.top * h), safe.bottom * h)
        let nx = Int(tx.rounded()) - p.x, ny = Int(ty.rounded()) - p.y
        return nx == dx && ny == dy ? nil : "move \(nx) \(ny)"
    }

    /// 174: the fast and the slow part of a `move` (app units) on an iPad. Inside the screen it goes fast; the part past
    /// an edge goes slow; all of it slow when the pointer's place is not known (it may be at an edge). nil: not a move,
    /// or one that stays inside the screen.
    static func padPushParts(_ command: String, from pos: (x: Int, y: Int)?,
                             span: (w: Int, h: Int)) -> (fast: (x: Int, y: Int), slow: (x: Int, y: Int))? {
        let parts = command.split(separator: " ")
        guard parts.count == 3, parts[0] == "move", let dx = Int(parts[1]), let dy = Int(parts[2]), dx != 0 || dy != 0 else {
            return nil
        }
        guard let p = pos else { return ((0, 0), (dx, dy)) }
        if (0...span.w).contains(p.x + dx), (0...span.h).contains(p.y + dy) { return nil }
        func reach(_ from: Int, _ d: Int, _ end: Int) -> Double {
            d > 0 ? Double(max(0, end - from)) / Double(d) : d < 0 ? Double(max(0, from)) / Double(-d) : 1
        }
        let k = min(1, reach(p.x, dx, span.w), reach(p.y, dy, span.h))
        let fast = (x: Int((Double(dx) * k).rounded(.towardZero)), y: Int((Double(dy) * k).rounded(.towardZero)))
        return (fast, (dx - fast.x, dy - fast.y))
    }

    /// 174: a short fast move starts slower than a long one (iPadOS speeds the pointer up over its first reports).
    /// Measured at 60 counts / 30 ms on v38 (11-25, every round trip the same each way): 160 units went 42 px, 320 → 101,
    /// 480 → 183, 640 → 312, and longer moves (curves from 640 on, PadCurve.shortest) ~0.55 px a unit. As app units
    /// (px / 0.55): what a move should go → what to send. Only for that pace; other paces send as they are.
    /// 188 (B42, Echo 187, 11-27, 辅助触控 on, v41): measured again, each size sent +/- (the same to a frame px both
    /// ways, x and y alike). The old table sent too much (asked 80 went 116, 100 → 140, 130 → 165: corrections went
    /// past and came back) and too little at the bottom (asked 30, sent 63: the pointer never moved; three corrections
    /// and a start over from the corner). Sent → went: 63 → 0, 80 → 36, 95 → 52, 105 → 60, 126 → 78, 166 → 118,
    /// 196 → 142, 240 → 166, 284 → 202, 359 → 268, 445 → 347, 526 → 455, 594 → 564, 667 → 657. Under 36, 80 (the
    /// least that moves it, ~6 px: inside the tolerance either way).
    static let padShortTable: [(want: Double, send: Double)] = [(0, 0), (1, 80), (36, 80), (52, 95), (60, 105), (78, 126),
        (118, 166), (142, 196), (166, 240), (202, 284), (268, 359), (347, 445), (455, 526), (564, 594), (657, 667)]
    static let padShortStep = 60, padShortPace = 30
    static func padShort(_ command: String, step: Int? = nil, pace: Int? = nil, gain: (x: Double, y: Double) = (1, 1)) -> String? {
        guard (step ?? padStep) == padShortStep, (pace ?? padPaceMs) == padShortPace else { return nil }
        let parts = command.split(separator: " ")
        guard parts.count == 3, parts[0] == "move", let dx = Int(parts[1]), let dy = Int(parts[2]) else { return nil }
        // 222: the table is in counts as they leave (the length times the gain: padGained multiplies after)
        guard let k = padShortRatio(hypot(Double(dx) * gain.x, Double(dy) * gain.y)) else { return nil }
        return "move \(Int((Double(dx) * k).rounded())) \(Int((Double(dy) * k).rounded()))"
    }
    /// What a short fast move of `len` app units is sent as, over `len` (nil: long enough to go as it is). 197 (N91): also
    /// a short curve's (PadCurve.stroke's scale).
    static func padShortRatio(_ len: Double) -> Double? {
        guard len > 0, let i = padShortTable.firstIndex(where: { $0.want >= len }), i > 0 else { return nil }
        let (a, b) = (padShortTable[i - 1], padShortTable[i])
        return (a.send + (b.send - a.send) * (len - a.want) / (b.want - a.want)) / len
    }
    /// 188 (B43, 11-27): app units the pointer was moved by reckoning (sent, not seen) since it was last seen. 187
    /// learned the gain from a hop whose start had been reckoned over ~60 strokes sent from the computer: it was
    /// 0.037 off and one hop took the y gain from 1.007 to 0.954. A hop whose start was reckoned over more than
    /// `padFreshUnits` (the 25 s keep-alive wiggles add 34 a pair) teaches the gain nothing.
    static var padUnseenUnits = Int.max / 2
    static let padFreshUnits = 1500
    /// 202: commands sent but pings, counted: a look begun at one count is taken as where the pointer is only while no
    /// command has been sent since (padAfterNudge).
    static var padSends = 0
    /// 202 (user 11-28: 「人手怎么可能每一次都點在每一個位置上呢…不能夠照原路折返…繼續想辦法給我搞定」; Echo 201 11-28
    /// 20:32–20:41: the idle nudge — out on one random curve, back on another — left the pointer ~6 px off each time, as
    /// iPadOS speeds two unlike curves up unlike; minutes idle put the reckoned spot 0.055 off, and two blind taps by a
    /// window's top landed on its controls): after each nudge the pointer is looked for (Pointer.padSeeAfterNudge) and,
    /// seen, taken as where it is. The nudge itself stays as it was, random.
    static var padAfterNudge: (() async -> Void)?
    static func padReckoned(_ command: String) {
        let parts = command.split(separator: " ")
        guard let verb = parts.first, verb == "move" || verb == "stroke" else { return }
        padUnseenUnits = min(Int.max / 2, padUnseenUnits + parts.dropFirst().compactMap { Int($0) }.reduce(0) { $0 + abs($1) })
    }
    static let padPosKey = "padPointerPosV1"
    /// Where the pointer is on the iPad, in app units from the top-left corner; nil when not known. Kept across launches
    /// (the iPad keeps its pointer where it was), forgotten after anything that can move it unseen.
    static var padPos: (x: Int, y: Int)? {
        get {
            guard let a = UserDefaults.standard.array(forKey: padPosKey) as? [Int], a.count == 2 else { return nil }
            return (a[0], a[1])
        }
        set {
            if let p = newValue { UserDefaults.standard.set([p.x, p.y], forKey: padPosKey) }
            else { UserDefaults.standard.removeObject(forKey: padPosKey) }
        }
    }
    /// Finds the pointer's height on screen (0 top … 1 bottom) when padPos is not known (Pointer, from the frames).
    static var padLocateY: (() async -> Double?)?
    /// 174: an iPad's home, by looking (Pointer.padHome): the middle of the screen, never a corner.
    static var padHomeVisual: (() async -> String?)?  // why it failed; nil: home
    static func onPad() -> Bool { UIDevice.current.model.hasPrefix("iPad") }  // also an iPhone app run on an iPad

    /// An iPad home's commands: `abort` first (the firmware forgets its corner, so its curves never bow up or left),
    /// then one move up and left, `padMargin` past each edge. nil when the pointer's height is not known.
    /// 174 (user 11-25 on 173: "贝塞尔曲线做得还不是很好"): one move, not left and then up: two straight lines into the
    /// corner every home (five in one calibration) were the user's "别拆成两段直线". The board curves it inside its box.
    static func padHome(from pos: (x: Int, y: Int)?, span: (w: Int, h: Int), locatedY: Double?) -> [String]? {
        let y: Int
        if let pos { y = pos.y } else if let f = locatedY { y = Int((f * Double(span.h)).rounded()) } else { return nil }
        let x = pos?.x ?? span.w  // pushing left is harmless however far
        let m = margin(span)
        return ["abort", "move -\(max(0, x) + m) -\(max(0, y) + m)"]
    }

    /// Where the pointer is after a command (it stops at the edges); nil for anything that may move it unseen.
    static func padTrack(_ command: String, from pos: (x: Int, y: Int)?, span: (w: Int, h: Int)) -> (x: Int, y: Int)? {
        let parts = command.split(separator: " ").map(String.init)
        switch parts.first ?? "" {
        case "move", "stroke":
            guard var p = pos else { return nil }
            let v = parts.dropFirst().compactMap { Int($0) }
            for i in stride(from: 0, to: v.count - 1, by: 2) {
                p = (min(max(p.x + v[i], 0), span.w), min(max(p.y + v[i + 1], 0), span.h))
            }
            return p
        case "click", "press", "release", "scroll", "type", "key", "ping", "curve", "status", "snap", "stream", "fps",
             "res", "log", "bench", "phy", "coex", "hid", "app", "step", "round", "pace": return pos
        default: return nil  // abort, flickhome, homescreen, unpair, …
        }
    }

    // 266 (owner 12-27: 「把這個ESP32再連接上那個服務器」; measured on the owner's iPad that evening: Echo stopped by iPadOS
    // is back in the background 3 s later, the board linked, the screen share gone and nobody to bring it to the front.
    // One click brought it there in a second, both with its window still under the two chats' and with the window gone
    // and the Dock out; 265 then shared the screen and went on watching by itself, 42 and 50 s after the click): the
    // board (v44) is told, while nothing moves, how the pointer gets from where it rests to Echo's icon in the Dock —
    // which lies in the strip its window shows under the chats' — and forgets it at the next movement.
    static let rescueAimKey = "rescueAimV1"
    /// Where the pointer's tip goes for that click (0…1): Echo's icon in the Dock less the click's own offset (209).
    static var rescueAim: (x: Double, y: Double) {
        guard let a = UserDefaults.standard.array(forKey: rescueAimKey) as? [Double], a.count == 2 else { return (0.5515, 0.9465) }
        return (a[0], a[1])
    }
    /// The board's line for it; nil: the place is not known well enough, or no curve goes there — then nothing is said,
    /// and the board, which forgot the last one as the pointer moved, does nothing.
    static func rescueWay(from pos: (x: Int, y: Int)?, unseen: Int, aim: (x: Double, y: Double), span: (w: Int, h: Int),
                          plan: (String, (x: Int, y: Int)) -> PadPlan.Plan?) -> String? {
        guard let p = pos, unseen <= padFreshUnits, span.w > 0, span.h > 0 else { return nil }
        let dx = Int((aim.x * Double(span.w)).rounded()) - p.x, dy = Int((aim.y * Double(span.h)).rounded()) - p.y
        if abs(Double(dx)) / Double(span.w) < 0.006, abs(Double(dy)) / Double(span.h) < 0.006 { return "rescue way here" }
        // 267 (266's own test, from the screen's top left, where the watch's back arrow leaves the pointer: a curve that
        // long is in 21 pieces, the board is told 16 at once): in one leg, else in two or three on the same line
        for legs in 1...3 {
            var at = p, told: [String] = []
            for k in 1...legs {
                let to = (x: p.x + dx * k / legs, y: p.y + dy * k / legs)
                guard let way = plan("move \(to.x - at.x) \(to.y - at.y)", at), !way.pieces.isEmpty, way.pieces.count <= 16 else { break }
                told.append("\(way.step) " + way.pieces.map { "\($0.x) \($0.y)" }.joined(separator: " "))
                at = to
            }
            if told.count == legs { return "rescue way " + told.joined(separator: "|") }
        }
        return nil
    }
    private var rescueTold: Task<Void, Never>?
    private var rescueOldBoard = -1  // the link on which the board did not know the word (before v44)
    /// After every movement: a second and a half on, if nothing else was sent and no button is held.
    private func rescueTell() {
        #if XIAOLAN
        guard Self.onPad(), Self.padPlanOn, !Self.padCalibrating, rescueOldBoard != links else { return }
        rescueTold?.cancel()
        let sends = Self.padSends, link = links
        rescueTold = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard let self, !Task.isCancelled, sends == Self.padSends, link == self.links, !self.padHeld,
                  let line = Self.rescueWay(from: Self.padPos, unseen: Self.padUnseenUnits, aim: Self.rescueAim, span: Self.padSpan,
                                            plan: { Self.padPlan($0, from: $1) }) else { return }
            do { _ = try await self.send(line, timeout: nil) } catch let e as BoardTimeout {
                DebugLog.write("rescue: the way not told: \(e.localizedDescription)")
            } catch {
                self.rescueOldBoard = link
                DebugLog.write("rescue: this board does not take a way: \(error.localizedDescription)")
            }
        }
        #endif
    }
    /// The board's one fixed action, asked for by a relaunched Echo itself. Its answer, for the log.
    func rescueGo() async -> String {
        do { return "ok " + (try await send("rescue go", timeout: nil)) } catch { return error.localizedDescription }
    }

    /// Send one command; returns the text after "ok" (e.g. bench's ms). Throws DeviceError on err/timeout.
    @discardableResult
    func send(_ command: String) async throws -> String {
        defer { if command.hasPrefix("move ") || command.hasPrefix("stroke ") || command == "release" { rescueTell() } }
        guard Self.onPad() else { return try await sendWatched(command) }
        if command != "ping" { Self.padSends &+= 1 }  // 202
        if command == "home" { return try await padHomeNow() }
        await padPace()
        if command.hasPrefix("raw ") {  // 223: a measuring stroke from the test channel, sent as it is
            Self.padPos = nil
            return try await sendWatched(String(command.dropFirst(4)))
        }
        var command = command
        if !padHeld, let clear = Self.padKeptClear(command, from: Self.padPos, span: Self.padSpan, calibrating: Self.padCalibrating) {
            DebugLog.write("ipad: \(command) would end at the screen's edge; \(clear) instead (kept clear)")
            command = clear
        }
        if !padHeld, let push = Self.padPushParts(command, from: Self.padPos, span: Self.padSpan) {
            return try await padPush(command, push)
        }
        let moves = command.hasPrefix("move ") || command.hasPrefix("stroke ")
        if moves { Self.padPlanned = nil }
        // 223: a move planned (PadPlan) — its own step named, then one curve made to land where it is aimed
        // 260: a calibration's too (padGainNow)
        if !padHeld, Self.padPlanOn, let from = Self.padPos, let plan = Self.padPlan(command, from: from) {
            do {
                if padStepNow != plan.step { _ = try await sendWatched("step \(plan.step)") }
                let reply = try await sendWatched("stroke " + plan.pieces.map { "\($0.x) \($0.y)" }.joined(separator: " "))
                Self.padPos = Self.padTrack(command, from: from, span: Self.padSpan)  // app units, as asked
                Self.padReckoned(command)  // 188
                Self.padPlanned = (plan.step, plan.predicted, Self.padSends, now())  // ended: the board said its last report went
                return reply
            } catch {
                Self.padPos = nil  // a command that failed may have moved part of the way
                throw error
            }
        }
        // 223: a drag's or a swipe's stroke as long as the table says it takes (its shape the caller's)
        // 224: at its own step, padHeldStep (the board told first)
        if padHeld, !Self.padCalibrating, Self.padPlanOn, let held = Self.padHeldStroke(command) {
            do {
                if padStepNow != Self.padHeldStep { _ = try await sendWatched("step \(Self.padHeldStep)") }
                let reply = try await sendWatched(held)
                Self.padPos = Self.padTrack(command, from: Self.padPos, span: Self.padSpan)
                Self.padReckoned(command)
                return reply
            } catch {
                Self.padPos = nil
                throw error
            }
        }
        if moves { await padStepBack() }  // 223: any other move goes at the board's own step
        let g = Self.padGainNow  // 222: every move by the gain, a drag's and a swipe's too
        let sent = Self.padGained(Self.padCurved(command, from: Self.padPos, span: Self.padSpan, held: padHeld, gain: g)
            ?? (padHeld ? nil : Self.padAnywhere(command)) ?? (padHeld ? nil : Self.padShort(command, gain: g)) ?? command, g)
        do {
            let reply = try await sendWatched(sent)
            Self.padPos = Self.padTrack(command, from: Self.padPos, span: Self.padSpan)  // app units, as asked
            Self.padReckoned(command)  // 188
            padHeld = Self.heldAfter(sent, was: padHeld)
            return reply
        } catch {
            Self.padPos = nil  // a command that failed may have moved part of the way
            throw error
        }
    }

    /// 174: a move past an edge (or from an unknown place): fast up to the edge, then the rest at the slow pace, its
    /// units scaled so it goes as far as asked; then back to the fast pace.
    private func padPush(_ command: String, _ push: (fast: (x: Int, y: Int), slow: (x: Int, y: Int))) async throws -> String {
        let from = Self.padPos
        await padStepBack()  // 223
        do {
            if push.fast.x != 0 || push.fast.y != 0 {
                let fast = "move \(push.fast.x) \(push.fast.y)"
                // 199 (user 11-28: every move a Bezier curve): from a place not known, a curve all the same
                _ = try await sendWatched(Self.padGained(Self.padCurved(fast, from: from, span: Self.padSpan, held: false, gain: Self.padGainNow)
                                          ?? PadCurve.strokeAnywhere(by: push.fast, span: Self.padSpan) ?? fast, Self.padGainNow))  // 222
            }
            let r = Self.padSlowRatio
            let slow = (x: Int((Double(push.slow.x) * r).rounded()), y: Int((Double(push.slow.y) * r).rounded()))
            _ = try await sendWatched("step \(Self.padSlowStep)")
            // 199 (Echo 198 11-28: the search's ±141 and 1434 went as straight lines here): the slow part a curve too
            _ = try await sendWatched(Self.padGained(PadCurve.strokeAnywhere(by: slow, span: Self.padSpan) ?? "move \(slow.x) \(slow.y)", Self.padGainNow))  // 222
            _ = try await sendWatched("step \(Self.padStep)")
        } catch {
            Self.padPos = nil
            _ = try? await sendWatched("step \(Self.padStep)")
            throw error
        }
        Self.padPos = Self.padTrack(command, from: from, span: Self.padSpan)
        Self.padReckoned(command)  // 188
        return ""
    }

    /// 184 (Echo 183, 11-26: aim's sideways nudge went at the fast pace, 60 units sent as 126, and saw the pointer 32 %
    /// of the time, almost never by a window's top; the iPad home's nudge, from an unknown place, went at the slow pace
    /// and saw it every time): a nudge of `dx` app units at the slow pace (as padPush's slow part), the place tracked.
    func padSlowNudge(_ dx: Int) async throws {
        guard Self.onPad() else { _ = try await send("move \(dx) 0"); return }
        await padPace()
        let from = Self.padPos
        do {
            _ = try await sendWatched("step \(Self.padSlowStep)")
            // 197 (N91): a small curve too, its units scaled by the slow ratio (the pace it goes at)
            let curve = from.flatMap { PadCurve.stroke(from: $0, by: (dx, 0), span: Self.padSpan, scale: Self.padSlowRatio) }
                ?? PadCurve.strokeAnywhere(by: (dx, 0), span: Self.padSpan, scale: Self.padSlowRatio)  // 199: a place not known too
            _ = try await sendWatched(Self.padGained(curve ?? "move \(Int((Double(dx) * Self.padSlowRatio).rounded())) 0", Self.padGainNow))  // 222
            _ = try await sendWatched("step \(Self.padStep)")
        } catch {
            Self.padPos = nil
            _ = try? await sendWatched("step \(Self.padStep)")
            throw error
        }
        Self.padPos = Self.padTrack("move \(dx) 0", from: from, span: Self.padSpan)
        Self.padReckoned("move \(dx) 0")  // 188
    }

    /// 171: a `move` on an iPad goes as a curve (PadCurve) when the pointer's place is known and no button is down (a
    /// drag keeps its line); otherwise nil (sent as it is).
    /// 197 (N91; user 11-28: 「必須强制走！不要設立門檻！」): however short; a short one lengthened as padShort would
    /// (only at padShort's pace; at another pace it goes as asked).
    static func padCurved(_ command: String, from pos: (x: Int, y: Int)?, span: (w: Int, h: Int), held: Bool,
                          step: Int? = nil, pace: Int? = nil, gain: (x: Double, y: Double) = (1, 1),
                          random: (ClosedRange<Double>) -> Double = { Double.random(in: $0) }) -> String? {
        let parts = command.split(separator: " ")
        guard !held, let pos, parts.count == 3, parts[0] == "move", let dx = Int(parts[1]), let dy = Int(parts[2]) else {
            return nil
        }
        let atShortPace = (step ?? padStep) == padShortStep && (pace ?? padPaceMs) == padShortPace
        // 222: the curve is drawn on the screen as it is (the span's units); what makes a short move short is its
        // counts as they leave — the length times the gain (padGained multiplies the curve's pieces after)
        let scale = atShortPace ? padShortRatio(hypot(Double(dx) * gain.x, Double(dy) * gain.y)) ?? 1 : 1
        return PadCurve.stroke(from: pos, by: (dx, dy), span: span, scale: scale, random: random)
    }

    /// 199 (user 11-28: 「全程，不論干什么，都要用貝塞爾曲線」): a `move` padCurved could not bow (its place not known, or no
    /// bow fitting on the screen by a corner) as a curve all the same (PadCurve.strokeAnywhere); nil for anything else.
    static func padAnywhere(_ command: String) -> String? {
        let parts = command.split(separator: " ")
        guard parts.count == 3, parts[0] == "move", let dx = Int(parts[1]), let dy = Int(parts[2]) else { return nil }
        return PadCurve.strokeAnywhere(by: (dx, dy), span: padSpan)
    }

    static func heldAfter(_ command: String, was held: Bool) -> Bool {
        switch command.split(separator: " ").first ?? "" {
        case "press": return true
        case "release", "click", "abort": return false
        default: return held
        }
    }

    /// 218: when Echo last sent the pointer anything but a ping (its own action; a screen that changes without one is
    /// a hand's — AppModel.paneNoteHand).
    static var lastActedAt = 0.0

    private func sendWatched(_ command: String) async throws -> String {
        if command != "ping" { Self.lastActedAt = Date().timeIntervalSince1970 }  // 218
        let stepped = command.hasPrefix("step ")
        if stepped { padStepNow = nil }  // 223: not known till the board answers
        do {
            let reply = try await send(command, timeout: nil)
            if stepped { padStepNow = Int(command.dropFirst(5)) }
            return reply
        } catch let e as BoardTimeout {
            if command != "ping", !command.hasPrefix("stream"), let onTimeout { await onTimeout(command) }
            throw e
        }
    }

    /// 171: the board starts at 40 counts a report (v35): set the one iPad pace (padStep) once per link, before anything
    /// moves. Every push past an edge of 11-25 was tested at 10. Older boards answer "unknown command": asked once a link.
    private var pacedLink = -1, pacedStep = 0, pacedMs = 0
    /// 223: the step the board is at (nil: not known). A planned move names its own; anything else has it put back.
    private var padStepNow: Int?
    /// 223: where the pointer was when the idle nudges began (app units), and the last action's time then.
    private var padNudgeHome: (x: Int, y: Int)?
    private var padNudgeActed = 0.0
    private func padStepBack() async {
        if padStepNow != Self.padStep { _ = try? await sendWatched("step \(Self.padStep)") }
    }
    private var padHeld = false
    func padPace() async {
        let step = Self.padStep, ms = Self.padPaceMs
        guard pacedLink != links || pacedStep != step || pacedMs != ms else { return }
        (pacedLink, pacedStep, pacedMs) = (links, step, ms)
        _ = try? await send("step \(step)", timeout: nil)
        padStepNow = step  // 223
        // 174: v37 boards' report interval; Bluetooth before Wi-Fi on the board's radio (11-25: at 40 counts a move went
        // ~3.5% too far one time in 7, one in 26 with `coex bt`: a missed connection event carried two reports).
        _ = try? await send("pace \(ms)", timeout: nil)
        _ = try? await send("coex bt", timeout: nil)
        // 174: v36 boards send every report `step` long along the move (not up to `step` on each axis): one speed in
        // every direction, so iPadOS's pointer acceleration is the same for every piece of a curve. 173's square
        // reports drew curves as stairs and landed them 4–7% off. Older boards answer "unknown command".
        _ = try? await send("round on", timeout: nil)
    }

    private func padHomeNow() async throws -> String {
        if let visual = Self.padHomeVisual {  // 174
            Self.padPos = nil
            await padPace()
            _ = try await sendWatched("abort")
            padHeld = false
            if let why = await visual() { throw DeviceError(message: why) }  // 175: what really went wrong
            return ""
        }
        var located: Double?
        if Self.padPos == nil, let locate = Self.padLocateY { located = await locate() }
        guard let steps = Self.padHome(from: Self.padPos, span: Self.padSpan, locatedY: located) else {
            DebugLog.write("ipad home: pointer position unknown and not seen; refused (a blind push could open Notification Center)")
            throw DeviceError(message: "iPad 上不知道指针在哪里：请先在小藍打开「共享整个屏幕」让它看得到指针，再校准。")
        }
        DebugLog.write("ipad home: " + steps.joined(separator: " · "))
        let from = Self.padPos
        Self.padPos = nil
        await padPace()
        _ = try await sendWatched(steps[0])  // abort
        padHeld = false
        // 174: to the corner fast (a curve) when the place is known, the push past the edges slow (padPush)
        Self.padPos = from
        if let push = Self.padPushParts(steps[1], from: from, span: Self.padSpan) {
            _ = try await padPush(steps[1], push)
        } else {
            _ = try await sendWatched(Self.padGained(steps[1], Self.padGainNow))  // 222
        }
        Self.padPos = (0, 0)
        return ""
    }

    /// A timeout is the board being slow (e.g. a snap while it also streams), not a lost link: it throws
    /// BoardTimeout and keeps the connection; only a real CoreBluetooth disconnect fails as link lost.
    @discardableResult
    func send(_ command: String, timeout custom: Double?) async throws -> String {
        let queuedAt = epoch, linkAt = linkEpoch
        await lock.lock()
        defer { lock.unlock() }
        try Task.checkCancellation()
        guard queuedAt == epoch, !stopping else { throw CancellationError() }
        guard linkAt == linkEpoch else { throw DeviceError(message: "board disconnected") }
        do {
            return try await exchange(command, timeout: custom)
        } catch let e as DeviceError where command != "ping" && Self.latched(e.message) {
            guard queuedAt == epoch, !stopping, linkAt == linkEpoch else { throw e }  // a stop clears it itself
            DebugLog.write("board: its stop was still set (nothing it is sent is done); cleared")
            _ = try await exchange("abort", timeout: 3)
            guard queuedAt == epoch, !stopping else { throw CancellationError() }
            guard linkAt == linkEpoch else { throw DeviceError(message: "board disconnected") }
            guard command == "release" else { throw e }
            return try await exchange(command, timeout: custom)
        }
    }

    /// 265 (264 on the iPad, 12-25 08:46Z or before to 10:02:49Z): the board's stop is a latch — set by an abort or by a
    /// controller's link dropping, cleared by its loop after an abort's clean-up — and it had stayed set: every tap's
    /// first `release` was refused with these words, 5,949 of them in 76 minutes, the messages seen and none opened,
    /// till the Bluetooth link happened to drop. The board refuses before it queues: what it refused was not done. The
    /// abort it asks for is sent once a refusal; a `release` (which does nothing twice) is then sent again, so the tap
    /// goes on; anything else fails as before, and the next goes through. A ping clears nothing (the firmware's rule: a
    /// ping must not resume what a stop has cut).
    nonisolated static func latched(_ message: String) -> Bool {
        message.hasPrefix("err aborted; send abort")
    }

    /// Stop must reach the board while an earlier command is still executing.
    func abort() async throws {
        guard !stopping else { return }
        stopping = true
        epoch += 1
        let waiting = pending; pending = [:]
        waiting.values.forEach { $0.resume(throwing: CancellationError()) }
        defer { stopping = false }
        do { _ = try await exchange("abort", timeout: 3) }
        catch { transport?.dropLink(); throw error }
    }

    private func exchange(_ command: String, timeout custom: Double?) async throws -> String {
        try Task.checkCancellation()
        guard connected, let transport else { throw DeviceError(message: "board not connected") }
        let timeout = custom ?? Self.timeout(command)
        let name = String(command.split(separator: " ").first ?? "")
        guard command.utf8.count <= 480, !command.contains("\n"), !command.contains("\r"), !command.contains("\0") else {
            throw DeviceError(message: "command exceeds board limit or contains a line break")
        }
        let started = now()
        let id = nextID
        nextID += 1
        let reply: BoardReply
        do {
            reply = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (c: CheckedContinuation<BoardReply, Error>) in
                    guard !Task.isCancelled else { c.resume(throwing: CancellationError()); return }
                    pending[id] = c
                    do { try transport.write("\(id) \(command)") } catch {
                        pending[id] = nil
                        c.resume(throwing: error)
                        return
                    }
                    Task { @MainActor [weak self] in
                        try? await Task.sleep(nanoseconds: UInt64(timeout * 1e9))
                        self?.fail(id, DeviceError(message: "timeout"))
                    }
                }
            } onCancel: {
                Task { @MainActor [weak self] in self?.fail(id, CancellationError()) }
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            let ms = (now() - started) * 1000
            if (error as? DeviceError)?.message == "timeout" {
                if name != "ping" { DebugLog.write(String(format: "cmd #%d %@ → timeout after %.0f ms", id, String(command.prefix(40)), ms)) }
                throw BoardTimeout(command: String(command.prefix(30)), seconds: timeout)
            }
            DebugLog.write(String(format: "cmd #%d %@ → link lost after %.0f ms: %@", id, String(command.prefix(40)), ms,
                                  error.localizedDescription))
            throw DeviceError(message: "board link lost during '\(command.prefix(30))': \(error.localizedDescription)")
        }
        beat = now()  // last reply of any kind
        if command != "ping" {
            last = beat  // last real command: the phone's idle time
            onTiming?(String(command.split(separator: " ").first ?? ""), (now() - started) * 1000)
        }
        if name != "ping" {
            DebugLog.write(String(format: "cmd #%d %@ → %@ %@ (%.0f ms)", id, String(command.prefix(40)),
                                  reply.ok ? "ok" : "err", String(reply.text.prefix(60)), (now() - started) * 1000))
        }
        guard reply.ok else { throw DeviceError(message: "err " + reply.text) }
        return reply.text
    }

    /// Send a debug-log line to the Mac harness through the board (`log <text>`): fire-and-forget, at most
    /// 10 a second, truncated to one write, dropped when the link is busy.
    @discardableResult
    func relayLog(_ text: String) -> Bool {
        guard connected, let transport else { return false }
        let t = now()
        logTimes = logTimes.filter { t - $0 < 1 }
        guard logTimes.count < 10 else { return false }
        let prefix = "\(nextID) log "
        nextID += 1
        var body = text.replacingOccurrences(of: "\n", with: " ")
        while prefix.utf8.count + body.utf8.count > transport.maxWrite && !body.isEmpty { body.removeLast() }
        guard transport.writeIfIdle(prefix + body) else { return false }
        logTimes.append(t)
        return true
    }

    private func fail(_ id: Int, _ error: Error) {
        pending.removeValue(forKey: id)?.resume(throwing: error)
    }

    /// While idle: ping every few seconds, so a board that went away shows as gone within seconds, and nudge
    /// the pointer now and then so the phone does not auto-lock. Runs until cancelled.
    func keepAwake(idle: Double = 25, heartbeat: Double = 2, screenLive: @escaping () -> Bool) async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(heartbeat * 1e9))
            if !connected || now() - beat < heartbeat { continue }
            do {
                // nudge only a phone that is awake and mirroring: there is nothing to keep awake otherwise
                if now() - last > idle && screenLive() {
                    // 219 (219 on the iPad, 12-03 14:02: the owner opened 主人 by hand eight seconds after this nudge,
                    // the nudge taken for an action of Echo's, the change of view for its doing — no hand seen, the chat
                    // looked through under the owner's finger): the nudge leaves no view changed; it is no action
                    let acted = Self.lastActedAt
                    defer { Self.lastActedAt = acted }
                    // held a moment: there and back within one display frame changes no pixel, and the watch needs a
                    // frame now and then on a still screen (VideoFeed.watchable)
                    if Self.onPad(), Self.padPlanOn, !Self.padCalibrating, let p = Self.padPos {
                        // 223 (221 on the iPad, 12-03, its 跟踪速度 at its fastest: out on one curve and back on another
                        // left the pointer a few px off each time, and an hour and a half of it walked the pointer
                        // into the screen's top-left corner): with planned moves the nudge goes out from, and back to,
                        // the place the pointer was first nudged at — each from where it was last seen (202), so
                        // nothing adds up. As far as 「move 8 0」 went before: ~6 px.
                        let d = max(8, Int((6 / PadPlan.width * Double(Self.padSpan.w)).rounded()))
                        if padNudgeHome == nil || acted != padNudgeActed { (padNudgeHome, padNudgeActed) = (p, acted) }
                        var home = padNudgeHome ?? p
                        if abs(home.x - p.x) > Self.padSpan.w / 20 || abs(home.y - p.y) > Self.padSpan.h / 20 {
                            home = p  // moved by something else since: from here
                            padNudgeHome = p
                        }
                        try await send("move \(home.x + d - p.x) \(home.y - p.y)")
                        try await Task.sleep(nanoseconds: 120_000_000)
                        try await send("move \(-d) 0")
                    } else {
                        try await send("move 8 0")  // 4 can send nothing: the board keeps a remainder (4 units a count)
                        try await Task.sleep(nanoseconds: 120_000_000)
                        try await send("move -8 0")
                    }
                    if Self.onPad() { await Self.padAfterNudge?() }  // 202: where it really stopped, by looking
                } else {
                    try await send("ping")
                }
            } catch {
                log("board gone: \(error.localizedDescription)")
            }
        }
    }

    var log: (String) -> Void = { print($0) }
}

func now() -> Double { Date().timeIntervalSince1970 }
