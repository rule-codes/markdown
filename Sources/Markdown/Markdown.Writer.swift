public import Cardinal
import CommonMark

extension Markdown {
    public struct Writer {
        let nodes: [CommonMark.Node]
        let style: Markdown.Style
        var column = 0
        var closed: Character?
        var result = ""
        var lines = 0
        var first = ""
        var rest = ""
        var kept = 0
        var isFresh = false
        var isSingleLine = false
        var isUnwrapped = false

        init(nodes: [CommonMark.Node], style: Markdown.Style) {
            self.nodes = nodes
            self.style = style
        }
    }
}

extension Markdown.Writer {
    mutating func begin() {
        if lines > 0 { result.append("\n") }
        lines += 1
        column = first.count
        closed = nil
        isFresh = true
    }

    mutating func end() {
        if isFresh {
            var length = first.utf8.count
            for byte in first.utf8.reversed() {
                guard length > kept, byte == UInt8(ascii: " ") else { break }
                length -= 1
            }
            result.append(contentsOf: first.prefix(length))
            isFresh = false
        }
        first = rest
        kept = 0
    }

    mutating func blank() {
        begin()
        end()
    }

    mutating func put(_ character: Character) {
        if character == "\n" {
            guard isSingleLine else {
                end()
                begin()
                return
            }
            put(" ")
            return
        }
        if isFresh {
            result.append(first)
            isFresh = false
        }
        column += 1
        closed = nil
        result.append(character)
    }

    mutating func put(_ text: String) {
        guard !text.isEmpty else { return }
        if text.utf8.contains(UInt8(ascii: "\n")) {
            for character in text { put(character) }
            return
        }
        if isFresh {
            result.append(first)
            isFresh = false
        }
        column += text.count
        closed = nil
        result.append(text)
    }

    mutating func put(_ character: Character, count: Int) {
        for _ in 0..<count { put(character) }
    }

    mutating func put(lines text: String) {
        guard !text.isEmpty else { return }
        begin()
        if text.last == "\n" {
            for character in text.dropLast() { put(character) }
        } else {
            put(text)
        }
        end()
    }
}

extension Markdown.Writer {
    mutating func blocks(_ range: Range<Int>, isTight: Bool) {
        let start = lines
        var previous: CommonMark.Block.List.Kind?
        var flip = false
        var sibling: CommonMark.Node?
        var index = range.lowerBound
        while index < range.upperBound {
            let end = nodes[index].end(at: index, within: range.upperBound)
            defer { index = end }
            guard nodes[index].isWritten else { continue }
            if lines > start, !isTight { blank() }
            if case .list(let kind, let isTight, _) = nodes[index] {
                flip = previous.map { Self.sameFamily($0, kind) && !flip } ?? false
                previous = kind
                list(kind, isTight: isTight, (index + 1)..<end, alternate: flip)
            } else {
                previous = nil
                flip = false
                block(index, end, after: sibling, isTight: isTight)
            }
            sibling = nodes[index]
        }
    }

    static func sameFamily(_ a: CommonMark.Block.List.Kind, _ b: CommonMark.Block.List.Kind) -> Bool {
        switch (a, b) {
        case (.bullet, .bullet), (.ordered, .ordered): true
        default: false
        }
    }

    mutating func block(_ index: Int, _ end: Int, after sibling: CommonMark.Node?, isTight: Bool) {
        let inner = (index + 1)..<end
        var continues = false
        if isTight {
            switch sibling {
            case .paragraph, .quote: continues = true
            default: break
            }
        }
        switch nodes[index] {
        case .paragraph:
            begin()
            inlines(inner, opens: true, closes: true)
            self.end()

        case .heading(let heading, _):
            var level = 1
            for candidate in 2...6 where Cardinal(UInt(candidate)) <= heading {
                level = candidate
            }
            self.heading(level, inner, continues: continues)

        case .thematicBreak:
            thematicBreak(continues: continues)

        case .code(let info, let text):
            var interrupts = continues
            if case .list = sibling { interrupts = true }
            if case .code = sibling { interrupts = true }
            if style.code == .indented, !interrupts, info == nil, Self.canIndent(text) {
                indented(text)
            } else {
                code(info: info, text)
            }

        case .html(let html):
            put(lines: html)

        case .quote:
            quote(inner)

        default:
            break
        }
    }

