import Foundation

struct DemoTurnContext: Sendable {
    var agent: Agent
    var channel: Channel
    var userText: String
    var previousAgentReplies: [(name: String, role: String, text: String)]
    var isThread: Bool
}

enum DemoResponder {
    static func reply(for context: DemoTurnContext) -> String {
        let topic = topicPhrase(from: context.userText)
        let collab = collaborationPrefix(context)
        let body: String
        switch context.agent.handle {
        case "strategist":
            body = strategist(topic: topic, context: context)
        case "engineer":
            body = engineer(topic: topic, context: context)
        case "designer":
            body = designer(topic: topic, context: context)
        case "researcher":
            body = researcher(topic: topic, context: context)
        default:
            body = generic(topic: topic, context: context)
        }
        let threadNote = context.isThread ? "\n\n_Replying in thread so the main channel stays readable._" : ""
        return collab + body + threadNote
    }

    static func streamChunks(for text: String) -> [String] {
        var chunks: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if character.isWhitespace || character == "\n" || current.count >= 8 {
                chunks.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            chunks.append(current)
        }
        return chunks
    }

    private static func topicPhrase(from text: String) -> String {
        let cleaned = MentionParser.mentionedHandles(in: text).reduce(text) { partial, handle in
            partial.replacingOccurrences(of: "@\(handle)", with: "", options: .caseInsensitive)
        }
        .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { return "this request" }
        if cleaned.count <= 90 { return cleaned }
        return String(cleaned.prefix(87)) + "..."
    }

    private static func collaborationPrefix(_ context: DemoTurnContext) -> String {
        guard let previous = context.previousAgentReplies.last else { return "" }
        return "Building on \(previous.name)'s \(previous.role.lowercased()) notes: "
    }

    private static func strategist(topic: String, context: DemoTurnContext) -> String {
        """
        Here's a tight plan for **\(topic)**.

        **Outcome**
        - Define the user win in one sentence and the decision this work should unlock.
        - Success looks like: faster alignment, fewer rework loops, and a shippable slice this week.

        **Sequence**
        1. Clarify the audience and the single job-to-be-done.
        2. Cut scope to a demoable path with one happy flow and one recovery flow.
        3. Assign owners: research validates assumptions, design sketches the path, engineering sizes the slice.

        **Risks**
        - Vague success metrics will stall the team.
        - Parallel exploration without a decision owner creates duplicate work.

        If you want, I can turn this into a one-page brief the rest of the team can execute.
        """
    }

    private static func engineer(topic: String, context: DemoTurnContext) -> String {
        """
        Implementation sketch for **\(topic)**:

        ```swift
        struct WorkSlice {
            var title: String
            var owner: String
            var doneWhen: String
        }

        let slice = WorkSlice(
            title: "\(topic)",
            owner: "iOS",
            doneWhen: "Happy path works on device with persisted state"
        )
        ```

        **Build plan**
        - Model the data first: messages, members, and a small status enum.
        - Keep networking behind a protocol so Demo Mode and live APIs share the same UI.
        - Stream tokens into the message row; persist on completion and on cancel.
        - Add a stop control that cancels in-flight tasks without dropping already-streamed text.

        **Estimate**
        - Thin slice: 1 focused pass.
        - Hardening (errors, empty states, retries): a second pass.

        I can break this into tickets next if you want a checklist.
        """
    }

    private static func designer(topic: String, context: DemoTurnContext) -> String {
        """
        Design direction for **\(topic)**:

        **Layout**
        - Keep the primary action in the thumb zone and the conversation history scannable.
        - Use a strong channel header, quiet timestamps, and distinct agent colors so multi-agent threads stay readable.

        **Interaction**
        - Composer stays pinned; `@mention` opens a compact picker above the keyboard.
        - Tapping a message opens a thread instead of crowding the main timeline.
        - Typing indicators should name the agent: “Designer is thinking…”

        **Visual system**
        - Light and dark surfaces with one accent per agent.
        - Code blocks in a monospaced card with a copy affordance.
        - Unread badges on the workspace list, not inside every bubble.

        I can turn this into a screen-by-screen flow if that's useful.
        """
    }

    private static func researcher(topic: String, context: DemoTurnContext) -> String {
        """
        Research notes on **\(topic)**:

        **What good looks like**
        - People expect chat tools to keep context, show who is speaking, and make it obvious when work is in flight.
        - Multi-agent products fail when every bot repeats the same summary. Distinct roles and visible handoffs fix that.

        **Patterns worth borrowing**
        - Channel + DM split for scanning.
        - Threads for side debates.
        - Mentions when the user wants a specialist, team mode when they want a working session.

        **Open questions**
        1. Who is the primary user, and what decision do they need in the next 10 minutes?
        2. Which claims need evidence versus a fast opinion?
        3. What should we measure after the first session: time-to-answer, or quality of the plan?

        I can pull a short comparison matrix if you name two alternatives.
        """
    }

    private static func generic(topic: String, context: DemoTurnContext) -> String {
        """
        \(context.agent.role) take on **\(topic)**:

        - I would start from the user's goal, then name the smallest useful next step.
        - I'll stay in my lane as \(context.agent.mentionToken) and call out assumptions.
        - If another agent already covered a point, I'll extend it instead of restating it.

        Tell me the constraint that matters most — time, quality, or scope — and I'll refine this.
        """
    }
}

struct DemoLLMClient: LLMStreaming, @unchecked Sendable {
    var delayNanoseconds: UInt64 = 18_000_000

    func stream(_ request: LLMRequest) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                let lastUser = request.messages.last(where: { $0.role == "user" })?.content ?? "Hello"
                let chunks = DemoResponder.streamChunks(for: lastUser)
                // DemoLLMClient is a fallback streamer; WorkspaceStore uses DemoResponder directly
                // so it can pass agent/channel context. This path still streams something useful.
                let text = "Demo stream for: \(lastUser)"
                for chunk in DemoResponder.streamChunks(for: text) {
                    if Task.isCancelled {
                        continuation.finish(throwing: CancellationError())
                        return
                    }
                    continuation.yield(chunk)
                    try? await Task.sleep(nanoseconds: delayNanoseconds)
                }
                _ = chunks
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
