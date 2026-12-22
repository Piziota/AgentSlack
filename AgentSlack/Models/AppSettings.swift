import Foundation

enum APIProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case xai
    case openai
    case openrouter
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .xai: return "xAI / Grok"
        case .openai: return "OpenAI"
        case .openrouter: return "OpenRouter"
        case .custom: return "Custom"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .xai: return "https://api.x.ai/v1"
        case .openai: return "https://api.openai.com/v1"
        case .openrouter: return "https://openrouter.ai/api/v1"
        case .custom: return "https://api.x.ai/v1"
        }
    }

    var defaultModel: String {
        switch self {
        case .xai: return "grok-3"
        case .openai: return "gpt-4o-mini"
        case .openrouter: return "openai/gpt-4o-mini"
        case .custom: return "grok-3"
        }
    }

    var keychainAccount: String { "api-key-\(rawValue)" }
}

enum TeamMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case sequential
    case parallel

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .sequential: return "Round-table"
        case .parallel: return "All at once"
        }
    }

    var subtitle: String {
        switch self {
        case .sequential: return "Agents reply in turn and build on each other"
        case .parallel: return "Every channel agent replies concurrently"
        }
    }
}

enum AppearancePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

struct AppSettings: Codable, Hashable, Sendable {
    var provider: APIProvider
    var baseURL: String
    var defaultModel: String
    var demoModeForced: Bool
    var teamMode: TeamMode
    var appearance: AppearancePreference
    var workspaceName: String

    static let `default` = AppSettings(
        provider: .xai,
        baseURL: APIProvider.xai.defaultBaseURL,
        defaultModel: APIProvider.xai.defaultModel,
        demoModeForced: false,
        teamMode: .sequential,
        appearance: .system,
        workspaceName: "AgentSlack"
    )

    mutating func applyProviderDefaults(_ provider: APIProvider) {
        self.provider = provider
        if provider != .custom {
            baseURL = provider.defaultBaseURL
            defaultModel = provider.defaultModel
        }
    }
}

struct WorkspaceSnapshot: Codable, Sendable {
    var agents: [Agent]
    var channels: [Channel]
    var messages: [ChatMessage]
    var settings: AppSettings
    var schemaVersion: Int

    static let currentSchemaVersion = 1

    static func empty() -> WorkspaceSnapshot {
        WorkspaceSnapshot(
            agents: [],
            channels: [],
            messages: [],
            settings: .default,
            schemaVersion: currentSchemaVersion
        )
    }
}
