import Foundation
import CryptoKit

/// The title "群聊(5)" is neither a destination nor a conversation identifier.
/// Keep only digests of sufficiently distinctive, non-self messages for revalidation.
struct GroupRoute: Codable, Equatable {
    let conversationKey: String
    let listDisplayName: String
    let memberCount: Int
    let anchors: [String]

    static func generic(_ name: String) -> Bool {
        ["群聊", "群組聊天", "群组聊天", "Group Chat"].contains(name.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    private static func count(_ title: String) -> Int? {
        let t = WatchOCR.titled(title)
        guard t.group, generic(t.name), let i = title.lastIndex(where: { $0 == "(" || $0 == "（" }) else { return nil }
        return Int(title[title.index(after: i)...].prefix(while: { $0.isNumber }))
    }
    private static func hashes(_ lines: [WatchReport.Line]) -> [String] {
        lines.suffix(24).compactMap { l -> String? in
            let who = l.sender.filter { !$0.isWhitespace }
            let body = l.text.filter { !$0.isWhitespace }
            guard !l.mine, !who.isEmpty, body.count >= 6, !body.hasPrefix("["),
                  !body.hasPrefix("【"), !body.hasPrefix("（引用") else { return nil }
            let data = Data((who + "\u{0}" + body).utf8)
            return SHA256.hash(data: data).prefix(16).map { String(format: "%02x", $0) }.joined()
        }
    }
    static func make(title: String, list: String?, lines: [WatchReport.Line], previous: [GroupRoute]) -> GroupRoute? {
        guard let n = count(title), n >= 2 else { return nil }
        let h = Array(hashes(lines).suffix(6))
        guard !h.isEmpty else { return nil }
        let candidates = previous.filter { old in
            old.memberCount == n && (list == nil || list == old.listDisplayName)
                && !Set(old.anchors).isDisjoint(with: h)
        }
        guard Set(candidates.map(\.conversationKey)).count <= 1,
              let label = list ?? candidates.first?.listDisplayName,
              !generic(label), (2...128).contains(label.count) else { return nil }
        return GroupRoute(conversationKey: candidates.first?.conversationKey ?? UUID().uuidString,
                          listDisplayName: label, memberCount: n, anchors: h)
    }
    func matches(title: String, lines: [WatchReport.Line]) -> Bool {
        Self.count(title) == memberCount && !Set(anchors).isDisjoint(with: Self.hashes(lines))
    }
    func unique(in names: [String]) -> Bool { names.filter { $0 == listDisplayName }.count == 1 }
    var encoded: String {
        guard let data = try? JSONEncoder().encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
    static func decode(_ value: String) -> GroupRoute? {
        guard value.utf8.count < 4096, let r = try? JSONDecoder().decode(GroupRoute.self, from: Data(value.utf8)),
              UUID(uuidString: r.conversationKey) != nil, (2...128).contains(r.listDisplayName.count),
              !generic(r.listDisplayName), r.memberCount >= 2, (1...6).contains(r.anchors.count),
              r.anchors.allSatisfy({ $0.count == 32 && $0.allSatisfy(\.isHexDigit) }) else { return nil }
        return r
    }
}

/// Per logical delivery, shared by the WebSocket and heartbeat transports.
/// Store intent before typing. A crash after this point cannot trigger a blind resend.
@MainActor final class RelayLedger {
    enum Decision: Equatable { case send, confirmed, unknown }
    static let shared = RelayLedger(store: .standard)
    private let store: UserDefaults
    private let key = "echo.relay.v258"
    init(store: UserDefaults) { self.store = store }
    private func update(_ id: String, value: Double?) {
        var entries = store.dictionary(forKey: key) as? [String: Double] ?? [:]
        entries[id] = value
        if entries.count > 2048 {
            for old in entries.sorted(by: { abs($0.value) < abs($1.value) }).prefix(entries.count - 2048) {
                entries.removeValue(forKey: old.key)
            }
        }
        store.set(entries, forKey: key)
    }
    func prior(_ id: String) -> Decision {
        if id.isEmpty { return .send }
        if let prior = (store.dictionary(forKey: key) as? [String: Double])?[id] {
            return prior > 0 ? .confirmed : .unknown
        }
        return .send
    }
    func begin(_ id: String) -> Decision {
        let existing = prior(id)
        guard !id.isEmpty, existing == .send else { return existing }
        update(id, value: -Date().timeIntervalSince1970)
        return .send
    }
    func finish(_ id: String, sent: Bool, typed: Bool) {
        guard !id.isEmpty else { return }
        if sent { update(id, value: Date().timeIntervalSince1970) }
        else if !typed { update(id, value: nil) }
    }
}
