enum MacKeyFace: Equatable {
    case letter(String)
    case symbol(top: String, bottom: String)
    case icon(String, corner: MacKeyCorner)
    case arrow(String)
    case modifier(symbol: String, name: String, corner: MacKeyCorner)
    case compactModifier(symbol: String, name: String)
    case text(String)
    case caption(String, corner: MacKeyCorner)
    case emojiGlyph
    case blank
}
