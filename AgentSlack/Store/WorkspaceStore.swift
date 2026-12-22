import Foundation
import Observation

struct TypingState: Identifiable, Hashable, Sendable {
    var id: UUID { agentID }
    var agentID: UUID
    var channelID: UUID
    var threadRootID: UUID?
}

@MainActor
@Observable
final class WorkspaceStore {
    var agents: [Agent] = []
    var channels: [Channel] = []
    var messages: [ChatMessage] = []
    var settings: AppSettings = .default
    var typing: [TypingState] = []
    var inFlightKeys: Set<String> = []
    var banner: String?
    var apiKeyDraft: String = ""
    var hasStoredAPIKey: Bool = false

    private var persistence: PersistenceStore?
    private var saveTask: Task<Void, Never>?
    private var generationTasks: [String: Task<Void, Never>] = [:]
    private let llmClient: LLMStreaming
    private let demoDelayNanoseconds: UInt64

    init(
        persistence: PersistenceStore? = nil,
        llmClient: LLMStreaming = LLMClient(),
        demoDelayNanoseconds: UInt64 = 16_000_000
    ) {
        self.persistence = persistence
        self.llmClient = llmClient
        self.demoDelayNanoseconds = demoDelayNanoseconds
    }

    var isDemoMode: Bool {
        settings.demoModeForced || !hasStoredAPIKey
    }

    var groupChannels: [Channel] {
        channels.filter { $0.kind == .group }.sorted { lhs, rhs in
            if lhs.isBuiltIn != rhs.isBuiltIn { return lhs.isBuiltIn && !rhs.isBuiltIn }
            return lhs.name < rhs.name
        }
    }

