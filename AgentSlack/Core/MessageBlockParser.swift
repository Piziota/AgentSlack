import Foundation

enum MessageBlockParser {
    static func parse(_ text: String) -> [MessageBlock] {
        var blocks: [MessageBlock] = []
        var remaining = text[...]
        let fence = "```"

        while let start = remaining.range(of: fence) {
            let before = String(remaining[..<start.lowerBound])
            if !before.isEmpty {
                blocks.append(.markdown(before))
            }
            let afterFence = remaining[start.upperBound...]
            let languageLineEnd = afterFence.firstIndex(of: "\n")
            let language: String?
            let codeStart: Substring.Index
            if let languageLineEnd {
                let rawLanguage = afterFence[..<languageLineEnd].trimmingCharacters(in: .whitespaces)
                language = rawLanguage.isEmpty ? nil : rawLanguage
                codeStart = afterFence.index(after: languageLineEnd)
            } else {
                language = nil
                codeStart = afterFence.startIndex
            }
            let codeRegion = afterFence[codeStart...]
            if let end = codeRegion.range(of: fence) {
                var code = String(codeRegion[..<end.lowerBound])
                if code.hasSuffix("\n") {
                    code.removeLast()
                }
                blocks.append(.code(language: language, code: code))
                remaining = codeRegion[end.upperBound...]
            } else {
                blocks.append(.code(language: language, code: String(codeRegion)))
                remaining = Substring()
            }
        }

        if !remaining.isEmpty {
            blocks.append(.markdown(String(remaining)))
        }
        if blocks.isEmpty {
            blocks.append(.markdown(text))
        }
        return blocks
    }
}
