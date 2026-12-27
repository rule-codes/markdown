import CommonMark

extension Markdown.Reader {
    struct Frame {
        var kind: Kind
        var index: Int?

        init(_ kind: Kind) { self.kind = kind }
    }
}

extension Markdown.Reader.Frame {
    var isTransparent: Bool {
        if case .link("") = kind { true } else { false }
    }

    func node(end: Int) -> CommonMark.Node {
        switch kind {
        case .strong: .strong(end: end)
        case .emphasis: .emphasis(end: end)
        case .link(let destination): .link(destination: destination, title: nil, end: end)
        }
    }
}
