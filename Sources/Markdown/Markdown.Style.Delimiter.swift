extension Markdown.Style {
    public enum Delimiter: Sendable, Hashable, CaseIterable {
        case period
        case parenthesis
    }
}

extension Markdown.Style.Delimiter {
    var character: Character {
        switch self {
        case .period: "."
        case .parenthesis: ")"
        }
    }
}
