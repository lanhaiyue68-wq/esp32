import Combine
import Foundation
import UIKit

/// Working mode: Start → the character takes off → the phone goes to the Home Screen and the agent runs, with
/// the Live Activity as its UI, a low-fps video of the mirror stream, "needs your help" pauses, notifications,
/// and the review editor at the end.
extension AppModel {

    var moveCount: Int { agent.steps.filter { !StepText.notMoves.contains($0["action"]?.str ?? "") }.count }
    var runID: String { traces.dir?.lastPathComponent ?? "" }

    /// Start a task (or a saved intent: its checklist goes to the planner and actor as hints). `hints` from a
    /// reviewed run win over the intent's.
    /// `reference` and `outgoing` come from WeChat watch (knowledge files, the privacy check); other runs clear them.
    func run(_ task: String, intent: SavedTask? = nil, hints: [String]? = nil,
             reference: String = "", outgoing: ((String) -> String?)? = nil, plan: String = "", stepLimit: Int? = nil, fastText: Bool = false, returnSends: Bool = false,
             frameCompletion: ((Data) -> String?)? = nil, directStart: Bool = false, keyboardGuard: Bool = false,
             learnedRoutes: Bool = true, approveSend: ((String) async -> Bool)? = nil, askHelp: Bool = true,
             askInstall: ((String) async -> Bool?)? = nil, askPublish: ((String) async -> Bool?)? = nil,
             askVerify: ((String) async -> Bool?)? = nil) async {
        guard !startingAgent, !agent.running, !recorder.recording else { return }
        startingAgent = true
        defer { startingAgent = false }
        currentIntent = intent
        lastTask = task
        agent.hints = hints.flatMap { $0.isEmpty ? nil : $0 } ?? intent?.checklist ?? []
        agent.reference = reference
        agent.outgoingGuard = outgoing
        agent.presetPlan = plan
        agent.directStart = directStart // ordinary tasks and fixed navigation do not inherit a prior phone-task mode
        agent.frameCompletion = frameCompletion // ordinary tasks and sends clear the navigation-only shortcut
        agent.stepLimit = stepLimit
        agent.fastText = fastText
        agent.returnSends = returnSends
        agent.keyboardGuard = keyboardGuard
        agent.learnedRoutes = learnedRoutes
        agent.approveSend = approveSend  // only a task from the cloud asks; every other run clears it
        agent.noHelp = !askHelp  // a task from the cloud: nobody can answer, it fails and says why
        // User 11-15: a missing app is asked about: the cloud's own way, or here in the app for a run the user started
        // on the phone. A WeChat watch run (keyboardGuard) has nobody at the phone: it notes the app as missing.
        let here: ((String) async -> Bool?)? = askHelp && !keyboardGuard ? { [weak self] app in await self?.askInstallHere(app) } : nil
        agent.askInstall = askInstall ?? here
        // D28: publishing is asked about the same way; a run with nobody to ask publishes nothing.
        let publishHere: ((String) async -> Bool?)? = askHelp && !keyboardGuard ? { [weak self] q in await self?.askPublishHere(q) } : nil
        agent.askPublish = askPublish ?? publishHere
        // D59: a security check is the owner's to do by hand, asked the same way; a run with nobody to ask notes it.
        let verifyHere: ((String) async -> Bool?)? = askHelp && !keyboardGuard ? { [weak self] q in await self?.askVerifyHere(q) } : nil
        agent.askVerify = askVerify ?? verifyHere
        await startAgent(task)
    }

    /// "See you later" (DepartureOverlay): the character takes off just before the phone goes Home.
    private func depart() async {
        // Watch runs often start while another app is already in front; no departure animation is visible then.
        guard UIApplication.shared.applicationState != .background else { return }
        departing = true
        try? await Task.sleep(nanoseconds: 800_000_000)
        departing = false
    }

