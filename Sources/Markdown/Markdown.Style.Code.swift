extension Markdown.Style {
    public enum Code: Sendable, Hashable {
        case fenced(Markdown.Style.Fence)
        case indented
    }
}
