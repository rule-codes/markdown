extension Markdown.Style {
    public enum Emphasis: Sendable, Hashable, CaseIterable {
        case asterisk
        case underscore
    }
}

extension Markdown.Style.Emphasis {
    var character: Character {
        switch self {
        case .asterisk: "*"
        case .underscore: "_"
        }
    }
}
