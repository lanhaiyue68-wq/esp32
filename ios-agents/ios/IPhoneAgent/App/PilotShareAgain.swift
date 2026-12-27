import UIKit

/// 267 (owner 12-27: 「大藍這邊有沒有加上這種斷線，能夠自己啟動？不能光小蘭加呀」; Pilot 257 on his iPhone was started anew by
/// iOS seven times in eight days, and each time the whole-screen sharing was gone till he opened the app and shared again
/// by hand). Measured on that iPhone the same evening: the app stopped, its board's keys alone (Home, Search, 「pilot」,
/// Return twice: `rescue go`, v46) brought it to the front in 10 s, also when iOS had not started it again; the
/// system's sheet opened, and one click by the board's corner and two moves, nothing looked at, landed on its button
/// within 1 % eight times of eight; 21 s from the stop to the sharing.
///
/// Only a sharing that was on when the app went away is started again; one that ended while the app ran is the user's.
/// A sheet is clicked once and never again: once shared, its 停止分享 lies where its button was.
enum ShareAgain {
    static let wantedKey = "pilotShareWantedV1", spotKey = "pilotShareSpotV1"
    enum Step: Equatable { case wait, front, share }

    /// What is done `elapsed` seconds after a relaunch that found the sharing gone. `sheet`: the system's sheet is up.
    static func step(elapsed: Double, board: Bool, calibrated: Bool, state: UIApplication.State, sheet: Bool,
                     fronts: Int, sinceFront: Double, shares: Int, sinceShare: Double) -> Step {
        guard board, !sheet else { return .wait }
        switch state {
        case .active: return calibrated && elapsed >= 4 && shares < 3 && sinceShare >= 20 ? .share : .wait
        case .background: return elapsed >= 8 && fronts < 3 && sinceFront >= 45 ? .front : .wait
        default: return .wait  // something of the system's is over it
        }
    }

    /// Where the click goes, in the board's own units from the corner, across and then down, as measured on the owner's
    /// iPhone 13 mini: the button's middle, 0.50 0.59 of the screen (138 360 ended at 0.467 0.622, 148 342 at 0.523 0.563).
    static var spot: (x: Int, y: Int) {
        guard let a = UserDefaults.standard.array(forKey: spotKey) as? [Int], a.count == 2 else { return (144, 351) }
        return (a[0], a[1])
    }
    static func note(sharing: Bool, in d: UserDefaults = .standard) { d.set(sharing, forKey: wantedKey) }
}

extension AppModel {
    func shareAgainAfterRelaunch() {
        #if !XIAOLAN
        guard !MockMode.on, feed.isNative, UserDefaults.standard.bool(forKey: ShareAgain.wantedKey) else { return }
        DebugLog.write("share: was on when the app went away; started again once the board is there and Pilot is in front")
        Task { @MainActor [weak self] in
            let began = now()
            var fronts = 0, shares = 0, frontAt = 0.0, shareAt = 0.0
            while now() - began < 12 * 3600 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self, !self.feed.sharingActive else { return }
                switch ShareAgain.step(elapsed: now() - began, board: self.board.connected, calibrated: self.pointer.calibrated,
                                       state: UIApplication.shared.applicationState, sheet: self.feed.requestingSharing,
                                       fronts: fronts, sinceFront: now() - frontAt, shares: shares, sinceShare: now() - shareAt) {
                case .wait: continue
                case .front:
                    fronts += 1
                    frontAt = now()
                    let said = await self.board.commands.rescueGo()
                    DebugLog.write("share: behind another app; the board asked to bring Pilot to the front (try \(fronts)): \(said)")
                case .share:
                    shares += 1
                    shareAt = now()
                    DebugLog.write("share: try \(shares): \(await self.shareUnseen() ? "shared again" : "not shared")")
                }
            }
        }
        #endif
    }

    /// The system's sheet and one click on its button, then the sheet put away by a click beside it.
    private func shareUnseen() async -> Bool {
        feed.startNativeSharing()
        try? await Task.sleep(nanoseconds: 2_600_000_000)
        guard feed.requestingSharing else { return feed.sharingActive }  // answered by a hand meanwhile, or refused
        do { try await pointer.clickUnseen(ShareAgain.spot.x, ShareAgain.spot.y) } catch {
            DebugLog.write("share: not clicked: \(error.localizedDescription)")
        }
        for _ in 0..<20 where !feed.sharingActive { try? await Task.sleep(nanoseconds: 200_000_000) }
        guard feed.sharingActive else {
            feed.stopNativeSharing()  // the next try opens a new sheet
            return false
        }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        if UIApplication.shared.applicationState != .active { try? await pointer.tap(0.5, 0.8, aim: true) }
        return true
    }
}