    var directChannels: [Channel] {
        channels.filter { $0.kind == .direct }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func load() {
        do {
            if persistence == nil {
                persistence = try PersistenceStore.applicationSupport()
            }
            if let snapshot = try persistence?.load(), !snapshot.agents.isEmpty {
                apply(snapshot)
            } else {
                apply(StarterData.makeSnapshot(defaultModel: settings.defaultModel))
                persistNow()
            }
        } catch {
            apply(StarterData.makeSnapshot(defaultModel: AppSettings.default.defaultModel))
            banner = "Started with a fresh workspace because saved data could not be loaded."
        }
        refreshAPIKeyState()
        syncAllAgentsMembership()
        syncDirectMessages()
    }

    func refreshAPIKeyState() {
        hasStoredAPIKey = KeychainStore.hasAPIKey(account: settings.provider.keychainAccount)
        apiKeyDraft = KeychainStore.loadAPIKey(account: settings.provider.keychainAccount) ?? ""
    }

    func saveAPIKey(_ key: String) {
        do {
            try KeychainStore.saveAPIKey(key, account: settings.provider.keychainAccount)
            refreshAPIKeyState()
            banner = hasStoredAPIKey ? "API key saved to Keychain." : "API key cleared."
        } catch {
            banner = error.localizedDescription
        }
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        mutate(&settings)
        refreshAPIKeyState()
        scheduleSave()
    }

    func agent(for id: UUID) -> Agent? {
        agents.first(where: { $0.id == id })
    }

    func channel(for id: UUID) -> Channel? {
        channels.first(where: { $0.id == id })
    }

    func dmChannel(for agentID: UUID) -> Channel? {
        channels.first(where: { $0.kind == .direct && $0.memberAgentIDs == [agentID] })
    }

    func topLevelMessages(in channelID: UUID) -> [ChatMessage] {
        messages.filter { $0.channelID == channelID && $0.isTopLevel }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func threadMessages(rootID: UUID) -> [ChatMessage] {
        messages.filter { $0.id == rootID || $0.threadRootID == rootID }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func replyCount(for messageID: UUID) -> Int {
        messages.filter { $0.threadRootID == messageID }.count
    }

    func unreadCount(for channel: Channel) -> Int {
        let lastRead = channel.lastReadAt ?? .distantPast
        return messages.filter {
            $0.channelID == channel.id && $0.createdAt > lastRead && !$0.author.isUser && !$0.isStreaming
        }.count
    }

    func markRead(_ channelID: UUID) {
        guard let index = channels.firstIndex(where: { $0.id == channelID }) else { return }
        channels[index].lastReadAt = Date()
        scheduleSave()
    }

    func searchResults(query: String) -> (channels: [Channel], messages: [ChatMessage]) {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return ([], []) }
        let matchedChannels = channels.filter {
            $0.displayName.lowercased().contains(needle) || $0.topic.lowercased().contains(needle) || $0.name.lowercased().contains(needle)
        }
        let matchedMessages = messages.filter { $0.text.lowercased().contains(needle) && !$0.isStreaming }
            .sorted { $0.createdAt > $1.createdAt }
        return (matchedChannels, Array(matchedMessages.prefix(30)))
    }

    func isGenerating(channelID: UUID, threadRootID: UUID?) -> Bool {
        inFlightKeys.contains(flightKey(channelID: channelID, threadRootID: threadRootID))
    }

    func typingAgents(channelID: UUID, threadRootID: UUID?) -> [Agent] {
        typing.filter { $0.channelID == channelID && $0.threadRootID == threadRootID }
            .compactMap { agent(for: $0.agentID) }
    }

    func send(text: String, channelID: UUID, threadRootID: UUID?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let channel = channel(for: channelID) else { return }

        let mentioned = MentionParser.resolveAgents(in: trimmed, from: agents, limitedTo: channel.memberAgentIDs)
        let userMessage = ChatMessage(
            channelID: channelID,
            threadRootID: threadRootID,
            author: .user,
            text: trimmed,
            mentionedAgentIDs: mentioned.map(\.id)
        )
        messages.append(userMessage)
        markRead(channelID)
        scheduleSave()

        let plan = GroupOrchestrator.plan(
            channel: channel,
            agents: agents,
            mentionedAgentIDs: mentioned.map(\.id),
            teamMode: settings.teamMode
        )
        guard !plan.isEmpty else { return }
        startGeneration(plan: plan, channel: channel, threadRootID: threadRootID, userText: trimmed)
    }

    func cancelGeneration(channelID: UUID, threadRootID: UUID?) {
        let key = flightKey(channelID: channelID, threadRootID: threadRootID)
        generationTasks[key]?.cancel()
        generationTasks[key] = nil
        inFlightKeys.remove(key)
        typing.removeAll { $0.channelID == channelID && $0.threadRootID == threadRootID }
        for index in messages.indices where messages[index].channelID == channelID
            && messages[index].threadRootID == threadRootID
            && messages[index].isStreaming {
            messages[index].isStreaming = false
            messages[index].isStopped = true
            if messages[index].text.isEmpty {
                messages[index].text = "_Stopped before a reply arrived._"
            }
        }
        scheduleSave()
    }

    func toggleReaction(messageID: UUID, emoji: String) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        if let reactionIndex = messages[index].reactions.firstIndex(where: { $0.emoji == emoji }) {
            if messages[index].reactions[reactionIndex].reactedByUser {
                messages[index].reactions[reactionIndex].count -= 1
                messages[index].reactions[reactionIndex].reactedByUser = false
                if messages[index].reactions[reactionIndex].count <= 0 {
                    messages[index].reactions.remove(at: reactionIndex)
                }
            } else {
                messages[index].reactions[reactionIndex].count += 1
                messages[index].reactions[reactionIndex].reactedByUser = true
            }
        } else {
            messages[index].reactions.append(Reaction(emoji: emoji, count: 1, reactedByUser: true))
        }
        scheduleSave()
    }

    func upsertAgent(_ agent: Agent) {
        var next = agent
        next.handle = uniqueHandle(Agent.normalizeHandle(agent.handle), excluding: agent.id)
        if let index = agents.firstIndex(where: { $0.id == next.id }) {
            agents[index] = next
        } else {
            agents.append(next)
        }
        syncAllAgentsMembership()
        syncDirectMessages()
        scheduleSave()
    }

    func duplicateAgent(_ agent: Agent) {
        var copy = agent.duplicated()
        copy.handle = uniqueHandle(copy.handle, excluding: copy.id)
        upsertAgent(copy)
    }

    func deleteAgent(_ agent: Agent) {
        agents.removeAll { $0.id == agent.id }
        let dmIDs = channels.filter { $0.kind == .direct && $0.memberAgentIDs.contains(agent.id) }.map(\.id)
        channels.removeAll { dmIDs.contains($0.id) }
        messages.removeAll { dmIDs.contains($0.channelID) }
        for index in channels.indices {
            channels[index].memberAgentIDs.removeAll { $0 == agent.id }
        }
        for index in messages.indices {
            if case .agent(let id) = messages[index].author, id == agent.id {
                messages[index].author = .system
                messages[index].text = "_(Former agent)_ " + messages[index].text
            }
        }
        syncAllAgentsMembership()
        scheduleSave()
    }

    func createChannel(name: String, topic: String, memberIDs: [UUID]) -> Channel {
        let channel = Channel(
            name: uniqueChannelName(name),
            topic: topic,
            kind: .group,
            memberAgentIDs: memberIDs,
            isBuiltIn: false
        )
        channels.append(channel)
        messages.append(
            ChatMessage(
                channelID: channel.id,
                author: .system,
                text: "Created \(channel.displayName). Add a topic, mention agents, or let Team Mode run the room."
            )
        )
        scheduleSave()
        return channel
    }

    func updateChannel(_ channel: Channel) {
        guard let index = channels.firstIndex(where: { $0.id == channel.id }) else { return }
        var next = channel
        if channels[index].isBuiltIn && channels[index].kind == .group {
            next.name = channels[index].name
            next.isBuiltIn = true
            next.memberAgentIDs = agents.map(\.id)
        } else if next.kind == .group {
            next.name = uniqueChannelName(next.name, excluding: next.id)
        }
        channels[index] = next
        scheduleSave()
    }

    func deleteChannel(_ channel: Channel) {
        guard !channel.isBuiltIn else { return }
        channels.removeAll { $0.id == channel.id }
        messages.removeAll { $0.channelID == channel.id }
        scheduleSave()
    }

    func persistNow() {
        saveTask?.cancel()
        let snapshot = WorkspaceSnapshot(
            agents: agents,
            channels: channels,
            messages: messages.filter { !$0.isStreaming },
            settings: settings,
            schemaVersion: WorkspaceSnapshot.currentSchemaVersion
        )
        do {
            try persistence?.save(snapshot)
        } catch {
            banner = "Could not save workspace: \(error.localizedDescription)"
        }
    }

    // MARK: - Generation

    private func startGeneration(plan: ResponsePlan, channel: Channel, threadRootID: UUID?, userText: String) {
        let key = flightKey(channelID: channel.id, threadRootID: threadRootID)
        generationTasks[key]?.cancel()
        inFlightKeys.insert(key)

        let task = Task { [weak self] in
            guard let self else { return }
            if plan.mode == .parallel && plan.agentIDs.count > 1 {
                await withTaskGroup(of: Void.self) { group in
                    for agentID in plan.agentIDs {
                        group.addTask { @MainActor in
                            await self.runAgent(
                                agentID: agentID,
                                channel: channel,
                                threadRootID: threadRootID,
                                userText: userText,
                                teammateNotes: []
                            )
                        }
                    }
                }
            } else {
                var notes: [String] = []
                for agentID in plan.agentIDs {
                    if Task.isCancelled { break }
                    await self.runAgent(
                        agentID: agentID,
                        channel: channel,
                        threadRootID: threadRootID,
                        userText: userText,
                        teammateNotes: notes
                    )
                    if let agent = self.agent(for: agentID),
                       let last = self.messages.last(where: { $0.author.agentID == agentID && $0.channelID == channel.id && $0.threadRootID == threadRootID }) {
                        notes.append("\(agent.mentionToken): \(last.text)")
                    }
                }
            }
            self.finishFlight(key: key, channelID: channel.id, threadRootID: threadRootID)
        }
        generationTasks[key] = task
    }

    private func runAgent(
        agentID: UUID,
        channel: Channel,
        threadRootID: UUID?,
        userText: String,
        teammateNotes: [String]
    ) async {
        guard let agent = agent(for: agentID) else { return }
        typing.append(TypingState(agentID: agentID, channelID: channel.id, threadRootID: threadRootID))

        let message = ChatMessage(
            channelID: channel.id,
            threadRootID: threadRootID,
            author: .agent(agentID),
            text: "",
            isStreaming: true
        )
        messages.append(message)
        let messageID = message.id

        do {
            if isDemoMode {
                try await streamDemo(
                    messageID: messageID,
                    agent: agent,
                    channel: channel,
                    userText: userText,
                    teammateNotes: teammateNotes,
                    threadRootID: threadRootID
                )
            } else {
                try await streamLive(
                    messageID: messageID,
                    agent: agent,
                    channel: channel,
                    threadRootID: threadRootID,
                    teammateNotes: teammateNotes
                )
            }
            finishMessage(messageID)
        } catch is CancellationError {
            markStopped(messageID)
        } catch {
            if Task.isCancelled {
                markStopped(messageID)
            } else {
                failMessage(messageID, error: error)
            }
        }

        typing.removeAll { $0.agentID == agentID && $0.channelID == channel.id && $0.threadRootID == threadRootID }
        scheduleSave()
    }

    private func streamDemo(
        messageID: UUID,
        agent: Agent,
        channel: Channel,
        userText: String,
        teammateNotes: [String],
        threadRootID: UUID?
    ) async throws {
        let previous = teammateNotes.compactMap { note -> (String, String, String)? in
            let parts = note.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            let handle = parts[0].replacingOccurrences(of: "@", with: "")
            let match = agents.first(where: { $0.handle == handle })
            return (match?.name ?? handle, match?.role ?? "teammate", parts[1].trimmingCharacters(in: .whitespaces))
        }
        let reply = DemoResponder.reply(
            for: DemoTurnContext(
                agent: agent,
                channel: channel,
                userText: userText,
                previousAgentReplies: previous,
                isThread: threadRootID != nil
            )
        )
        for chunk in DemoResponder.streamChunks(for: reply) {
            try Task.checkCancellation()
            append(chunk, to: messageID)
            try await Task.sleep(nanoseconds: demoDelayNanoseconds)
        }
    }

    private func streamLive(
        messageID: UUID,
        agent: Agent,
        channel: Channel,
        threadRootID: UUID?,
        teammateNotes: [String]
    ) async throws {
        guard let apiKey = KeychainStore.loadAPIKey(account: settings.provider.keychainAccount), !apiKey.isEmpty else {
            throw LLMClientError.missingAPIKey
        }
        let history = GroupOrchestrator.conversationMessages(
            allMessages: messages.filter { $0.id != messageID },
            channelID: channel.id,
            threadRootID: threadRootID
        )
        let request = LLMRequest(
            baseURL: agent.baseURLOverride?.nilIfBlank ?? settings.baseURL,
            apiKey: apiKey,
            model: agent.model.nilIfBlank ?? settings.defaultModel,
            messages: GroupOrchestrator.llmMessages(
                agent: agent,
                channel: channel,
                history: history,
                agents: agents,
                teammateNotes: teammateNotes
            )
        )
        for try await delta in llmClient.stream(request) {
            try Task.checkCancellation()
            append(delta, to: messageID)
        }
    }

    private func append(_ chunk: String, to messageID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        messages[index].text += chunk
    }

    private func finishMessage(_ messageID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        messages[index].isStreaming = false
        if messages[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            messages[index].text = "_No content returned._"
        }
    }

    private func markStopped(_ messageID: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        messages[index].isStreaming = false
        messages[index].isStopped = true
        if messages[index].text.isEmpty {
            messages[index].text = "_Stopped before a reply arrived._"
        }
    }

    private func failMessage(_ messageID: UUID, error: Error) {
        guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return }
        messages[index].isStreaming = false
        let prefix = messages[index].text.isEmpty ? "" : messages[index].text + "\n\n"
        messages[index].text = prefix + "_Error: \(error.localizedDescription)_"
        banner = error.localizedDescription
    }

