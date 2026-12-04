import UIKit

/// 225 (user 12-02 22:40, of the sharing started again by Echo itself: 「在 Echo 自己的頁面上要用 App 收到的滑鼠位置來對準，
/// 不要盲點」 — not done till now: Echo 224 on the iPad, 12-04 02:47Z, brought itself to the front by its banner and clicked
/// the system's 「共享整个屏幕」 0.05 under it — its long move down, unseen, went 9% too far (measured after: +0.578 and
/// +0.571 for +0.529) — and the sheet took the click for a cancel): where the pointer is over Echo's own window, as iPadOS
/// tells the app (a hover), in screen fractions. Known with no screen sharing at all, while Echo is in front.
/// 227 (226 on the iPad 12-04 04:48–04:50Z: the hover told the place well with Echo just started — (0.4975, 0.5645) for
/// a pointer seen at (0.499, 0.564) — but after Echo had been behind WeChat and WeCom and came back, its window told
/// nothing more, all three tries): a recognizer on every window Echo has, put on again on each call if it is gone.
@MainActor enum PointerHover {
    private(set) static var last: (at: CGPoint, time: Double)?
    private static let target = Target()
    static let name = "PointerHover"

    /// On every window of Echo's scenes (a window without one gets one); true when there is a window at all.
    @discardableResult
    static func install() -> Bool {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        for w in windows where !(w.gestureRecognizers ?? []).contains(where: { $0.name == name && $0.isEnabled }) {
            let r = UIHoverGestureRecognizer(target: target, action: #selector(Target.hovered(_:)))
            r.name = name
            r.cancelsTouchesInView = false
            w.addGestureRecognizer(r)
        }
        return !windows.isEmpty
    }

    /// 227: for the log when the window told nothing — the app's state and its windows.
    static func describe() -> String {
        let state: String
        switch UIApplication.shared.applicationState {
        case .active: state = "active"
        case .inactive: state = "inactive"
        default: state = "background"
        }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap(\.windows)
        let shown = windows.map { w -> String in
            let r = (w.gestureRecognizers ?? []).filter { $0.name == name }.count
            return "\(type(of: w))\(w.isKeyWindow ? " key" : "")\(w.isHidden ? " hidden" : "") \(Int(w.frame.width))x\(Int(w.frame.height)) r\(r)"
        }
        return "app \(state), \(scenes.count) scene(s): " + shown.joined(separator: "; ")
    }

    /// A hover's place on the window, as a fraction of the screen the window is on.
    static func fraction(_ p: CGPoint, screen: CGSize) -> CGPoint? {
        guard screen.width > 0, screen.height > 0 else { return nil }
        return CGPoint(x: p.x / screen.width, y: p.y / screen.height)
    }

    static func note(_ p: CGPoint, at time: Double = Date().timeIntervalSince1970) { last = (p, time) }

    /// Where the pointer was over Echo's window, told at `time` or after; nil: not since (not over Echo's window).
    static func since(_ time: Double) -> CGPoint? {
        guard let l = last, l.time >= time else { return nil }
        return l.at
    }

    final class Target: NSObject {
        @objc func hovered(_ r: UIHoverGestureRecognizer) {
            guard r.state == .began || r.state == .changed, let w = r.view as? UIWindow else { return }
            let screen = w.windowScene?.screen ?? UIScreen.main
            let p = w.convert(r.location(in: w), to: screen.coordinateSpace)
            MainActor.assumeIsolated {
                if let f = PointerHover.fraction(p, screen: screen.bounds.size) { PointerHover.note(f) }
            }
        }
    }
}
