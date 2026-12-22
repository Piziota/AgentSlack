import SwiftUI

struct ComposerView: View {
    @Environment(WorkspaceStore.self) private var store
    var channel: Channel
    var threadRootID: UUID?
    @Binding var draft: String
    var onSend: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            if let query = MentionParser.activeQuery(in: draft) {
                mentionPicker(query)
            }

            if channel.kind == .group {
                teamModeBar
            }

            HStack(alignment: .bottom, spacing: 8) {
                Button {
                    insertAt()
                } label: {
                    Image(systemName: "at")
                        .font(.body.weight(.semibold))
                        .frame(width: 32, height: 32)
                }
                .disabled(channel.kind == .direct)

                TextField(placeholder, text: $draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...6)
                    .focused($focused)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                if store.isGenerating(channelID: channel.id, threadRootID: threadRootID) {
                    Button(role: .destructive) {
                        store.cancelGeneration(channelID: channel.id, threadRootID: threadRootID)
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.title2)
                    }
                    .accessibilityLabel("Stop response")
                } else {
                    Button(action: onSend) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                            .foregroundStyle(canSend ? AppTheme.accent : Color.secondary)
                    }
                    .disabled(!canSend)
                    .accessibilityLabel("Send")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !store.isGenerating(channelID: channel.id, threadRootID: threadRootID)
    }

    private var placeholder: String {
        if threadRootID != nil { return "Reply in thread" }
        if channel.kind == .direct { return "Message \(channel.displayName)" }
        return "Message \(channel.displayName)"
    }

    private var teamModeBar: some View {
        HStack {
            Picker("Team Mode", selection: teamModeBinding) {
                ForEach(TeamMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            Text(store.settings.teamMode.subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var teamModeBinding: Binding<TeamMode> {
        Binding(
            get: { store.settings.teamMode },
            set: { newValue in store.updateSettings { $0.teamMode = newValue } }
        )
    }

    private func mentionPicker(_ query: MentionQuery) -> some View {
        let suggestions = MentionParser.suggestions(for: query, agents: store.agents, memberIDs: channel.memberAgentIDs)
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if suggestions.isEmpty {
                    Text("No matching agents")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                }
                ForEach(suggestions) { agent in
                    Button {
                        draft = MentionParser.applying(agent, to: draft, query: query)
                    } label: {
                        HStack(spacing: 6) {
                            AgentAvatarView(agent: agent, size: 22)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(agent.mentionToken)
                                    .font(.caption.weight(.semibold))
                                Text(agent.role)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(agent.accentColor.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func insertAt() {
        if draft.isEmpty || draft.last?.isWhitespace == true {
            draft.append("@")
        } else {
            draft.append(" @")
        }
        focused = true
    }
}
