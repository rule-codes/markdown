import Cardinal
import CommonMark
import Markdown
import Testing

@Suite
struct `Markdown.Writer Tests` {
    struct Note: CommonMark.Block.Extension {}

    struct Mark: CommonMark.Inline.Extension {
        var plainText: String { "" }
    }

    static func write(_ blocks: [CommonMark.Block], _ style: Markdown.Style = .init()) -> String {
        CommonMark.Document(blocks: blocks).markdown(style: style)
    }

    static func bullets(isTight: Bool = true, _ items: [CommonMark.Block]...) -> CommonMark.Block {
        .list(.init(kind: .bullet, isTight: isTight, items: items.map { .init(blocks: $0) }))
    }

    static let a = CommonMark.Block.paragraph([.text("a")])

    static let inlines: [(content: [CommonMark.Inline], text: String)] = [
        ([.text("a"), .html(""), .text("b")], "ab"),
        ([.text("a"), .extension(Mark()), .text("b")], "ab"),
        ([.emphasis([.text("a")]), .text("")], "*a*"),
        ([.emphasis([.text("a ")]), .text("b")], "*a&#32;*b"),
        ([.text("a"), .softBreak, .text("1.x")], "a\n1.x"),
        ([.text("a"), .softBreak, .text("1.")], "a\n1."),
        ([.text("a"), .softBreak, .text("1."), .softBreak, .text("b")], "a\n1.\nb"),
        ([.text("a"), .softBreak, .text("1."), .emphasis([.text("b")])], "a\n1\\.*b*"),
        ([.text("a"), .softBreak, .text("001. b")], "a\n001\\. b"),
        ([.text("a"), .softBreak, .text("2. b")], "a\n2. b"),
        ([.text("a"), .softBreak, .text("-")], "a\n\\-"),
        ([.text("a"), .softBreak, .text("-b")], "a\n-b"),
        ([.text("a"), .softBreak, .text("+")], "a\n\\+"),
        ([.text("a"), .softBreak, .text("+b")], "a\n+b"),
        ([.text("a ")], "a&#32;"),
        ([.text("a\t")], "a&#9;"),
        ([.text(" a")], "&#32;a"),
        ([.text("\u{2003}a")], "\u{2003}a"),
        ([.emphasis([.text("\u{2003}a")])], "*&#8195;a*"),
        ([.link(.init(destination: "a", title: nil, content: [.text("x")]))], "[x](a)"),
        ([.link(.init(destination: "a<b", title: nil, content: [.text("x")]))], "[x](<a\\<b>)"),
        ([.link(.init(destination: "a>b", title: nil, content: [.text("x")]))], "[x](<a\\>b>)"),
        ([.link(.init(destination: "a b", title: "t", content: [.text("x")]))], "[x](<a b> \"t\")"),
        ([.link(.init(destination: "", title: nil, content: [.text("x")]))], "[x](<>)"),
    ]

    @Test(arguments: inlines)
    func `inline content is written so that it reads back as itself`(content: [CommonMark.Inline], text: String) {
        #expect(Self.write([.paragraph(content)]) == text)
    }

    @Test
    func `a line break in a heading of level 3 becomes a space`() {
        #expect(Self.write([.heading(.init(level: 3, content: [.text("a"), .softBreak, .text("b")]))]) == "### a b")
    }

    @Test
    func `a block of another package is left out`() {
        #expect(Self.write([Self.a, .extension(Note()), .thematicBreak]) == "a\n\n***")
    }

    @Test
    func `code after code or a list is fenced, for indented code would join it`() {
        let code = CommonMark.Block.code(.init(info: nil, text: "b\n"))
        #expect(Self.write([code, code], .init(code: .indented)) == "    b\n\n```\nb\n```")
        #expect(Self.write([Self.bullets([Self.a]), code], .init(code: .indented)) == "- a\n\n```\nb\n```")
    }

    @Test
    func `indented code is written with or without its last line end`() {
        #expect(Self.write([.code(.init(info: nil, text: "a"))], .init(code: .indented)) == "    a")
        #expect(Self.write([.code(.init(info: nil, text: "a\n\nb\n"))], .init(code: .indented)) == "    a\n\n    b")
    }

    static let infos: [(info: String, text: String)] = [
        ("~a", "~~~ ~a"), ("a\nb", "~~~a&#10;b"), ("a\\+b", "~~~a\\\\+b"), ("a\\!b", "~~~a\\\\!b"), ("a\\b", "~~~a\\b"),
        ("a\\", "~~~a\\"), ("a&", "~~~a&"), ("a&b", "~~~a\\&b"), ("a&1", "~~~a&1"),
    ]

