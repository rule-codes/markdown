public import CommonMark
import WHATWG_HTML
import WHATWG_HTML_Tokenizer

extension CommonMark.Document {
    public init(html: String) {
        var reader = Markdown.Reader()
        for token in WHATWG.HTML.Tokenizer(html) {
            reader.read(token)
        }
        self.init(reader.finish())
    }
}

extension CommonMark.Document {
    public var markdown: String {
        markdown(style: .init())
    }

    public func markdown(style: Markdown.Style) -> String {
        var writer = Markdown.Writer(nodes: nodes, style: style)
        writer.blocks(0..<nodes.count, isTight: false)
        return writer.result
    }
}
