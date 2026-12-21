import AVFoundation
import Speech
import HeadphoneCore

@MainActor
final class SpeechCapture {
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var continuation: CheckedContinuation<String, Error>?
    private var timer: Task<Void, Never>?
    private var finalizer: Task<Void, Never>?
    private var generation = UUID()
    private var tapInstalled = false
    private var text = ""
    private var timing: SpeechTiming?
    var onText: ((String) -> Void)?

    func authorize() async throws {
        let mic = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { continuation.resume(returning: $0) }
        }
        guard mic else { throw AppError.message("Cần quyền microphone. Mở Cài đặt iOS để cấp quyền cho app.") }
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speech == .authorized else { throw AppError.message("Cần quyền nhận dạng lời nói. Mở Cài đặt iOS để cấp quyền cho app.") }
    }

    func record(silence: Double, maximum: Double) async throws -> String {
        cancel()
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN")), recognizer.isAvailable else {
            throw AppError.message("Nhận dạng tiếng Việt chưa sẵn sàng. Kiểm tra mạng và thử lại.")
        }
        let id = UUID()
        generation = id
        text = ""
        timing = SpeechTiming(startedAt: ProcessInfo.processInfo.systemUptime, silence: silence, noSpeech: 10, maximum: maximum)
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.taskHint = .dictation
            self.request = request
            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == id, self.continuation != nil else { return }
                    if let result {
                        self.text = result.bestTranscription.formattedString
                        self.timing?.observe(self.text, at: ProcessInfo.processInfo.systemUptime)
                        self.onText?(self.text)
                        if result.isFinal { self.complete(); return }
                    }
                    if error != nil {
                        if self.text.isEmpty { self.complete(error: AppError.message("Không nhận dạng được lời nói. Kiểm tra mạng và quyền microphone.")) }
                        else { self.complete() }
                    }
                }
            }
            let node = engine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                complete(error: AppError.message("Định dạng mic tai nghe không khả dụng."))
                return
            }
            node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
            tapInstalled = true
            do { engine.prepare(); try engine.start() }
            catch { complete(error: error); return }
            timer = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(nanoseconds: 200_000_000) } catch { return }
                    guard let self, self.generation == id else { return }
                    if self.timing?.shouldFinish(at: ProcessInfo.processInfo.systemUptime) == true { self.finish(); return }
                }
            }
        }
    }
    func finish() {
        guard continuation != nil, finalizer == nil else { return }
        stopInput()
        request?.endAudio()
        let id = generation
        finalizer = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 1_500_000_000) } catch { return }
            guard let self, self.generation == id else { return }
            self.complete()
        }
    }
    func cancel() { complete(error: CancellationError()) }
    private func stopInput() {
        engine.stop()
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        timer?.cancel(); timer = nil
    }
    private func complete(error: Error? = nil) {
        generation = UUID()
        stopInput()
        finalizer?.cancel(); finalizer = nil
        let pending = continuation
        continuation = nil
        task?.cancel(); task = nil
        request?.endAudio(); request = nil
        if let error { pending?.resume(throwing: error) }
        else if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            pending?.resume(throwing: AppError.message("Không nghe được câu hỏi. Chạm để xác nhận rồi thử lại."))
        } else { pending?.resume(returning: text) }
    }
}
