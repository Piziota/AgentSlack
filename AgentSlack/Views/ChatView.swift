import SwiftUI

struct ChatView: View {
    @Environment(WorkspaceStore.self) private var store
    var channelID: UUID
    @State private var draft = ""
    @State private var threadRoot: ChatMessage?
    @State private var showChannelEditor = false

    var body: some View {
        Group {
            if let channel = store.channel(for: channelID) {
                conversation(channel)
            } else {
                ContentUnavailableView("Channel unavailable", systemImage: "bubble.left")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.markRead(channelID) }
        .onDisappear { store.markRead(channelID) }
    }

    private func conversation(_ channel: Channel) -> some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(store.topLevelMessages(in: channel.id).enumerated()), id: \.element.id) { index, message in
                            MessageRowView(
                                message: message,
                                showHeader: shouldShowHeader(at: index, in: store.topLevelMessages(in: channel.id)),
                                onOpenThread: { threadRoot = message }
                            )
                            .id(message.id)
                            .onTapGesture {
                                threadRoot = message
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
                .onChange(of: store.messages.count) { _, _ in
                    scrollToBottom(proxy: proxy, channelID: channel.id)
                }
                .onChange(of: store.topLevelMessages(in: channel.id).last?.text) { _, _ in
                    scrollToBottom(proxy: proxy, channelID: channel.id)
                }
            }

            TypingIndicatorView(agents: store.typingAgents(channelID: channel.id, threadRootID: nil))

            ComposerView(channel: channel, threadRootID: nil, draft: $draft) {
                store.send(text: draft, channelID: channel.id, threadRootID: nil)
                draft = ""
            }
        }
        .navigationTitle(channel.displayName)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text(channel.displayName)
                        .font(.headline)
                    Text(subtitle(for: channel))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if channel.kind == .group {
                    Button {
                        showChannelEditor = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                }
            }
        }
        .sheet(item: $threadRoot) { root in
            NavigationStack {
                ThreadView(channelID: channel.id, rootID: root.id)
            }
        }
        .sheet(isPresented: $showChannelEditor) {
            NavigationStack {
                ChannelEditorView(channelID: channel.id)
            }
        }
    }

    private func subtitle(for channel: Channel) -> String {
        if channel.kind == .direct, let agent = store.agents.first(where: { channel.memberAgentIDs.contains($0.id) }) {
            return "\(agent.mentionToken) · \(agent.role)"
        }
        let count = channel.memberAgentIDs.count
        let topic = channel.topic.isEmpty ? "\(count) agents" : channel.topic
        return topic
    }

    private func shouldShowHeader(at index: Int, in messages: [ChatMessage]) -> Bool {
        guard index > 0 else { return true }
        let current = messages[index]
        let previous = messages[index - 1]
        if current.author != previous.author { return true }
        return current.createdAt.timeIntervalSince(previous.createdAt) > 300
    }

    private func scrollToBottom(proxy: ScrollViewProxy, channelID: UUID) {
        if let last = store.topLevelMessages(in: channelID).last {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }
}
