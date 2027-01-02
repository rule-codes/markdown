// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "markdown",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Markdown", targets: ["Markdown"])
    ],
    traits: [
        .trait(name: "Coder", description: "CommonMark documents as coder's Textual, which states their text for every format")
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/coder", branch: "main"),
        .package(url: "https://github.com/rule-codes/commonmark", branch: "main"),
        .package(url: "https://github.com/rule-codes/whatwg-html", branch: "main"),
    ],
    targets: [
        .target(
            name: "Markdown",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "CommonMark", package: "commonmark"),
                .product(name: "WHATWG HTML", package: "whatwg-html"),
                .product(name: "WHATWG HTML Tokenizer", package: "whatwg-html"),
                .product(name: "Coder", package: "coder", condition: .when(traits: ["Coder"])),
            ]
        ),
        .testTarget(
            name: "Markdown Tests",
            dependencies: [
                .target(name: "Markdown"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "CommonMark", package: "commonmark"),
                .product(name: "CommonMark Test Support", package: "commonmark"),
                .product(name: "Coder", package: "coder", condition: .when(traits: ["Coder"])),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
