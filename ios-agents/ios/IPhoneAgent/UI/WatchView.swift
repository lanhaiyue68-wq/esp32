import SwiftUI

/// WeChat watch settings and the start / stop button (WatchMode.swift). Everything is kept on this iPhone.
struct WatchView: View {
    @ObservedObject var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage(WatchSettings.onlyListedKey) private var onlyListed = true
    @AppStorage(WatchSettings.targetsKey) private var targets = ""
    @AppStorage(WatchSettings.interjectKey) private var interject = false
    @AppStorage(WatchSettings.sendersKey) private var senders = ""
    @AppStorage(WatchSettings.phoneTasksKey) private var phoneTasks = false
    @AppStorage(WatchSettings.passphrasesKey) private var passphrases = WatchSettings.defaultPassphrase
    @AppStorage(WatchSettings.myNamesKey) private var myNames = ""
    @AppStorage(WatchSettings.instructionKey) private var instruction = WatchSettings.defaultInstruction
    @AppStorage(WatchSettings.fallbackKey) private var fallback = WatchSettings.defaultFallback
    @AppStorage(WatchSettings.knowledgeKey) private var knowledge = ""
    @AppStorage(WatchSettings.knowledgeFromComputerKey) private var fromComputer = false
    @AppStorage(WatchSettings.computerURLKey) private var computerURL = ""
    @AppStorage(WatchSettings.computerTokenKey) private var computerToken = ""
    @AppStorage(WatchSettings.computerFilesKey) private var computerChosen = ""
    @AppStorage(WatchSettings.serverOnKey) private var serverOn = false
    @AppStorage(WatchSettings.serverURLKey) private var serverURL = ""
    @AppStorage(WatchSettings.robotKey) private var robot = WatchSettings.defaultRobot
    @AppStorage(WatchSettings.weworkOnKey) private var weworkOn = false
    @AppStorage(WatchSettings.weworkURLKey) private var weworkURL = ""
    @AppStorage(WatchSettings.weworkCodeKey) private var weworkCode = ""
    @AppStorage(WatchSettings.serverRepliesKey) private var serverReplies = false
    @AppStorage(WatchSettings.privateWordsKey) private var privateWords = ""
    @AppStorage(WatchSettings.blockNumbersKey) private var blockNumbers = true
    @AppStorage(WatchSettings.intervalKey) private var interval = 5
    @AppStorage(WatchSettings.followKey) private var follow = ""
    @AppStorage(WatchSettings.lookTasksKey) private var lookTasks = true
    @AppStorage(WatchSettings.checkIDKey) private var checkID = false
    @AppStorage(WatchSettings.ownerIDKey) private var ownerID = ""
    @AppStorage(OwnerTools.reposKey) private var repos = ""
    @AppStorage(OwnerTools.endpointsKey) private var endpoints = ""
    @AppStorage("captureAudioV1") private var captureAudio = true
    @State private var githubToken = OwnerTools.githubToken
    @State private var apiToken = OwnerTools.apiToken
    @State private var ownerPIN = WatchSettings.ownerPIN
    @State private var files: [String] = []
    @State private var computerFiles: [ComputerKnowledge.File] = []
    @State private var computerProblem: String?
    @State private var loadingComputer = false
    @State private var problem: String?
    @State private var summary: String?
    @State private var summarizing = false
    /// 236: the server's own mode and codewords, when the server writes the replies (ServerReplyRules)
    @State private var serverRules: ServerReplyRules.Rules?
    @State private var serverWords = ""
    @State private var serverRulesNote = "正在读取服务器上的设置…"
    @State private var savingWords = false

