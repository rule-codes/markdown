import Cardinal
import CommonMark

extension Markdown.Reader {
    struct Block {
        var level: UInt?
        var isElement: Bool
        var index: Int?
    }
}

extension Markdown.Reader.Block {
    func node(end: Int) -> CommonMark.Node {
        guard let level else { return .paragraph(end: end) }
        return .heading(level: Cardinal(level), end: end)
    }
}
