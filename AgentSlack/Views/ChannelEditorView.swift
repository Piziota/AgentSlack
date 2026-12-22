import SwiftUI

struct ChannelEditorView: View {
    @Environment(WorkspaceStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var channelID: UUID?

    @State private var name = ""
    @State private var topic = ""
    @State private var memberIDs: Set<UUID> = []

    private var existing: Channel? {
        channelID.flatMap { store.channel(for: $0) }
    }

    var body: some View {
        Form {
            Section("Channel") {
                TextField("Name", text: $name)
                    .textInputAutocapitalization(.never)
                    .disabled(existing?.isBuiltIn == true)
                TextField("Topic", text: $topic, axis: .vertical)
                    .lineLimit(2...4)
            }

            Section("Members") {
                if existing?.isBuiltIn == true && existing?.kind == .group {
                    Text("Every agent is a member of #all-agents.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(store.agents) { agent in
                    Button {
                        toggle(agent.id)
                    } label: {
                        HStack {
                            AgentAvatarView(agent: agent, size: 28)
                            VStack(alignment: .leading) {
                                Text(agent.name).foregroundStyle(.primary)
                                Text(agent.mentionToken).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if memberIDs.contains(agent.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                    }
                    .disabled(existing?.isBuiltIn == true && existing?.kind == .group)
                }
            }

            if let existing, !existing.isBuiltIn {
                Section {
                    Button("Delete channel", role: .destructive) {
                        store.deleteChannel(existing)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(existing == nil ? "New Channel" : "Channel Details")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(existing == nil ? "Create" : "Save") {
                    save()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || memberIDs.isEmpty)
            }
        }
        .onAppear(perform: hydrate)
    }

    private func hydrate() {
        if let existing {
            name = existing.name
            topic = existing.topic
            memberIDs = Set(existing.memberAgentIDs)
        } else {
            memberIDs = Set(store.agents.map(\.id))
        }
    }

    private func toggle(_ id: UUID) {
        if memberIDs.contains(id) {
            memberIDs.remove(id)
        } else {
            memberIDs.insert(id)
        }
    }

    private func save() {
        if var existing {
            existing.name = name
            existing.topic = topic
            existing.memberAgentIDs = store.agents.map(\.id).filter { memberIDs.contains($0) }
            store.updateChannel(existing)
        } else {
            _ = store.createChannel(
                name: name,
                topic: topic,
                memberIDs: store.agents.map(\.id).filter { memberIDs.contains($0) }
            )
        }
        dismiss()
    }
}
