import Foundation

public struct VolumeTrigger {
    public var window: TimeInterval
    private var previous: Float?
    private var firstRise: TimeInterval?
    public init(window: TimeInterval = 0.8) { self.window = window }
    public mutating func reset() { previous = nil; firstRise = nil }
    public mutating func feed(_ value: Float, at time: TimeInterval) -> Bool {
        defer { previous = value }
        guard value.isFinite, let old = previous else { return false }
        if value < old - 0.001 { firstRise = nil; return false }
        guard value > old + 0.001 else { return false }
        if let first = firstRise, time >= first, time - first <= window {
            firstRise = nil
            return true
        }
        firstRise = time
        return false
    }
}

public enum ConversationPhase: String { case off, idle, recording, processing, ready, speaking, paused, failed }
public enum ConversationAction { case none, record, submit, read, pause, resume, acknowledge }

public struct Conversation {
    public private(set) var phase: ConversationPhase = .off
    public init() {}
    public mutating func start() { phase = .idle }
    public mutating func stop() { phase = .off }
    public mutating func fail() { if phase != .off { phase = .failed } }
    public mutating func receivedAnswer() { if phase == .processing { phase = .ready } }
    public mutating func finishedReading() { if phase == .speaking { phase = .idle } }
    public mutating func trigger() -> ConversationAction {
        switch phase {
        case .off, .processing: return .none
        case .idle: phase = .recording; return .record
        case .recording: phase = .processing; return .submit
        case .ready: phase = .speaking; return .read
        case .speaking: phase = .paused; return .pause
        case .paused: phase = .speaking; return .resume
        case .failed: phase = .idle; return .acknowledge
        }
    }
}
