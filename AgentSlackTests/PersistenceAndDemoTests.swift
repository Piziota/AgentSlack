import XCTest
@testable import AgentSlack

final class PersistenceAndDemoTests: XCTestCase {
    func testRoundTripSnapshot() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let store = PersistenceStore(fileURL: directory.appendingPathComponent("workspace.json"))
        let snapshot = StarterData.makeSnapshot(defaultModel: "grok-3")
        try store.save(snapshot)
        let loaded = try store.load()
        XCTAssertEqual(loaded?.agents.count, 4)
        XCTAssertEqual(loaded?.channels.contains(where: { $0.name == "all-agents" }), true)
        XCTAssertEqual(loaded?.messages.isEmpty, false)
    }

    func testMessageBlockParserSplitsFencedCode() {
        let text = """
        Intro
        ```swift
        let x = 1
        ```
        Outro
        """
        let blocks = MessageBlockParser.parse(text)
        XCTAssertEqual(blocks.count, 3)
        guard case .code(let language, let code) = blocks[1] else {
            return XCTFail("Expected a code block")
        }
        XCTAssertEqual(language, "swift")
        XCTAssertEqual(code, "let x = 1")
    }

    func testDemoResponderBuildsOnPreviousAgent() {
        let engineer = StarterData.starterAgents(defaultModel: "grok-3").first(where: { $0.handle == "engineer" })!
        let channel = Channel(name: "all-agents", kind: .group, memberAgentIDs: [engineer.id])
        let reply = DemoResponder.reply(
            for: DemoTurnContext(
                agent: engineer,
                channel: channel,
                userText: "Design a settings screen",
                previousAgentReplies: [("Strategist", "Product strategy", "Cut scope.")],
                isThread: false
            )
        )
        XCTAssertTrue(reply.contains("Building on Strategist"))
        XCTAssertTrue(reply.contains("```swift"))
    }

    func testStarterHandlesAreNormalized() {
        XCTAssertEqual(Agent.normalizeHandle("@Design Lead"), "designlead")
        XCTAssertEqual(Channel.normalizeName("#Launch Plan", kind: .group), "launch-plan")
    }
}
