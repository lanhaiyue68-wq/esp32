import Foundation

/// 236 (user 12-08: 「這個插嘴模式，也就之前咱們說的接茬模式。為什么在這個小藍里面顯示的還是灰的點不了。然后就是那個暗號也沒法改，
/// 他默認的就是天王蓋地虎，沒法改」): with the server writing every reply (小藍, always), whether it interjects and what
/// the owner's command codeword is are the server's settings — the ones the owner's 「YOUR_CODEWORD 開啟接茬模式」 changes — and
/// this iPad's own mode and passphrases decide nothing, so they were shown greyed. The page shows and changes the
/// server's instead, over this device's key (指令連線: the server's address and the device key). One place holds them,
/// the server, so the page and the owner's commands never disagree.
@MainActor enum ServerReplyRules {
    struct Rules: Equatable { var interject: Bool; var codewords: [String] }

    /// A call's JSON object; nil when the server was not reached or said no.
    private static func call(_ method: String, _ path: String, _ body: [String: Any]?, base: String, token: String) async -> [String: Any]? {
        guard let got = try? await CloudBridge.http(base: base, token: token, method: method, path: path, body: body),
              got.0 == 200 else { return nil }
        return (try? JSONSerialization.jsonObject(with: got.1)) as? [String: Any]
    }

    /// The two settings out of the server's answers (`{"policy": {"chime_in_enabled": …}}`, `{"config":
    /// {"default_codewords": […]}}`); a server that names no codeword uses YOUR_CODEWORD.
    static func rules(policy: [String: Any]?, codewords: [String: Any]?) -> Rules? {
        guard let p = policy?["policy"] as? [String: Any], let c = codewords?["config"] as? [String: Any] else { return nil }
        let named = (c["default_codewords"] as? [Any] ?? []).compactMap { $0 as? String }
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return Rules(interject: p["chime_in_enabled"] as? Bool ?? true, codewords: named.isEmpty ? ["CHANGE_ME_YOUR_CODEWORD"] : named)
    }

    static func load(base: String, token: String) async -> Rules? {
        let policy = await call("GET", "/api/v1/kernel/policy", nil, base: base, token: token)
        guard policy != nil else { return nil }
        return rules(policy: policy, codewords: await call("GET", "/api/v1/kernel/codewords", nil, base: base, token: token))
    }

    static func set(interject: Bool, base: String, token: String) async -> Bool {
        await call("POST", "/api/v1/kernel/policy", ["chime_in_enabled": interject], base: base, token: token) != nil
    }

    /// Never none: with no codeword the owner could give no command at all.
    static func set(codewords: [String], base: String, token: String) async -> Bool {
        guard !codewords.isEmpty else { return false }
        return await call("POST", "/api/v1/kernel/codewords", ["default_codewords": codewords], base: base, token: token) != nil
    }
}
