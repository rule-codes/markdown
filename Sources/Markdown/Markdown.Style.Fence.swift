extension Markdown.Style {
    public enum Fence: Sendable, Hashable, CaseIterable {
        case backtick
        case tilde
    }
}

extension Markdown.Style.Fence {
    var character: Character {
        switch self {
        case .backtick: "`"
        case .tilde: "~"
        }
    }
}
