import AVFoundation
import Speech

/// On-device push-to-talk transcription using the macOS 26+ Speech framework
/// (`SpeechAnalyzer` + `SpeechTranscriber`): hold to listen, release to stop.
/// `onPartial` receives the current best full transcript (committed + volatile);
/// `onFinal` is called once after `stop()` drains the final results.
@available(macOS 26.0, *)
@MainActor
final class PushToTalkTranscriber {
    enum Failure: Error, LocalizedError {
        case unavailable
        case unsupportedLocale
        case noAudioFormat
        case notPrepared
        case microphoneDenied

        var errorDescription: String? {
            switch self {
            case .unavailable: return "On-device speech transcription is unavailable"
            case .unsupportedLocale: return "Speech transcription does not support this locale"
            case .noAudioFormat: return "No audio format for speech transcription"
            case .notPrepared: return "Speech transcriber not prepared yet"
            case .microphoneDenied: return "Microphone permission denied"
            }
        }
    }

    private struct Session {
        let transcriber: SpeechTranscriber
        let analyzer: SpeechAnalyzer
    }

    private let engine = AVAudioEngine()
    private let onPartial: (String) -> Void
    private let onFinal: (String) -> Void
    private let onError: (any Error) -> Void

    private var locale: Locale?
    private var analyzerFormat: AVAudioFormat?
    private var warmSession: Session?
    private var activeSession: Session?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var tapInstalled = false
    private(set) var isRunning = false
    private var committed = ""
    private var volatileText = ""

    init(
        onPartial: @escaping (String) -> Void,
        onFinal: @escaping (String) -> Void,
        onError: @escaping (any Error) -> Void = { _ in }
    ) {
        self.onPartial = onPartial
        self.onFinal = onFinal
        self.onError = onError
    }

    /// Resolve locale, install assets if needed, and prewarm the first session.
    func prepare(for requested: Locale = .current) async throws {
        guard SpeechTranscriber.isAvailable else { throw Failure.unavailable }
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: requested) else {
            throw Failure.unsupportedLocale
        }

        let probe = Self.makeTranscriber(locale: locale)
        if let install = try await AssetInventory.assetInstallationRequest(supporting: [probe]) {
            try await install.downloadAndInstall()
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [probe]) else {
            throw Failure.noAudioFormat
        }

