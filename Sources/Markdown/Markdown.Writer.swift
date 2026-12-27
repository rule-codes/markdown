public import Cardinal
import CommonMark

extension Markdown {
    public struct Writer {
        let style: Markdown.Style
        var column: UInt = 0
        var closed: Character?
        var result = ""
        var lines = 0
        var first = ""
        var rest = ""
        var kept = 0
        var isFresh = false
        var isSingleLine = false
        var isUnwrapped = false

        init(style: Markdown.Style) {
            self.style = style
        }
    }
}

extension Markdown.Writer {
    mutating func begin() {
        if lines > 0 { result.append("\n") }
        lines += 1
        column = UInt(first.count)
        closed = nil
        isFresh = true
    }

    mutating func end() {
        if isFresh {
            var line = first.utf8[...]
            while line.count > kept, line.last == UInt8(ascii: " ") { _ = line.popLast() }
            result.append(contentsOf: Substring(line))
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
        column &+= 1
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
        column &+= UInt(text.count)
        closed = nil
        result.append(text)
    }

    mutating func put(_ character: Character, count: UInt) {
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
    mutating func blocks(_ rest: inout ArraySlice<CommonMark.Node>, to limit: Int, isTight: Bool) {
        let start = lines
        var previous: CommonMark.Block.List.Kind?
        var flip = false
        var sibling: CommonMark.Node?
        while let branch = Branch(first: rest, to: limit) {
            _ = rest.popFirst()
            defer { branch.leave(&rest) }
            guard branch.node.isWritten else { continue }
            if lines > start, !isTight { blank() }
            if case .list(let kind, let isTight, _) = branch.node {
                flip = previous.map { Self.sameFamily($0, kind) && !flip } ?? false
                previous = kind
                list(kind, isTight: isTight, &rest, to: branch.end, alternate: flip)
            } else {
                previous = nil
                flip = false
                block(branch, &rest, after: sibling, isTight: isTight)
            }
            sibling = branch.node
        }
    }

    static func sameFamily(_ a: CommonMark.Block.List.Kind, _ b: CommonMark.Block.List.Kind) -> Bool {
        switch (a, b) {
        case (.bullet, .bullet), (.ordered, .ordered): true
        default: false
        }
    }

    mutating func block(
        _ branch: Branch,
        _ rest: inout ArraySlice<CommonMark.Node>,
        after sibling: CommonMark.Node?,
        isTight: Bool
    ) {
        var continues = false
        if isTight {
            switch sibling {
            case .paragraph, .quote: continues = true
            default: break
            }
        }
        switch branch.node {
        case .paragraph:
            begin()
            inlines(&rest, to: branch.end, opens: true, closes: true)
            end()

        case .heading(let heading, _):
            var level: UInt = 1
            for candidate: UInt in 2...6 where Cardinal(candidate) <= heading {
                level = candidate
            }
            self.heading(level, &rest, to: branch.end, continues: continues)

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

        default:
            quote(&rest, to: branch.end)
        }
    }

    mutating func heading(_ level: UInt, _ rest: inout ArraySlice<CommonMark.Node>, to limit: Int, continues: Bool) {
        let nodes = rest.prefix(max(limit &- rest.startIndex, 0))
        var breaks = false
        for node in nodes {
            switch node {
            case .softBreak, .lineBreak: breaks = true
            default: break
            }
        }
        begin()
        if level <= 2, !nodes.isEmpty, breaks || (style.heading == .setext && !continues) {
            isUnwrapped = true
            inlines(&rest, to: limit, opens: true, closes: true)
            isUnwrapped = false
            end()
            begin()
            put(level == 1 ? "=" : "-", count: 3)
        } else {
            put("#", count: level)
            put(" ")
            isSingleLine = true
            inlines(&rest, to: limit, opens: true, closes: true)
            isSingleLine = false
        }
        end()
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
        end()
    }

    static func canIndent(_ text: String) -> Bool {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        if lines.last?.isEmpty == true { _ = lines.popLast() }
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
        let fence = max(3, Self.run(of: mark.character, in: text) &+ 1)
        begin()
        put(mark.character, count: fence)
        self.info(info ?? "", after: mark.character)
        end()
        put(lines: text)
        begin()
        put(mark.character, count: fence)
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
        Cardinal(run(of: mark, in: text))
    }

    private static func run(of mark: Character, in text: String) -> UInt {
        var longest: UInt = 0
        var run: UInt = 0
        for character in text {
            run = character == mark ? run &+ 1 : 0
            longest = max(longest, run)
        }
        return longest
    }

    mutating func quote(_ nodes: inout ArraySlice<CommonMark.Node>, to end: Int) {
        let start = lines
        first.append("> ")
        rest.append("> ")
        blocks(&nodes, to: end, isTight: false)
        if lines == start { blank() }
        outdent(2)
    }

    private mutating func outdent(_ width: UInt) {
        for _ in 0..<width { _ = rest.popLast() }
        first = rest
    }

    mutating func list(
        _ kind: CommonMark.Block.List.Kind,
        isTight: Bool,
        _ rest: inout ArraySlice<CommonMark.Node>,
        to limit: Int,
        alternate: Bool
    ) {
        let start = lines
        var number = 0
        if case .ordered(let start) = kind { number = start }
        while let branch = Branch(first: rest, to: limit) {
            if case .item = branch.node { _ = rest.popFirst() }
            if lines > start, !isTight { blank() }
            var marker: String
            switch kind {
            case .bullet:
                var bullet = style.bullet
                if alternate { bullet = bullet == .hyphen ? .asterisk : .hyphen }
                if branch.end == rest.startIndex, wouldBreak(bullet.character) {
                    bullet = bullet == .hyphen ? .asterisk : .hyphen
                }
                marker = String(bullet.character)

            case .ordered:
                var delimiter = style.delimiter
                if alternate { delimiter = delimiter == .period ? .parenthesis : .period }
                marker = "\(number)"
                marker.append(delimiter.character)
            }
            item(marker, &rest, to: branch.end, isTight: isTight)
            if style.numbering == .counting, number < Self.largest { number += 1 }
        }
    }

    static let largest = 999_999_999

    func wouldBreak(_ mark: Character) -> Bool {
        first.count { $0 == mark } > 1
    }

    mutating func item(_ marker: String, _ nodes: inout ArraySlice<CommonMark.Node>, to end: Int, isTight: Bool) {
        let start = lines
        let width = UInt(marker.utf8.count) &+ 1
        first.append(marker)
        first.append(" ")
        kept = first.utf8.count
        for _ in 0..<width { rest.append(" ") }
        blocks(&nodes, to: end, isTight: isTight)
        if lines == start {
            _ = first.popLast()
            kept = first.utf8.count
            blank()
        }
        outdent(width)
    }
}

extension Markdown.Writer {
    mutating func inlines(
        _ rest: inout ArraySlice<CommonMark.Node>,
        to limit: Int,
        opens: Bool = false,
        closes: Bool = false,
        within enclosure: Enclosure? = nil
    ) {
        var opens = opens
        while let branch = Branch(first: rest, to: limit) {
            _ = rest.popFirst()
            let next = branch.next(in: rest, to: limit)
            var isLast = closes && next == nil
            if case .softBreak = next { isLast = true }
            if case .lineBreak = next { isLast = true }
            inline(branch, &rest, before: next, opens: opens, closes: isLast, within: enclosure)
            branch.leave(&rest)
            opens = false
        }
    }

    mutating func inline(
        _ branch: Branch,
        _ rest: inout ArraySlice<CommonMark.Node>,
        before next: CommonMark.Node?,
        opens: Bool,
        closes: Bool,
        within enclosure: Enclosure?
    ) {
        switch branch.node {
        case .text(let text):
            escaped(text, opens: opens, closes: closes, isFlanked: enclosure != nil, before: next)

        case .span(let code):
            span(code)

        case .emphasis:
            emphasis(style.emphasis, count: 1, &rest, to: branch.end, before: next, within: enclosure)

        case .strong:
            emphasis(style.strong, count: 2, &rest, to: branch.end, before: next, within: enclosure)

        case .link(let destination, let title, _):
            put("[")
            inlines(&rest, to: branch.end)
            put("]")
            target(destination, title)

        case .image(let source, let title, _):
            put("![")
            inlines(&rest, to: branch.end)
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
        count: UInt,
        _ rest: inout ArraySlice<CommonMark.Node>,
        to end: Int,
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
        let inner = Enclosure(character: character, isBound: isBound || enclosure?.isBound == true)
        inlines(&rest, to: end, opens: true, closes: true, within: inner)
        put(character, count: count)
        closed = character
    }

    mutating func escaped(_ text: String, opens: Bool, closes: Bool, isFlanked: Bool, before next: CommonMark.Node?) {
        var digits = isFresh
        var start = isFresh
        var continues = isFresh && !opens
        var zeros = true
        var isOne = false
        var rest = text.makeIterator()
        var leading = opens || isFresh
        while let character = rest.next() {
            let isDropped = isFlanked ? character.isWhitespace : character == " " || character == "\t"
            if !isDropped { leading = false }
            let isEdge = isDropped && (leading || (closes && IteratorSequence(rest).allSatisfy { isFlanked ? $0.isWhitespace : $0 == " " || $0 == "\t" }))
            if isEdge || character.isNewline {
                for scalar in Self.scalars(of: character) {
                    put("&#")
                    put(String(scalar.value))
                    put(";")
                }
                digits = false
                start = false
                continue
            }
            if character == " ", wraps(before: rest, next) {
                put("\n" as Character)
                digits = true
                start = true
                continues = true
                zeros = true
                isOne = false
                continue
            }
            switch character {
            case "\\", "`", "*", "_", "[", "]", "<", ">", "&", "!", "#", "(", ")", "~", "|":
                put("\\")
                digits = false

            case "-", "+", "=":
                if start, !continues || Self.startsBlock(character, before: rest, isWrapped: style.lineLength != nil) { put("\\") }
                digits = false

            case ".":
                if digits, !start, !continues || (isOne && Self.startsList(before: rest, next)) {
                    put("\\")
                }
                digits = false

            default:
                if !character.isNumber { digits = false }
                isOne = zeros && character == "1"
                zeros = zeros && character == "0"
            }
            put(character)
            start = false
        }
    }

    static func scalars(of character: Character) -> [Unicode.Scalar] {
        Array(character.unicodeScalars)
    }

    static func startsBlock(_ mark: Character, before rest: String.Iterator, isWrapped: Bool) -> Bool {
        var rest = rest
        var following = rest.next()
        switch mark {
        case "=":
            while following == "=" { following = rest.next() }
            return following?.isWhitespace != false && (isWrapped || IteratorSequence(rest).allSatisfy(\.isWhitespace))

        case "-": return following == nil || following == "-" || following?.isWhitespace == true
        default: return following == nil || following?.isWhitespace == true
        }
    }

    static func startsList(before rest: String.Iterator, _ next: CommonMark.Node?) -> Bool {
        var rest = rest
        if let following = rest.next(), !following.isWhitespace { return false }
        if !IteratorSequence(rest).allSatisfy(\.isWhitespace) { return true }
        switch next {
        case nil, .softBreak, .lineBreak: return false
        default: return true
        }
    }

    func wraps(before rest: String.Iterator, _ next: CommonMark.Node?) -> Bool {
        guard let limit = style.lineLength, !isSingleLine, !isUnwrapped, !isFresh else { return false }
        guard result.last?.isWhitespace == false else { return false }
        var length: UInt = 0
        for character in IteratorSequence(rest) {
            if character.isWhitespace { break }
            length &+= 1
        }
        if length == 0 {
            var rest = rest
            guard rest.next() == nil else { return false }
            switch next {
            case .emphasis, .strong, .link, .image, .span: length = 1
            default: return false
            }
        }
        return Cardinal(column &+ 1 &+ length) > limit
    }

    mutating func span(_ code: String) {
        let ticks = Self.run(of: "`", in: code) &+ 1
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
