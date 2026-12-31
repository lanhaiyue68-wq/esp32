import Foundation

/// 282 (小藍 277, 12-30: signed anew and put over 276, the app came up with every setting at its default — the servers, whom
/// it watches for, the pointer's speed as learned — while the files in Documents were all there): the settings a watch
/// needs, kept beside them as well, and put back when they are found gone. No key, passcode or token is among them (those
/// are in the Keychain, which such an update leaves alone).
enum SettingsKeep {
    static let keys = [WatchSettings.serverOnKey, WatchSettings.serverURLKey, WatchSettings.robotKey, WatchSettings.serverRepliesKey,
                       WatchSettings.weworkOnKey, WatchSettings.weworkURLKey, WatchSettings.weworkCodeKey,
                       WatchSettings.targetsKey, WatchSettings.followKey, WatchSettings.myNamesKey, WatchSettings.onlyListedKey,
                       WatchSettings.handPauseKey, "cloud.enabled", "cloud.server", "cloud.device", PadPlan.tableKey]
    static var file: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("settings-keep.plist") }

    static func save(_ d: UserDefaults = .standard, to url: URL = file) {
        var kept: [String: Any] = [:]
        for k in keys { if let v = d.object(forKey: k) { kept[k] = v } }
        guard !emptied(d), let data = try? PropertyListSerialization.data(fromPropertyList: kept, format: .xml, options: 0) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// Both servers' addresses gone: a watch cannot have been set up so.
    static func emptied(_ d: UserDefaults) -> Bool {
        ["cloud.server", WatchSettings.serverURLKey, WatchSettings.weworkURLKey].allSatisfy { (d.string(forKey: $0) ?? "").isEmpty }
    }

    @discardableResult
    static func restoreIfEmptied(_ d: UserDefaults = .standard, from url: URL = file) -> Int {
        guard emptied(d), let data = try? Data(contentsOf: url),
              let kept = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return 0 }
        let back = keys.filter { kept[$0] != nil && d.object(forKey: $0) == nil }
        for k in back { d.set(kept[k], forKey: k) }
        if !back.isEmpty { DebugLog.write("settings: found emptied; \(back.count) put back from the file kept in Documents") }
        return back.count
    }
}
