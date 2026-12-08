import Foundation

struct MarkdownHeading: Equatable, Identifiable {
    let id: String
    let level: Int
    let title: String
    let line: Int
    let utf16Offset: Int

    static func extract(from text: String) -> [MarkdownHeading] {
        var headings: [MarkdownHeading] = []
        var inFence = false
        var fenceMarker: Character = "`"
        var fenceCount = 0
        var lineNumber = 1
        var offset = 0
        var headingIndex = 0

        let nsText = text as NSString
        let length = nsText.length

        while offset < length {
            let lineRange = nsText.lineRange(for: NSRange(location: offset, length: 0))
            let rawLine = nsText.substring(with: lineRange)
            let trimmed = rawLine.trimmingCharacters(in: .newlines)
            let stripped = trimmed.drop(while: { $0 == " " || $0 == "\t" })

            if let first = stripped.first, first == "`" || first == "~" {
                let runCount = stripped.prefix(while: { $0 == first }).count
                if runCount >= 3 {
                    if !inFence {
                        inFence = true
                        fenceMarker = first
                        fenceCount = runCount
                    } else if first == fenceMarker && runCount >= fenceCount {
                        let remainder = stripped.dropFirst(runCount).trimmingCharacters(in: .whitespaces)
                        if remainder.isEmpty {
                            inFence = false
                        }
                    }
                    offset = NSMaxRange(lineRange)
                    lineNumber += 1
                    continue
                }
            }

            if !inFence {
                let leadingSpaces = trimmed.prefix(while: { $0 == " " }).count
                if leadingSpaces <= 3 {
                    let afterSpaces = trimmed.dropFirst(leadingSpaces)
                    let hashes = afterSpaces.prefix(while: { $0 == "#" }).count
                    if hashes >= 1 && hashes <= 6 {
                        let rest = afterSpaces.dropFirst(hashes)
                        if rest.isEmpty || rest.first == " " || rest.first == "\t" {
                            var title = String(rest).trimmingCharacters(in: .whitespaces)
                            while title.hasSuffix("#") {
                                let withoutHash = title.dropLast()
                                if withoutHash.isEmpty || withoutHash.last == " " || withoutHash.last == "\t" || withoutHash.last == "#" {
                                    title = String(withoutHash).trimmingCharacters(in: .whitespaces)
                                } else {
                                    break
                                }
                            }
                            title = cleanInlineMarkdown(title)
                            if !title.isEmpty {
                                headings.append(
                                    MarkdownHeading(
                                        id: "h-\(headingIndex)",
                                        level: hashes,
                                        title: title,
                                        line: lineNumber,
                                        utf16Offset: lineRange.location
                                    )
                                )
                                headingIndex += 1
                            }
                        }
                    }
                }
            }

            offset = NSMaxRange(lineRange)
            lineNumber += 1
        }

        return headings
    }

    private static func cleanInlineMarkdown(_ input: String) -> String {
        var s = input
        if let linkRegex = try? NSRegularExpression(pattern: #"\[([^\]]+)\]\([^\)]+\)"#) {
            s = linkRegex.stringByReplacingMatches(
                in: s,
                range: NSRange(s.startIndex..., in: s),
                withTemplate: "$1"
            )
        }
        s = s.replacingOccurrences(of: "`", with: "")
        s = s.replacingOccurrences(of: "**", with: "")
        s = s.replacingOccurrences(of: "__", with: "")
        return s.trimmingCharacters(in: .whitespaces)
    }
}
