import Foundation

enum MessageAuthor: Codable, Hashable, Sendable {
    case user
    case agent(UUID)
    case system

    var isUser: Bool {
        if case .user = self { return true }
        return false
    }

    var agentID: UUID? {
        if case .agent(let id) = self { return id }
        return nil
    }
}

struct Reaction: Codable, Hashable, Sendable, Identifiable {
    var emoji: String
    var count: Int
    var reactedByUser: Bool

    var id: String { emoji }
}

struct ChatMessage: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var channelID: UUID
    var threadRootID: UUID?
    var author: MessageAuthor
    var text: String
    var createdAt: Date
    var reactions: [Reaction]
    var isStreaming: Bool
    var mentionedAgentIDs: [UUID]
    var isStopped: Bool

    init(
        id: UUID = UUID(),
        channelID: UUID,
        threadRootID: UUID? = nil,
        author: MessageAuthor,
        text: String,
        createdAt: Date = Date(),
        reactions: [Reaction] = [],
        isStreaming: Bool = false,
        mentionedAgentIDs: [UUID] = [],
        isStopped: Bool = false
    ) {
        self.id = id
        self.channelID = channelID
        self.threadRootID = threadRootID
        self.author = author
        self.text = text
        self.createdAt = createdAt
        self.reactions = reactions
        self.isStreaming = isStreaming
        self.mentionedAgentIDs = mentionedAgentIDs
        self.isStopped = isStopped
    }

    var isTopLevel: Bool { threadRootID == nil }

    var previewText: String {
        let collapsed = text.replacingOccurrences(of: "\n", with: " ")
        if collapsed.count <= 80 { return collapsed }
        return String(collapsed.prefix(77)) + "..."
    }
}

enum MessageBlock: Hashable, Sendable {
    case markdown(String)
    case code(language: String?, code: String)
}
