import Foundation

/// 263 (owner 12-18: 「小藍…再多一個功能，就是Claude不在的時候可以充當回復角色」): the kernel's reply lane. While 小藍
/// watches, it keeps asking the kernel for a reply to write (GET …/reply-lane/next, a long poll). The kernel puts one
/// there only when the PC's Claude is not there (composer.py); the page — the chat as 小藍 read it, how the owner
/// talks — is answered by the ChatGPT this iPad is signed in to (PlusChat.looker, as it looks at pictures) and sent
/// back. The kernel reads the answer against the page and decides what is said: nothing is typed from here.
/// Not signed in, not watching, the cloud bridge off: no lane, and the kernel asks DeepSeek.
@MainActor enum ReplyLane {
    struct Job: Equatable {
        let id: String
        let system: String
        let user: String
    }

    /// The job in the kernel's answer; nil: none this time.
    nonisolated static func job(from data: Data) -> Job? {
        guard let d = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let j = d["job"] as? [String: Any],
              let id = j["id"] as? String, !id.isEmpty, let system = j["system"] as? String, let user = j["user"] as? String,
              !user.isEmpty else { return nil }
        return Job(id: id, system: system, user: user)
    }

    static func run(cloud: @escaping @MainActor () -> CloudBridge?, watching: @escaping @MainActor () -> Bool) async {
        while !Task.isCancelled {
            guard watching(), let c = cloud(), c.enabled, c.configured, let codex = PlusChat.looker() else {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                continue
            }
            await once(server: c.server, token: c.token, device: c.device, codex: codex)
        }
    }

    private static func once(server: String, token: String, device: String, codex: ChatModel) async {
        let base = "/api/v1/devices/" + CloudBridge.escaped(device) + "/reply-lane"
        do {
            let (code, data) = try await CloudBridge.http(base: server, token: token, method: "GET", path: base + "/next?wait=10", body: nil)
            guard code == 200 else {  // a kernel without the lane (404), or not this device's: asked again in half a minute
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                return
            }
            guard let job = job(from: data) else { return }
            let began = Date()
            let path = base + "/" + CloudBridge.escaped(job.id)
            Task { _ = try? await CloudBridge.http(base: server, token: token, method: "POST", path: path, body: ["ack": true]) }
            var answer = ""
            var failed = ""
            do {
                answer = try await codex.chat(system: job.system, text: job.user, image: nil, maxTokens: 500, temperature: 0.3).text
            } catch {
                failed = String(error.localizedDescription.prefix(60))
            }
            let ms = Int(Date().timeIntervalSince(began) * 1000)
            _ = try? await CloudBridge.http(base: server, token: token, method: "POST", path: path,
                                            body: ["answer": answer, "ms": ms, "model": codex.model, "error": failed])
            DebugLog.write("reply lane: \(codex.model) wrote a reply in \(ms) ms" + (answer.isEmpty ? " (nothing: \(failed))" : ""))
        } catch {
            try? await Task.sleep(nanoseconds: 3_000_000_000)  // the network, the kernel restarting
        }
    }
}
