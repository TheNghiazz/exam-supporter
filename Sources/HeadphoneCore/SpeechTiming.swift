import Foundation

public struct SpeechTiming {
    private let start: TimeInterval
    private let silence: TimeInterval
    private let noSpeech: TimeInterval
    private let maximum: TimeInterval
    private var lastChange: TimeInterval?
    private var lastText = ""
    public init(startedAt: TimeInterval, silence: TimeInterval, noSpeech: TimeInterval, maximum: TimeInterval) {
        start = startedAt; self.silence = silence; self.noSpeech = noSpeech; self.maximum = maximum
    }
    public mutating func observe(_ text: String, at time: TimeInterval) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.isEmpty && value != lastText { lastText = value; lastChange = time }
    }
    public func shouldFinish(at time: TimeInterval) -> Bool {
        if time - start >= maximum { return true }
        if let lastChange { return time - lastChange >= silence }
        return time - start >= noSpeech
    }
}
