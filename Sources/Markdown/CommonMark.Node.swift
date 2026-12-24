import CommonMark

extension CommonMark.Node {
    var isWritten: Bool {
        switch self {
        case .thematicBreak, .paragraph, .heading, .code, .html, .quote, .list: true
        default: false
        }
    }

    func end(at index: Int, within upper: Int) -> Int {
        switch self {
        case .paragraph(let end), .heading(_, let end), .quote(let end), .list(_, _, let end), .item(let end),
            .emphasis(let end), .strong(let end), .link(_, _, let end), .image(_, _, let end):
            min(max(end, index + 1), upper)

        default:
            index + 1
        }
    }
}
