import SwiftUI

struct ThreadView: View {
    @Environment(WorkspaceStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var channelID: UUID
    var rootID: UUID
    @State private var draft = ""

    var body: some View {
        Group {
            if let channel = store.channel(for: channelID) {
                VStack(spacing: 0) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(store.threadMessages(rootID: rootID).enumerated()), id: \.element.id) { index, message in
                                    MessageRowView(
                                        message: message,
                                        showHeader: shouldShowHeader(at: index, in: store.threadMessages(rootID: rootID)),
                                        onOpenThread: nil
                                    )
                                    .id(message.id)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                        .onChange(of: store.threadMessages(rootID: rootID).last?.text) { _, _ in
                            if let last = store.threadMessages(rootID: rootID).last {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }

                    TypingIndicatorView(agents: store.typingAgents(channelID: channelID, threadRootID: rootID))

                    ComposerView(channel: channel, threadRootID: rootID, draft: $draft) {
                        store.send(text: draft, channelID: channelID, threadRootID: rootID)
                        draft = ""
                    }
                }
                .navigationTitle("Thread")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                }
            } else {
                ContentUnavailableView("Thread unavailable", systemImage: "bubble.left")
            }
        }
    }

    private func shouldShowHeader(at index: Int, in messages: [ChatMessage]) -> Bool {
        guard index > 0 else { return true }
        let current = messages[index]
        let previous = messages[index - 1]
        if current.author != previous.author { return true }
        return current.createdAt.timeIntervalSince(previous.createdAt) > 300
    }
}
