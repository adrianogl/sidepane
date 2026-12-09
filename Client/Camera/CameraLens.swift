enum CameraLens: String, CaseIterable, Identifiable {
    case front
    case back
    case ultraWide

    var id: String { rawValue }
}