    func startAgent(_ task: String) async {
        let ticket = runStartGate.begin()
        func checkStart() throws { try runStartGate.check(ticket) }
        if MockMode.on {
            await depart()
            do { try checkStart(); mockRun(task) } catch {}
            return
        }
        guard settings.isConfigured else {
            say(String(localized: "Set up the model in Settings first."))
            return
        }
        guard !Task.isCancelled else { return }
        if feed.isNative && !feed.watchable {  // a still screen sends nothing; the preflight below nudges for a frame
            say("请先在取屏设置中共享整个屏幕，再开始任务。\(feed.nativeStatus)")
            if UIApplication.shared.applicationState != .background { setupPage = .see }
            return
        }
        guard await calibrator.ensureCalibrated() else {
            say(String(localized: "The pointer isn't calibrated yet."))
            return
        }
        do {
            try checkStart()
            agent.actor = try await settings.client("actor")
            agent.sendChecker = agent.actor  // the fast model looks at where each message would go (build 115)
            agent.doneChecker = agent.actor  // and checks the finished answer (build 116: Codex ~12 s, Doubao ~1.3 s)
            try checkStart()
            let plannerModel = try await settings.client("planner")
            #if XIAOLAN
            // 193: 小藍's lead model plans first (LeadModel), the other if it fails
            agent.planner = PlusChat.planner(fallback: plannerModel, lead: LeadModel.planner)  // 197: its own lead
            #else
            agent.planner = PlusChat.planner(fallback: plannerModel)  // phase C: Plus commands, Doubao if it fails
            #endif
            agent.verifiesDone = true
            PlusRest.shared.onFailure = { [weak self] in self?.say($0) }
            if PlusRest.allDown { say("Codex 目前連不上，這次由豆包規劃；恢復後會自動換回") }
            DebugLog.write("planner state: \(PlusRest.summaryAll); \(StallWatch.snapshot)")
            try checkStart()
        } catch is CancellationError { return }
        catch {
            say("LLM: \(error.localizedDescription)")
            return
        }
        // Verify the decoder while still in this app, then go Home and verify the planner's first frame.
        // A fresh App can join an old mirror whose keyframe has already left the board's buffer.
        let t0 = now()
        var startupStage = "video preflight"
        var liveRequested = false
        func mark(_ what: String) {
            startupStage = what
            let ms = (now() - t0) * 1000
            DebugLog.write(String(format: "start: %@ (+%.0f ms)", what, ms))
            traces.write(kind: "startup", ["stage": .str(what), "elapsed_ms": .num(ms), "video": .obj(feed.diagnostics)])
        }
        traces.start(task: task)  // the run folder exists from here: a failed start keeps its log and video
        startVideo()
        FrameMode.fallback = nil  // each run starts in the chosen mode
        let snapMode = !feed.isNative && FrameMode.current == .snap
        do {
            try checkStart()
            mark("video preflight")
            say(feed.isNative ? "正在检查直接取屏…" : String(localized: "Checking the mirrored screen…"))
            let source = try await feed.prepareForRun(snapMode: snapMode)
            try checkStart()
            mark("foreground frame verified: " + source)
            await depart()  // take off only once the screen is known to be readable
            try checkStart()
            mark("configuring task frame mode")
            if snapMode {
                if feed.streamOn { try await feed.stream(false) }
                mark("snap-per-step mode (stream off)")
            } else {
                mark("stream on") // already enabled by the foreground preflight
            }
            try checkStart()
            live.start(task: task, runID: runID, limit: agent.maxSteps)
            liveRequested = true
            mark("Live Activity requested")
            mark(keepAwake.start() ? "background audio on" : "background audio failed (BLE wake-ups only)")
            backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "agent") { [weak self] in
                self?.say("iOS is ending background time; background audio keeps the run going")
                self?.endBackgroundTask()
            }
            let left = now()
            let alreadyAway = UIApplication.shared.applicationState == .background
            mark("leaving app")
            var away = false
            // 254 (owner 12-11): if Pilot is currently in the foreground and the task opens a known app, jump
            // directly into that app via URL scheme (0.3 s) instead of swiping Home and searching!
            #if !XIAOLAN
            if !alreadyAway, let target = AppURLSchemes.detectFromTask(task) {
                let opened = await UIApplication.shared.open(target.url)
                if opened {
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    if UIApplication.shared.applicationState == .background {
                        away = true
                        mark("direct URL jump to \(target.app) (\(target.url.absoluteString))")
                    }
                }
            }
            #endif
            if !away { away = await leaveApp() }
            try checkStart()
            if !away { away = await askUserToLeave() }
            try checkStart()
            guard away else {  // never let the agent start on its own app
                throw DeviceError(message: String(localized: "Lan Agent is still on screen"))
            }
            mark("app in background")
            if !snapMode && !alreadyAway {
                let changed = await feed.fresh(since: left, timeout: 3) != nil
                await feed.settled()
                mark(changed ? "screen changed and settled" : "no screen change seen in 3 s; settled")
            }
            try checkStart()
            mark("verifying first task frame")
            let firstFrame = try await feed.currentFrame()
            // With no departure gesture, a currently usable frame is sufficient. A quiet screen can be
            // validated by the board heartbeat; foreground departures still need a frame after leaving.
            try await feed.requireFrame(after: alreadyAway ? nil : left)
            try checkStart()
            if alreadyAway { mark("already in background; current frame verified") }
            mark("first frame: " + firstFrame)
            try agent.start(task, traceStarted: true)
            mark("agent started")
            say("started: \(task)")
            began(task, early: true)
        } catch {
            let cancelled = error is CancellationError
            say(cancelled ? "start: cancelled" : "cannot start: \(error.localizedDescription)")
            traces.write(feed.frame, kind: "step", ["action": .str(cancelled ? "stopped" : "error"),
                                                    "reason": .str(cancelled ? "start cancelled" : "cannot start: \(error.localizedDescription)"),
                                                    "startup_stage": .str(startupStage), "video": .obj(feed.diagnostics)])
            var failedMetrics = metrics.snapshot()
            failedMetrics["startup_stage"] = startupStage
            traces.writeMetrics(failedMetrics)
            videoSink = nil
            saveVideoFrame(feed.frame)
            videoDir = nil
            traces.finish()
            if liveRequested { live.end((cancelled ? .idle : .failure, cancelled ? String(localized: "Stopped") : String(localized: "Could not start"))) }
            if !watching { keepAwake.stop() }  // WeChat watch keeps it on between checks
            endBackgroundTask()
            runs.reload()
            runMood = cancelled ? nil : .failure
            if !watching && !cancelled {  // watch counts failed checks itself and tells the user once it gives up
                notifier.post(.failed, title: String(localized: "Could not start"),
                              body: error.localizedDescription, run: runID)
                openReview(run: runID)
            }
        }
    }

    /// Emergency stop: cancel the agent and release the mouse button.
    func stopAgent() async {
        runStartGate.cancel()
        stopWatch(String(localized: "stopped by you"))  // a stop from anywhere also ends WeChat watch
        answerHelp(.stop)
        answerInstall(false)
        answerPublish(false)
        answerVerify(false)
        mockJob?.cancel()
        agent.stop()
        try? await Task.sleep(nanoseconds: 100_000_000)  // let a gesture in flight finish its own release
        if board.connected && !MockMode.on {
            do { try await pointer.reset() } catch { say("release failed: \(error.localizedDescription)") }
        }
    }

    /// A run began: the character thinks, the Live Activity appears, the video starts.
    /// early: the Live Activity and the video were started before the agent (a real run's start sequence).
    func began(_ task: String, early: Bool = false) {
        moodReset?.cancel()
        runMood = .thinking
        runStarted = Date()
        if !early {
            live.start(task: task, runID: runID, limit: agent.maxSteps)
            if !MockMode.on { startVideo() }  // always: the review needs it, even for a run that stops at once
        }
        runs.reload()
    }

    /// After each recorded step: a short "acting" hop, then back to thinking while the model looks again.
    func stepped() {
        runs.reload()
        guard agent.running, let last = agent.steps.last, help == nil else { return }
        let moved = !StepText.notMoves.contains(last["action"]?.str ?? "")
        runMood = moved ? .acting : .thinking
        live.update(mood: runMood ?? .thinking, step: moveCount, line: StepText.line(last), phase: .running)
        if moved {
            moodReset?.cancel()
            moodReset = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard !Task.isCancelled, self?.agent.running == true, self?.help == nil else { return }
                self?.runMood = .thinking
            }
        }
    }

    /// Between steps: what the character says in the Dynamic Island and where its eyes go.
    func doing(_ d: AgentLoop.Doing) {
        guard agent.running, help == nil else { return }
        switch d {
        case .looking: live.show(.looking, mood: .thinking)
        case .waiting: live.show(.waiting, mood: .thinking)
        case .planning: live.show(.planning, mood: .thinking)
        case .thinking: live.show(.thinking, mood: .thinking)
        case .retrying: live.show(.retrying, mood: .thinking)
        case .acting(let act): live.show(.acting(act), mood: .acting)
        }
    }

    /// The run ended: outcome on the character, Live Activity and a notification; then the review opens.
    func ended() {
        videoSink = nil
        saveVideoFrame(feed.frame)  // the last screen too, however the run ended
        videoDir = nil
        traces.finish()
        help = nil
        takingOver = false
        recovering = nil
        notifier.clearHelp()
        notifier.clearLinkAsks()
        let last = agent.steps.last
        let outcome = Outcome(last: last?["action"]?.str, running: false)
        let seconds = Date().timeIntervalSince(runStarted)
        runMood = outcome.mood
        live.end((outcome.mood, last.map(StepText.line) ?? ""))
        runs.reload()
        let summary = String(localized: "\(moveCount) steps · \(seconds.durationText)")
        // 234 (R11 04:37 & R12 05:42): cloud runs finish back-to-back; posting a local banner at the end of one task
        // dropped it straight over the top of the next task's screen, and dismissing it could tap the banner and pull
        // Pilot to the foreground. Treat cloud runs like watching: no per-task local banner or openReview.
        let silent = watching || cloud.current != nil
        switch silent ? Outcome.running : outcome {
        case .done:
            Haptics.success()
            let answer = last?["answer"]?.str ?? agent.task
            notifier.post(.done, title: String(localized: "Done: \(answer)"), body: summary, run: runID)
        case .failed:
            let why = StepText.userReason(last?["reason"]?.str ?? "")
            notifier.post(.failed, title: String(localized: "Not finished: \(why)"), body: summary, run: runID)
        default: break
        }
        if let intent = currentIntent {
            intents.record(intent.id, RunStat(run: runID, ok: outcome == .done, seconds: seconds))
        }
        if !silent && (outcome != .stopped || UIApplication.shared.applicationState == .active) { openReview(run: runID) }
        moodReset?.cancel()
        moodReset = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, self?.agent.running == false else { return }
            self?.runMood = nil
        }
    }

    func agentFinished() {
        let wasCloud = cloud.current != nil
        let lastAction = agent.steps.last?["action"]?.str ?? ""
        if let held = cloud.current, held.instruction == agent.task { keptCloudRun = (held.id, agent.steps) }
        ended()
        if let last = agent.steps.last { say("finished: \(last["action"]?.str ?? "") \(last["reason"]?.str ?? last["answer"]?.str ?? "")") }
        // 253 (owner 12-11: 「干完活过后，回到主页吧」): previously feed.stream(false) ran concurrently with
        // pointer.goHome(), racing against goHome()'s Home Screen verification and leaving 大藍 stuck in WeChat/X;
        // also cloud-cancelled/error tasks skipped goHome(). Always return to Home Screen FIRST while the screen
        // stream is still live, then stop streaming.
        let shouldReturnHome = !watching && (["done", "fail", "error"].contains(lastAction) || wasCloud)
        if shouldReturnHome {
            Task { [weak self] in
                guard let self else { return }
                defer {
                    if !self.watching && !self.agent.running && !self.startingAgent {
                        Task { try? await self.feed.stream(false) }
                    }
                }
                guard !self.agent.running, !self.startingAgent else { return }
                for attempt in 1...2 {
                    guard !self.agent.running, !self.startingAgent else { return }
                    do {
                        try await self.pointer.goHome()
                        self.agent.endedIn = nil
                        self.say("run: back on the Home Screen")
                        return
                    } catch {
                        self.say("run: goHome attempt \(attempt) failed: \(error.localizedDescription)")
                        if attempt == 1 { try? await Task.sleep(nanoseconds: 400_000_000) }
                    }
                }
            }
        } else if !watching {
            Task { try? await feed.stream(false) }
        }
        endBackgroundTask()
        let run = runID, task = agent.task, steps = agent.steps
        Task { [weak self] in
            await self?.learnFromRun(run, task: task, steps: steps)  // background audio keeps the app up for this call
            guard let self, !self.agent.running, !self.startingAgent, !self.watching else { return }
            self.keepAwake.stop()
        }
    }

    /// Self-learning after every run: the planner model reviews the run's own steps and keeps up to three lessons
    /// for similar tasks (LessonBook), shown in the trace as a "learned" record.
    func learnFromRun(_ run: String, task: String, steps: [JObject]) async {
        // Only from a run that got there: after a failed one the model can only guess the right way, and those guesses
        // ("tap the pencil at the bottom right") taught the next runs to repeat the mistake (traces(44)).
        guard let lessons = agent.lessons, lessons.enabled, !MockMode.on, !run.isEmpty else { return }
        let skipped: String?
        if steps.last?["action"]?.str != "done" {
            skipped = "Task did not finish; no successful route was inferred."
        } else if !steps.contains(where: { !StepText.notMoves.contains($0["action"]?.str ?? "") }) {
            skipped = "No executed phone action to review."
        } else if !LessonBook.worthReviewing(steps) {
            skipped = "Too many stale or waiting steps to learn a reliable route."
        } else { skipped = nil }
        if let skipped {
            lessons.recordReview(run, task: task, state: .skipped, reason: skipped)
            return
        }
        let epoch = lessons.epoch  // a clear, the switch or a correction while the model answers wins over the reply
        lessons.recordReview(run, task: task, state: .reviewing, reason: "Reviewing the recorded task steps.", epoch: epoch)
        do {
            let reply = try await settings.client("planner").chat(system: LessonBook.reflectionPrompt,
                                                                  text: LessonBook.reflectionInput(task: task, steps: steps),
                                                                  image: nil, maxTokens: 600, temperature: 0.2)
            let found = LessonBook.parseLessons(reply.text)
            lessons.learnFromRun(run, task: task, lessons: found, epoch: epoch)
            guard lessons.enabled, epoch == lessons.epoch else { return }
            let retained = lessons.activity.first { $0.id == run }?.retained ?? 0
            if runID == run { traces.write(kind: "learned", ["retained": .int(retained)]) }
            DebugLog.write("learned: \(retained) retained lesson(s) from run \(run)")
        } catch {
            lessons.recordReview(run, task: task, state: .failed,
                                 reason: "Review failed; check the model connection. No new lesson was saved.", epoch: epoch)
            DebugLog.write("learning after the run failed: \(error.localizedDescription)")
        }
    }

    func endBackgroundTask() {
        if backgroundTask != .invalid { UIApplication.shared.endBackgroundTask(backgroundTask) }
        backgroundTask = .invalid
    }

    // MARK: - review

    func outcome(for run: Run) -> Outcome {
        run.outcome(isActive: run.id == runID && (startingAgent || agent.running))
    }

    /// Opens the review editor for a run (with its intent, if it ran one).
    func openReview(run id: String) {
        runs.reload()
        guard let run = runs.run(id) else { return }
        let intent = intents.items.first { $0.refRun == id || $0.runs.contains { $0.run == id } }
        review = ReviewDraft(run: run, intent: intent)
    }

    /// The model rewrites the prompt and checklist from the trace and the user's corrections.
    func optimize(_ draft: ReviewDraft) async throws -> (prompt: String, hints: [String]) {
        if MockMode.on {
            try await Task.sleep(nanoseconds: 1_400_000_000)
            return (String(localized: "Open Clock › Alarms, tap +, type 0700 for the time, set Repeat to every day, then tap Save"),
                    [String(localized: "Type the time instead of scrolling the wheel"),
                     String(localized: "The + button is at the top right of Alarms"),
                     String(localized: "Check all seven days under Repeat, then tap Back")])
        }
        let reply = try await settings.client("planner").chat(system: ReviewDraft.optimizerPrompt,
                                                              text: draft.optimizerInput(), image: nil,
                                                              maxTokens: 800, temperature: 0.2)
        guard let result = ReviewDraft.parseOptimized(reply.text) else {
            throw LLMError(message: String(localized: "The model gave no improved prompt."))
        }
        return result
    }

    // MARK: - needs your help

    /// The agent is stuck: pause, tell the user (Live Activity + notification) and wait for their choice.
    func needsHelp(_ reason: String) async -> AgentLoop.HelpChoice {
        help = reason.isEmpty ? String(localized: "I'm stuck on this step.") : StepText.userReason(reason)
        runMood = .failure
        let line = String(localized: "Needs your help: \(help ?? "")")
        live.update(mood: .failure, step: moveCount, line: line, phase: .help, status: .help)
        notifier.post(.help, title: String(localized: "Needs your help"), body: help ?? "", run: runID)
        return await withCheckedContinuation { helpWait = $0 }
    }

    /// An app the task needs is not on the phone: ask here (panel on Home, Live Activity, notification) and wait.
    func askInstallHere(_ app: String) async -> Bool {
        installAsk = app
        let line = "手机上没有“\(app)”，要下载安装吗？"
        live.update(mood: .listening, step: moveCount, line: line, phase: .help, status: .help)
        notifier.post(.install, title: line, body: "打开 Lan Agent 选择“下载”或“不下载”（不下载就结束这个任务）。", run: runID)
        return await withCheckedContinuation { installWait = $0 }
    }

    /// D28: what a run filled in is about to be published: ask here (panel on Home, Live Activity, notification) and wait.
    func askPublishHere(_ question: String) async -> Bool {
        publishAsk = question
        live.update(mood: .listening, step: moveCount, line: question, phase: .help, status: .help)
        notifier.post(.install, title: question, body: "打开 Lan Agent 选择“发布”或“不发布”。", run: runID)
        return await withCheckedContinuation { publishWait = $0 }
    }

    /// D59: a security check (滑块, 拼图) is on screen: the owner is asked to do it by hand (panel on Home, Live Activity,
    /// notification). No answer in 10 minutes is a no: the thing is left as not done and the run goes on.
    func askVerifyHere(_ question: String) async -> Bool {
        verifyAsk = question
        live.update(mood: .listening, step: moveCount, line: question, phase: .help, status: .help)
        notifier.post(.install, title: "需要你亲手完成安全验证", body: question, run: runID)
        let timeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.verifyWaitSeconds * 1_000_000_000)
            if !Task.isCancelled { self?.answerVerify(false) }
        }
        defer { timeout.cancel() }
        return await withCheckedContinuation { verifyWait = $0 }
    }

    static let verifyWaitSeconds: UInt64 = 600

    func answerVerify(_ done: Bool) {
        guard let wait = verifyWait else { return }
        verifyWait = nil
        verifyAsk = nil
        notifier.clearHelp()
        live.update(mood: .thinking, step: moveCount, line: done ? "验证完成，接着做" : "这一项记为未完成，接着做别的", phase: .running,
                    status: .looking)
        wait.resume(returning: done)
    }

    func answerPublish(_ yes: Bool) {
        guard let wait = publishWait else { return }
        publishWait = nil
        publishAsk = nil
        notifier.clearHelp()
        live.update(mood: .thinking, step: moveCount, line: yes ? "发布…" : "不发布，接着做别的", phase: .running, status: .looking)
        wait.resume(returning: yes)
    }

    func answerInstall(_ yes: Bool) {
        guard let wait = installWait else { return }
        installWait = nil
        installAsk = nil
        notifier.clearHelp()
        live.update(mood: .thinking, step: moveCount, line: yes ? "去 App Store 下载…" : "不下载，结束任务", phase: .running,
                    status: .looking)
        wait.resume(returning: yes)
    }

    func answerHelp(_ choice: AgentLoop.HelpChoice) {
        guard let wait = helpWait else { return }
        resumeAsked = now()  // Continue tapped in this app: the run sends it away before looking again
        helpWait = nil
        help = nil
        takingOver = false
        notifier.clearHelp()
        runMood = choice == .stop ? .idle : .thinking
        live.update(mood: runMood ?? .thinking, step: moveCount, line: String(localized: "Going on from here…"), phase: .running,
                    status: .looking)
        wait.resume(returning: choice)
    }

    /// The user does the step by hand, then taps Continue.
    func takeOver() {
        guard help != nil else { return }
        takingOver = true
        live.update(mood: .listening, step: moveCount, line: String(localized: "Your turn. Tap Continue when you're done."),
                    phase: .help, status: .yourTurn)
        notifier.post(.takeover, title: String(localized: "Your turn"),
                      body: String(localized: "Do the step yourself, then tap Continue."), run: runID)
    }

    /// Live Activity buttons.
    func control(_ command: AgentCommand) async {
        switch command {
        case .stop: await stopAgent()
        case .resume: answerHelp(.resume)
        case .skip: answerHelp(.skip)
        case .takeOver: takeOver()
        case .stopRecording: await recorder.stop()
        }
    }

    /// Notification actions; tapping the notification itself opens the review.
    func notificationAction(_ action: Notifier.Action?, run: String) {
        switch action {
        case .stop?: Task { await stopAgent() }
        case .resume?: answerHelp(.resume)
        case .skip?: answerHelp(.skip)
        case .takeOver?: takeOver()
        case .retry?: Task { await self.run(lastTask, intent: currentIntent) }
        case .review?, nil:
            if agent.running { tab = .agent } else if !run.hasPrefix("rec-") && review == nil { openReview(run: run) }
        }
    }

    // MARK: - recording the run

    /// Saves the mirror stream at ~2 fps into the run folder (video/<ms>.jpg), for the review's video view.
    private func startVideo() {
        guard let dir = traces.dir?.appendingPathComponent("video") else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        videoDir = dir
        videoSink = feed.liveFrames.compactMap { $0 }
            .throttle(for: .milliseconds(500), scheduler: RunLoop.main, latest: true)
            .sink { [weak self] jpeg in self?.saveVideoFrame(jpeg) }
    }

    /// Each frame is written at once, so a run that stops or fails early still has its video.
    func saveVideoFrame(_ jpeg: Data?) {
        guard let jpeg, videoDir != nil else { return }
        traces.writeVideo(jpeg)
    }
}
