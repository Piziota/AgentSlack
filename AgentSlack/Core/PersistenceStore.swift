import Foundation

enum PersistenceStoreError: LocalizedError {
    case directoryUnavailable

    var errorDescription: String? {
        "Could not access the app's local storage directory."
    }
}

struct PersistenceStore: Sendable {
    var fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    static func applicationSupport(fileName: String = "workspace.json") throws -> PersistenceStore {
        let manager = FileManager.default
        guard let root = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw PersistenceStoreError.directoryUnavailable
        }
        let directory = root.appendingPathComponent("AgentSlack", isDirectory: true)
        if !manager.fileExists(atPath: directory.path) {
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return PersistenceStore(fileURL: directory.appendingPathComponent(fileName))
    }

    func load() throws -> WorkspaceSnapshot? {
        let manager = FileManager.default
        guard manager.fileExists(atPath: fileURL.path) else { return nil }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(WorkspaceSnapshot.self, from: data)
    }

    func save(_ snapshot: WorkspaceSnapshot) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let tempURL = directory.appendingPathComponent(".\(fileURL.lastPathComponent).tmp")
        try data.write(to: tempURL, options: .atomic)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.removeItem(at: fileURL)
        }
        try FileManager.default.moveItem(at: tempURL, to: fileURL)
    }
}
