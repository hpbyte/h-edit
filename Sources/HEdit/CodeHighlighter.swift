import AppKit

final class CodeHighlighter {
    private static let maxHighlightLength = 300_000

    private enum Language {
        case tsJs
        case swift
        case python
        case rust
        case go
        case cLike
        case json
        case yaml
        case sql
        case shell
        case htmlXml
        case css
        case diff
        case plain

        static func detect(extension ext: String?, filename: String?) -> Language {
            if let name = filename?.lowercased() {
                if name == "dockerfile" || name == "makefile" { return .shell }
            }
            switch (ext ?? "").lowercased() {
            case "ts", "tsx", "js", "jsx", "mjs", "cjs", "mts", "cts": return .tsJs
            case "swift": return .swift
            case "py", "pyi": return .python
            case "rs": return .rust
            case "go": return .go
            case "c", "h", "cc", "cpp", "hpp", "m", "mm", "java", "kt", "kts", "cs", "dart", "php": return .cLike
            case "json", "jsonl", "jsonc": return .json
            case "yaml", "yml", "toml", "ini", "env": return .yaml
            case "sql": return .sql
            case "sh", "bash", "zsh", "fish": return .shell
            case "html", "htm", "xml", "svg", "plist": return .htmlXml
            case "css", "scss", "less": return .css
            case "diff", "patch": return .diff
            default: return .plain
            }
        }
    }

    private static let tsJsKeywords: Set<String> = [
        "import", "export", "from", "default", "as", "type", "interface", "enum", "namespace",
        "const", "let", "var", "function", "class", "extends", "implements", "abstract",
        "public", "private", "protected", "readonly", "static", "override", "declare",
        "async", "await", "return", "yield", "if", "else", "switch", "case", "break",
        "continue", "for", "of", "in", "while", "do", "try", "catch", "finally", "throw",
        "new", "this", "super", "typeof", "instanceof", "keyof", "infer", "satisfies",
        "void", "never", "unknown", "any", "delete", "get", "set", "module", "require"
    ]

    private static let swiftKeywords: Set<String> = [
        "import", "struct", "class", "enum", "protocol", "extension", "actor", "typealias",
        "func", "init", "deinit", "subscript", "let", "var", "static", "final", "override",
        "public", "private", "fileprivate", "internal", "open", "mutating", "nonmutating",
        "async", "await", "throws", "rethrows", "try", "catch", "throw", "return", "defer",
        "if", "else", "guard", "switch", "case", "default", "where", "for", "in", "while",
        "repeat", "break", "continue", "fallthrough", "self", "Self", "super", "as", "is",
        "some", "any", "weak", "unowned", "lazy", "inout", "nonisolated", "convenience", "required"
    ]

    private static let pythonKeywords: Set<String> = [
        "import", "from", "as", "def", "class", "return", "yield", "async", "await",
        "if", "elif", "else", "for", "in", "while", "break", "continue", "pass",
        "try", "except", "finally", "raise", "with", "lambda", "global", "nonlocal",
        "and", "or", "not", "is", "del", "assert", "match", "case"
    ]

    private static let rustKeywords: Set<String> = [
        "use", "mod", "pub", "crate", "super", "self", "Self", "fn", "struct", "enum",
        "trait", "impl", "type", "const", "static", "let", "mut", "ref", "move",
        "async", "await", "return", "if", "else", "match", "for", "in", "while", "loop",
        "break", "continue", "where", "as", "unsafe", "extern", "dyn"
    ]

    private static let goKeywords: Set<String> = [
        "package", "import", "func", "type", "struct", "interface", "map", "chan",
        "var", "const", "return", "defer", "go", "select", "if", "else", "switch",
        "case", "default", "for", "range", "break", "continue", "fallthrough", "goto"
    ]

    private static let cLikeKeywords: Set<String> = [
        "import", "package", "include", "using", "namespace", "class", "struct", "enum",
        "interface", "extends", "implements", "public", "private", "protected", "static",
        "final", "const", "volatile", "virtual", "override", "abstract", "async", "await",
        "void", "return", "if", "else", "switch", "case", "default", "for", "while", "do",
        "break", "continue", "try", "catch", "finally", "throw", "new", "delete", "this",
        "super", "auto", "var", "val", "fun", "typedef", "sizeof", "template", "typename"
    ]

    private static let shellKeywords: Set<String> = [
        "if", "then", "else", "elif", "fi", "for", "in", "do", "done", "while", "until",
        "case", "esac", "function", "return", "exit", "export", "local", "readonly",
        "set", "unset", "shift", "source", "echo", "printf", "cd", "pwd", "exec"
    ]