    var body: some View {
        NavigationStack {
            Form {
                controls
                Section {
                    Toggle("Only these chats", isOn: $onlyListed)
                    TextField("Chat or group names, one per line", text: $targets, axis: .vertical)
                        .lineLimit(3...8)
                } header: {
                    Text("Which Chats to Read")
                } footer: {
                    // build98 (user 11-09): a red mark opens any chat; only the listed ones get replies and tasks.
                    Text(onlyListed ? "这里列出的会话和群：有红色未读数字或免打扰的小红点就打开，可以回复、执行任务。其他会话有红色标记也会打开，但只读，不回复。公众号、服务通知除外。"
                                    : "所有私聊都会读、也会回复；这里列出的群可以回复、执行任务，其他群只读，不回复。公众号、服务通知除外。")
                }
                followSection
                triggers
                ownerSections
                Section {
                    Toggle("Allow phone tasks from WeChat", isOn: $phoneTasks)
                        .disabled(serverOn && serverReplies)
                    if phoneTasks {
                        SecureField("Phone task passcode", text: $ownerPIN)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onChange(of: ownerPIN) { _, value in WatchSettings.ownerPIN = value }
                    }
                    if phoneTasks && (WatchSettings.lines(senders).isEmpty || WatchSettings.lines(targets).isEmpty) {
                        Text("List both a chat and its permitted sender before phone tasks can run.")
                            .font(.footnote).foregroundStyle(.orange)
                    }
                    if phoneTasks && ownerPIN.trimmingCharacters(in: .whitespacesAndNewlines).count < 4 {
                        Text("Set a passcode of at least 4 characters before phone tasks can run.")
                            .font(.footnote).foregroundStyle(.orange)
                    }
                } header: {
                    Text("Phone Tasks")
                } footer: {
                    Text("Only a private chat listed in both lists can give phone tasks, and the message must contain the passcode; a group message starts one only with “群里核对微信号” on, the sender's WeChat ID matching and a passphrase in the message, because anyone can copy a nickname there. The passcode stays in this iPhone's Keychain and is removed before anything is read or replied. Give the owner a unique remark in WeChat. ChatTool reply mode does not run phone tasks.")
                }
                Section("How to Reply") {
                    TextField("How replies should sound", text: $instruction, axis: .vertical)
                        .lineLimit(2...8)
                    TextField("Reply when the knowledge base has no answer", text: $fallback, axis: .vertical)
                        .lineLimit(1...4)
                }
                knowledgeSection
                chatToolSection
                Section {
                    Toggle("Block phone, ID and bank card numbers and emails", isOn: $blockNumbers)
                    TextField("Never send these (one per line): names, addresses…", text: $privateWords, axis: .vertical)
                        .lineLimit(2...6)
                } header: {
                    Text("Privacy")
                } footer: {
                    Text("Checked before anything is typed, ChatTool's replies included: a reply that contains them is stopped and rewritten, never sent.")
                }
                readLogSection
                Section {
                    Stepper(value: $interval, in: 1...60) { Text("Check at least every \(interval) min") }
                } footer: {
                    Text("A change on WeChat starts a check at once; this is the safety net.")
                }
            }
            .navigationTitle("WeChat Watch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task {
                files = KnowledgeBase.files()
                if fromComputer && computerFiles.isEmpty { await loadComputerFiles() }
            }
        }
    }

    private var controls: some View {
        Section {
            if app.watching || !app.watchStatus.isEmpty {
                Label(app.watchStatus, systemImage: app.watching ? "eye" : "eye.slash")
                if app.watching { Text("Read \(app.watchRead) messages so far").font(.footnote).foregroundStyle(.secondary) }
            }
            Button(role: app.watching ? .destructive : nil) {
                if app.watching {
                    Task { await app.stopAgent() }  // ends the watch and any check under way
                } else {
                    problem = app.startWatch()
                    if problem == nil { dismiss() }
                }
            } label: {
                Label(app.watching ? "Stop Watching" : "Start Watching", systemImage: app.watching ? "stop.fill" : "eye.fill")
            }
            if let problem { Text(verbatim: problem).foregroundStyle(.red) }
        } footer: {
            Text(app.feed.isNative
                 ? "监听期间保持整屏共享和手机解锁。等待本身不调用模型，只在微信变化或定期检查时请求模型。"
                 : "While watching, leave this iPhone to the agent and keep Screen Mirroring on. Waiting costs nothing; the model is asked only when WeChat changes or at the regular check.")
        }
    }

    private var followSection: some View {
        Section {
            TextField("群名，一行一个", text: $follow, axis: .vertical)
                .lineLimit(2...6)
        } header: {
            Text(verbatim: "自动盯着的群")
        } footer: {
            Text(verbatim: "这里的群有新消息就读进来存好，不回复。之后问“这个群今天聊了什么”，就从存好的记录总结。")
        }
    }