    @Test(arguments: infos)
    func `the info of code is escaped where it would read otherwise`(info: String, text: String) {
        #expect(Self.write([.code(.init(info: info, text: "x\n"))], .init(code: .fenced(.tilde))) == text + "\nx\n~~~")
    }

    @Test(arguments: [("", 0), ("a", 0), ("`a``b`", 2), ("```", 3)] as [(String, UInt)])
    func `the longest run of a mark is counted`(text: String, count: UInt) {
        #expect(Markdown.Writer.longest(of: "`", in: text) == Cardinal(count))
    }

    @Test
    func `a break right after a paragraph takes no hyphens, which would make it a heading`() {
        let list = Self.bullets([Self.a, .thematicBreak])
        #expect(Self.write([list], .init(bullet: .plus, thematicBreak: .hyphen)) == "+ a\n  ***")
        #expect(Self.write([list], .init(bullet: .plus, thematicBreak: .underscore)) == "+ a\n  ___")
    }

    @Test
    func `the third of three empty bullets takes another mark, for three would be a break`() {
        let list = Self.bullets([Self.bullets([Self.bullets([])])])
        #expect(Self.write([list]) == "- - *")
        #expect(Self.write([list], .init(bullet: .asterisk)) == "* * -")
        #expect(Self.write([Self.bullets([Self.bullets([])])]) == "- -")
        #expect(Self.write([.quote([Self.bullets([])])]) == "> -")
    }

    static let firsts: [(block: CommonMark.Block, text: String)] = [
        (.html("<b>\n"), "<b>"), (.thematicBreak, "***"), (.code(.init(info: nil, text: "b\n")), "```\n  b\n  ```"),
        (.heading(.init(level: 1, content: [.text("b")])), "# b"),
    ]

    @Test(arguments: firsts)
    func `only the first line of an item has the mark`(block: CommonMark.Block, text: String) {
        #expect(Self.write([Self.bullets(isTight: false, [block, Self.a])]) == "- \(text)\n\n  a")
    }

    @Test
    func `an item keeps the space after its mark for an empty paragraph and not for no block`() {
        #expect(Self.write([Self.bullets([.paragraph([])])]) == "- ")
        #expect(Self.write([Self.bullets([])]) == "-")
    }

    @Test
    func `the numbers of a list stop at the largest one CommonMark reads`() {
        let list = CommonMark.Block.list(
            .init(kind: .ordered(start: 999_999_998), isTight: true, items: [.init(blocks: [Self.a]), .init(blocks: [Self.a]), .init(blocks: [Self.a])])
        )
        let written = Self.write([list])
        #expect(written == "999999998. a\n999999999. a\n999999999. a")
        #expect(CommonMark.Document(CommonMark.Parser().parse(written)).blocks == [list])
    }

    @Test(arguments: [Int.min, -1, 0, 1, 2])
    func `a node that ends too early holds nothing, whatever number it states`(end: Int) {
        let document = CommonMark.Document([.text("x"), .paragraph(end: end), .paragraph(end: 4), .text("a")])
        #expect(document.markdown == "\n\na")
    }

    @Test
    func `a node that cannot stand where it is, is left out with all it holds`() {
        #expect(CommonMark.Document([.emphasis(end: 2), .thematicBreak, .thematicBreak]).markdown == "***")
        #expect(CommonMark.Document([.paragraph(end: 4), .quote(end: 3), .text("a"), .text("b")]).markdown == "b")
    }

    @Test
    func `a line that is full ends before a word and before a mark`() {
        let paragraph = CommonMark.Block.paragraph([.text("abc "), .emphasis([.text("d")]), .text(" e  f")])
        #expect(Self.write([paragraph], .init(lineLength: 3)) == "abc\n*d*\ne  f")
    }

    @Test
    func `a node that ends too late ends with the document`() {
        #expect(CommonMark.Document([.quote(end: .max), .paragraph(end: .max), .text("a")]).markdown == "> a")
    }

    @Test
    func `a list that holds a block without an item writes the block as one`() {
        let nodes: [CommonMark.Node] = [.list(kind: .bullet, isTight: true, end: 3), .paragraph(end: 3), .text("a")]
        #expect(CommonMark.Document(nodes).markdown == "- a")
    }
}
