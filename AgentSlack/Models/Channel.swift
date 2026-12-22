import Foundation

enum ChannelKind: String, Codable, Hashable, Sendable {
    case group
    case direct
}

struct Channel: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var topic: String
    var kind: ChannelKind
    var memberAgentIDs: [UUID]
    var isBuiltIn: Bool
    var createdAt: Date
    var lastReadAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        topic: String = "",
        kind: ChannelKind,
        memberAgentIDs: [UUID],
        isBuiltIn: Bool = false,
        createdAt: Date = Date(),
        lastReadAt: Date? = Date()
    ) {
        self.id = id
        self.name = Channel.normalizeName(name, kind: kind)
        self.topic = topic
        self.kind = kind
        self.memberAgentIDs = memberAgentIDs
        self.isBuiltIn = isBuiltIn
        self.createdAt = createdAt
        self.lastReadAt = lastReadAt
    }

    var displayName: String {
        switch kind {
        case .group:
            return "#\(name)"
        case .direct:
            return name
        }
    }

    static func normalizeName(_ raw: String, kind: ChannelKind) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let withoutHash = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        if kind == .direct {
            return withoutHash.isEmpty ? "direct-message" : withoutHash
        }
        let slug = withoutHash
            .lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        return slug.isEmpty ? "channel" : slug
    }
}
