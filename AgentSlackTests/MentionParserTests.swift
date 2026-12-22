import XCTest
@testable import AgentSlack

final class MentionParserTests: XCTestCase {
    func testMentionedHandlesAreUniqueAndOrdered() {
        let handles = MentionParser.mentionedHandles(in: "Hey @engineer and @designer, then @engineer again")
        XCTAssertEqual(handles, ["engineer", "designer"])
    }

    func testEmailAddressesAreNotMentions() {
        let handles = MentionParser.mentionedHandles(in: "Write to team@example.com please")
        XCTAssertTrue(handles.isEmpty)
    }

    func testResolveAgentsHonorsMembership() {
        let engineer = Agent(name: "Engineer", handle: "engineer", role: "Eng", avatarSymbol: "hammer", accentColorHex: "000000", systemPrompt: "", model: "m")
        let designer = Agent(name: "Designer", handle: "designer", role: "Design", avatarSymbol: "paintbrush", accentColorHex: "000000", systemPrompt: "", model: "m")
        let resolved = MentionParser.resolveAgents(
            in: "@engineer @designer",
            from: [engineer, designer],
            limitedTo: [engineer.id]
        )
        XCTAssertEqual(resolved.map(\.handle), ["engineer"])
    }

    func testActiveQueryAtEndOfComposer() {
        let query = MentionParser.activeQuery(in: "Need help @des")
        XCTAssertEqual(query?.query, "des")
        XCTAssertEqual(query?.utf16Length, 4)
    }

    func testApplyingSuggestionReplacesQuery() {
        let designer = Agent(name: "Designer", handle: "designer", role: "Design", avatarSymbol: "paintbrush", accentColorHex: "000000", systemPrompt: "", model: "m")
        let query = MentionParser.activeQuery(in: "Ping @des")!
        let next = MentionParser.applying(designer, to: "Ping @des", query: query)
        XCTAssertEqual(next, "Ping @designer ")
    }
}
