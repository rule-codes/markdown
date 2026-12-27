import Cardinal
import CommonMark
import Markdown
import Testing

@Suite
struct `Markdown.Reader Tests` {
    static func bullets(_ items: [CommonMark.Block]...) -> CommonMark.Block {
        .list(.init(kind: .bullet, isTight: true, items: items.map { .init(blocks: $0) }))
    }

    static let cases: [(html: String, blocks: [CommonMark.Block])] = [
        ("<!doctype html><!-- a --><p>b</p>", [.paragraph([.text("b")])]),
        ("<blockquote><p>a", [.quote([.paragraph([.text("a")])])]),
        ("<ul><li>a", [bullets([.paragraph([.text("a")])])]),
        ("<b>a<p>b</p></b>", [.paragraph([.strong([.text("a")])]), .paragraph([.text("b")])]),
        ("<b><i>a</b>b", [.paragraph([.strong([.emphasis([.text("a")])]), .text("b")])]),
        (
            "<i><a href=\"x\">a</i>b",
            [.paragraph([.emphasis([.link(.init(destination: "x", title: nil, content: [.text("a")]))]), .text("b")])]
        ),
        (
            "<a href=\"x\"><b>a</a>b",
            [.paragraph([.link(.init(destination: "x", title: nil, content: [.strong([.text("a")])])), .text("b")])]
        ),
        ("a</b>b</i>c</a>d", [.paragraph([.text("abcd")])]),
        ("<blockquote><ul><li>a</blockquote>b", [.quote([bullets([.paragraph([.text("a")])])]), .paragraph([.text("b")])]),
        ("a</blockquote>b", [.paragraph([.text("a")]), .paragraph([.text("b")])]),
        (
            "<img src=\"x\" alt=\" a  b \" title=\"\">",
            [.paragraph([.image(.init(source: "x", title: nil, description: [.text("a b")]))])]
        ),
        ("<img src=\"  x\">", [.paragraph([.image(.init(source: "x", title: nil, description: []))])]),
        ("<p>a <span> b</span></p>", [.paragraph([.text("a b")])]),
        ("<ul><li><ul><li>a</li></ul></li></ul>", [bullets([bullets([.paragraph([.text("a")])])])]),
        ("a<h2>b</h2>", [.paragraph([.text("a")]), .heading(.init(level: 2, content: [.text("b")]))]),
        ("a<blockquote>b</blockquote>", [.paragraph([.text("a")]), .quote([.paragraph([.text("b")])])]),
        ("<ul><li>a<li>b</ul>c", [bullets([.paragraph([.text("a")])], [.paragraph([.text("b")])]), .paragraph([.text("c")])]),
        ("<ul><li>a</li>b<li>c</li></ul>", [bullets([.paragraph([.text("a")])], [.paragraph([.text("c")])])]),
        ("<li>a</li>", [.paragraph([.text("a")])]),
        ("<div>a</p>b</div>", [.paragraph([.text("ab")])]),
        (
            "<b><i><b><i><b><i><b><i><b>a",
            [
                .paragraph([
                    .strong([.emphasis([.strong([.emphasis([.strong([.emphasis([.strong([.emphasis([.strong([.text("a")])])])])])])])])])
                ])
            ]
        ),
    ]

    @Test(arguments: cases)
    func `HTML is read as the blocks it shows, also where tags are missing or crossed`(html: String, blocks: [CommonMark.Block]) {
        #expect(CommonMark.Document(html: html).blocks == blocks, "\(html)")
    }

    @Test
    func `a list that starts at the largest number is read and written`() {
        let document = CommonMark.Document(html: "<ol start=\"9223372036854775807\"><li>a</li><li>b</li></ol>")
        #expect(document.markdown == "9223372036854775807. a\n9223372036854775807. b")
    }
}
