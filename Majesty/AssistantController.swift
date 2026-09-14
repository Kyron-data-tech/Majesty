import AppKit
import Combine
import Foundation

@MainActor
final class AssistantController: ObservableObject {
    @Published var running = false
    @Published var status = "Stopped"
    @Published var transcript = ""
    @Published var lastCommand = ""
    @Published var lastReply = ""
    @Published var contextSummary = ""
    @Published var ollamaAvailable = false
    @Published var modelInstalled = false
    @Published var accessibilityAllowed = false
    @Published var onDeviceSpeech = false
    @Published var awaitingConfirmation = false
    @Published var dictationMode = false
    @Published var history: [String] = []

    private let accessibility = AccessibilityService()
    private lazy var executor = ActionExecutor(accessibility: accessibility)
    private let speech = SpeechService()
    private let voice = SpeechOutputService()
    private let ollama = OllamaClient()
    private let fastRouter = FastCommandRouter()
    private var cancellables = Set<AnyCancellable>()
    private var pendingActions: [AgentAction] = []

    init() {
        speech.$liveTranscript
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.transcript = $0 }
            .store(in: &cancellables)

        speech.$isDictationMode
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.dictationMode = $0 }
            .store(in: &cancellables)

        speech.onWake = { [weak self] in
            self?.status = "Listening…"
            NSSound(named: "Tink")?.play()
        }
        speech.onCommand = { [weak self] command in
            Task { @MainActor in await self?.handle(command) }
        }
        speech.onDictationChunk = { [weak self] text in
            Task { @MainActor in self?.commitDictation(text) }
        }
        speech.onError = { [weak self] text in self?.status = text }

        Task { await refreshChecks() }
    }

    func start() async {
        accessibilityAllowed = accessibility.isTrusted()
        if !accessibilityAllowed {
            accessibility.requestAccess()
            status = "Allow Majesty in Accessibility settings, then press Start again."
            return
        }

        status = "Requesting microphone…"
        guard await speech.requestPermissions() else {
            status = "Microphone or Speech Recognition permission was denied."
            return
        }

        speech.start()
        running = true
        onDeviceSpeech = speech.onDeviceAvailable
        status = "Say “Majesty”"
        await refreshChecks()
    }

    func stop() {
        speech.stop()
        running = false
        dictationMode = false
        awaitingConfirmation = false
        pendingActions = []
        status = "Stopped"
    }

    func refreshChecks() async {
        accessibilityAllowed = accessibility.isTrusted()
        ollamaAvailable = await ollama.isAvailable()
        modelInstalled = ollamaAvailable ? await ollama.isModelInstalled() : false
        onDeviceSpeech = speech.onDeviceAvailable
        contextSummary = accessibility.captureContext().compactDescription
    }

    func testCommand(_ command: String) async {
        await handle(command)
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func openOllamaDownload() {
        if let url = URL(string: "https://ollama.com/download") { NSWorkspace.shared.open(url) }
    }

    private func commitDictation(_ raw: String) {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let normalized = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let spokenPunctuation: [String: String] = [
            "comma": ", ",
            "period": ". ",
            "full stop": ". ",
            "question mark": "? ",
            "exclamation mark": "! ",
            "exclamation point": "! ",
            "colon": ": ",
            "semicolon": "; ",
            "dash": " — ",
            "hyphen": "-",
            "open quote": "“",
            "close quote": "”",
            "open parenthesis": "(",
            "close parenthesis": ")"
        ]

        if normalized == "new paragraph" {
            executor.typeText("\n\n")
            return
        }
        if normalized == "new line" {
            executor.typeText("\n")
            return
        }
        if let punctuation = spokenPunctuation[normalized] {
            executor.typeText(punctuation)
            return
        }

        if !text.hasSuffix(" ") && !text.hasSuffix("\n") { text += " " }
        executor.typeText(text)
        status = "Dictating — say “Majesty, stop dictation” to stop"
    }

    private func handle(_ raw: String) async {
        let command = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else { return }
        lastCommand = command
        appendHistory("You: \(command)")

        let normalized = command.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if awaitingConfirmation {
            if ["confirm", "yes", "do it", "continue", "send", "send it", "run it", "okay", "ok"].contains(normalized) {
                awaitingConfirmation = false
                let actions = pendingActions
                pendingActions = []
                guard let confirmed = actions.first else {
                    status = dictationMode ? "Dictating" : "Say “Majesty”"
                    return
                }
                await execute([confirmed], finalReply: "", speak: false)
                let remaining = Array(actions.dropFirst())
                if remaining.isEmpty {
                    lastReply = "Done."
                    appendHistory("Majesty: Done.")
                    if !dictationMode { voice.say("Done") }
                    status = dictationMode ? "Dictating" : "Say “Majesty”"
                } else {
                    await executePlan(.init(reply: "Done.", actions: remaining))
                }
                return
            }
            if ["cancel", "no", "stop", "never mind", "nevermind"].contains(normalized) {
                awaitingConfirmation = false
                pendingActions = []
                lastReply = "Cancelled."
                appendHistory("Majesty: Cancelled.")
                status = dictationMode ? "Dictating" : "Say “Majesty”"
                if !dictationMode { voice.say("Cancelled") }
                return
            }
            lastReply = "I’m waiting for confirm or cancel."
            status = "Waiting for confirmation"
            return
        }

        status = "Understanding…"
        let context = accessibility.captureContext()
        contextSummary = context.compactDescription

        do {
            let plan: AgentPlan
            if let fast = fastRouter.plan(for: command) {
                plan = fast
            } else {
                guard await ollama.isAvailable() else { throw MajestyError.ollamaUnavailable }
                guard await ollama.isModelInstalled() else { throw MajestyError.modelUnavailable("qwen3:8b") }
                plan = try await ollama.plan(command: command, context: context)
            }
            await executePlan(plan)
        } catch {
            handleError(error)
        }
    }

    private func executePlan(_ plan: AgentPlan) async {
        if let riskyIndex = plan.actions.firstIndex(where: { SafetyPolicy.requiresConfirmation($0) }) {
            let safePrefix = Array(plan.actions[..<riskyIndex])
            let riskySuffix = Array(plan.actions[riskyIndex...])
            if !safePrefix.isEmpty {
                await execute(safePrefix, finalReply: "", speak: false)
            }
            pendingActions = riskySuffix
            awaitingConfirmation = true
            let prompt = SafetyPolicy.confirmationPrompt(for: riskySuffix)
            lastReply = prompt
            appendHistory("Majesty: \(prompt)")
            status = "Waiting for confirmation"
            if !dictationMode { voice.say(prompt) }
            return
        }
        await execute(plan.actions, finalReply: plan.reply)
    }

    private func execute(_ actions: [AgentAction], finalReply: String, speak: Bool = true) async {
        status = "Working…"
        var runtimeReply: String?

        do {
            for action in actions {
                switch action.type.lowercased() {
                case "start_dictation":
                    speech.setDictationMode(true)
                    dictationMode = true
                    status = "Dictating — speak normally; wake me to give commands"
                    NSSound(named: "Glass")?.play()

                case "stop_dictation":
                    speech.setDictationMode(false)
                    dictationMode = false
                    status = "Say “Majesty”"
                    NSSound(named: "Pop")?.play()

                case "speak_selection":
                    let text = try selectedTextForAI()
                    lastReply = String(text.prefix(1400))
                    voice.say(text)
                    runtimeReply = "Reading selected text."

                case "summarize_selection":
                    let text = try selectedTextForAI()
                    status = "Summarizing locally…"
                    let summary = try await ollama.summarize(text: text)
                    runtimeReply = summary
                    voice.say(summary)

                case "transform_selection":
                    let text = try selectedTextForAI()
                    let instruction = action.instruction ?? "Rewrite this clearly while preserving meaning. Return only the rewritten text."
                    status = "Rewriting locally…"
                    let transformed = try await ollama.transform(text: text, instruction: instruction)
                    guard !transformed.isEmpty else { throw MajestyError.malformedModelResponse }
                    try await executor.execute(.init(type: "replace_selection", text: transformed))
                    runtimeReply = "Rewritten. You can say Majesty, undo if you want the original back."

                default:
                    try await executor.execute(action)
                    try? await Task.sleep(nanoseconds: 100_000_000)
                }
            }

            let reply = (runtimeReply ?? finalReply).trimmingCharacters(in: .whitespacesAndNewlines)
            if !reply.isEmpty {
                lastReply = reply
                appendHistory("Majesty: \(reply)")
                let alreadySpokenByAction = actions.contains { ["speak_selection", "summarize_selection"].contains($0.type.lowercased()) }
                if speak && !dictationMode && !alreadySpokenByAction { voice.say(reply) }
            }
            if !dictationMode { status = "Say “Majesty”" }
        } catch {
            handleError(error)
        }
        contextSummary = accessibility.captureContext().compactDescription
    }

    private func selectedTextForAI() throws -> String {
        let context = accessibility.captureContext()
        if let text = context.selectedText?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        throw MajestyError.noSelectedText
    }

    private func handleError(_ error: Error) {
        lastReply = error.localizedDescription
        appendHistory("Majesty: \(lastReply)")
        status = "Error"
        if !dictationMode { voice.say(error.localizedDescription) }
    }

    private func appendHistory(_ item: String) {
        history.insert(item, at: 0)
        if history.count > 60 { history.removeLast(history.count - 60) }
    }
}