    private var ownerSections: some View {
        Group {
            Section {
                Toggle("看图、看视频、读链接、总结（只读任务）", isOn: $lookTasks)
                Toggle("听视频的声音（口播文案）", isOn: $captureAudio)
                Toggle("群里核对微信号", isOn: $checkID)
                if checkID {
                    TextField("主人的微信号", text: $ownerID)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            } header: {
                Text(verbatim: "主人任务")
            } footer: {
                Text(verbatim: "只读任务：名单里的人私聊发图片、视频、链接，或在群里@你、带暗号说要看什么，就去看、去听、去总结，不发送也不修改任何东西。名字按这台手机看到的算，给主人设一个别人看不到的备注最安全。打开“群里核对微信号”后，群里的任务会先点开对方头像核对微信号：对上了才做；再带上暗号，就和私聊带口令一样什么都能做。改了“听视频的声音”要重新共享屏幕才生效。")
            }
            Section {
                SecureField("GitHub 访问令牌", text: $githubToken)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .onChange(of: githubToken) { _, value in Keychain.set(value.trimmingCharacters(in: .whitespacesAndNewlines), for: OwnerTools.githubTokenAccount) }
                TextField("GitHub 仓库（owner/name），一行一个", text: $repos, axis: .vertical)
                    .lineLimit(1...5).textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("服务器接口，一行一个：名称 | GET 或 POST | 网址 | 说明", text: $endpoints, axis: .vertical)
                    .lineLimit(1...6).textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("服务器接口的令牌（Bearer）", text: $apiToken)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .onChange(of: apiToken) { _, value in Keychain.set(value.trimmingCharacters(in: .whitespacesAndNewlines), for: OwnerTools.apiTokenAccount) }
            } header: {
                Text(verbatim: "工具（主人专用）")
            } footer: {
                Text(verbatim: "主人可以让它查这些 GitHub 仓库（搜代码、读文件、看编译和提交），或调用这里列出的服务器接口。只有证明是主人才能用：私聊带口令，或群里带暗号并通过微信号核对。不是 GET 的接口会改东西，要再回“确认”才执行。令牌只存在这台 iPhone 的钥匙串里。")
            }
        }
    }

    /// 236: the server writes the replies — 小藍 always (WatchSettings.serverReplies), whatever the switch under
    /// 「Computer (ChatTool)」 says (off on a new iPad, where this page then showed the iPad's own mode and passphrase,
    /// which decide nothing there).
    private var serverDecides: Bool {
        #if XIAOLAN
        return true
        #else
        return serverReplies
        #endif
    }
    private var modeBinding: Binding<Bool> {
        serverDecides ? Binding(get: { serverRules?.interject ?? false }, set: { setServerInterject($0) }) : $interject
    }
    private var wordsBinding: Binding<String> { serverDecides ? $serverWords : $passphrases }
    /// The server's codewords as typed differ from the ones it has, and are not none: the save button shows.
    private var wordsChanged: Bool {
        guard serverDecides, let rules = serverRules else { return false }
        let typed = WatchSettings.lines(serverWords)
        return !typed.isEmpty && typed != rules.codewords
    }

    private var triggers: some View {
        Section {
            // 236 (user 12-08: 「插嘴模式…為什么在這個小藍里面顯示的還是灰的點不了」): the server writes the replies, so the
            // mode shown and changed is the server's (its 接茬模式), not this iPad's own, which decides nothing then
            Picker("Mode", selection: modeBinding) {
                Text("Reply only when triggered").tag(false)
                Text("Interject").tag(true)
            }
            .disabled(serverDecides && serverRules == nil)
            // 198 (user 11-28: 「我在微信裡的名字…是灰的填不了」): the server replies, but whether a line @s this account is
            // still told by these names (its atMe), so they stay editable
            TextField("My name in WeChat, as people @ me (one per line)", text: $myNames, axis: .vertical)
                .lineLimit(1...4)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            TextField("Whitelist: who may trigger a reply, one per line (empty: anyone)", text: $senders, axis: .vertical)
                .lineLimit(2...6)
                .disabled(serverDecides)
            // 236 (user 12-08: 「那個暗號也沒法改，他默認的就是天王蓋地虎」): the server's command codeword (YOUR_CODEWORD), not this
            // iPad's own passphrase; saved by its button, so a half-typed one is never sent
            TextField("Passphrases, one per line (“@我” means when you @ this account)", text: wordsBinding, axis: .vertical)
                .lineLimit(1...4)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .disabled(serverDecides && serverRules == nil)
            if wordsChanged {
                Button { saveServerWords() } label: { Text(verbatim: savingWords ? "正在保存…" : "保存暗号") }
                    .disabled(savingWords)
            }
        } header: {
            Text("When to Reply")
        } footer: {
            if serverDecides {
                Text(verbatim: serverRules == nil ? serverRulesNote
                     : "回复由服务器决定，模式和暗号是服务器上的设置：模式＝接茬模式；暗号＝主人下指令时放在最前面的那个词（例如「YOUR_CODEWORD 开启接茬模式」）。在微信里用暗号改的也是这同一份。\(serverRulesNote.isEmpty ? "" : "\n" + serverRulesNote)")
            } else {
                Text(interject
                     ? "A whitelisted person who @mentions you or says a passphrase gets a reply. Besides that, small talk may get one short, light remark; never on money, promises, privacy or work."
                     : "Only a whitelisted person who @mentions you or says a passphrase gets a reply. Everything else is only read and kept, so the agent learns the chat.")
            }
        }
        .task(id: serverDecides) { await loadServerRules() }
    }

    /// 236: the server's mode and codewords, read over this device's key (指令連線).
    private func loadServerRules() async {
        guard serverDecides else { return }
        let base = app.cloud.server.trimmingCharacters(in: .whitespaces), token = app.cloud.token
        guard !base.isEmpty, !token.isEmpty else {
            serverRulesNote = "要在这里改模式和暗号，先在「指令连线」里填好服务器地址和这台设备的密钥。"
            return
        }
        guard let rules = await ServerReplyRules.load(base: base, token: token) else {
            serverRulesNote = "没连上服务器，模式和暗号暂时改不了。"
            return
        }
        serverRules = rules
        serverWords = rules.codewords.joined(separator: "\n")
        serverRulesNote = ""
    }

    private func setServerInterject(_ on: Bool) {
        guard let rules = serverRules, rules.interject != on else { return }
        serverRules?.interject = on
        let base = app.cloud.server.trimmingCharacters(in: .whitespaces), token = app.cloud.token
        Task {
            if await ServerReplyRules.set(interject: on, base: base, token: token) {
                serverRulesNote = ""
            } else {
                serverRules?.interject = !on
                serverRulesNote = "模式没改成：没连上服务器。"
            }
        }
    }

    private func saveServerWords() {
        let words = WatchSettings.lines(serverWords)
        guard serverRules != nil, !words.isEmpty, !savingWords else { return }
        savingWords = true
        let base = app.cloud.server.trimmingCharacters(in: .whitespaces), token = app.cloud.token
        Task {
            if await ServerReplyRules.set(codewords: words, base: base, token: token) {
                serverRules?.codewords = words
                serverWords = words.joined(separator: "\n")
                serverRulesNote = ""
            } else {
                serverRulesNote = "暗号没保存：没连上服务器。"
            }
            savingWords = false
        }
    }

    private var knowledgeSection: some View {
        Section {
            Picker("Source", selection: $fromComputer) {
                Text("Files on this iPhone").tag(false)
                Text("My computer").tag(true)
            }
            if fromComputer {
                TextField("Computer address, like http://192.168.31.85:8882", text: $computerURL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                SecureField("Password shown by the computer", text: $computerToken)
                Button { Task { await loadComputerFiles() } } label: {
                    HStack { Text("Load the Computer's Files"); if loadingComputer { Spacer(); ProgressView() } }
                }
                .disabled(loadingComputer)
                if let computerProblem { Text(verbatim: computerProblem).font(.footnote).foregroundStyle(.red) }
                ForEach(computerFiles, id: \.self) { file in
                    Toggle(isOn: chosen(file.name, in: $computerChosen)) {
                        VStack(alignment: .leading) {
                            Text(verbatim: file.name)
                            Text("\(file.chars) characters").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } else {
                if files.isEmpty { Text("No files yet.").foregroundStyle(.secondary) }
                ForEach(files, id: \.self) { name in
                    Toggle(isOn: chosen(name, in: $knowledge)) { Text(verbatim: name) }
                }
                let picked = WatchSettings.lines(knowledge).filter(files.contains)
                if !picked.isEmpty {
                    let used = KnowledgeBase.text(picked)
                    Text("\(used.text.count) of \(KnowledgeBase.limit) characters used\(used.truncated ? String(localized: "; the rest is cut") : "")")
                        .font(.footnote).foregroundStyle(used.truncated ? .orange : .secondary)
                }
            }
        } header: {
            Text("Knowledge Base")
        } footer: {
            Text(fromComputer
                 ? "Run tools/lan-knowledge-server on the computer; it serves one folder (ChatTool's 小蓝知识库 by default). Only the files switched on here are fetched."
                 : "Put .md or .txt files in Files › On My iPhone › Lan Agent › knowledge. Replies use only the files switched on here; nothing else of yours is sent.")
        }
    }

    private var chatToolSection: some View {
        Section {
            Toggle("Connect to ChatTool on my computer", isOn: $serverOn)
            if serverOn {
                TextField("ChatTool address, like http://192.168.31.85:8881", text: $serverURL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                TextField("Robot ID", text: $robot)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Toggle("ChatTool decides the replies", isOn: $serverReplies)
                ChatToolStatus(link: app.chatTool)
            }
            // 小藍 iPad 版: the WeCom engine's orders (智企微行), done in 企业微信 on this iPad.
            Toggle("Take WeCom orders too", isOn: $weworkOn)
            if weworkOn {
                TextField("WeCom order server, like http://192.168.31.85:18970/qiwei", text: $weworkURL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                TextField("WeCom robot code", text: $weworkCode)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                ChatToolStatus(link: app.weworkTool)
            }
        } header: {
            Text("Computer (ChatTool)")
        } footer: {
            Text(serverReplies
                 ? "This iPhone reads and reports every message; ChatTool's prefix and allowed senders decide what to send, and this iPhone types it."
                 : "Messages read here also show up in ChatTool's dashboard and digests. Replies are still decided here.")
        }
    }

    private var readLogSection: some View {
        Section {
            let today = ReadLog.messages().count
            Text("\(today) messages read today")
            Button { Task { await summarize() } } label: {
                HStack { Text("Summarize Today"); if summarizing { Spacer(); ProgressView() } }
            }
            .disabled(summarizing || today == 0)
            if let summary { Text(verbatim: summary).font(.callout).textSelection(.enabled) }
        } header: {
            Text("Read Log")
        } footer: {
            Text("Every message read is kept in Files › On My iPhone › Lan Agent › readlog, one file per day, with the summaries next to them.")
        }
    }

    private func chosen(_ name: String, in store: Binding<String>) -> Binding<Bool> {
        Binding(get: { WatchSettings.lines(store.wrappedValue).contains(name) }, set: { on in
            var names = WatchSettings.lines(store.wrappedValue).filter { $0 != name }
            if on { names.append(name) }
            store.wrappedValue = names.joined(separator: "\n")
        })
    }

    private func loadComputerFiles() async {
        loadingComputer = true
        defer { loadingComputer = false }
        do {
            computerFiles = try await ComputerKnowledge.files(server: computerURL, token: computerToken)
            computerProblem = computerFiles.isEmpty ? String(localized: "The computer's folder has no .md or .txt files.") : nil
        } catch {
            computerProblem = error.localizedDescription
        }
    }

    private func summarize() async {
        summarizing = true
        defer { summarizing = false }
        summary = await app.summarizeToday()
    }
}

/// ChatTool's connection while watching, its reports and the replies it still wants sent.
struct ChatToolStatus: View {
    @ObservedObject var link: ChatToolLink

    var body: some View {
        switch link.state {
        case .off: Text("Connects when watching starts").foregroundStyle(.secondary)
        case .connecting: Label("Connecting…", systemImage: "arrow.triangle.2.circlepath")
        case .connected: Label("Connected · reported \(link.reported) · \(link.pending.count) replies to send", systemImage: "checkmark.circle")
        case .waiting(let why): Label("Not reachable: \(why)", systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
        }
    }
}
