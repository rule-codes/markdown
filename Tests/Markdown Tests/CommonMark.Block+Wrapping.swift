import CommonMark

extension [CommonMark.Inline] {
    var unwrapped: Self {
        var result: Self = []
        for inline in self {
            var next = inline
            switch inline {
            case .softBreak:
                next = .text(" ")

            case .emphasis(let content):
                next = .emphasis(content.unwrapped)

            case .strong(let content):
                next = .strong(content.unwrapped)

            case .link(var link):
                link.content = link.content.unwrapped
                next = .link(link)

            case .image(var image):
                image.description = image.description.unwrapped
                next = .image(image)

            default:
                break
            }
            if case .text(let second) = next, case .text(let first) = result.last {
                result.removeLast()
                result.append(.text(first + second))
            } else {
                result.append(next)
            }
        }
        return result
    }
}

extension [CommonMark.Block] {
    var unwrapped: Self {
        map { block in
            switch block {
            case .paragraph(let content):
                return .paragraph(content.unwrapped)

            case .heading(var heading):
                heading.content = heading.content.unwrapped
                return .heading(heading)

            case .quote(let blocks):
                return .quote(blocks.unwrapped)

            case .list(var list):
                list.items = list.items.map { .init(blocks: $0.blocks.unwrapped) }
                return .list(list)

            default:
                return block
            }
        }
    }
}
