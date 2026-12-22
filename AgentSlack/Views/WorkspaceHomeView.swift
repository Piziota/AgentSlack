import SwiftUI

struct WorkspaceHomeView: View {
    @Environment(WorkspaceStore.self) private var store
    @State private var searchText = ""
    @State private var showNewChannel = false
    @State private var showAgents = false
    @State private var showSettings = false
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if store.isDemoMode {
                    Section {
                        Label("Demo Mode is on — replies are simulated locally. Add an API key in Settings to use a live model.", systemImage: "sparkles")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    channelsSection
                    directsSection
                } else {
                    searchSection
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(store.settings.workspaceName)
            .searchable(text: $searchText, prompt: "Search channels and messages")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("New channel", systemImage: "plus.bubble") { showNewChannel = true }
                        Button("Manage agents", systemImage: "person.3") { showAgents = true }
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
            .navigationDestination(for: UUID.self) { channelID in
                ChatView(channelID: channelID)
            }
            .sheet(isPresented: $showNewChannel) {
                NavigationStack {
                    ChannelEditorView(channelID: nil)
                }
            }
            .sheet(isPresented: $showAgents) {
                NavigationStack {
                    AgentListView()
                }
            }
            .sheet(isPresented: $showSettings) {
                NavigationStack {
                    SettingsView()
                }
            }
        }
    }

    private var channelsSection: some View {
        Section {
            ForEach(filtered(store.groupChannels)) { channel in
                NavigationLink(value: channel.id) {
                    ChannelRow(channel: channel, unread: store.unreadCount(for: channel), agents: store.agents)
                }
            }
        } header: {
            HStack {
                Text("Channels")
                Spacer()
                Button {
                    showNewChannel = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
    }

    private var directsSection: some View {
        Section {
            ForEach(filtered(store.directChannels)) { channel in
                NavigationLink(value: channel.id) {
                    ChannelRow(channel: channel, unread: store.unreadCount(for: channel), agents: store.agents)
                }
            }
        } header: {
            HStack {
                Text("Direct Messages")
                Spacer()
                Button {
                    showAgents = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
    }

    private var searchSection: some View {
        let results = store.searchResults(query: searchText)
        return Group {
            Section("Channels & DMs") {
                if results.channels.isEmpty {
                    Text("No matching conversations")
                        .foregroundStyle(.secondary)
                }
                ForEach(results.channels) { channel in
                    NavigationLink(value: channel.id) {
                        ChannelRow(channel: channel, unread: store.unreadCount(for: channel), agents: store.agents)
                    }
                }
            }
            Section("Messages") {
                if results.messages.isEmpty {
                    Text("No matching messages")
                        .foregroundStyle(.secondary)
                }
                ForEach(results.messages) { message in
                    Button {
                        path.append(message.channelID)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.channel(for: message.channelID)?.displayName ?? "Conversation")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(message.previewText)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
    }

    private func filtered(_ channels: [Channel]) -> [Channel] {
        channels
    }
}

struct ChannelRow: View {
    var channel: Channel
    var unread: Int
    var agents: [Agent]

    var body: some View {
        HStack(spacing: 12) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                Text(channel.displayName)
                    .font(.body.weight(unread > 0 ? .semibold : .regular))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if unread > 0 {
                Text("\(unread)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(AppTheme.accent, in: Capsule())
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var leading: some View {
        if channel.kind == .direct, let agent = agents.first(where: { channel.memberAgentIDs.contains($0.id) }) {
            AgentAvatarView(agent: agent, size: 36)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppTheme.brand.opacity(0.15))
                Text("#")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(AppTheme.brand)
            }
            .frame(width: 36, height: 36)
        }
    }

    private var subtitle: String {
        if channel.kind == .direct, let agent = agents.first(where: { channel.memberAgentIDs.contains($0.id) }) {
            return "\(agent.mentionToken) · \(agent.role)"
        }
        if !channel.topic.isEmpty { return channel.topic }
        return "\(channel.memberAgentIDs.count) members"
    }
}
