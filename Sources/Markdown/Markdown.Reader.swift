import Cardinal
import CommonMark
import WHATWG_HTML
import WHATWG_HTML_Tokenizer

extension Markdown {
    struct Reader {
        var nodes = Small<CommonMark.Node>(repeating: .thematicBreak)
        var containers = Small<Level>(repeating: .init(.quote, at: 0))
        var frames = Small<Frame>(repeating: .init(.strong))
        var block: Block?
        var isText = false
        var skipping: String?
        var skipDepth = 0
    }
}

extension Markdown.Reader {

    static let skipped: Set<String> = ["script", "style", "noscript", "template", "title", "form"]
    static let headings: [String: UInt] = ["h1": 1, "h2": 2, "h3": 3, "h4": 4, "h5": 5, "h6": 6]
}

extension Markdown.Reader {
    mutating func read(_ token: WHATWG.HTML.Token) {
        if let name = skipping {
            switch token {
            case .start(let tag) where tag.name == name && !tag.selfClosing:
                skipDepth += 1

            case .end(let tag) where tag.name == name:
                skipDepth -= 1
                if skipDepth == 0 { skipping = nil }

            default:
                break
            }
            return
        }
        switch token {
        case .text(let text):
            push(text: Self.collapsed(text))

        case .start(let tag):
            start(tag)

        case .end(let tag):
            end(tag)

        case .doctype, .comment, .instruction:
            break
        }
    }

    mutating func finish() -> [CommonMark.Node] {
        boundary()
        while let level = containers.popLast() { close(level) }
        return nodes.array()
    }
}

extension Markdown.Reader {
    static func collapsed(_ text: String) -> String {
        var collapsed = ""
        var space = false
        for character in text {
            if character.isWhitespace || character == "\u{A0}" {
                space = true
            } else {
                if space { collapsed.append(" ") }
                space = false
                collapsed.append(character)
            }
        }
        if space { collapsed.append(" ") }
        return collapsed
    }

    var isOpen: Bool {
        guard block?.index != nil else { return false }
        return frames.last { !$0.isTransparent }.map { $0.index != nil } ?? true
    }

    mutating func open() {
        if isOpen { return }
        var block = block ?? .init(level: nil, isElement: false)
        if block.index == nil {
            block.index = nodes.count
            nodes.append(block.node(end: 0))
        }
        self.block = block
        for index in stride(from: 0, to: frames.count, by: 1) {
            guard var frame = frames[index], !frame.isTransparent, frame.index == nil else { continue }
            frame.index = nodes.count
            nodes.append(frame.node(end: 0))
            frames[index] = frame
        }
        isText = false
    }

    mutating func push(text: String) {
        let isOpen = isOpen
        var text = text
        if !isOpen, text.hasPrefix(" ") {
            text.removeFirst()
            space()
        }
        guard !text.isEmpty else { return }
        if !isOpen { open() }
        merge(text)
    }

    mutating func space() {
        if block?.index != nil { merge(" ") }
    }

    mutating func merge(_ text: String) {
        guard isText, case .text(var previous) = nodes.last else {
            nodes.append(.text(text))
            isText = true
            return
        }
        nodes.last = .softBreak
        if previous.hasSuffix(" "), text.hasPrefix(" ") {
            previous.append(contentsOf: text.dropFirst())
        } else {
            previous.append(text)
        }
        nodes.last = .text(previous)
    }

    mutating func trim() -> Bool {
        guard isText, case .text(var text) = nodes.last, text.hasSuffix(" ") else { return false }
        text.removeLast()
        if text.isEmpty {
            nodes.popLast()
        } else {
            nodes.last = .text(text)
        }
        return true
    }

    mutating func close(_ frame: Frame) {
        guard let index = frame.index else { return }
        let hasSpace = trim()
        nodes[index] = frame.node(end: nodes.count)
        isText = false
        if hasSpace { space() }
    }

    mutating func boundary() {
        while let frame = frames.popLast() { close(frame) }
        if let block, let index = block.index {
            _ = trim()
            nodes[index] = block.node(end: nodes.count)
            closed(at: index, isList: false)
        }
        block = nil
        isText = false
    }

    mutating func closed(at index: Int, isList: Bool) {
        if case .list = containers.last?.kind {
            nodes.truncate(to: index)
        } else {
            containers.last?.add(isList: isList)
        }
    }

