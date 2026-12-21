import XCTest
@testable import HeadphoneCore

final class ControlTests: XCTestCase {
    func testVolumeRequiresTwoRisesAndDoesNotReuseSecondRise() {
        var detector = VolumeTrigger(window: 0.8)
        XCTAssertFalse(detector.feed(0.3, at: 0))
        XCTAssertFalse(detector.feed(0.4, at: 0.1))
        XCTAssertTrue(detector.feed(0.5, at: 0.5))
        XCTAssertFalse(detector.feed(0.6, at: 0.6))
        XCTAssertTrue(detector.feed(0.7, at: 0.7))
    }

    func testVolumeIgnoresSameValueAndExpiredPair() {
        var detector = VolumeTrigger(window: 0.8)
        XCTAssertFalse(detector.feed(0.3, at: 0))
        XCTAssertFalse(detector.feed(0.4, at: 1))
        XCTAssertFalse(detector.feed(0.4, at: 1.1))
        XCTAssertFalse(detector.feed(0.5, at: 2))
        XCTAssertTrue(detector.feed(0.6, at: 2.1))
    }

    func testVolumeDecreaseBreaksPairAndResetBreaksPair() {
        var detector = VolumeTrigger(window: 0.8)
        _ = detector.feed(0.3, at: 0)
        _ = detector.feed(0.4, at: 0.1)
        XCTAssertFalse(detector.feed(0.3, at: 0.2))
        XCTAssertFalse(detector.feed(0.4, at: 0.3))
        detector.reset()
        XCTAssertFalse(detector.feed(0.5, at: 0.4))
    }

    func testAnswerIsNeverReadUntilSeparateTrigger() {
        var session = Conversation()
        XCTAssertEqual(session.trigger(), .none)
        session.start()
        XCTAssertEqual(session.trigger(), .record)
        XCTAssertEqual(session.phase, .recording)
        XCTAssertEqual(session.trigger(), .submit)
        XCTAssertEqual(session.trigger(), .none)
        session.receivedAnswer()
        XCTAssertEqual(session.phase, .ready)
        XCTAssertEqual(session.trigger(), .read)
        XCTAssertEqual(session.trigger(), .pause)
        XCTAssertEqual(session.trigger(), .resume)
        session.finishedReading()
        XCTAssertEqual(session.phase, .idle)
    }

    func testStopAndFailureCannotBeOverwrittenByLateResponse() {
        var session = Conversation()
        session.start()
        session.stop()
        session.receivedAnswer()
        XCTAssertEqual(session.phase, .off)
        session.start()
        session.fail()
        XCTAssertEqual(session.trigger(), .acknowledge)
        XCTAssertEqual(session.phase, .idle)
        session.receivedAnswer()
        XCTAssertEqual(session.phase, .idle)
    }

    func testSilenceDeadlineOnlyResetsWhenTextChanges() {
        var timing = SpeechTiming(startedAt: 0, silence: 2, noSpeech: 10, maximum: 60)
        XCTAssertFalse(timing.shouldFinish(at: 9))
        timing.observe("xin chào", at: 9)
        timing.observe("xin chào", at: 10)
        XCTAssertTrue(timing.shouldFinish(at: 11))
    }

    func testNoSpeechAndMaximumDeadlines() {
        var timing = SpeechTiming(startedAt: 0, silence: 2, noSpeech: 10, maximum: 60)
        XCTAssertTrue(timing.shouldFinish(at: 10))
        timing.observe("câu hỏi", at: 59)
        XCTAssertTrue(timing.shouldFinish(at: 60))
    }
}
