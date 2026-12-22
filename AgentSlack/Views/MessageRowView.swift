import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MessageRowView: View {
    @Environment(WorkspaceStore.self) private var store
    var message: ChatMessage
    var showHeader: Bool
    var onOpenThread: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            avatar
            VStack(alignment: .leading, spacing: 4) {
                if showHeader {
                    header
                }
                bubble
                reactions
                if message.isTopLevel, store.replyCount(for: message.id) > 0, let onOpenThread {
                    Button(action: onOpenThread) {
                        Label("\(store.replyCount(for: message.id)) \(store.replyCount(for: message.id) == 1 ? "reply" : "replies")", systemImage: "bubble.left.and.bubble.right")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppTheme.accent)
                    .padding(.top, 2)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, showHeader ? 8 : 2)
        .contextMenu { contextMenu }
    }

    @ViewBuilder
    private var avatar: some View {
        if showHeader {
            switch message.author {
            case .user:
                AgentAvatarView(agent: nil, size: 34, fallbackSymbol: "person.fill", fallbackColor: AppTheme.brand)
            case .agent(let id):
                AgentAvatarView(agent: store.agent(for: id), size: 34)
            case .system:
                AgentAvatarView(agent: nil, size: 34, fallbackSymbol: "sparkles", fallbackColor: .secondary)
            }
        } else {
            Color.clear.frame(width: 34, height: 1)
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text(authorName)
                .font(.subheadline.weight(.semibold))
            if let agent = authorAgent {
                RoleBadge(text: agent.role, color: agent.accentColor)
            }
            Text(Self.timeFormatter.string(from: message.createdAt))
                .font(.caption2)
                .foregroundStyle(.secondary)
            if message.isStreaming {
                Text("streaming")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if message.isStopped {
                Text("stopped")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var bubble: some View {
        MarkdownMessageView(text: message.text.isEmpty && message.isStreaming ? " " : message.text, isUser: false)
            .padding(.vertical, 2)
    }

    @ViewBuilder
    private var reactions: some View {
        if !message.reactions.isEmpty {
            HStack(spacing: 6) {
                ForEach(message.reactions) { reaction in
                    Button {
                        store.toggleReaction(messageID: message.id, emoji: reaction.emoji)
                    } label: {
                        Text("\(reaction.emoji) \(reaction.count)")
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(reaction.reactedByUser ? AppTheme.accent.opacity(0.18) : Color.primary.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var contextMenu: some View {
        Button("Copy", systemImage: "doc.on.doc") {
            #if canImport(UIKit)
            UIPasteboard.general.string = message.text
            #endif
        }
        if message.isTopLevel, let onOpenThread {
            Button("Reply in thread", systemImage: "arrowshape.turn.up.left") {
                onOpenThread()
            }
        }
        Menu("React") {
            ForEach(AppTheme.reactionChoices, id: \.self) { emoji in
                Button(emoji) {
                    store.toggleReaction(messageID: message.id, emoji: emoji)
                }
            }
        }
    }

    private var authorAgent: Agent? {
        if case .agent(let id) = message.author { return store.agent(for: id) }
        return nil
    }

    private var authorName: String {
        switch message.author {
        case .user: return "You"
        case .agent(let id): return store.agent(for: id)?.name ?? "Agent"
        case .system: return "AgentSlack"
        }
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()
}

struct TypingIndicatorView: View {
    var agents: [Agent]

    var body: some View {
        if !agents.isEmpty {
            HStack(spacing: 8) {
                ForEach(agents) { agent in
                    HStack(spacing: 6) {
                        AgentAvatarView(agent: agent, size: 18)
                        Text("\(agent.name) is thinking")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ProgressView()
                            .controlSize(.mini)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(agent.accentColor.opacity(0.12), in: Capsule())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }
}
