import CommonMark
extension Markdown.Reader {
    enum Container {
        case root
        case quote
        case list(CommonMark.Block.List.Kind)
        case item
    }
}
