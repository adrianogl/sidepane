import CoreGraphics

enum GestureEventField {
    static let eventType = CGEventField(rawValue: 55)!
    static let hidType = CGEventField(rawValue: 110)!
    static let zoomValue = CGEventField(rawValue: 113)!
    static let rotationValue = CGEventField(rawValue: 114)!
    static let phase = CGEventField(rawValue: 132)!
}
