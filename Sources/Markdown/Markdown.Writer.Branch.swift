import CommonMark

extension Markdown.Writer {
    struct Branch {
        let node: CommonMark.Node
        let end: Int
    }
}

extension Markdown.Writer.Branch {
    init?(first rest: ArraySlice<CommonMark.Node>, to limit: Int) {
        guard rest.startIndex < limit, let node = rest.first else { return nil }
        self.init(node: node, end: min(max(node.end ?? 0, rest.startIndex &+ 1), limit))
    }

    func leave(_ rest: inout ArraySlice<CommonMark.Node>) {
        while rest.startIndex < end { _ = rest.popFirst() }
    }

    func next(in rest: ArraySlice<CommonMark.Node>, to limit: Int) -> CommonMark.Node? {
        guard end < limit else { return nil }
        return rest.dropFirst(max(end &- rest.startIndex, 0)).first
    }
}
