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

    var node: CommonMark.Node {
        switch kind {
        case .strong: .strong(end: 0)
        case .emphasis: .emphasis(end: 0)
        case .link(let destination): .link(destination: destination, title: nil, end: 0)
        }
    }
}
