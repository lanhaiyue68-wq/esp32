import Foundation

/// 282 (小藍 277, 12-30: signed anew and put over 276, the app came up with every setting at its default — the servers, whom
/// it watches for, the pointer's speed as learned — while the files in Documents were all there): the settings a watch
/// needs, kept beside them as well, and put back when they are found gone. No key, passcode or token is among them (those
/// are in the Keychain, which such an update leaves alone).
///
/// 283 (小藍 282: the same update had taken the model's name and address too, and nobody put them back: no picture and no
/// video looked at for twenty hours — 「Choose a vision model」 — and codex asked first, half a minute each time, for a
/// setting back at its default): those are kept as well; a setting is put back whenever it alone is gone; and one gone is
/// not dropped from the file by the next save. The key itself stays in the Keychain, untouched.
enum SettingsKeep {
    static let keys = [WatchSettings.serverOnKey, WatchSettings.serverURLKey, WatchSettings.robotKey, WatchSettings.serverRepliesKey,
                       WatchSettings.weworkOnKey, WatchSettings.weworkURLKey, WatchSettings.weworkCodeKey,
                       WatchSettings.targetsKey, WatchSettings.followKey, WatchSettings.myNamesKey, WatchSettings.onlyListedKey,
                       WatchSettings.handPauseKey, "cloud.enabled", "cloud.server", "cloud.device", PadPlan.tableKey,
                       "modelProvider", "baseURL", "model", "plannerModel", "actorModel", "extraBody",
                       LeadModel.key, LeadModel.plannerKey]
    static var file: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("settings-keep2.plist") }

    private static func kept(_ url: URL) -> [String: Any] {
        guard let data = try? Data(contentsOf: url) else { return [:] }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]) ?? [:]
    }

    static func save(_ d: UserDefaults = .standard, to url: URL = file) {
        var all = kept(url)
        for k in keys { if let v = d.object(forKey: k) { all[k] = v } }
        guard !all.isEmpty, let data = try? PropertyListSerialization.data(fromPropertyList: all, format: .xml, options: 0) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// Every setting kept that the app no longer has at all (one set to nothing by hand is there, and empty: left so).
    @discardableResult
    static func restoreMissing(_ d: UserDefaults = .standard, from url: URL = file) -> Int {
        let all = kept(url), back = keys.filter { all[$0] != nil && d.object(forKey: $0) == nil }
        for k in back { d.set(all[k], forKey: k) }
        if !back.isEmpty { DebugLog.write("settings: gone and put back from the file kept in Documents: \(back.joined(separator: ", "))") }
        return back.count
    }
}
