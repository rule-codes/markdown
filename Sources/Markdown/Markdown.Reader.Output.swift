import CommonMark

extension Markdown.Reader {
    struct Output {
        var nodes = Markdown.Reader.Small<CommonMark.Node>(repeating: .thematicBreak)
    }
}

extension Markdown.Reader.Output {
    var count: Int { nodes.count }

    mutating func open(_ node: CommonMark.Node) -> Int {
        let index = nodes.count
        nodes.append(node)
        return index
    }

    mutating func close(_ index: Int) {
        let end = nodes.count
        switch nodes[index] {
        case .paragraph: nodes[index] = .paragraph(end: end)
        case .heading(let level, _): nodes[index] = .heading(level: level, end: end)
        case .quote: nodes[index] = .quote(end: end)
        case .list(let kind, let isTight, _): nodes[index] = .list(kind: kind, isTight: isTight, end: end)
        case .item: nodes[index] = .item(end: end)
        case .emphasis: nodes[index] = .emphasis(end: end)
        case .strong: nodes[index] = .strong(end: end)
        case .link(let destination, let title, _): nodes[index] = .link(destination: destination, title: title, end: end)
        case .image(let source, let title, _): nodes[index] = .image(source: source, title: title, end: end)
        default: break
        }
    }

    mutating func append(_ node: CommonMark.Node) {
        nodes.append(node)
    }

    func array() -> [CommonMark.Node] {
        var result: [CommonMark.Node] = []
        result.reserveCapacity(nodes.count)
        for index in nodes.indices {
            result.append(nodes[index])
        }
        return result
    }
}
