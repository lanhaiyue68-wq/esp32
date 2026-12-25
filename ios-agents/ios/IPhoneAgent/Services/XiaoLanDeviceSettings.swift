import Foundation

/// 246 (user 12-11: 「主人有最高權限可以一句話改任何設置吧，就不用在設備上自己設置了」): the settings that live on this
/// iPad, not on the server, changed by the server's order 391 when the owner says so in a message with the codeword
/// (「YOUR_CODEWORD 别守个人微信了」, 「YOUR_CODEWORD 手动操作停一分钟」). The server reads the owner's words; this only writes what it
/// was sent, each value checked. The settings page shows the change at once (its fields are bound to the same keys).
/// Who the owner is and the server's link are not among them.
enum XiaoLanDeviceSettings {
    static let order = 391
    /// The choices of 「有人手動操作時」 on the settings page (seconds, 0: no pause).
    static let handPauses = [0, 15, 30, 60, 120]

    struct Result: Equatable { var changed: [String]; var refused: [String] }

    private static func flag(_ v: Any?) -> Bool? {
        guard let v, CFGetTypeID(v as CFTypeRef) == CFBooleanGetTypeID() else { return nil }
        return v as? Bool
    }

    private static func number(_ v: Any?) -> Double? {
        guard let v, flag(v) == nil else { return nil }
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s.trimmingCharacters(in: .whitespaces)) }
        return nil
    }

    /// The order's "settings" written to `d`: what changed and what was refused, in words for the owner (Simplified:
    /// they go back into WeChat). Nothing is written when the two apps would both be left unwatched — the owner's
    /// own messages would then never be read again.
    static func apply(_ settings: [String: Any], to d: UserDefaults = .standard) -> Result {
        var result = Result(changed: [], refused: [])
        var wechatOff = d.bool(forKey: WatchSettings.wechatOffKey), weworkOn = d.bool(forKey: WatchSettings.weworkOnKey)
        var writes: [(String, Any)] = []
        for key in settings.keys.sorted() {
            let v = settings[key]
            switch key {
            case "wechat_watch":
                guard let on = flag(v) else { result.refused.append("守候个人微信：要说开还是关"); continue }
                wechatOff = !on
                writes.append((WatchSettings.wechatOffKey, !on))
                result.changed.append("守候个人微信：\(on ? "开" : "暂停")")
            case "wework_watch":
                guard let on = flag(v) else { result.refused.append("守候企业微信：要说开还是关"); continue }
                weworkOn = on
                writes.append((WatchSettings.weworkOnKey, on))
                result.changed.append("守候企业微信：\(on ? "开" : "关")")
            case "hand_pause_s":
                guard let s = number(v), s >= 0 else { result.refused.append("有人手动操作时暂停几秒：没看懂"); continue }
                let near = handPauses.min { abs(Double($0) - s) < abs(Double($1) - s) } ?? 30
                writes.append((WatchSettings.handPauseKey, near))
                result.changed.append(near == 0 ? "有人手动操作时：不暂停" : "有人手动操作时：暂停，画面停 \(near) 秒后接着守")
            case "my_names":
                let typed: [String]
                if let list = v as? [Any] { typed = list.compactMap { $0 as? String } } else if let s = v as? String { typed = [s] } else { typed = [] }
                let names = WatchSettings.lines(typed.joined(separator: "\n")).filter { $0.count <= 30 }
                guard !names.isEmpty else { result.refused.append("我在微信里的名字：不能清空（别人@我就认不出了）"); continue }
                writes.append((WatchSettings.myNamesKey, names.joined(separator: "\n")))
                result.changed.append("我在微信里的名字：\(names.joined(separator: "、"))")
            default:
                result.refused.append("「\(key)」这一项小蓝上没有")
            }
        }
        if wechatOff, !weworkOn, !writes.isEmpty {
            return Result(changed: [], refused: ["个人微信和企业微信至少要守一个，不然你的消息我也收不到；这次没改"])
        }
        for (k, v) in writes { d.set(v, forKey: k) }
        return result
    }

    /// The order's packet item (its "settings" object) applied; nothing readable: refused.
    static func apply(raw: String, to d: UserDefaults = .standard) -> Result {
        guard let item = (try? JSONSerialization.jsonObject(with: Data(raw.utf8))) as? [String: Any],
              let settings = item["settings"] as? [String: Any], !settings.isEmpty else {
            return Result(changed: [], refused: ["设置指令里没有要改的内容"])
        }
        return apply(settings, to: d)
    }
}