    mutating func heading(_ level: Int, _ range: Range<Int>, continues: Bool) {
        var breaks = false
        for index in range {
            switch nodes[index] {
            case .softBreak, .lineBreak: breaks = true
            default: break
            }
        }
        begin()
        if level <= 2, !range.isEmpty, breaks || (style.heading == .setext && !continues) {
            isUnwrapped = true
            inlines(range, opens: true, closes: true)
            isUnwrapped = false
            self.end()
            begin()
            put(level == 1 ? "=" : "-", count: 3)
        } else {
            put("#", count: level)
            put(" ")
            isSingleLine = true
            inlines(range, opens: true, closes: true)
            isSingleLine = false
        }
        self.end()
    }

    mutating func thematicBreak(continues: Bool) {
        begin()
        var character = style.thematicBreak.character
        for candidate in [character, "*", "_", "-"] {
            character = candidate
            if candidate == "-", continues { continue }
            if !first.contains(candidate) { break }
        }
        put(character, count: 3)
        self.end()
    }

    static func canIndent(_ text: String) -> Bool {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.last?.isEmpty == true { lines.removeLast() }
        func isBlank(_ line: Substring) -> Bool { line.allSatisfy { $0 == " " || $0 == "\t" } }
        guard let top = lines.first, let bottom = lines.last else { return false }
        return !isBlank(top) && !isBlank(bottom) && lines.allSatisfy { !isBlank($0) || $0.isEmpty }
    }

    mutating func indented(_ text: String) {
        for line in text.dropLast(text.last == "\n" ? 1 : 0).split(separator: "\n", omittingEmptySubsequences: false) {
            begin()
            if !line.isEmpty {
                put("    ")
                put(String(line))
            }
            end()
        }
    }

    mutating func code(info: String?, _ text: String) {
        var mark = Markdown.Style.Fence.backtick
        if case .fenced(let preferred) = style.code { mark = preferred }
        if info?.contains("`") == true { mark = .tilde }
        let fence = max(3, Int(clamping: Self.longest(of: mark.character, in: text)) + 1)
        begin()
        put(mark.character, count: fence)
        self.info(info ?? "", after: mark.character)
        end()
        put(lines: text)
        begin()
        put(mark.character, count: fence)
        end()
    }

    mutating func info(_ info: String, after mark: Character) {
        if info.first == mark { put(" " as Character) }
        var rest = info[...]
        while let character = rest.popFirst() {
            switch character {
            case "\n", "\r\n": put("&#10;")

            case "\\" where rest.first.map { $0.isASCII && ($0.isPunctuation || $0.isSymbol) } ?? false:
                put("\\\\")

            case "&" where rest.first.map { $0 == "#" || $0.isLetter } ?? false: put("\\&")
            default: put(character)
            }
        }
    }

    public static func longest(of mark: Character, in text: String) -> Cardinal {
        var longest = 0
        var run = 0
        for character in text {
            run = character == mark ? run + 1 : 0
            longest = max(longest, run)
        }
        return Cardinal(UInt(longest))
    }

    mutating func quote(_ range: Range<Int>) {
        let start = lines
        first.append("> ")
        rest.append("> ")
        blocks(range, isTight: false)
        if lines == start { blank() }
        rest.removeLast(2)
        first = rest
    }

    mutating func list(_ kind: CommonMark.Block.List.Kind, isTight: Bool, _ range: Range<Int>, alternate: Bool) {
        let start = lines
        var number = 0
        if case .ordered(let start) = kind { number = start }
        var index = range.lowerBound
        while index < range.upperBound {
            let end = nodes[index].end(at: index, within: range.upperBound)
            if lines > start, !isTight { blank() }
            var marker: String
            switch kind {
            case .bullet:
                var bullet = style.bullet
                if alternate { bullet = bullet == .hyphen ? .asterisk : .hyphen }
                if index + 1 >= end, wouldBreak(bullet.character) {
                    bullet = bullet == .hyphen ? .asterisk : .hyphen
                }
                marker = String(bullet.character)

            case .ordered:
                var delimiter = style.delimiter
                if alternate { delimiter = delimiter == .period ? .parenthesis : .period }
                marker = "\(number)"
                marker.append(delimiter.character)
            }
            if case .item = nodes[index] {
                item(marker, (index + 1)..<end, isTight: isTight)
            } else {
                item(marker, index..<end, isTight: isTight)
            }
            if style.numbering == .counting { number += 1 }
            index = end
        }
    }

