import XCTest
@testable import HeadphoneCore

final class StubProtocol: URLProtocol {
    static var responseCode = 200
    static var responseBody = Data()
    static var request: URLRequest?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.request = request
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: Self.responseCode, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.responseBody)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class GeminiTests: XCTestCase {
    func client(status: Int = 200, json: String) -> GeminiClient {
        StubProtocol.responseCode = status
        StubProtocol.responseBody = Data(json.utf8)
        StubProtocol.request = nil
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        return GeminiClient(session: URLSession(configuration: config))
    }

    func testIndependentHighRequestAndOnlyModelOutputIsRead() async throws {
        let api = client(json: #"{"status":"completed","steps":[{"type":"thought","content":[{"type":"text","text":"private reasoning"}]},{"type":"model_output","content":[{"type":"text","text":"Xin chào"}]}]}"#)
        let answer = try await api.ask(question: "Câu hỏi mới", key: "test-key", model: "gemini-helium")
        XCTAssertEqual(answer.text, "Xin chào")
        XCTAssertFalse(answer.truncated)
        let request = try XCTUnwrap(StubProtocol.request)
        XCTAssertEqual(request.url?.absoluteString, "https://generativelanguage.googleapis.com/v1beta/interactions")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-goog-api-key"), "test-key")
        // URLProtocol may expose the body through a stream.
        var body = request.httpBody
        if body == nil, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var bytes = [UInt8](repeating: 0, count: 4096)
            var data = Data()
            while stream.hasBytesAvailable {
                let count = stream.read(&bytes, maxLength: bytes.count)
                if count <= 0 { break }
                data.append(bytes, count: count)
            }
            body = data
        }
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(body)) as? [String: Any])
        XCTAssertEqual(payload["input"] as? String, "Câu hỏi mới")
        XCTAssertEqual(payload["store"] as? Bool, false)
        XCTAssertNil(payload["previous_interaction_id"])
        XCTAssertEqual((payload["generation_config"] as? [String: Any])?["thinking_level"] as? String, "high")
    }

    func testQuotaErrorDoesNotEchoProviderBodyOrKey() async {
        let api = client(status: 429, json: #"{"error":{"message":"secret test-key"}}"#)
        do {
            _ = try await api.ask(question: "x", key: "test-key", model: "gemini-helium")
            XCTFail("Expected quota error")
        } catch {
            XCTAssertEqual(error as? GeminiError, .quota)
            XCTAssertFalse(error.localizedDescription.contains("test-key"))
        }
    }

    func testEmptyOutputIsRejected() async {
        let api = client(json: #"{"status":"completed","steps":[{"type":"thought","content":[{"type":"text","text":"reasoning"}]}]}"#)
        do {
            _ = try await api.ask(question: "x", key: "k", model: "gemini-helium")
            XCTFail("Expected empty error")
        } catch { XCTAssertEqual(error as? GeminiError, .empty) }
    }

    func testTruncationRemainsVisible() async throws {
        let api = client(json: #"{"status":"requires_continuation","steps":[{"type":"model_output","content":[{"type":"text","text":"Một phần"}]}]}"#)
        let answer = try await api.ask(question: "x", key: "k", model: "gemini-helium")
        XCTAssertTrue(answer.truncated)
    }

    func testMissingKeyMakesNoRequest() async {
        let api = client(json: "{}")
        do {
            _ = try await api.ask(question: "x", key: " ", model: "gemini-helium")
            XCTFail("Expected key error")
        } catch { XCTAssertEqual(error as? GeminiError, .missingKey) }
        XCTAssertNil(StubProtocol.request)
    }

    func testFailedStatusNeverReturnsPartialText() async {
        let api = client(json: #"{"status":"failed","steps":[{"type":"model_output","content":[{"type":"text","text":"partial"}]}]}"#)
        do {
            _ = try await api.ask(question: "x", key: "k", model: "gemini-helium")
            XCTFail("Expected failed interaction")
        } catch { XCTAssertEqual(error as? GeminiError, .blocked) }
    }
}
