import Foundation

struct MentionQuery: Equatable, Sendable {
    /// Range covering the `@` and the typed query, using UTF-16 offsets for UIKit/SwiftUI text views.
    var utf16Location: Int
    var utf16Length: Int
    var query: String
}

enum MentionParser {
    private static let handlePattern = try! NSRegularExpression(
        pattern: #"(?<![A-Za-z0-9._%+-])@([A-Za-z0-9][A-Za-z0-9_-]{0,31})"#,
        options: []
    )

    static func mentionedHandles(in text: String) -> [String] {
        let ns = text as NSString
        let matches = handlePattern.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        var handles: [String] = []
        for match in matches {
            guard match.numberOfRanges >= 2 else { continue }
            let handle = ns.substring(with: match.range(at: 1)).lowercased()
            if seen.insert(handle).inserted {
                handles.append(handle)
            }
        }
        return handles
    }

    static func resolveAgents(in text: String, from agents: [Agent], limitedTo memberIDs: [UUID]? = nil) -> [Agent] {
        let handles = mentionedHandles(in: text)
        let allowed: [Agent]
        if let memberIDs {
            let set = Set(memberIDs)
            allowed = agents.filter { set.contains($0.id) }
        } else {
            allowed = agents
        }
        var resolved: [Agent] = []
        var seen = Set<UUID>()
        for handle in handles {
            if let agent = allowed.first(where: { $0.handle == handle && $0.isActive }), seen.insert(agent.id).inserted {
                resolved.append(agent)
            }
        }
        return resolved
    }

    /// Returns the in-progress `@query` at the end of the composer text, if the user is mentioning someone.
    static func activeQuery(in text: String) -> MentionQuery? {
        let ns = text as NSString
        let length = ns.length
        guard length > 0 else { return nil }

        var index = length - 1
        while index >= 0 {
            let scalar = ns.character(at: index)
            if scalar == 64 { // @
                if index > 0 {
                    let previous = ns.character(at: index - 1)
                    if isHandleChar(previous) {
                        return nil
                    }
                }
                let queryRange = NSRange(location: index + 1, length: length - index - 1)
                let query = ns.substring(with: queryRange)
                if query.contains(where: { $0.isWhitespace || $0.isNewline }) {
                    return nil
                }
                if query.contains(where: { char in
                    !(char.isLetter || char.isNumber || char == "-" || char == "_")
                }) {
                    return nil
                }
                return MentionQuery(
                    utf16Location: index,
                    utf16Length: length - index,
                    query: query.lowercased()
                )
            }
            if !isHandleChar(scalar) {
                return nil
            }
            index -= 1
        }
        return nil
    }

    static func suggestions(for query: MentionQuery, agents: [Agent], memberIDs: [UUID]) -> [Agent] {
        let members = Set(memberIDs)
        let pool = agents.filter { members.contains($0.id) && $0.isActive }
        let needle = query.query
        let filtered = needle.isEmpty ? pool : pool.filter {
            $0.handle.hasPrefix(needle) || $0.name.lowercased().hasPrefix(needle) || $0.role.lowercased().hasPrefix(needle)
        }
        return filtered.sorted { $0.handle < $1.handle }
    }

    static func applying(_ agent: Agent, to text: String, query: MentionQuery) -> String {
        let ns = text as NSString
        let replacement = "@\(agent.handle) "
        let range = NSRange(location: query.utf16Location, length: query.utf16Length)
        guard NSMaxRange(range) <= ns.length else { return text + replacement }
        return ns.replacingCharacters(in: range, with: replacement)
    }

    private static func isHandleChar(_ utf16: unichar) -> Bool {
        if utf16 >= 48 && utf16 <= 57 { return true }
        if utf16 >= 65 && utf16 <= 90 { return true }
        if utf16 >= 97 && utf16 <= 122 { return true }
        if utf16 == 45 || utf16 == 95 { return true }
        return false
    }
}
