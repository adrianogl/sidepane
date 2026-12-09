extension CameraLens {
    var title: String {
        switch self {
        case .front: "Frontal"
        case .back: "Traseira"
        case .ultraWide: "Ultra-angular"
        }
    }
}
