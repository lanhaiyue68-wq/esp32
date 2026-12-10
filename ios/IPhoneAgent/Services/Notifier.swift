import Foundation
import UserNotifications

/// Local notifications for runs: done / failed / needs help / mirroring lost / board disconnected, with
/// actions (Review, Retry, Stop, Continue, Skip, Take over). Tapping one opens the run's review.
@MainActor final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    enum Kind: String { case done, failed, help, takeover, mirroring, board, wifi, install }
    enum Action: String { case review, retry, stop, resume, skip, takeOver }

    /// Called with the action (nil = the notification itself was tapped) and the run id.
    var onAction: ((Action?, String) -> Void)?
    private let center = UNUserNotificationCenter.current()
    static let askedKey = "askedNotifications"

    override init() {
        super.init()
        center.delegate = self
        let review = UNNotificationAction(identifier: Action.review.rawValue, title: String(localized: "Review"),
                                          options: [.foreground])
        let retry = UNNotificationAction(identifier: Action.retry.rawValue, title: String(localized: "Retry"),
                                         options: [.foreground])
        let stop = UNNotificationAction(identifier: Action.stop.rawValue, title: String(localized: "Stop"),
                                        options: [.destructive])
        let resume = UNNotificationAction(identifier: Action.resume.rawValue, title: String(localized: "Continue"))
        let skip = UNNotificationAction(identifier: Action.skip.rawValue, title: String(localized: "Skip step"))
        let takeOver = UNNotificationAction(identifier: Action.takeOver.rawValue, title: String(localized: "Take over"))
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Kind.done.rawValue, actions: [review], intentIdentifiers: []),
            UNNotificationCategory(identifier: Kind.failed.rawValue, actions: [review, retry], intentIdentifiers: []),
            UNNotificationCategory(identifier: Kind.help.rawValue, actions: [takeOver, skip, stop], intentIdentifiers: []),
            UNNotificationCategory(identifier: Kind.takeover.rawValue, actions: [resume, stop], intentIdentifiers: []),
            UNNotificationCategory(identifier: Kind.mirroring.rawValue, actions: [stop, review], intentIdentifiers: []),
            UNNotificationCategory(identifier: Kind.board.rawValue, actions: [stop, review], intentIdentifiers: []),
            UNNotificationCategory(identifier: Kind.wifi.rawValue, actions: [stop, review], intentIdentifiers: []),
        ])
    }

    /// Asked once, on the first Start (with a one-line reason shown by the app first).
    static var asked: Bool { UserDefaults.standard.bool(forKey: askedKey) }

    /// 195 (N79b, Echo 195 11-28 01:26: 「no screen sharing for 20 s; the owner told」 logged, nothing seen on the iPad —
    /// the permission was only ever asked before a run started from Home, never by the watch): asked when it never was;
    /// what iOS allows now, for the log ("allowed", "denied", "not asked").
    func ensurePermission() async -> String {
        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined {
            await requestPermission()
            status = await center.notificationSettings().authorizationStatus
        }
        switch status {
        case .authorized, .provisional, .ephemeral: return "allowed"
        case .denied: return "denied"
        default: return "not asked"
        }
    }

    func requestPermission() async {
        UserDefaults.standard.set(true, forKey: Self.askedKey)
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    /// 218 (Echo 217, 12-02 20:38, the iPad: a reply not sent, the owner told — and the notice's banner came down across
    /// the screen's top, over both windows' title bars, still there 6.3 s on): when this app last posted a notice, and
    /// how long its banner is taken to lie there.
    static var lastPostedAt = 0.0
    static let bannerStays = 10.0
    static func bannerLeft(now: Double = Date().timeIntervalSince1970) -> Double { max(0, bannerStays - (now - lastPostedAt)) }

    /// 245 (Echo 243, 12-10 06:10Z: a reply not sent, the owner told; the notice's body ran on to a second line across
    /// WeChat's title bar, 「字，或发送键变成换行），已清…」, read as the open chat's title — the chat's new line went to
    /// the server as one of a chat so named, whose reply was then searched for, not found, and the search page left open:
    /// eight orders given up, 「微信没有回到会话列表」): a line at a window's top that is part of the notice this app
    /// posted in the last 30 s is no chat's title. The chats a notice names (in 「」) are left out of it, so the chat
    /// itself, open under the notice, is still told by its own title.
    static var lastText = ""
    static func ownText(_ text: String, now: Double = Date().timeIntervalSince1970) -> Bool {
        now - lastPostedAt < 30 && noticeLine(text, of: lastText)
    }
    nonisolated static func noticeLine(_ text: String, of notice: String) -> Bool {
        var said = notice.filter { !$0.isWhitespace }
        while let open = said.range(of: "「"), let close = said.range(of: "」", range: open.upperBound..<said.endIndex) {
            said.removeSubrange(open.lowerBound..<close.upperBound)
        }
        let t = Array(text.filter { !$0.isWhitespace })
        guard t.count >= 4 else { return false }
        let grams = (0...(t.count - 3)).map { String(t[$0..<$0 + 3]) }
        let hits = grams.filter { said.contains($0) }.count
        return Double(hits) >= Double(grams.count) * 0.6
    }

    func post(_ kind: Kind, title: String, body: String, run: String) {
        Self.lastPostedAt = Date().timeIntervalSince1970  // 218
        Self.lastText = title + body  // 245
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = kind.rawValue
        content.userInfo = ["run": run]
        let urgent: Set<Kind> = [.help, .mirroring, .board, .wifi, .install]  // the run waits for the user
        content.sound = urgent.contains(kind) ? .default : nil
        content.interruptionLevel = urgent.contains(kind) ? .timeSensitive : .active
        center.removeDeliveredNotifications(withIdentifiers: [Kind.help.rawValue, Kind.takeover.rawValue])
        center.add(UNNotificationRequest(identifier: kind.rawValue, content: content, trigger: nil))
    }

    func clearHelp() {
        center.removeDeliveredNotifications(withIdentifiers: [Kind.help.rawValue, Kind.takeover.rawValue, Kind.install.rawValue])
    }

    /// The link is back: the "start mirroring / check the board / join Wi-Fi" asks are stale.
    func clearLinkAsks() {
        center.removeDeliveredNotifications(withIdentifiers: [Kind.mirroring.rawValue, Kind.board.rawValue, Kind.wifi.rawValue])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification)
        async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let run = response.notification.request.content.userInfo["run"] as? String ?? ""
        let id = response.actionIdentifier
        let action = id == UNNotificationDefaultActionIdentifier ? nil : Action(rawValue: id)
        await MainActor.run { onAction?(action, run) }
    }
}
