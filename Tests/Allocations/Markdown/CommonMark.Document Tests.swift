#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import CommonMark
    import Markdown
    import Testing

    extension Allocations {
        @Test
        func `CommonMark.Document.init(html:) allocates its nodes`() {
            Self.record("CommonMark.Document.init(html:)", expected: 1) {
                Benchmark.consume(CommonMark.Document(html: "a"))
            }
        }
    }
#endif
