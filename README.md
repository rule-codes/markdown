# markdown

The namespace of Markdown.

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/markdown", branch: "main")`
- `.product(name: "Markdown", package: "markdown")`

Module `Markdown` here has the same name as the one of swiftlang/swift-markdown, and no alias is known to build both into one app.

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Lazy` here has the same name as the one of guillermomuntaner/Burritos; to use both, write:

`.product(name: "Burritos", package: "Burritos", moduleAliases: ["Lazy": "BurritosLazy"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Markdown` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Markdown

- `Markdown` (enum)
- `Markdown.Style` (struct)
- `Markdown.Style.Break` (enum)
- `Markdown.Style.Bullet` (enum)
- `Markdown.Style.Code` (enum)
- `Markdown.Style.Delimiter` (enum)
- `Markdown.Style.Emphasis` (enum)
- `Markdown.Style.Fence` (enum)
- `Markdown.Style.Heading` (enum)
- `Markdown.Style.Numbering` (enum)
- `Markdown.Writer` (struct)
