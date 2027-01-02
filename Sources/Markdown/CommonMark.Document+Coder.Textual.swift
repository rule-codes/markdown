#if Coder
    public import Coder
    public import CommonMark

    extension CommonMark.Document: Coder::Coder.Textual {

        public init(coded text: Swift::String) {
            self.init(CommonMark.Parser().parse(text))
        }

        public var coded: Swift::String { markdown }
    }
#endif