    func wouldBreak(_ mark: Character) -> Bool {
        first.count { $0 == mark } >= 2
    }

    mutating func item(_ marker: String, _ range: Range<Int>, isTight: Bool) {
        let start = lines
        let width = marker.utf8.count + 1
        first.append(marker)
        let bare = first.utf8.count
        first.append(" ")
        kept = first.utf8.count
        for _ in 0..<width { rest.append(" ") }
        blocks(range, isTight: isTight)
        if lines == start {
            first.removeLast(first.utf8.count - bare)
            kept = bare
            blank()
        }
        rest.removeLast(width)
        first = rest
    }
}

extension Markdown.Writer {
    mutating func inlines(
        _ range: Range<Int>,
        opens: Bool = false,
        closes: Bool = false,
        within enclosure: Enclosure? = nil
    ) {
        var index = range.lowerBound
        while index < range.upperBound {
            let end = nodes[index].end(at: index, within: range.upperBound)
            let next = end < range.upperBound ? nodes[end] : nil
            var isLast = closes && next == nil
            if case .softBreak = next { isLast = true }
            if case .lineBreak = next { isLast = true }
            inline(index, end, before: next, opens: opens && index == range.lowerBound, closes: isLast, within: enclosure)
            index = end
        }
    }

    mutating func inline(
        _ index: Int,
        _ end: Int,
        before next: CommonMark.Node?,
        opens: Bool,
        closes: Bool,
        within enclosure: Enclosure?
    ) {
        let inner = (index + 1)..<end
        switch nodes[index] {
        case .text(let text):
            escaped(text, opens: opens, closes: closes, isFlanked: enclosure != nil, before: next)

        case .span(let code):
            span(code)

        case .emphasis:
            emphasis(style.emphasis, count: 1, inner, before: next, within: enclosure)

        case .strong:
            emphasis(style.strong, count: 2, inner, before: next, within: enclosure)

        case .link(let destination, let title, _):
            put("[")
            inlines(inner)
            put("]")
            target(destination, title)

        case .image(let source, let title, _):
            put("![")
            inlines(inner)
            put("]")
            target(source, title)

        case .raw(let html):
            put(html)

        case .softBreak:
            put("\n" as Character)

        case .lineBreak:
            put("\\")
            put("\n" as Character)

        default:
            break
        }
    }

    mutating func emphasis(
        _ preferred: Markdown.Style.Emphasis,
        count: Int,
        _ range: Range<Int>,
        before next: CommonMark.Node?,
        within enclosure: Enclosure?
    ) {
        var followed = false
        if case .text(let text) = next { followed = text.first?.isMarkdownWord ?? false }
        let isBound = followed || (!isFresh && result.last?.isMarkdownWord == true)

        var character = preferred.character
        let other: Character = character == "*" ? "_" : "*"
        if character == enclosure?.character || (!isFresh && character == closed) { character = other }
        if let enclosure, enclosure.isBound { character = enclosure.character }
        if isBound { character = "*" }

        put(character, count: count)
        inlines(range, opens: true, closes: true, within: Enclosure(character: character, isBound: isBound || enclosure?.isBound == true))
        put(character, count: count)
        closed = character
    }