    mutating func close(_ level: Level) {
        guard level.count > 0 else { return nodes.truncate(to: level.index) }
        switch level.kind {
        case .quote:
            nodes[level.index] = .quote(end: nodes.count)
            closed(at: level.index, isList: false)

        case .item:
            nodes[level.index] = .item(end: nodes.count)
            containers.last?.add(item: level)

        case .list(let kind):
            nodes[level.index] = .list(kind: kind, isTight: level.isTight, end: nodes.count)
            closed(at: level.index, isList: true)
        }
    }

    mutating func open(_ kind: Container) {
        containers.append(.init(kind, at: nodes.count))
        switch kind {
        case .quote: nodes.append(.quote(end: 0))
        case .item: nodes.append(.item(end: 0))
        case .list(let kind): nodes.append(.list(kind: kind, isTight: true, end: 0))
        }
    }

    mutating func closeItem() {
        if case .item = containers.last?.kind { closeContainer() }
    }

    mutating func closeContainer() {
        if let level = containers.popLast() { close(level) }
    }
}

extension Markdown.Reader {
    mutating func start(_ tag: WHATWG.HTML.Token.Tag) {
        let name = tag.name
        if Self.skipped.contains(name) {
            if !tag.selfClosing {
                skipping = name
                skipDepth = 1
            }
            return
        }
        if let level = Self.headings[name] {
            boundary()
            block = .init(level: level, isElement: true)
            return
        }
        switch name {
        case "p":
            boundary()
            block = .init(level: nil, isElement: true)

        case "blockquote":
            boundary()
            open(.quote)

        case "ul", "ol":
            boundary()
            let start = tag[attribute: "start"].flatMap { Int($0) } ?? 1
            open(.list(name == "ul" ? .bullet : .ordered(start: start)))

        case "li":
            boundary()
            closeItem()
            if case .list = containers.last?.kind {
                open(.item)
            }

        case "strong", "b":
            frames.append(.init(.strong))

        case "em", "i":
            frames.append(.init(.emphasis))

        case "a":
            frames.append(.init(.link(tag[attribute: "href"] ?? "")))

        case "img":
            image(tag)

        default:
            if Self.separates(tag) { boundary() }
        }
    }

    mutating func end(_ tag: WHATWG.HTML.Token.Tag) {
        let name = tag.name
        if Self.headings[name] != nil || name == "p" {
            if block?.isElement == true { boundary() }
            return
        }
        switch name {
        case "blockquote":
            boundary()
            closeQuote()

        case "ul", "ol":
            boundary()
            closeItem()
            if case .list = containers.last?.kind { closeContainer() }

        case "li":
            boundary()
            closeItem()

        case "strong", "b":
            closeFrame(matching: { if case .strong = $0 { true } else { false } })

        case "em", "i":
            closeFrame(matching: { if case .emphasis = $0 { true } else { false } })

        case "a":
            closeFrame(matching: { if case .link = $0 { true } else { false } })

        default:
            if Self.separates(tag) { boundary() }
        }
    }

    static func separates(_ tag: WHATWG.HTML.Token.Tag) -> Bool {
        switch tag.display {
        case .block, .lineBreak: true
        case .inline, .none: false
        }
    }

    mutating func closeQuote() {
        func isQuote(_ level: Level) -> Bool { if case .quote = level.kind { true } else { false } }
        var isInside = containers.last(where: isQuote) != nil
        while isInside, let level = containers.popLast() {
            close(level)
            isInside = !isQuote(level)
        }
    }

    mutating func closeFrame(matching matches: (Frame.Kind) -> Bool) {
        var isInside = frames.last { matches($0.kind) } != nil
        while isInside, let frame = frames.popLast() {
            close(frame)
            isInside = !matches(frame.kind)
        }
    }

    mutating func image(_ tag: WHATWG.HTML.Token.Tag) {
        for name in ["data-src", "data-lazy-src", "src"] {
            guard let source = tag[attribute: name]?.drop(while: \.isWhitespace), !source.isEmpty else {
                continue
            }
            guard !source.lowercased().hasPrefix("data:") else { continue }
            var description = Self.collapsed(tag[attribute: "alt"] ?? "")
            if description.hasPrefix(" ") { description.removeFirst() }
            if description.hasSuffix(" ") { description.removeLast() }
            let title = tag[attribute: "title"].flatMap { $0.isEmpty ? nil : $0 }
            open()
            let end = nodes.count &+ (description.isEmpty ? 1 : 2)
            nodes.append(.image(source: String(source), title: title, end: end))
            if !description.isEmpty { nodes.append(.text(description)) }
            isText = false
            return
        }
    }
}
