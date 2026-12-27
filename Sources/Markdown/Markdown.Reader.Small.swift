extension Markdown.Reader {
    struct Small<Element> {
        private var inline: InlineArray<8, Element>
        private var stored: UInt8 = 0
        private var heap: [Element] = []

        init(repeating filler: Element) {
            self.inline = InlineArray(repeating: filler)
        }
    }
}

extension Markdown.Reader.Small {
    var count: Int { Int(stored) &+ heap.count }

    subscript(index: Int) -> Element? {
        get {
            if index >= 0, index < Int(stored), index < inline.count { return inline[index] }
            let index = index &- inline.count
            return index >= 0 && index < heap.count ? heap[index] : nil
        }
        set {
            guard let newValue else { return }
            let position = index &- inline.count
            if index >= 0, index < inline.count {
                inline[index] = newValue
            } else if position >= 0, position < heap.count {
                heap[position] = newValue
            }
        }
    }

    var last: Element? {
        get { self[count &- 1] }
        set { self[count &- 1] = newValue }
    }

    func last(where matches: (Element) -> Bool) -> Element? {
        for index in stride(from: count &- 1, through: 0, by: -1) {
            if let element = self[index], matches(element) { return element }
        }
        return nil
    }

    mutating func append(_ element: Element) {
        let index = Int(stored)
        guard index < inline.count else { return heap.append(element) }
        inline[index] = element
        stored &+= 1
    }

    @discardableResult
    mutating func popLast() -> Element? {
        if let element = heap.popLast() { return element }
        let last = last
        if stored > 0 { stored -= 1 }
        return last
    }

    mutating func truncate(to end: Int) {
        while count > end { popLast() }
    }

    func array() -> [Element] {
        var array: [Element] = []
        array.reserveCapacity(count)
        for index in inline.indices where index < Int(stored) { array.append(inline[index]) }
        array.append(contentsOf: heap)
        return array
    }
}
