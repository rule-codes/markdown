import Cardinal
import CommonMark
import CommonMark_Test_Support
import Markdown
import Testing

@Suite
struct `Markdown.Style Tests` {
    static let styles: [Markdown.Style] = {
        let other = Markdown.Style(
            bullet: .plus,
            numbering: .repeating,
            delimiter: .parenthesis,
            emphasis: .underscore,
            strong: .underscore,
            code: .fenced(.tilde),
            heading: .setext,
            thematicBreak: .underscore
        )
        var styles: [Markdown.Style] = [.init(), other]
        for bullet in Markdown.Style.Bullet.allCases {
            for thematicBreak in Markdown.Style.Break.allCases {
                for heading in Markdown.Style.Heading.allCases {
                    styles.append(.init(bullet: bullet, heading: heading, thematicBreak: thematicBreak))
                }
            }
        }
        for numbering in Markdown.Style.Numbering.allCases {
            for delimiter in Markdown.Style.Delimiter.allCases {
                styles.append(.init(numbering: numbering, delimiter: delimiter))
            }
        }
        for emphasis in Markdown.Style.Emphasis.allCases {
            for strong in Markdown.Style.Emphasis.allCases {
                styles.append(.init(emphasis: emphasis, strong: strong))
            }
        }
        for code in [Markdown.Style.Code.fenced(.backtick), .fenced(.tilde), .indented] {
            var style = other
            style.code = code
            styles.append(style)
            styles.append(.init(code: code))
        }
        return styles
    }()

    static func read(_ markdown: String) -> CommonMark.Document {
        CommonMark.Document(CommonMark.Parser().parse(markdown))
    }

    static func write(_ blocks: [CommonMark.Block], _ style: Markdown.Style) -> String {
        CommonMark.Document(blocks: blocks).markdown(style: style)
    }

    static let items: [CommonMark.Block.List.Item] = [
        .init(blocks: [.paragraph([.text("a")])]),
        .init(blocks: [.paragraph([.text("b")])]),
    ]

    @Test(arguments: zip(Markdown.Style.Bullet.allCases, ["- a\n- b", "* a\n* b", "+ a\n+ b"]))
    func `marks a bullet list`(_ bullet: Markdown.Style.Bullet, _ expected: String) {
        let list = CommonMark.Block.list(.init(kind: .bullet, isTight: true, items: Self.items))
        #expect(Self.write([list], .init(bullet: bullet)) == expected)
    }

    @Test
    func `numbers an ordered list and ends each number`() {
        let list = CommonMark.Block.list(.init(kind: .ordered(start: 3), isTight: true, items: Self.items))
        #expect(Self.write([list], .init()) == "3. a\n4. b")
        #expect(Self.write([list], .init(numbering: .repeating, delimiter: .parenthesis)) == "3) a\n3) b")
    }

    @Test
    func `marks emphasis and strong emphasis`() {
        let blocks: [CommonMark.Block] = [.paragraph([.emphasis([.text("a")]), .text(" "), .strong([.text("b")])])]
        #expect(Self.write(blocks, .init(emphasis: .underscore)) == "_a_ **b**")
        #expect(Self.write(blocks, .init(strong: .underscore)) == "*a* __b__")
    }

    @Test
    func `writes code fenced or indented with a fence longer than its content`() {
        let blocks: [CommonMark.Block] = [.code(.init(info: nil, text: "~~~~\n```\n"))]
        #expect(Self.write(blocks, .init()) == "````\n~~~~\n```\n````")
        #expect(Self.write(blocks, .init(code: .fenced(.tilde))) == "~~~~~\n~~~~\n```\n~~~~~")
        #expect(Self.write(blocks, .init(code: .indented)) == "    ~~~~\n    ```")
    }

    @Test
    func `underlines a heading of level 1 or 2`() {
        let blocks: [CommonMark.Block] = [
            .heading(.init(level: Cardinal.one, content: [.text("a")])),
            .heading(.init(level: Cardinal(3), content: [.text("b")])),
        ]
        #expect(Self.write(blocks, .init(heading: .setext)) == "a\n===\n\n### b")
    }

    @Test(arguments: zip(Markdown.Style.Break.allCases, ["***", "---", "___"]))
    func `writes the thematic break`(_ character: Markdown.Style.Break, _ expected: String) {
        #expect(Self.write([.thematicBreak], .init(thematicBreak: character)) == expected)
    }

    @Test
    func `wraps a paragraph at the line length, within its quote`() {
        let blocks: [CommonMark.Block] = [.quote([.paragraph([.text("one two three four")])])]
        #expect(Self.write(blocks, .init(lineLength: Cardinal(10))) == "> one two\n> three\n> four")
    }

    @Test
    func `gives the same text for the default style`() {
        let document = CommonMark.Document(blocks: [
            .list(.init(kind: .bullet, isTight: true, items: [.init(blocks: [.paragraph([.emphasis([.text("a")])])])])),
            .thematicBreak,
            .code(.init(info: nil, text: "b\n")),
        ])
        #expect(document.markdown(style: .init()) == document.markdown)
        #expect(document.markdown == "- *a*\n\n***\n\n```\nb\n```")
    }

    @Test(
        arguments: [
            "- x", "* x", "+ x", "1. x", "1) x", "# x", "> x", "---", "===", "***", "___", "``` x", "~~~ x",
        ]
    )
    func `never makes a new block when it wraps`(_ tail: String) {
        let blocks: [CommonMark.Block] = [.paragraph([.text("word " + tail)])]
        let written = Self.write(blocks, .init(lineLength: Cardinal.one))
        #expect(Self.read(written).blocks.unwrapped == blocks)
    }

    @Test
    func `takes another spelling where the preferred one would read otherwise`() {
        let breaks: [CommonMark.Block] = [
            .list(.init(kind: .bullet, isTight: true, items: [.init(blocks: [.thematicBreak])]))
        ]
        #expect(Self.write(breaks, .init(thematicBreak: .hyphen)) == "- ***")
        let within: [CommonMark.Block] = [.paragraph([.text("a"), .emphasis([.text("b")]), .text("c")])]
        #expect(Self.write(within, .init(emphasis: .underscore)) == "a*b*c")
    }

    @Test(
        arguments: [
            "foo******bar*********baz", "- a\n  > b\n  ```\n  c\n  ```\n- d", "Foo\nbar\n\\---\nbaz", "foo&#10;bar",
            "``` ```\na", "~~~ a ``` b\nc\n~~~", "> foo\n    - bar", "Foo *bar\nbaz*\n====",
        ]
    )
    func `reads back what needs escaping or another spelling`(_ source: String) {
        let document = Self.read(source)
        for style in Self.styles {
            #expect(Self.read(document.markdown(style: style)) == document)
        }
    }

    @Test(arguments: `Markdown.Style Tests`.styles)
    func `reads back every example of CommonMark 0.31.2`(_ style: Markdown.Style) {
        for example in CommonMark.Specification.examples {
            let document = Self.read(example.markdown)
            #expect(Self.read(document.markdown(style: style)) == document, "example \(example.number)")
        }
    }

    @Test(arguments: [Cardinal.one, Cardinal(20), Cardinal(72)])
    func `reads back every example wrapped, apart from where lines end`(_ length: Cardinal) {
        for var style in Self.styles.prefix(2) {
            style.lineLength = length
            for example in CommonMark.Specification.examples {
                let document = Self.read(example.markdown)
                let written = document.markdown(style: style)
                #expect(Self.read(written).blocks.unwrapped == document.blocks.unwrapped, "example \(example.number)")
            }
        }
    }
}
