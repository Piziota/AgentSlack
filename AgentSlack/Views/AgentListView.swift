import SwiftUI

struct AgentListView: View {
    @Environment(WorkspaceStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editorAgent: Agent?
    @State private var isCreating = false

    var body: some View {
        List {
            ForEach(store.agents) { agent in
                Button {
                    editorAgent = agent
                } label: {
                    HStack(spacing: 12) {
                        AgentAvatarView(agent: agent, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(agent.name)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.primary)
                                RoleBadge(text: agent.role, color: agent.accentColor)
                            }
                            Text("\(agent.mentionToken) · \(agent.model)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !agent.isActive {
                            Text("Inactive")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        store.deleteAgent(agent)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    Button {
                        store.duplicateAgent(agent)
                    } label: {
                        Label("Duplicate", systemImage: "plus.square.on.square")
                    }
                    .tint(.indigo)
                }
            }
        }
        .navigationTitle("Agents")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") { dismiss() }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCreating = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $editorAgent) { agent in
            NavigationStack {
                AgentEditorView(agent: agent, isNew: false)
            }
        }
        .sheet(isPresented: $isCreating) {
            NavigationStack {
                AgentEditorView(
                    agent: Agent(
                        name: "New Agent",
                        handle: "agent",
                        role: "Assistant",
                        avatarSymbol: "sparkles",
                        accentColorHex: "7C5CFF",
                        systemPrompt: "You are a helpful teammate. Be concise and specific.",
                        model: store.settings.defaultModel
                    ),
                    isNew: true
                )
            }
        }
    }
}

struct AgentEditorView: View {
    @Environment(WorkspaceStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var agent: Agent
    var isNew: Bool

    var body: some View {
        Form {
            Section("Identity") {
                TextField("Name", text: $agent.name)
                TextField("Handle", text: $agent.handle)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Role", text: $agent.role)
                Toggle("Active", isOn: $agent.isActive)
            }

            Section("Avatar") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 10) {
                    ForEach(StarterData.avatarChoices, id: \.self) { symbol in
                        Button {
                            agent.avatarSymbol = symbol
                        } label: {
                            Image(systemName: symbol)
                                .frame(width: 32, height: 32)
                                .background(agent.avatarSymbol == symbol ? agent.accentColor.opacity(0.2) : Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack {
                    AgentAvatarView(agent: agent, size: 44)
                    Text(agent.mentionToken)
                        .font(.headline)
                }
            }

            Section("Accent color") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 10) {
                    ForEach(StarterData.colorChoices, id: \.self) { hex in
                        Button {
                            agent.accentColorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay {
                                    if agent.accentColorHex == hex {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section("Model") {
                TextField("Model", text: $agent.model)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Base URL override (optional)", text: baseURLBinding)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            }

            Section("System prompt") {
                TextEditor(text: $agent.systemPrompt)
                    .frame(minHeight: 140)
            }

            if !isNew {
                Section {
                    Button("Duplicate agent") {
                        store.duplicateAgent(agent)
                        dismiss()
                    }
                    Button("Delete agent", role: .destructive) {
                        store.deleteAgent(agent)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(isNew ? "New Agent" : "Edit Agent")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    store.upsertAgent(agent)
                    dismiss()
                }
                .disabled(agent.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var baseURLBinding: Binding<String> {
        Binding(
            get: { agent.baseURLOverride ?? "" },
            set: { agent.baseURLOverride = $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        )
    }
}
