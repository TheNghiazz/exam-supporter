import AVFoundation
import MediaPlayer
import HeadphoneCore

enum TriggerMode: String, CaseIterable, Identifiable {
    case volume, media
    var id: String { rawValue }
    var title: String { self == .volume ? "Tăng âm lượng hai lần" : "Lệnh phát / tạm dừng" }
}

@MainActor
final class SignalMonitor {
    private var observation: NSKeyValueObservation?
    private var handlers: [(MPRemoteCommand, Any)] = []
    private var detector = VolumeTrigger()
    var onEvent: ((String) -> Void)?
    var onTrigger: (() -> Void)?
    var mode: TriggerMode = .volume
    func start(window: Double) {
        stop()
        detector = VolumeTrigger(window: window)
        let session = AVAudioSession.sharedInstance()
        _ = detector.feed(session.outputVolume, at: ProcessInfo.processInfo.systemUptime)
        observation = session.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let volume = change.newValue else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.onEvent?("Âm lượng \(Int(volume * 100))%")
                let detected = self.detector.feed(volume, at: ProcessInfo.processInfo.systemUptime)
                if self.mode == .volume, detected { self.onTrigger?() }
            }
        }
        let center = MPRemoteCommandCenter.shared()
        for (name, command) in [("Phát", center.playCommand), ("Tạm dừng", center.pauseCommand), ("Phát / tạm dừng", center.togglePlayPauseCommand), ("Bài tiếp", center.nextTrackCommand), ("Bài trước", center.previousTrackCommand)] {
            command.isEnabled = true
            let handler = command.addTarget { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.onEvent?(name)
                    // Next/previous are diagnostic only to avoid surprising assignments.
                    if self?.mode == .media, name != "Bài tiếp", name != "Bài trước" { self?.onTrigger?() }
                }
                return .success
            }
            handlers.append((command, handler))
        }
    }
    func resetVolume() {
        detector.reset()
        _ = detector.feed(AVAudioSession.sharedInstance().outputVolume, at: ProcessInfo.processInfo.systemUptime)
    }
    func stop() {
        observation?.invalidate(); observation = nil
        for (command, handler) in handlers { command.removeTarget(handler); command.isEnabled = false }
        handlers.removeAll()
        detector.reset()
    }
}
