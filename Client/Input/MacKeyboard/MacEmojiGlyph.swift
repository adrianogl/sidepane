import UIKit

enum MacEmojiGlyph {
    static func image(diameter: CGFloat, isFilled: Bool) -> UIImage {
        let size = CGSize(width: diameter, height: diameter)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let cg = context.cgContext
            UIColor.black.setStroke()
            UIColor.black.setFill()
            let center = CGPoint(x: diameter / 2, y: diameter / 2)
            let stroke = diameter * MacKeyboardConstants.emojiGlyphStrokeRatio
            if isFilled {
                UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
                cg.setBlendMode(.clear)
            } else {
                let face = UIBezierPath(ovalIn: CGRect(origin: .zero, size: size).insetBy(dx: stroke / 2, dy: stroke / 2))
                face.lineWidth = stroke
                face.stroke()
            }
            let eyeDiameter = diameter * 0.115
            for side: CGFloat in [-1, 1] {
                let eyeCenter = CGPoint(x: center.x + side * diameter * 0.15, y: center.y - diameter * 0.115)
                UIBezierPath(ovalIn: CGRect(
                    x: eyeCenter.x - eyeDiameter / 2, y: eyeCenter.y - eyeDiameter / 2,
                    width: eyeDiameter, height: eyeDiameter
                )).fill()
            }
            let corner = diameter * 0.335
            let cornerY = center.y + diameter * 0.06
            let bottomY = center.y + diameter * 0.335
            let mouth = UIBezierPath()
            mouth.move(to: CGPoint(x: center.x - corner, y: cornerY))
            mouth.addQuadCurve(to: CGPoint(x: center.x + corner, y: cornerY), controlPoint: CGPoint(x: center.x, y: cornerY + diameter * 0.06))
            mouth.addCurve(
                to: CGPoint(x: center.x, y: bottomY),
                controlPoint1: CGPoint(x: center.x + corner * 0.95, y: center.y + diameter * 0.24),
                controlPoint2: CGPoint(x: center.x + corner * 0.55, y: bottomY)
            )
            mouth.addCurve(
                to: CGPoint(x: center.x - corner, y: cornerY),
                controlPoint1: CGPoint(x: center.x - corner * 0.55, y: bottomY),
                controlPoint2: CGPoint(x: center.x - corner * 0.95, y: center.y + diameter * 0.24)
            )
            mouth.close()
            cg.saveGState()
            mouth.addClip()
            cg.fill(CGRect(x: 0, y: center.y + diameter * 0.2, width: diameter, height: diameter))
            cg.restoreGState()
            mouth.lineWidth = stroke * 0.8
            mouth.lineJoinStyle = .round
            mouth.stroke()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }
}
