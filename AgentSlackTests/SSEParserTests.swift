import XCTest
@testable import AgentSlack

final class SSEParserTests: XCTestCase {
    func testParsesChunkedEvents() {
        var parser = SSEParser()
        let first = parser.push("data: {\"choices\":[{\"delta\":{\"content\":\"Hel")
        XCTAssertTrue(first.isEmpty)
        let second = parser.push("lo\"}}]}\n\ndata: [DONE]\n\n")
        XCTAssertEqual(second.count, 2)
        XCTAssertEqual(SSEParser.deltaContent(from: second[0]), "Hello")
        XCTAssertTrue(SSEParser.isDone(second[1]))
    }

    func testIgnoresCommentsAndJoinsDataLines() {
        let payload = SSEParser.payload(from: ": keep-alive\ndata: hello\ndata: world")
        XCTAssertEqual(payload, "hello\nworld")
    }

    func testCompletionsURLAppendsPath() throws {
        let url = try LLMClient.completionsURL(from: "https://api.x.ai/v1/")
        XCTAssertEqual(url.absoluteString, "https://api.x.ai/v1/chat/completions")
    }
}
