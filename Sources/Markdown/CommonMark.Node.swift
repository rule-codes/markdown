import CommonMark

extension CommonMark.Node {
    var isWritten: Bool {
        switch self {
        case .thematicBreak, .paragraph, .heading, .code, .html, .quote, .list: true
        default: false
        }
    }
}
