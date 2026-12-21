import Foundation

public struct GeminiAnswer: Equatable {
    public let text: String
    public let truncated: Bool
}

public enum GeminiError: Error, LocalizedError, Equatable {
    case missingKey, emptyQuestion, invalidModel, unauthorized, unavailableModel, quota, empty, blocked, malformed, server(Int)
    public var errorDescription: String? {
        switch self {
        case .missingKey: return "Hãy nhập Gemini API key trong cài đặt."
        case .emptyQuestion: return "Chưa nhận được câu hỏi."
        case .invalidModel: return "Tên model không hợp lệ."
        case .unauthorized: return "API key không hợp lệ hoặc không có quyền truy cập model."
        case .unavailableModel: return "Model không khả dụng. Kiểm tra tên model và quyền của tài khoản API."
        case .quota: return "Đã hết hạn mức hoặc gửi quá nhanh. Không tự gửi lại yêu cầu."
        case .empty: return "Gemini không trả về văn bản có thể đọc."
        case .blocked: return "Gemini không hoàn tất câu trả lời hoặc nội dung bị chặn."
        case .malformed: return "Phản hồi Gemini không đúng định dạng mong đợi."
        case .server(let code): return "Gemini trả lỗi HTTP \(code). Không tự gửi lại yêu cầu."
        }
    }
}

public struct GeminiClient {
    private let session: URLSession
    public init(session: URLSession = .shared) { self.session = session }
    public func ask(question: String, key: String, model: String) async throws -> GeminiAnswer {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw GeminiError.missingKey }
        guard !question.isEmpty else { throw GeminiError.emptyQuestion }
        guard !model.isEmpty, model.range(of: #"^[a-zA-Z0-9._/-]+$"#, options: .regularExpression) != nil else { throw GeminiError.invalidModel }
        var request = URLRequest(url: URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "input": question,
            "system_instruction": "Trả lời bằng tiếng Việt, dễ nghe khi đọc thành tiếng. Tránh bảng và định dạng Markdown. Nếu không biết, hãy nói rõ.",
            "store": false,
            "generation_config": ["thinking_level": "high", "max_output_tokens": 2048]
        ])
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw GeminiError.malformed }
        switch http.statusCode {
        case 200..<300: break
        case 401, 403: throw GeminiError.unauthorized
        case 404: throw GeminiError.unavailableModel
        case 429: throw GeminiError.quota
        default: throw GeminiError.server(http.statusCode)
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let status = object["status"] as? String,
              let steps = object["steps"] as? [[String: Any]] else { throw GeminiError.malformed }
        let normalized = status.lowercased()
        let truncated = normalized == "requires_continuation" || normalized == "incomplete"
        guard normalized == "completed" || truncated else { throw GeminiError.blocked }
        let text = steps.filter { $0["type"] as? String == "model_output" }.flatMap { step -> [String] in
            let content = step["content"] as? [[String: Any]] ?? []
            return content.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }
        }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw GeminiError.empty }
        return GeminiAnswer(text: text, truncated: truncated)
    }
}
