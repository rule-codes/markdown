#if Coder
    import Coder
    import CommonMark
    import Markdown
    import Testing

    @Suite struct `CommonMark.Document+Coder.Textual Tests` {

        @Test func `a document is coded as its Markdown`() {
            let text = "# Title\n\nSome *words*.\n"
            let coded = CommonMark.Document(coded: text).coded
            #expect(coded == CommonMark.Document(CommonMark.Parser().parse(text)).markdown)
            #expect(CommonMark.Document(coded: coded).coded == coded)
        }
    }
#endif
