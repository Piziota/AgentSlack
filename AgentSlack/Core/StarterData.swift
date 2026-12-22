import Foundation

enum StarterData {
    static func makeSnapshot(defaultModel: String) -> WorkspaceSnapshot {
        let agents = starterAgents(defaultModel: defaultModel)
        let allAgents = Channel(
            name: "all-agents",
            topic: "Team room for every active agent. Mention someone or let Team Mode run the room.",
            kind: .group,
            memberAgentIDs: agents.map(\.id),
            isBuiltIn: true
        )
        let dms = agents.map { agent in
            Channel(
                name: agent.name,
                topic: agent.role,
                kind: .direct,
                memberAgentIDs: [agent.id],
                isBuiltIn: true
            )
        }

        var messages: [ChatMessage] = [
            ChatMessage(
                channelID: allAgents.id,
                author: .system,
                text: "Welcome to **#all-agents**. Every starter agent is in this room. Try `@engineer` to target one teammate, or send a message with Team Mode on so the group can collaborate."
            )
        ]
        for (agent, dm) in zip(agents, dms) {
            messages.append(
                ChatMessage(
                    channelID: dm.id,
                    author: .agent(agent.id),
                    text: "Hi — I'm **\(agent.name)**, your \(agent.role.lowercased()). Ask me anything in this DM, or find me in `#all-agents`."
                )
            )
        }

        return WorkspaceSnapshot(
            agents: agents,
            channels: [allAgents] + dms,
            messages: messages,
            settings: .default,
            schemaVersion: WorkspaceSnapshot.currentSchemaVersion
        )
    }

    static func starterAgents(defaultModel: String) -> [Agent] {
        [
            Agent(
                name: "Strategist",
                handle: "strategist",
                role: "Product strategy",
                avatarSymbol: "flag.checkered",
                accentColorHex: "7C5CFF",
                systemPrompt: "You are a sharp product strategist. Clarify goals, cut scope, name tradeoffs, and propose a sequenced plan. Prefer short structured Markdown with bullets.",
                model: defaultModel
            ),
            Agent(
                name: "Engineer",
                handle: "engineer",
                role: "Software engineering",
                avatarSymbol: "hammer.fill",
                accentColorHex: "3B82F6",
                systemPrompt: "You are a pragmatic senior engineer. Propose architecture, data models, and implementation steps. Use fenced code blocks when they help. Call out risks and testing.",
                model: defaultModel
            ),
            Agent(
                name: "Designer",
                handle: "designer",
                role: "Product design",
                avatarSymbol: "paintbrush.pointed.fill",
                accentColorHex: "EC4899",
                systemPrompt: "You are a product designer. Focus on user flows, hierarchy, interaction, and accessibility. Be concrete about screens, states, and copy.",
                model: defaultModel
            ),
            Agent(
                name: "Researcher",
                handle: "researcher",
                role: "Research",
                avatarSymbol: "magnifyingglass",
                accentColorHex: "10B981",
                systemPrompt: "You are a careful researcher. Separate facts, assumptions, and open questions. Offer comparable patterns and what evidence would change the recommendation.",
                model: defaultModel
            )
        ]
    }

    static let avatarChoices = [
        "flag.checkered", "hammer.fill", "paintbrush.pointed.fill", "magnifyingglass",
        "brain.head.profile", "lightbulb.fill", "book.fill", "chart.line.uptrend.xyaxis",
        "person.crop.circle", "sparkles", "wrench.and.screwdriver.fill", "globe",
        "bubble.left.and.bubble.right.fill", "terminal.fill", "pencil.and.outline", "leaf.fill"
    ]

    static let colorChoices = [
        "7C5CFF", "3B82F6", "EC4899", "10B981", "F59E0B", "EF4444", "06B6D4", "8B5CF6", "64748B", "F97316"
    ]
}