    mutating func escaped(_ text: String, opens: Bool, closes: Bool, isFlanked: Bool, before next: CommonMark.Node?) {
        var digits = isFresh
        var start = isFresh
        var continues = isFresh && !opens
        var line = text.startIndex
        var index = text.startIndex
        var leading = opens || isFresh
        while index < text.endIndex {
            let character = text[index]
            let after = text.index(after: index)
            let isDropped = isFlanked ? character.isWhitespace : character == " " || character == "\t"
            if !isDropped { leading = false }
            let trailing = closes && text[index...].allSatisfy { isFlanked ? $0.isWhitespace : $0 == " " || $0 == "\t" }
            if character.isNewline || (isDropped && (leading || trailing)) {
                for scalar in Self.scalars(of: character) {
                    put("&#")
                    put(String(scalar.value))
                    put(";")
                }
                digits = false
                start = false
                index = after
                continue
            }
            if character == " ", wraps(text, at: index, before: next) {
                put("\n" as Character)
                digits = true
                start = true
                continues = true
                line = after
                index = after
                continue
            }
            switch character {
            case "\\", "`", "*", "_", "[", "]", "<", ">", "&", "!", "#", "(", ")", "~", "|":
                put("\\")
                digits = false

            case "-", "+", "=":
                if start, !continues || Self.startsBlock(character, before: text[after...], isWrapped: style.lineLength != nil) { put("\\") }
                digits = false

            case ".":
                if digits, !start, !continues || Self.startsList(text[line..<index], before: text[after...], next) {
                    put("\\")
                }
                digits = false

            default:
                if !character.isNumber { digits = false }
            }
            put(character)
            start = false
            index = after
        }
    }

    static func scalars(of character: Character) -> [Unicode.Scalar] {
        Array(character.unicodeScalars)
    }

    static func startsBlock(_ mark: Character, before rest: Substring, isWrapped: Bool) -> Bool {
        let following = rest.first
        switch mark {
        case "=":
            let tail = rest.drop { $0 == "=" }
            return isWrapped ? tail.first?.isWhitespace != false : tail.allSatisfy(\.isWhitespace)

        case "-": return following == nil || following == "-" || following?.isWhitespace == true
        default: return following == nil || following?.isWhitespace == true
        }
    }

    static func startsList(_ number: Substring, before rest: Substring, _ next: CommonMark.Node?) -> Bool {
        guard number.drop(while: { $0 == "0" }) == "1" else { return false }
        if let following = rest.first, !following.isWhitespace { return false }
        if !rest.allSatisfy(\.isWhitespace) { return true }
        switch next {
        case nil, .softBreak, .lineBreak: return false
        default: return true
        }
    }

    func wraps(_ text: String, at index: String.Index, before next: CommonMark.Node?) -> Bool {
        guard let limit = style.lineLength, !isSingleLine, !isUnwrapped, !isFresh else { return false }
        guard result.last?.isWhitespace == false else { return false }
        let rest = text[text.index(after: index)...]
        var length = 0
        if let following = rest.first {
            guard !following.isWhitespace else { return false }
            length = rest.prefix { !$0.isWhitespace }.count
        } else {
            switch next {
            case .emphasis, .strong, .link, .image, .span: length = 1
            default: return false
            }
        }
        return Cardinal(UInt(column + 1 + length)) > limit
    }

    mutating func span(_ code: String) {
        let ticks = Int(clamping: Self.longest(of: "`", in: code)) + 1
        let isBlank = code.allSatisfy { $0 == " " }
        let pad = code.hasPrefix("`") || code.hasSuffix("`") || (!isBlank && code.hasPrefix(" ") && code.hasSuffix(" "))
        put("`", count: ticks)
        if pad { put(" ") }
        put(code)
        if pad { put(" ") }
        put("`", count: ticks)
    }

    mutating func target(_ destination: String, _ title: String?) {
        let plain =
            !destination.isEmpty
            && !destination.contains { $0.isWhitespace || $0.isNewline || $0 == "<" || $0 == ">" }
        put("(")
        if !plain { put("<") }
        for character in destination {
            switch character {
            case "\\", "&", "<", ">": put("\\")
            case "(", ")": if plain { put("\\") }
            default: break
            }
            put(character)
        }
        if !plain { put(">") }
        if let title {
            put(" \"")
            for character in title {
                if character == "\"" || character == "\\" || character == "&" { put("\\") }
                put(character)
            }
            put("\"")
        }
        put(")")
    }
}

extension Markdown.Writer: Sendable, Hashable {}
