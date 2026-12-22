import Foundation

struct SSEParser: Sendable {
    private var buffer = ""

    mutating func push(_ chunk: String) -> [String] {
        buffer += chunk.replacingOccurrences(of: "\r\n", with: "\n")
        var events: [String] = []
        while let range = buffer.range(of: "\n\n") {
            let rawEvent = String(buffer[..<range.lowerBound])
            buffer = String(buffer[range.upperBound...])
            if let payload = Self.payload(from: rawEvent) {
                events.append(payload)
            }
        }
        return events
    }

    mutating func finish() -> [String] {
        let leftover = buffer
        buffer = ""
        if leftover.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return []
        }
        if let payload = Self.payload(from: leftover) {
            return [payload]
        }
        return []
    }

    static func payload(from rawEvent: String) -> String? {
        var dataLines: [String] = []
        for line in rawEvent.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix(":") { continue }
            if line.hasPrefix("data:") {
                var value = String(line.dropFirst(5))
                if value.hasPrefix(" ") { value.removeFirst() }
                dataLines.append(value)
            }
        }
        guard !dataLines.isEmpty else { return nil }
        return dataLines.joined(separator: "\n")
    }

    static func deltaContent(from payload: String) -> String? {
        let trimmed = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "[DONE]" { return nil }
        guard let data = trimmed.data(using: .utf8) else { return nil }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let error = json["error"] as? [String: Any], let message = error["message"] as? String {
            return "[[ERROR]]\(message)"
        }
        guard let choices = json["choices"] as? [[String: Any]], let first = choices.first else { return nil }
        if let delta = first["delta"] as? [String: Any], let content = delta["content"] as? String {
            return content
        }
        if let message = first["message"] as? [String: Any], let content = message["content"] as? String {
            return content
        }
        if let text = first["text"] as? String {
            return text
        }
        return nil
    }

    static func isDone(_ payload: String) -> Bool {
        payload.trimmingCharacters(in: .whitespacesAndNewlines) == "[DONE]"
    }
}