    private func finishFlight(key: String, channelID: UUID, threadRootID: UUID?) {
        inFlightKeys.remove(key)
        generationTasks[key] = nil
        typing.removeAll { $0.channelID == channelID && $0.threadRootID == threadRootID }
        persistNow()
    }

    private func flightKey(channelID: UUID, threadRootID: UUID?) -> String {
        "\(channelID.uuidString)|\(threadRootID?.uuidString ?? "root")"
    }

    // MARK: - Sync helpers

    private func apply(_ snapshot: WorkspaceSnapshot) {
        agents = snapshot.agents
        channels = snapshot.channels
        messages = snapshot.messages
        settings = snapshot.settings
    }

    private func syncAllAgentsMembership() {
        guard let index = channels.firstIndex(where: { $0.isBuiltIn && $0.name == "all-agents" }) else { return }
        channels[index].memberAgentIDs = agents.map(\.id)
    }

    private func syncDirectMessages() {
        for agent in agents {
            if let index = channels.firstIndex(where: { $0.kind == .direct && $0.memberAgentIDs.contains(agent.id) }) {
                channels[index].name = agent.name
                channels[index].topic = agent.role
                channels[index].memberAgentIDs = [agent.id]
            } else {
                channels.append(
                    Channel(
                        name: agent.name,
                        topic: agent.role,
                        kind: .direct,
                        memberAgentIDs: [agent.id],
                        isBuiltIn: true
                    )
                )
            }
        }
        let agentIDs = Set(agents.map(\.id))
        let staleDMs = channels.filter { $0.kind == .direct && Set($0.memberAgentIDs).isDisjoint(with: agentIDs) }
        let staleIDs = Set(staleDMs.map(\.id))
        channels.removeAll { staleIDs.contains($0.id) }
        messages.removeAll { staleIDs.contains($0.channelID) }
    }

    private func uniqueHandle(_ base: String, excluding id: UUID) -> String {
        var candidate = base
        var suffix = 2
        while agents.contains(where: { $0.id != id && $0.handle == candidate }) {
            candidate = "\(base)-\(suffix)"
            suffix += 1
        }
        return candidate
    }

    private func uniqueChannelName(_ raw: String, excluding id: UUID? = nil) -> String {
        let base = Channel.normalizeName(raw, kind: .group)
        var candidate = base
        var suffix = 2
        while channels.contains(where: { $0.id != id && $0.kind == .group && $0.name == candidate }) {
            candidate = "\(base)-\(suffix)"
            suffix += 1
        }
        return candidate
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            self?.persistNow()
        }
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private extension Optional where Wrapped == String {
    var nilIfBlank: String? {
        self?.nilIfBlank
    }
}
