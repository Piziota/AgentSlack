import Foundation

struct Agent: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var handle: String
    var role: String
    var avatarSymbol: String
    var accentColorHex: String
    var systemPrompt: String
    var model: String
    var baseURLOverride: String?
    var isActive: Bool
    var createdAt: Date

    var mentionToken: String { "@\(handle)" }

    init(
        id: UUID = UUID(),
        name: String,
        handle: String,
        role: String,
        avatarSymbol: String,
        accentColorHex: String,
        systemPrompt: String,
        model: String,
        baseURLOverride: String? = nil,
        isActive: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.handle = Agent.normalizeHandle(handle)
        self.role = role
        self.avatarSymbol = avatarSymbol
        self.accentColorHex = accentColorHex
        self.systemPrompt = systemPrompt
        self.model = model
        self.baseURLOverride = baseURLOverride
        self.isActive = isActive
        self.createdAt = createdAt
    }

    static func normalizeHandle(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let withoutAt = trimmed.hasPrefix("@") ? String(trimmed.dropFirst()) : trimmed
        let allowed = withoutAt.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        return allowed.isEmpty ? "agent" : allowed
    }

    func duplicated() -> Agent {
        Agent(
            name: "\(name) Copy",
            handle: "\(handle)-copy",
            role: role,
            avatarSymbol: avatarSymbol,
            accentColorHex: accentColorHex,
            systemPrompt: systemPrompt,
            model: model,
            baseURLOverride: baseURLOverride,
            isActive: isActive
        )
    }
}
