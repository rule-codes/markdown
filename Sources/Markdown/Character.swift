extension Character {
    var isMarkdownWord: Bool { !isWhitespace && !isPunctuation && !isSymbol }
}
