import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct LLMRequest: Sendable {
    var baseURL: String
    var apiKey: String
    var model: String
    var messages: [LLMChatMessage]
    var temperature: Double = 0.7
}

enum LLMClientError: LocalizedError, Sendable {
    case invalidURL
    case missingAPIKey
    case httpStatus(Int, String)
    case emptyResponse
    case cancelled

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The API base URL is invalid."
        case .missingAPIKey:
            return "Add an API key in Settings, or keep Demo Mode on."
        case .httpStatus(let code, let body):
            let snippet = body.trimmingCharacters(in: .whitespacesAndNewlines)
            if snippet.isEmpty { return "The API returned HTTP \(code)." }
            return "The API returned HTTP \(code): \(snippet.prefix(240))"
        case .emptyResponse:
            return "The API returned an empty response."
        case .cancelled:
            return "The request was cancelled."
        }
    }
}

protocol LLMStreaming: Sendable {
    func stream(_ request: LLMRequest) -> AsyncThrowingStream<String, Error>
}

struct LLMClient: LLMStreaming, @unchecked Sendable {
    var session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func stream(_ request: LLMRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.perform(request, continuation: continuation)
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish(throwing: LLMClientError.cancelled)
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func perform(
        _ request: LLMRequest,
        continuation: AsyncThrowingStream<String, Error>.Continuation
    ) async throws {
        guard !request.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw LLMClientError.missingAPIKey
        }
        let url = try Self.completionsURL(from: request.baseURL)
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(request.apiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        urlRequest.timeoutInterval = 120

        let body = ChatCompletionsBody(
            model: request.model,
            messages: request.messages,
            stream: true,
            temperature: request.temperature
        )
        urlRequest.httpBody = try JSONEncoder().encode(body)

        #if canImport(FoundationNetworking)
        // Linux FoundationNetworking does not expose URLSession.AsyncBytes.
        let (data, response) = try await session.data(for: urlRequest)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let bodyText = String(data: data, encoding: .utf8) ?? ""
        if status < 200 || status >= 300 {
            throw LLMClientError.httpStatus(status, bodyText)
        }
        try emitSSE(bodyText, status: status, continuation: continuation)
        #else
        let (bytes, response) = try await session.bytes(for: urlRequest)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status < 200 || status >= 300 {
            var collected = Data()
            for try await byte in bytes {
                collected.append(byte)
                if collected.count > 8_192 { break }
            }
            let text = String(data: collected, encoding: .utf8) ?? ""
            throw LLMClientError.httpStatus(status, text)
        }

        var parser = SSEParser()
        var lineBuffer = Data()
        var emitted = false

        for try await byte in bytes {
            try Task.checkCancellation()
            lineBuffer.append(byte)
            if byte == 10 { // \n
                if let chunk = String(data: lineBuffer, encoding: .utf8) {
                    let payloads = parser.push(chunk)
                    if payloads.contains(where: SSEParser.isDone) {
                        _ = try emit(payloads: payloads, status: status, continuation: continuation)
                        return
                    }
                    if try emit(payloads: payloads, status: status, continuation: continuation) {
                        emitted = true
                    }
                }
                lineBuffer.removeAll(keepingCapacity: true)
            }
        }

        if let chunk = String(data: lineBuffer, encoding: .utf8), !chunk.isEmpty {
            if try emit(payloads: parser.push(chunk) + parser.finish(), status: status, continuation: continuation) {
                emitted = true
            }
        } else if try emit(payloads: parser.finish(), status: status, continuation: continuation) {
            emitted = true
        }

        if !emitted {
            throw LLMClientError.emptyResponse
        }
        #endif
    }

    private func emitSSE(
        _ bodyText: String,
        status: Int,
        continuation: AsyncThrowingStream<String, Error>.Continuation
    ) throws {
        var parser = SSEParser()
        let emitted = try emit(payloads: parser.push(bodyText) + parser.finish(), status: status, continuation: continuation)
        if !emitted {
            throw LLMClientError.emptyResponse
        }
    }

    @discardableResult
    private func emit(
        payloads: [String],
        status: Int,
        continuation: AsyncThrowingStream<String, Error>.Continuation
    ) throws -> Bool {
        var emitted = false
        for payload in payloads {
            if SSEParser.isDone(payload) { break }
            if let delta = SSEParser.deltaContent(from: payload), !delta.isEmpty {
                if delta.hasPrefix("[[ERROR]]") {
                    throw LLMClientError.httpStatus(status, String(delta.dropFirst(9)))
                }
                emitted = true
                continuation.yield(delta)
            }
        }
        return emitted
    }

    static func completionsURL(from baseURL: String) throws -> URL {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        if trimmed.hasSuffix("/chat/completions") {
            guard let url = URL(string: trimmed) else { throw LLMClientError.invalidURL }
            return url
        }
        guard let url = URL(string: trimmed + "/chat/completions") else {
            throw LLMClientError.invalidURL
        }
        return url
    }
}

private struct ChatCompletionsBody: Encodable {
    var model: String
    var messages: [LLMChatMessage]
    var stream: Bool
    var temperature: Double
}
