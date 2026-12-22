import Foundation

struct ResponsePlan: Equatable, Sendable {
    var agentIDs: [UUID]
    var mode: TeamMode
    var reason: String

    var isEmpty: Bool { agentIDs.isEmpty }
}

enum GroupOrchestrator {
    static func plan(
        channel: Channel,
        agents: [Agent],
        mentionedAgentIDs: [UUID],
        teamMode: TeamMode
    ) -> ResponsePlan {
        let activeMembers = channel.memberAgentIDs.compactMap { id in
            agents.first(where: { $0.id == id && $0.isActive })
        }

        if channel.kind == .direct {
            let ids = activeMembers.map(\.id)
            return ResponsePlan(agentIDs: ids, mode: .sequential, reason: "direct-message")
        }

        let mentionedMembers = mentionedAgentIDs.filter { id in
            activeMembers.contains(where: { $0.id == id })
        }

        if !mentionedMembers.isEmpty {
            let mode: TeamMode = mentionedMembers.count == 1 ? .sequential : teamMode
            return ResponsePlan(
                agentIDs: mentionedMembers,
                mode: mode,
                reason: "mentions"
            )
        }

        return ResponsePlan(
            agentIDs: activeMembers.map(\.id),
            mode: teamMode,
            reason: "team-mode"
        )
    }

    static func conversationMessages(
        allMessages: [ChatMessage],
        channelID: UUID,
        threadRootID: UUID?
    ) -> [ChatMessage] {
        let inChannel = allMessages.filter { $0.channelID == channelID && !$0.isStreaming }
        if let threadRootID {
            return inChannel.filter { $0.id == threadRootID || $0.threadRootID == threadRootID }
                .sorted { $0.createdAt < $1.createdAt }
        }
        return inChannel.filter(\.isTopLevel).sorted { $0.createdAt < $1.createdAt }
    }

    static func llmMessages(
        agent: Agent,
        channel: Channel,
        history: [ChatMessage],
        agents: [Agent],
        teammateNotes: [String]
    ) -> [LLMChatMessage] {
        var messages: [LLMChatMessage] = []
        messages.append(LLMChatMessage(role: "system", content: systemPrompt(for: agent, channel: channel, agents: agents)))

        for item in history.suffix(40) {
            switch item.author {
            case .user:
                messages.append(LLMChatMessage(role: "user", content: item.text))
            case .agent(let id):
                let name = agents.first(where: { $0.id == id })?.mentionToken ?? "@agent"
                if id == agent.id {
                    messages.append(LLMChatMessage(role: "assistant", content: item.text))
                } else {
                    messages.append(LLMChatMessage(role: "user", content: "\(name): \(item.text)"))
                }
            case .system:
                messages.append(LLMChatMessage(role: "user", content: item.text))
            }
        }

        if !teammateNotes.isEmpty {
            let joined = teammateNotes.joined(separator: "\n\n")
            messages.append(
                LLMChatMessage(
                    role: "user",
                    content: """
                    Teammates have already replied in this turn. Build on their ideas, avoid repeating them, and add your \(agent.role.lowercased()) perspective:

                    \(joined)
                    """
                )
            )
        }

        return messages
    }

    static func systemPrompt(for agent: Agent, channel: Channel, agents: [Agent]) -> String {
        let roster = channel.memberAgentIDs.compactMap { id in
            agents.first(where: { $0.id == id })
        }.map { "\($0.mentionToken) (\($0.role))" }.joined(separator: ", ")

        let channelLine: String
        switch channel.kind {
        case .direct:
            channelLine = "You are in a 1-on-1 direct message with the user."
        case .group:
            channelLine = "You are in the group channel \(channel.displayName). Topic: \(channel.topic.isEmpty ? "none" : channel.topic). Members: \(roster)."
        }

        return """
        \(agent.systemPrompt)

        You are \(agent.name) (\(agent.mentionToken)), role: \(agent.role).
        \(channelLine)
        Reply in Markdown. Be concise, specific, and collaborative. Do not prefix your reply with your name or handle.
        """
    }
}

struct LLMChatMessage: Codable, Hashable, Sendable {
    var role: String
    var content: String
}
