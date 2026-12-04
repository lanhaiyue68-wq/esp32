import UIKit

/// 225 (user 12-02 22:40, of the sharing started again by Echo itself: 「在 Echo 自己的頁面上要用 App 收到的滑鼠位置來對準，
/// 不要盲點」 — not done till now: Echo 224 on the iPad, 12-04 02:47Z, brought itself to the front by its banner and clicked
/// the system's 「共享整个屏幕」 0.05 under it — its long move down, unseen, went 9% too far (measured after: +0.578 and
/// +0.571 for +0.529) — and the sheet took the click for a cancel): where the pointer is over Echo's own window, as iPadOS
/// tells the app (a hover), in screen fractions. Known with no screen sharing at all, while Echo is in front.
@MainActor enum PointerHover {
    private(set) static var last: (at: CGPoint, time: Double)?
    private static weak var window: UIWindow?
    private static var recognizer: UIHoverGestureRecognizer?
    private static let target = Target()

    /// On Echo's key window (again when the window is another); true when it is on one.
    @discardableResult
    static func install() -> Bool {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard let w = windows.first(where: \.isKeyWindow) ?? windows.first else { return false }
        if window === w, recognizer != nil { return true }
        if let r = recognizer { r.view?.removeGestureRecognizer(r) }
        let r = UIHoverGestureRecognizer(target: target, action: #selector(Target.hovered(_:)))
        r.cancelsTouchesInView = false
        w.addGestureRecognizer(r)
        (window, recognizer) = (w, r)
        return true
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