        self.locale = locale
        self.analyzerFormat = format
        self.warmSession = try await makeWarmSession()
        print("Starfall voice: prepared locale \(locale.identifier), format \(format.sampleRate) Hz")
    }

    /// Call on key-down. Reuses the prewarmed session once, then builds fresh ones.
    func start() async throws {
        guard !isRunning else { return }
        if locale == nil || analyzerFormat == nil {
            try await prepare()
        }
        guard locale != nil, let format = analyzerFormat else { throw Failure.notPrepared }
        guard await AVAudioApplication.requestRecordPermission() else {
            throw Failure.microphoneDenied
        }

        let session: Session
        if let warm = warmSession {
            session = warm
        } else {
            session = try await makeWarmSession()
        }
        warmSession = nil

        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        let transcriber = session.transcriber

        activeSession = session
        inputContinuation = continuation
        committed = ""
        volatileText = ""
        isRunning = true

        resultsTask = Task { @MainActor [weak self] in
            do {
                for try await result in transcriber.results {
                    guard let self else { return }
                    let text = String(result.text.characters)
                    if result.isFinal {
                        self.committed = Self.join(self.committed, text)
                        self.volatileText = ""
                        self.onPartial(self.committed)
                    } else {
                        self.volatileText = text
                        self.onPartial(Self.join(self.committed, text))
                    }
                }
            } catch is CancellationError {
                // Cancelled by cancel().
            } catch {
                guard let self, self.isRunning else { return }
                self.onError(error)
            }
        }

        do {
            try await session.analyzer.start(inputSequence: stream)
            let started = try Self.startEngine(
                engine, targetFormat: format, continuation: continuation
            )
            guard started else { throw Failure.noAudioFormat }
            tapInstalled = true
            print("Starfall voice: listening…")
        } catch {
            continuation.finish()
            inputContinuation = nil
            await session.analyzer.cancelAndFinishNow()
            resultsTask?.cancel()
            resultsTask = nil
            activeSession = nil
            isRunning = false
            throw error
        }
    }

    /// Call on key-up. Stops capture, drains final results, then emits onFinal once.
    func stop() async throws {
        guard isRunning, let session = activeSession else { return }
        stopEngine()
        inputContinuation?.finish()
        inputContinuation = nil

        do {
            try await session.analyzer.finalizeAndFinishThroughEndOfInput()
            await resultsTask?.value
            resultsTask = nil
            activeSession = nil
            isRunning = false
            print("Starfall voice: final \"\(committed)\"")
            onFinal(committed)
        } catch {
            resultsTask?.cancel()
            resultsTask = nil
            activeSession = nil
            isRunning = false
            await session.analyzer.cancelAndFinishNow()
            throw error
        }
    }

    /// Call on Escape. Discards the utterance without finalizing.
    func cancel() async {
        guard isRunning else { return }
        stopEngine()
        inputContinuation?.finish()
        inputContinuation = nil

        isRunning = false
        let task = resultsTask
        resultsTask = nil
        task?.cancel()

        let session = activeSession
        activeSession = nil
        await session?.analyzer.cancelAndFinishNow()
    }

    private func makeWarmSession() async throws -> Session {
        guard let locale, let format = analyzerFormat else { throw Failure.notPrepared }
        let transcriber = Self.makeTranscriber(locale: locale)
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        try await analyzer.prepareToAnalyze(in: format)
        return Session(transcriber: transcriber, analyzer: analyzer)
    }

    private static func makeTranscriber(locale: Locale) -> SpeechTranscriber {
        SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults, .fastResults],
            attributeOptions: []
        )
    }

    private static func join(_ a: String, _ b: String) -> String {
        let part = b.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !part.isEmpty else { return a }
        return a.isEmpty ? part : a + " " + part
    }

    private func stopEngine() {
        guard tapInstalled else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        tapInstalled = false
    }

    // MARK: Audio thread

    nonisolated private static func startEngine(
        _ engine: AVAudioEngine,
        targetFormat: AVAudioFormat,
        continuation: AsyncStream<AnalyzerInput>.Continuation
    ) throws -> Bool {
        let input = engine.inputNode
        let source = input.outputFormat(forBus: 0)
        guard source.sampleRate > 0,
              let converter = AVAudioConverter(from: source, to: targetFormat) else {
            return false
        }
        converter.primeMethod = .none
        converter.downmix = true
        let ratio = targetFormat.sampleRate / source.sampleRate

        input.installTap(onBus: 0, bufferSize: 1024, format: source) { buffer, _ in
            guard let out = convert(buffer, with: converter, to: targetFormat, ratio: ratio) else {
                return
            }
            continuation.yield(AnalyzerInput(buffer: out))
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        return true
    }

    nonisolated private static func convert(
        _ buffer: AVAudioPCMBuffer,
        with converter: AVAudioConverter,
        to format: AVAudioFormat,
        ratio: Double
    ) -> AVAudioPCMBuffer? {
        guard buffer.frameLength > 0 else { return nil }
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
            return nil
        }
        nonisolated(unsafe) var fed = false
        nonisolated(unsafe) let source = buffer
        var error: NSError?
        let status = converter.convert(to: out, error: &error) { _, inputStatus in
            if fed {
                inputStatus.pointee = .noDataNow
                return nil
            }
            fed = true
            inputStatus.pointee = .haveData
            return source
        }
        guard status != .error, out.frameLength > 0 else { return nil }
        return out
    }
}
