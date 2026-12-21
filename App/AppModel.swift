import AVFoundation
import Combine
import HeadphoneCore
import UIKit

struct AppSettings: Codable {
    var model = "gemini-helium"
    var mode = TriggerMode.volume.rawValue
    var pairWindow = 0.8
    var silence = 2.0
    var maximum = 60.0
    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: "settings"), let value = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return value
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "settings") }
}

struct SignalEvent: Identifiable {
    let id = UUID()
    let date = Date()
    let message: String
}

@MainActor
final class AppModel: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var settings = AppSettings.load() { didSet { settings.save() } }
    @Published var diagnostic = false
    @Published private(set) var active = false
    @Published private(set) var preparing = false
    @Published private(set) var conversation = Conversation()
    @Published private(set) var question = ""
    @Published private(set) var answer = ""
    @Published private(set) var truncated = false
    @Published private(set) var message = "Kết nối tai nghe và bật phiên để bắt đầu."
    @Published private(set) var route = "Chưa kiểm tra"
    @Published private(set) var events: [SignalEvent] = []
    private let audio = AudioService()
    private let capture = SpeechCapture()
    private let signals = SignalMonitor()
    private let speaker = AVSpeechSynthesizer()
    private let gemini = GeminiClient()
    private var operation: Task<Void, Never>?
    private var generation = UUID()

    override init() {
        super.init()
        speaker.delegate = self
        signals.onEvent = { [weak self] in self?.log($0) }
        signals.onTrigger = { [weak self] in
            guard let self else { return }
            self.log("Nhận kích hoạt")
            if !self.diagnostic { self.trigger() }
        }
        capture.onText = { [weak self] in self?.question = $0 }
        NotificationCenter.default.addObserver(self, selector: #selector(routeChanged), name: AVAudioSession.routeChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(interrupted), name: AVAudioSession.interruptionNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(mediaReset), name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    }

    var stateLabel: String {
        if preparing { return "Đang chuẩn bị" }
        if active && diagnostic { return "Đang kiểm tra tín hiệu" }
        switch conversation.phase {
        case .off: return "Chưa bật phiên"
        case .idle: return "Chờ câu hỏi"
        case .recording: return "Đang nghe"
        case .processing: return "Đang xử lý"
        case .ready: return "Có kết quả · Chạm để nghe"
        case .speaking: return "Đang đọc"
        case .paused: return "Đã tạm dừng"
        case .failed: return "Cần kiểm tra"
        }
    }
    var triggerLabel: String {
        switch conversation.phase {
        case .recording: return "Gửi câu hỏi"
        case .ready: return "Đọc câu trả lời"
        case .speaking: return "Tạm dừng đọc"
        case .paused: return "Đọc tiếp"
        case .failed: return "Xác nhận lỗi"
        default: return "Bắt đầu câu hỏi"
        }
    }
    func start() {
        guard !active, !preparing else { return }
        generation = UUID()
        let id = generation
        preparing = true
        operation = Task { [weak self] in
            guard let self else { return }
            do {
                if !self.diagnostic, KeychainStore.load().isEmpty { throw GeminiError.missingKey }
                try await self.capture.authorize()
                guard self.generation == id, !Task.isCancelled else { return }
                try self.audio.configure()
                try await Task.sleep(nanoseconds: 350_000_000)
                guard self.generation == id, !Task.isCancelled else { return }
                try self.audio.requireInput()
                self.refreshRoute()
                self.signals.mode = TriggerMode(rawValue: self.settings.mode) ?? .volume
                self.signals.start(window: self.settings.pairWindow)
                self.conversation.start()
                self.active = true
                self.preparing = false
                UIApplication.shared.isIdleTimerDisabled = true
                self.message = self.diagnostic ? "Thử nút tai nghe và xem nhật ký. Chế độ này không gửi Gemini." : "Chạm theo cách đã chọn để bắt đầu. Mic chỉ thu trong lượt câu hỏi."
                self.log("Bật phiên")
            } catch {
                guard self.generation == id else { return }
                self.preparing = false
                self.message = self.describe(error)
                self.audio.deactivate()
            }
        }
    }
    func stop() {
        generation = UUID()
        operation?.cancel(); operation = nil
        capture.cancel()
        speaker.stopSpeaking(at: .immediate)
        signals.stop()
        active = false; preparing = false
        conversation.stop()
        UIApplication.shared.isIdleTimerDisabled = false
        audio.deactivate()
        message = "Phiên đã dừng. Microphone đã tắt."
        log("Dừng phiên")
    }
    func backgrounded() {
        guard active || preparing else { return }
        stop()
        message = "App đã vào nền nên phiên được dừng. Mở app và bật lại phiên để tiếp tục."
    }
    func trigger() {
        guard active, !preparing, !diagnostic else { return }
        let action = conversation.trigger()
        switch action {
        case .none: break
        case .record: beginQuestion()
        case .submit: capture.finish()
        case .read:
            do {
                try audio.requireOutput()
                guard let voice = AVSpeechSynthesisVoice(language: "vi-VN") else { throw AppError.message("Thiết bị chưa có giọng đọc tiếng Việt. Hãy tải giọng trong cài đặt iOS.") }
                let utterance = AVSpeechUtterance(string: answer)
                utterance.voice = voice
                utterance.rate = AVSpeechUtteranceDefaultSpeechRate
                speaker.speak(utterance)
            } catch { fail(error) }
        case .pause:
            if !speaker.pauseSpeaking(at: .immediate) { fail(AppError.message("Không tạm dừng được giọng đọc.")) }
        case .resume:
            do {
                try audio.requireOutput()
                if !speaker.continueSpeaking() { throw AppError.message("Không tiếp tục được giọng đọc.") }
            } catch { fail(error) }
        case .acknowledge: message = "Chạm lần nữa để bắt đầu câu hỏi mới."
        }
    }
    private func beginQuestion() {
        question = ""; answer = ""; truncated = false
        let id = generation
        preparing = true
        operation = Task { [weak self] in
            guard let self else { return }
            do {
                try self.audio.requireInput()
                try await self.audio.tone()
                guard self.generation == id, !Task.isCancelled else { return }
                self.preparing = false
                self.message = "Hãy nói sau tiếng báo. Ngừng nói hoặc chạm để gửi."
                let text = try await self.capture.record(silence: self.settings.silence, maximum: self.settings.maximum)
                guard self.generation == id, !Task.isCancelled else { return }
                if self.conversation.phase == .recording { _ = self.conversation.trigger() }
                self.question = text
                self.message = "Đã tắt mic. Đang chờ Gemini High trả lời."
                let result = try await self.gemini.ask(question: text, key: KeychainStore.load(), model: self.settings.model)
                guard self.generation == id, !Task.isCancelled else { return }
                try self.audio.requireOutput()
                self.answer = result.text
                self.truncated = result.truncated
                self.preparing = true
                try await self.audio.tone(frequency: 1175, duration: 0.25)
                guard self.generation == id, !Task.isCancelled else { return }
                self.preparing = false
                self.conversation.receivedAnswer()
                self.message = "Có kết quả. Chạm tai nghe để nghe."
            } catch {
                guard self.generation == id, !Task.isCancelled else { return }
                self.fail(error)
                try? await self.audio.tone(frequency: 330, duration: 0.3)
            }
        }
    }
    private func fail(_ error: Error) {
        preparing = false
        capture.cancel()
        speaker.stopSpeaking(at: .immediate)
        conversation.fail()
        message = describe(error)
        log("Phiên gặp lỗi")
    }
    private func describe(_ error: Error) -> String {
        if let url = error as? URLError {
            return url.code == .timedOut ? "Gemini hết thời gian chờ. Không tự gửi lại yêu cầu." : "Không kết nối được dịch vụ. Kiểm tra mạng và thử lại."
        }
        if error is GeminiError || error is AppError { return error.localizedDescription }
        return "Không hoàn tất thao tác âm thanh. Dừng phiên và thử lại."
    }
    private func log(_ value: String) {
        events.append(SignalEvent(message: value))
        if events.count > 200 { events.removeFirst(events.count - 200) }
    }
    func clearEvents() { events.removeAll() }
    private func refreshRoute() { route = "Mic · \(audio.inputName)\nNghe · \(audio.outputName)" }
    @objc nonisolated private func routeChanged(_ notification: Notification) {
        Task { @MainActor [weak self] in self?.handleRouteChange() }
    }
    private func handleRouteChange() {
        refreshRoute()
        signals.resetVolume()
        guard active else { return }
        if !audio.hasHeadphoneOutput || !audio.hasHeadphoneInput {
            stop()
            message = "Đường tai nghe đã ngắt. Phiên dừng để tránh dùng mic hoặc loa iPhone."
        }
    }
    @objc nonisolated private func interrupted(_ notification: Notification) {
        let began = (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.began.rawValue
        Task { @MainActor [weak self] in
            guard let self, began, self.active || self.preparing else { return }
            self.stop()
            self.message = "Âm thanh bị gián đoạn. Bật lại phiên khi sẵn sàng."
        }
    }
    @objc nonisolated private func mediaReset(_ notification: Notification) {
        Task { @MainActor [weak self] in
            self?.stop()
            self?.message = "Dịch vụ âm thanh iOS đã khởi động lại. Hãy đóng và mở lại app."
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self, self.active else { return }
            self.conversation.finishedReading()
            self.message = "Đã đọc xong. Chạm để hỏi câu mới."
        }
    }
}
