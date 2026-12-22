import XCTest
@testable import AgentSlack

final class GroupOrchestratorTests: XCTestCase {
    func testDirectMessageTargetsTheSingleAgent() {
        let agent = sampleAgent("engineer")
        let channel = Channel(name: "Engineer", kind: .direct, memberAgentIDs: [agent.id])
        let plan = GroupOrchestrator.plan(channel: channel, agents: [agent], mentionedAgentIDs: [], teamMode: .parallel)
        XCTAssertEqual(plan.agentIDs, [agent.id])
        XCTAssertEqual(plan.reason, "direct-message")
    }

    func testMentionsOverrideTeamMode() {
        let engineer = sampleAgent("engineer")
        let designer = sampleAgent("designer")
        let channel = Channel(name: "all-agents", kind: .group, memberAgentIDs: [engineer.id, designer.id], isBuiltIn: true)
        let plan = GroupOrchestrator.plan(
            channel: channel,
            agents: [engineer, designer],
            mentionedAgentIDs: [designer.id],
            teamMode: .parallel
        )
        XCTAssertEqual(plan.agentIDs, [designer.id])
        XCTAssertEqual(plan.reason, "mentions")
    }

    func testTeamModeUsesAllActiveMembersWhenNobodyIsMentioned() {
        let engineer = sampleAgent("engineer")
        var designer = sampleAgent("designer")
        designer.isActive = false
        let researcher = sampleAgent("researcher")
        let channel = Channel(name: "all-agents", kind: .group, memberAgentIDs: [engineer.id, designer.id, researcher.id])
        let plan = GroupOrchestrator.plan(
            channel: channel,
            agents: [engineer, designer, researcher],
            mentionedAgentIDs: [],
            teamMode: .sequential
        )
        XCTAssertEqual(plan.agentIDs, [engineer.id, researcher.id])
        XCTAssertEqual(plan.mode, .sequential)
        XCTAssertEqual(plan.reason, "team-mode")
    }

    func testSequentialPromptIncludesTeammateNotes() {
        let engineer = sampleAgent("engineer")
        let channel = Channel(name: "all-agents", topic: "Ship it", kind: .group, memberAgentIDs: [engineer.id])
        let history = [ChatMessage(channelID: channel.id, author: .user, text: "Plan the launch")]
        let messages = GroupOrchestrator.llmMessages(
            agent: engineer,
            channel: channel,
            history: history,
            agents: [engineer],
            teammateNotes: ["@strategist: Cut scope to one flow."]
        )
        XCTAssertEqual(messages.first?.role, "system")
        XCTAssertTrue(messages.last?.content.contains("Cut scope to one flow.") == true)
    }

    private func sampleAgent(_ handle: String) -> Agent {
        Agent(name: handle.capitalized, handle: handle, role: handle, avatarSymbol: "sparkles", accentColorHex: "7C5CFF", systemPrompt: "Help", model: "grok-3")
    }
}