    private static let sqlKeywords: Set<String> = [
        "SELECT", "FROM", "WHERE", "INSERT", "INTO", "VALUES", "UPDATE", "SET", "DELETE",
        "CREATE", "ALTER", "DROP", "TABLE", "INDEX", "UNIQUE", "VIEW", "TRIGGER",
        "PRIMARY", "FOREIGN", "KEY", "REFERENCES", "NOT", "NULL", "DEFAULT", "CHECK",
        "JOIN", "INNER", "LEFT", "RIGHT", "FULL", "OUTER", "CROSS", "ON", "USING",
        "GROUP", "BY", "HAVING", "ORDER", "ASC", "DESC", "LIMIT", "OFFSET", "DISTINCT",
        "UNION", "ALL", "WITH", "RECURSIVE", "AS", "AND", "OR", "IN", "EXISTS", "BETWEEN",
        "LIKE", "ILIKE", "IS", "CASE", "WHEN", "THEN", "ELSE", "END", "RETURNING", "CONFLICT", "DO", "NOTHING"
    ]

    private static let literalWords: Set<String> = [
        "true", "false", "null", "nil", "undefined", "None", "True", "False", "NaN", "Infinity"
    ]

    func highlight(
        textView: NSTextView,
        fileExtension: String?,
        filename: String?,
        baseFont: NSFont
    ) {
        guard let layoutManager = textView.layoutManager,
              let textStorage = textView.textStorage else {
            return
        }

        let length = textStorage.length
        guard length > 0, length <= Self.maxHighlightLength else { return }

        let lang = Language.detect(extension: fileExtension, filename: filename)
        guard lang != .plain else { return }

        let italicFont = NSFont(name: "Menlo-Italic", size: baseFont.pointSize) ?? baseFont
        let text = textStorage.string

        switch lang {
        case .diff:
            highlightDiff(text: text, layoutManager: layoutManager)
        case .htmlXml:
            highlightHtmlXml(text: text, layoutManager: layoutManager, italicFont: italicFont)
        case .yaml:
            highlightYaml(text: text, layoutManager: layoutManager, italicFont: italicFont)
        case .json:
            highlightJson(text: text, layoutManager: layoutManager, italicFont: italicFont)
        default:
            highlightCode(text: text, lang: lang, layoutManager: layoutManager, italicFont: italicFont)
        }
    }

