import AVFoundation
import Foundation

enum AppError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let value) = self { return value }; return nil }
}

@MainActor
final class AudioService {
    let session = AVAudioSession.sharedInstance()
    private var tonePlayer: AVAudioPlayer?
    var outputName: String { session.currentRoute.outputs.map(\.portName).joined(separator: ", ") }
    var inputName: String { session.currentRoute.inputs.map(\.portName).joined(separator: ", ") }
    var hasHeadphoneOutput: Bool {
        session.currentRoute.outputs.contains { [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .usbAudio].contains($0.portType) }
    }
    var hasHeadphoneInput: Bool {
        session.currentRoute.inputs.contains { [.bluetoothHFP, .headsetMic, .usbAudio].contains($0.portType) }
    }
    func configure() throws {
        try session.setCategory(.playAndRecord, mode: .default, options: [.allowBluetooth, .allowBluetoothA2DP])
        try session.setActive(true)
        let available = session.availableInputs ?? []
        if let mic = available.first(where: { $0.portType == .bluetoothHFP }) ?? available.first(where: { [.headsetMic, .usbAudio].contains($0.portType) }) {
            try session.setPreferredInput(mic)
        }
    }
    func requireOutput() throws {
        guard hasHeadphoneOutput else { throw AppError.message("Hãy kết nối tai nghe. App sẽ không phát qua loa iPhone.") }
    }
    func requireInput() throws {
        try requireOutput()
        guard hasHeadphoneInput else { throw AppError.message("Chưa có mic tai nghe khả dụng. App không tự dùng mic iPhone.") }
    }
    func deactivate() {
        tonePlayer?.stop()
        tonePlayer = nil
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
    func tone(frequency: Double = 880, duration: Double = 0.16) async throws {
        try requireOutput()
        let rate = 22050
        let count = Int(Double(rate) * duration)
        var pcm = Data()
        func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
            var value = value.littleEndian
            withUnsafeBytes(of: &value) { data.append(contentsOf: $0) }
        }
        for i in 0..<count {
            let envelope = min(1, Double(i) / 150, Double(count - i) / 150)
            let sample = Int16(sin(Double(i) * 2 * .pi * frequency / Double(rate)) * 5000 * envelope)
            append(sample, to: &pcm)
        }
        var wav = Data("RIFF".utf8)
        append(UInt32(36 + pcm.count), to: &wav)
        wav.append(Data("WAVEfmt ".utf8))
        append(UInt32(16), to: &wav)
        append(UInt16(1), to: &wav)
        append(UInt16(1), to: &wav)
        append(UInt32(rate), to: &wav)
        append(UInt32(rate * 2), to: &wav)
        append(UInt16(2), to: &wav)
        append(UInt16(16), to: &wav)
        wav.append(Data("data".utf8))
        append(UInt32(pcm.count), to: &wav)
        wav.append(pcm)
        tonePlayer = try AVAudioPlayer(data: wav)
        tonePlayer?.play()
        try await Task.sleep(nanoseconds: UInt64((duration + 0.08) * 1_000_000_000))
        tonePlayer = nil
    }
}
