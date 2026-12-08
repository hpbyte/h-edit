import AppKit

final class MarkdownHighlighter {
    private static let maxHighlightLength = 250_000

    private static let inlineCodeRegex = try! NSRegularExpression(pattern: #"`[^`\n]+`"#)
    private static let boldRegex = try! NSRegularExpression(pattern: #"\*\*[^*\n]+\*\*|__[^_\n]+__"#)
    private static let linkRegex = try! NSRegularExpression(pattern: #"\[([^\]\n]+)\]\(([^)\n]+)\)"#)
    private static let calloutRegex = try! NSRegularExpression(pattern: #"^(\s*>\s*)(\[!(?:NOTE|TIP|IMPORTANT|WARNING|CAUTION)\])"#)
    private static let listRegex = try! NSRegularExpression(pattern: #"^(\s*(?:[-*+]|\d+\.)\s+(?:\[[ xX]\]\s+)?)"#)

    func highlight(textView: NSTextView, isMarkdown: Bool, baseFont: NSFont) {
        guard let layoutManager = textView.layoutManager,
              let textStorage = textView.textStorage else {
            return
        }

        let fullRange = NSRange(location: 0, length: textStorage.length)
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: fullRange)
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)
        layoutManager.removeTemporaryAttribute(.font, forCharacterRange: fullRange)

        guard isMarkdown, fullRange.length > 0, fullRange.length <= Self.maxHighlightLength else {
            return
        }

        let boldFont = NSFont(name: "Menlo-Bold", size: baseFont.pointSize)
            ?? NSFont.monospacedSystemFont(ofSize: baseFont.pointSize, weight: .semibold)
        let nsText = textStorage.string as NSString
        var offset = 0
        var inFence = false
        var fenceMarker: Character = "`"
        var fenceCount = 0

        while offset < fullRange.length {
            let lineRange = nsText.lineRange(for: NSRange(location: offset, length: 0))
            let line = nsText.substring(with: lineRange)
            let trimmed = line.trimmingCharacters(in: .newlines)
            let stripped = trimmed.drop(while: { $0 == " " || $0 == "\t" })

            if let first = stripped.first, first == "`" || first == "~" {
                let runCount = stripped.prefix(while: { $0 == first }).count
                if runCount >= 3 {
                    if !inFence {
                        inFence = true
                        fenceMarker = first
                        fenceCount = runCount
                        layoutManager.addTemporaryAttributes([
                            .foregroundColor: Theme.mutedInk,
                            .backgroundColor: Theme.codeBlockBackground
                        ], forCharacterRange: lineRange)
                    } else if first == fenceMarker && runCount >= fenceCount &&
                                stripped.dropFirst(runCount).trimmingCharacters(in: .whitespaces).isEmpty {
                        inFence = false
                        layoutManager.addTemporaryAttributes([
                            .foregroundColor: Theme.mutedInk,
                            .backgroundColor: Theme.codeBlockBackground
                        ], forCharacterRange: lineRange)
                    } else {
                        layoutManager.addTemporaryAttributes([
                            .backgroundColor: Theme.codeBlockBackground
                        ], forCharacterRange: lineRange)
                    }
                    offset = NSMaxRange(lineRange)
                    continue
                }
            }

            if inFence {
                layoutManager.addTemporaryAttributes([
                    .backgroundColor: Theme.codeBlockBackground,
                    .foregroundColor: Theme.secondaryInk
                ], forCharacterRange: lineRange)
                offset = NSMaxRange(lineRange)
                continue
            }

            let leadingSpaces = trimmed.prefix(while: { $0 == " " }).count
            if leadingSpaces <= 3 {
                let afterSpaces = trimmed.dropFirst(leadingSpaces)
                let hashes = afterSpaces.prefix(while: { $0 == "#" }).count
                if hashes >= 1 && hashes <= 6 {
                    let rest = afterSpaces.dropFirst(hashes)
                    if rest.isEmpty || rest.first == " " || rest.first == "\t" {
                        let markerRange = NSRange(location: lineRange.location + leadingSpaces, length: hashes)
                        layoutManager.addTemporaryAttributes([
                            .foregroundColor: Theme.accent,
                            .font: boldFont
                        ], forCharacterRange: lineRange)
                        layoutManager.addTemporaryAttributes([
                            .foregroundColor: Theme.mutedInk
                        ], forCharacterRange: markerRange)
                        offset = NSMaxRange(lineRange)
                        continue
                    }
                }
            }

            let trimmedNS = trimmed as NSString
            let localRange = NSRange(location: 0, length: trimmedNS.length)

            if trimmed.hasPrefix(">") || stripped.hasPrefix(">") {
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.secondaryInk
                ], forCharacterRange: lineRange)
                if let match = Self.calloutRegex.firstMatch(in: trimmed, range: localRange) {
                    let badgeRange = NSRange(
                        location: lineRange.location + match.range(at: 2).location,
                        length: match.range(at: 2).length
                    )
                    layoutManager.addTemporaryAttributes([
                        .foregroundColor: Theme.accent,
                        .font: boldFont
                    ], forCharacterRange: badgeRange)
                }
            } else if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.mutedInk
                ], forCharacterRange: lineRange)
            }

            if let match = Self.listRegex.firstMatch(in: trimmed, range: localRange) {
                let markerRange = NSRange(
                    location: lineRange.location + match.range(at: 1).location,
                    length: match.range(at: 1).length
                )
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.accent
                ], forCharacterRange: markerRange)
            }

            for match in Self.boldRegex.matches(in: trimmed, range: localRange) {
                let range = NSRange(location: lineRange.location + match.range.location, length: match.range.length)
                layoutManager.addTemporaryAttributes([.font: boldFont], forCharacterRange: range)
            }

            for match in Self.linkRegex.matches(in: trimmed, range: localRange) {
                let labelRange = NSRange(
                    location: lineRange.location + match.range(at: 1).location,
                    length: match.range(at: 1).length
                )
                let urlRange = NSRange(
                    location: lineRange.location + match.range(at: 2).location,
                    length: match.range(at: 2).length
                )
                layoutManager.addTemporaryAttributes([.foregroundColor: Theme.accent], forCharacterRange: labelRange)
                layoutManager.addTemporaryAttributes([.foregroundColor: Theme.mutedInk], forCharacterRange: urlRange)
            }

            for match in Self.inlineCodeRegex.matches(in: trimmed, range: localRange) {
                let range = NSRange(location: lineRange.location + match.range.location, length: match.range.length)
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.codeInk,
                    .backgroundColor: Theme.codeBlockBackground
                ], forCharacterRange: range)
            }

            offset = NSMaxRange(lineRange)
        }
    }
}
