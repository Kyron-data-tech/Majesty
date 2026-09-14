import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechService: ObservableObject {
    @Published private(set) var liveTranscript = ""
    @Published private(set) var onDeviceAvailable = false
    @Published private(set) var isDictationMode = false

    var onWake: (() -> Void)?
    var onCommand: ((String) -> Void)?
    var onDictationChunk: ((String) -> Void)?
    var onError: ((String) -> Void)?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var wakeRange: Range<String.Index>?
    private var isRunning = false
    private var restarting = false
    private var pendingKind: PendingKind?

    private enum PendingKind {
        case command(String)
        case dictation(String)
    }

    init() {
        onDeviceAvailable = recognizer?.supportsOnDeviceRecognition ?? false
    }

    func requestPermissions() async -> Bool {
        let speechAllowed = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        let micAllowed = await AVCaptureDevice.requestAccess(for: .audio)
        return speechAllowed && micAllowed
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        startRecognitionSession()
    }

    func stop() {
        isRunning = false
        teardownSession()
        liveTranscript = ""
        wakeRange = nil
        pendingKind = nil
    }

    func setDictationMode(_ enabled: Bool) {
        guard isDictationMode != enabled else { return }
        isDictationMode = enabled
        restartSoon(delay: 0.08)
    }

    private func startRecognitionSession() {
        guard isRunning, !restarting else { return }
        teardownSession(keepRunning: true)

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.taskHint = .dictation
        if recognizer?.supportsOnDeviceRecognition == true {
            req.requiresOnDeviceRecognition = true
        }
        request = req

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak req] buffer, _ in
            req?.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            onError?("Microphone could not start: \(error.localizedDescription)")
            return
        }

        liveTranscript = ""
        wakeRange = nil
        pendingKind = nil

        task = recognizer?.recognitionTask(with: req) { [weak self] result, error in
            guard let self else { return }
            Task { @MainActor in
                if let result { self.consume(result.bestTranscription.formattedString) }
                if error != nil || result?.isFinal == true {
                    self.commitPendingOrRestart()
                }
            }
        }
    }

    private func consume(_ transcript: String) {
        liveTranscript = transcript

        if isDictationMode {
            if let range = transcript.range(of: "majesty", options: [.caseInsensitive, .diacriticInsensitive]) {
                if wakeRange == nil {
                    wakeRange = range
                    onWake?()
                }
                let command = String(transcript[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
                if !command.isEmpty {
                    schedule(.command(command), after: 0.9)
                }
                return
            }

            let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { schedule(.dictation(text), after: 0.85) }
            return
        }

        if wakeRange == nil {
            guard let range = transcript.range(of: "majesty", options: [.caseInsensitive, .diacriticInsensitive]) else { return }
            wakeRange = range
            onWake?()
        }

        guard let wakeRange else { return }
        let command = String(transcript[wakeRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if !command.isEmpty { schedule(.command(command), after: 1.0) }
    }

    private func schedule(_ kind: PendingKind, after seconds: TimeInterval) {
        pendingKind = kind
        silenceTimer?.invalidate()
        silenceTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.commitPendingOrRestart() }
        }
    }

    private func commitPendingOrRestart() {
        silenceTimer?.invalidate()
        silenceTimer = nil
        let pending = pendingKind
        pendingKind = nil

        switch pending {
        case .command(let command):
            onCommand?(command)
        case .dictation(let text):
            onDictationChunk?(text)
        case .none:
            break
        }
        restartSoon()
    }

    private func restartSoon(delay: TimeInterval = 0.18) {
        guard isRunning, !restarting else { return }
        restarting = true
        teardownSession(keepRunning: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.restarting = false
            self.startRecognitionSession()
        }
    }

    private func teardownSession(keepRunning: Bool = false) {
        silenceTimer?.invalidate()
        silenceTimer = nil
        task?.cancel()
        task = nil
        request?.endAudio()
        request = nil
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        wakeRange = nil
        pendingKind = nil
        if !keepRunning { isRunning = false }
    }
}
