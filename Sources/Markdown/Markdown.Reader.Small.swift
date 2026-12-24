extension Markdown.Reader {
    struct Small<Element> {
        var inline: InlineArray<8, Element>
        var heap: [Element] = []
        var isSpilled = false
        var stored = 0

        init(repeating filler: Element) {
            self.inline = InlineArray(repeating: filler)
        }
    }
}

extension Markdown.Reader.Small {
    var count: Int { isSpilled ? heap.count : stored }

    var isEmpty: Bool { count == 0 }

    var last: Element? {
        let end = count
        return end == 0 ? nil : self[end - 1]
    }

    subscript(index: Int) -> Element {
        get { isSpilled ? heap[index] : inline[index] }
        set {
            if isSpilled {
                heap[index] = newValue
            } else {
                inline[index] = newValue
            }
        }
    }

    mutating func append(_ element: Element) {
        if isSpilled {
            heap.append(element)
            return
        }
        if stored < inline.count {
            inline[stored] = element
            stored += 1
            return
        }
        heap.reserveCapacity(2 * inline.count + 1)
        for index in 0..<stored {
            heap.append(inline[index])
        }
        heap.append(element)
        isSpilled = true
    }

    @discardableResult
    mutating func removeLast() -> Element {
        if isSpilled {
            return heap.removeLast()
        }
        stored -= 1
        return inline[stored]
    }

    mutating func truncate(to end: Int) {
        if isSpilled {
            heap.removeSubrange(end...)
        } else {
            stored = end
        }
    }
}

extension Markdown.Reader.Small {
    var endIndex: Int { count }

    var indices: Range<Int> { 0..<count }
}
