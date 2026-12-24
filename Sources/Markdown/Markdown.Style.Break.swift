extension Markdown.Style {
    public enum Break: Sendable, Hashable, CaseIterable {
        case asterisk
        case hyphen
        case underscore
    }
}

extension Markdown.Style.Break {
    var character: Character {
        switch self {
        case .asterisk: "*"
        case .hyphen: "-"
        case .underscore: "_"
        }
    }
}