    private func highlightDiff(text: String, layoutManager: NSLayoutManager) {
        let ns = text as NSString
        var offset = 0
        while offset < ns.length {
            let range = ns.lineRange(for: NSRange(location: offset, length: 0))
            let line = ns.substring(with: range)
            if line.hasPrefix("+++") || line.hasPrefix("---") {
                layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxAttribute], forCharacterRange: range)
            } else if line.hasPrefix("+") {
                layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxString], forCharacterRange: range)
            } else if line.hasPrefix("-") {
                layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxNumber], forCharacterRange: range)
            } else if line.hasPrefix("@@") {
                layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxFunction], forCharacterRange: range)
            }
            offset = NSMaxRange(range)
        }
    }

    private func highlightYaml(text: String, layoutManager: NSLayoutManager, italicFont: NSFont) {
        let ns = text as NSString
        var offset = 0
        let keyRegex = try! NSRegularExpression(pattern: #"^(\s*(?:-\s+)?)([A-Za-z0-9_.-]+)(\s*[:=])"#)
        let stringRegex = try! NSRegularExpression(pattern: #"'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*""#)
        let numBoolRegex = try! NSRegularExpression(pattern: #"\b(?:true|false|null|~|-?\d+(?:\.\d+)?)\b"#)

        while offset < ns.length {
            let lineRange = ns.lineRange(for: NSRange(location: offset, length: 0))
            let line = ns.substring(with: lineRange)
            let trimmed = line.trimmingCharacters(in: .newlines)
            let localNS = trimmed as NSString
            let fullLocal = NSRange(location: 0, length: localNS.length)

            var commentStart = localNS.length
            var inSingle = false
            var inDouble = false
            for i in 0..<localNS.length {
                let c = localNS.character(at: i)
                if c == 39 && !inDouble { inSingle.toggle() }
                else if c == 34 && !inSingle { inDouble.toggle() }
                else if c == 35 && !inSingle && !inDouble && (i == 0 || localNS.character(at: i - 1) == 32 || localNS.character(at: i - 1) == 9) {
                    commentStart = i
                    break
                }
            }

            if commentStart < localNS.length {
                let commentRange = NSRange(location: lineRange.location + commentStart, length: localNS.length - commentStart)
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.syntaxComment,
                    .font: italicFont
                ], forCharacterRange: commentRange)
            }

            let codeLen = commentStart
            if codeLen > 0 {
                let codeRange = NSRange(location: 0, length: codeLen)
                if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                    layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxKeyword], forCharacterRange: NSRange(location: lineRange.location, length: codeLen))
                } else {
                    if let m = keyRegex.firstMatch(in: trimmed, range: codeRange) {
                        let kr = NSRange(location: lineRange.location + m.range(at: 2).location, length: m.range(at: 2).length)
                        layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxAttribute], forCharacterRange: kr)
                    }
                    for m in numBoolRegex.matches(in: trimmed, range: codeRange) {
                        let r = NSRange(location: lineRange.location + m.range.location, length: m.range.length)
                        layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxNumber], forCharacterRange: r)
                    }
                    for m in stringRegex.matches(in: trimmed, range: codeRange) {
                        let r = NSRange(location: lineRange.location + m.range.location, length: m.range.length)
                        layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxString], forCharacterRange: r)
                    }
                }
            }
            _ = fullLocal
            offset = NSMaxRange(lineRange)
        }
    }

    private func highlightJson(text: String, layoutManager: NSLayoutManager, italicFont: NSFont) {
        let chars = Array(text.utf16)
        let n = chars.count
        var i = 0

        while i < n {
            let c = chars[i]
            if c == 47 && i + 1 < n && chars[i + 1] == 47 {
                let start = i
                while i < n && chars[i] != 10 { i += 1 }
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.syntaxComment,
                    .font: italicFont
                ], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }
            if c == 34 {
                let start = i
                i += 1
                while i < n {
                    if chars[i] == 92 { i += 2; continue }
                    if chars[i] == 34 { i += 1; break }
                    i += 1
                }
                var look = i
                while look < n && (chars[look] == 32 || chars[look] == 9 || chars[look] == 10 || chars[look] == 13) {
                    look += 1
                }
                let isKey = look < n && chars[look] == 58
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: isKey ? Theme.syntaxAttribute : Theme.syntaxString
                ], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }
            if isDigit(c) || (c == 45 && i + 1 < n && isDigit(chars[i + 1])) {
                let start = i
                i += 1
                while i < n && (isDigit(chars[i]) || chars[i] == 46 || chars[i] == 101 || chars[i] == 69 || chars[i] == 43 || chars[i] == 45) {
                    i += 1
                }
                layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxNumber], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }
            if isIdentStart(c) {
                let start = i
                while i < n && isIdentPart(chars[i]) { i += 1 }
                let word = String(decoding: chars[start..<i], as: UTF16.self)
                if Self.literalWords.contains(word) {
                    layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxNumber], forCharacterRange: NSRange(location: start, length: i - start))
                }
                continue
            }
            i += 1
        }
    }

    private func highlightHtmlXml(text: String, layoutManager: NSLayoutManager, italicFont: NSFont) {
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)

        let tagRegex = try! NSRegularExpression(pattern: #"</?([A-Za-z][A-Za-z0-9:_-]*)"#)
        for m in tagRegex.matches(in: text, range: full) {
            layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxKeyword], forCharacterRange: m.range(at: 1))
        }

        let attrRegex = try! NSRegularExpression(pattern: #"\s([A-Za-z_:][A-Za-z0-9_.:-]*)\s*="#)
        for m in attrRegex.matches(in: text, range: full) {
            layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxAttribute], forCharacterRange: m.range(at: 1))
        }

        let strRegex = try! NSRegularExpression(pattern: #""[^"]*"|'[^']*'"#)
        for m in strRegex.matches(in: text, range: full) {
            layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxString], forCharacterRange: m.range)
        }

        let commentRegex = try! NSRegularExpression(pattern: #"<!--[\s\S]*?-->"#)
        for m in commentRegex.matches(in: text, range: full) {
            layoutManager.addTemporaryAttributes([
                .foregroundColor: Theme.syntaxComment,
                .font: italicFont
            ], forCharacterRange: m.range)
        }
    }

    private func highlightCode(text: String, lang: Language, layoutManager: NSLayoutManager, italicFont: NSFont) {
        let chars = Array(text.utf16)
        let n = chars.count
        var i = 0

        let keywords = keywordSet(for: lang)
        let hasSlashComment = lang != .python && lang != .shell && lang != .sql
        let hasHashComment = lang == .python || lang == .shell
        let hasDashComment = lang == .sql
        let hasBacktickString = lang == .tsJs || lang == .go || lang == .shell
        let isSql = lang == .sql

        while i < n {
            let c = chars[i]

            if hasSlashComment && c == 47 && i + 1 < n {
                if chars[i + 1] == 47 {
                    let start = i
                    while i < n && chars[i] != 10 { i += 1 }
                    layoutManager.addTemporaryAttributes([
                        .foregroundColor: Theme.syntaxComment,
                        .font: italicFont
                    ], forCharacterRange: NSRange(location: start, length: i - start))
                    continue
                }
                if chars[i + 1] == 42 {
                    let start = i
                    i += 2
                    while i + 1 < n && !(chars[i] == 42 && chars[i + 1] == 47) { i += 1 }
                    i = min(i + 2, n)
                    layoutManager.addTemporaryAttributes([
                        .foregroundColor: Theme.syntaxComment,
                        .font: italicFont
                    ], forCharacterRange: NSRange(location: start, length: i - start))
                    continue
                }
            }

            if hasDashComment && c == 45 && i + 1 < n && chars[i + 1] == 45 {
                let start = i
                while i < n && chars[i] != 10 { i += 1 }
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.syntaxComment,
                    .font: italicFont
                ], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }

            if hasHashComment && c == 35 {
                let start = i
                while i < n && chars[i] != 10 { i += 1 }
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.syntaxComment,
                    .font: italicFont
                ], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }

            if c == 34 || c == 39 || (hasBacktickString && c == 96) {
                let quote = c
                let start = i
                if lang == .python && i + 2 < n && chars[i + 1] == quote && chars[i + 2] == quote {
                    i += 3
                    while i + 2 < n && !(chars[i] == quote && chars[i + 1] == quote && chars[i + 2] == quote) {
                        if chars[i] == 92 { i += 2; continue }
                        i += 1
                    }
                    i = min(i + 3, n)
                } else {
                    i += 1
                    while i < n {
                        if chars[i] == 92 { i += 2; continue }
                        if chars[i] == quote { i += 1; break }
                        if quote != 96 && chars[i] == 10 { break }
                        i += 1
                    }
                }
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.syntaxString
                ], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }

            if c == 64 && i + 1 < n && isIdentStart(chars[i + 1]) {
                let start = i
                i += 1
                while i < n && isIdentPart(chars[i]) { i += 1 }
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.syntaxAttribute
                ], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }

            if isDigit(c) && (i == 0 || !isIdentPart(chars[i - 1])) {
                let start = i
                i += 1
                while i < n && (isIdentPart(chars[i]) || chars[i] == 46) { i += 1 }
                layoutManager.addTemporaryAttributes([
                    .foregroundColor: Theme.syntaxNumber
                ], forCharacterRange: NSRange(location: start, length: i - start))
                continue
            }

            if isIdentStart(c) {
                let start = i
                while i < n && isIdentPart(chars[i]) { i += 1 }
                let word = String(decoding: chars[start..<i], as: UTF16.self)
                let range = NSRange(location: start, length: i - start)

                let prevNonSpace = previousNonSpace(in: chars, before: start)
                let nextNonSpace = nextNonSpaceChar(in: chars, from: i)

                if (isSql && keywords.contains(word.uppercased())) || (!isSql && keywords.contains(word)) {
                    layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxKeyword], forCharacterRange: range)
                } else if Self.literalWords.contains(word) {
                    layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxNumber], forCharacterRange: range)
                } else if nextNonSpace == 40 {
                    layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxFunction], forCharacterRange: range)
                } else if nextNonSpace == 58 && prevNonSpace != 63 && lang != .python {
                    layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxAttribute], forCharacterRange: range)
                } else if isUpperASCII(chars[start]) && word.count > 1 && word.contains(where: { $0.isLowercase }) {
                    layoutManager.addTemporaryAttributes([.foregroundColor: Theme.syntaxType], forCharacterRange: range)
                }
                continue
            }

            i += 1
        }
    }

    private func keywordSet(for lang: Language) -> Set<String> {
        switch lang {
        case .tsJs: return Self.tsJsKeywords
        case .swift: return Self.swiftKeywords
        case .python: return Self.pythonKeywords
        case .rust: return Self.rustKeywords
        case .go: return Self.goKeywords
        case .cLike, .css: return Self.cLikeKeywords
        case .shell: return Self.shellKeywords
        case .sql: return Self.sqlKeywords
        default: return []
        }
    }

    private func isDigit(_ c: UInt16) -> Bool {
        c >= 48 && c <= 57
    }

    private func isUpperASCII(_ c: UInt16) -> Bool {
        c >= 65 && c <= 90
    }

    private func isIdentStart(_ c: UInt16) -> Bool {
        (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95 || c == 36
    }

    private func isIdentPart(_ c: UInt16) -> Bool {
        isIdentStart(c) || isDigit(c)
    }

    private func previousNonSpace(in chars: [UInt16], before index: Int) -> UInt16? {
        var j = index - 1
        while j >= 0 {
            let ch = chars[j]
            if ch != 32 && ch != 9 { return ch }
            j -= 1
        }
        return nil
    }

    private func nextNonSpaceChar(in chars: [UInt16], from index: Int) -> UInt16? {
        var j = index
        while j < chars.count {
            let ch = chars[j]
            if ch != 32 && ch != 9 { return ch }
            j += 1
        }
        return nil
    }
}
