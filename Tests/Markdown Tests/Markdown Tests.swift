import Markdown
import Testing

extension Markdown {
    enum Note {
        static let text = "note"
    }
}

@Suite
struct `Markdown Tests` {
    @Test
    func `a package can put a name inside the namespace`() {
        #expect(Markdown.Note.text == "note")
    }
}
