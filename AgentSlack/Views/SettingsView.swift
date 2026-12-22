import SwiftUI

struct SettingsView: View {
    @Environment(WorkspaceStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = ""
    @State private var showKey = false

    var body: some View {
        Form {
            Section {
                Picker("Provider", selection: providerBinding) {
                    ForEach(APIProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                TextField("Base URL", text: baseURLBinding)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                TextField("Default model", text: modelBinding)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("API")
            } footer: {
                Text("AgentSlack talks to OpenAI-compatible Chat Completions endpoints and streams tokens over SSE.")
            }

            Section {
                HStack {
                    if showKey {
                        TextField("API key", text: $apiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } else {
                        SecureField("API key", text: $apiKey)
                    }
                    Button(showKey ? "Hide" : "Show") { showKey.toggle() }
                        .font(.caption)
                }
                Button("Save key to Keychain") {
                    store.saveAPIKey(apiKey)
                }
                if store.hasStoredAPIKey {
                    Button("Remove saved key", role: .destructive) {
                        apiKey = ""
                        store.saveAPIKey("")
                    }
                }
            } header: {
                Text("Keychain")
            } footer: {
                Text(store.hasStoredAPIKey ? "A key is stored for \(store.settings.provider.displayName)." : "No API key saved for this provider.")
            }

            Section {
                Toggle("Force Demo Mode", isOn: demoBinding)
                LabeledContent("Currently using") {
                    Text(store.isDemoMode ? "Demo Mode" : "Live API")
                }
            } header: {
                Text("Demo Mode")
            } footer: {
                Text("Demo Mode turns on automatically when no API key is saved, so you can try 1-on-1 and team chats immediately.")
            }

            Section("Team Mode") {
                Picker("Default", selection: teamModeBinding) {
                    ForEach(TeamMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                Text(store.settings.teamMode.subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Appearance") {
                Picker("Theme", selection: appearanceBinding) {
                    ForEach(AppearancePreference.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                TextField("Workspace name", text: workspaceBinding)
            }

            Section("About") {
                LabeledContent("App", value: "AgentSlack")
                LabeledContent("Agents", value: "\(store.agents.count)")
                LabeledContent("Channels", value: "\(store.groupChannels.count)")
            }
        }
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .onAppear {
            store.refreshAPIKeyState()
            apiKey = store.apiKeyDraft
        }
        .onChange(of: store.settings.provider) { _, _ in
            store.refreshAPIKeyState()
            apiKey = store.apiKeyDraft
        }
    }

    private var providerBinding: Binding<APIProvider> {
        Binding(
            get: { store.settings.provider },
            set: { provider in
                store.updateSettings { $0.applyProviderDefaults(provider) }
            }
        )
    }

    private var baseURLBinding: Binding<String> {
        Binding(
            get: { store.settings.baseURL },
            set: { value in store.updateSettings { $0.baseURL = value } }
        )
    }

    private var modelBinding: Binding<String> {
        Binding(
            get: { store.settings.defaultModel },
            set: { value in store.updateSettings { $0.defaultModel = value } }
        )
    }

    private var demoBinding: Binding<Bool> {
        Binding(
            get: { store.settings.demoModeForced },
            set: { value in store.updateSettings { $0.demoModeForced = value } }
        )
    }

    private var teamModeBinding: Binding<TeamMode> {
        Binding(
            get: { store.settings.teamMode },
            set: { value in store.updateSettings { $0.teamMode = value } }
        )
    }

    private var appearanceBinding: Binding<AppearancePreference> {
        Binding(
            get: { store.settings.appearance },
            set: { value in store.updateSettings { $0.appearance = value } }
        )
    }

    private var workspaceBinding: Binding<String> {
        Binding(
            get: { store.settings.workspaceName },
            set: { value in store.updateSettings { $0.workspaceName = value } }
        )
    }
}
