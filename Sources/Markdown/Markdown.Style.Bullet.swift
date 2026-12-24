extension Markdown.Style {
    public enum Bullet: Sendable, Hashable, CaseIterable {
        case hyphen
        case asterisk
        case plus
    }
}

extension Markdown.Style.Bullet {
    var character: Character {
        switch self {
        case .hyphen: "-"
        case .asterisk: "*"
        case .plus: "+"
        }
    }
}
