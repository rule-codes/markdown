public import Cardinal

extension Markdown {
    public struct Style: Sendable, Hashable {
        public var bullet: Bullet
        public var numbering: Numbering
        public var delimiter: Delimiter
        public var emphasis: Emphasis
        public var strong: Emphasis
        public var code: Code
        public var heading: Heading
        public var thematicBreak: Break
        public var lineLength: Cardinal?

        public init(
            bullet: Bullet = .hyphen,
            numbering: Numbering = .counting,
            delimiter: Delimiter = .period,
            emphasis: Emphasis = .asterisk,
            strong: Emphasis = .asterisk,
            code: Code = .fenced(.backtick),
            heading: Heading = .atx,
            thematicBreak: Break = .asterisk,
            lineLength: Cardinal? = nil
        ) {
            self.bullet = bullet
            self.numbering = numbering
            self.delimiter = delimiter
            self.emphasis = emphasis
            self.strong = strong
            self.code = code
            self.heading = heading
            self.thematicBreak = thematicBreak
            self.lineLength = lineLength
        }
    }
}
