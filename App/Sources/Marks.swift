import AppKit
import QuickMarkCore

enum Tool: String, CaseIterable, Identifiable {
    case arrow, box, text
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var key: String { String(title.first!) }
    var symbol: String {
        switch self {
        case .arrow: return "arrow.up.right"
        case .box: return "rectangle"
        case .text: return "textformat"
        }
    }
}

/// One thing drawn on the picture. Positions are in points from the top left of the marked area.
struct Mark {
    enum Kind {
        case arrow(CGPoint, CGPoint)
        case box(CGRect)
        case text(CGPoint, String)
    }
    var kind: Kind
    var colour: NSColor
}

enum MarkDrawing {
    static var textFont: NSFont { NSFont.systemFont(ofSize: CGFloat(Flatten.textSize), weight: .bold) }

    /// Draws marks into the current graphics context, which must be flipped (origin top left).
    static func draw(_ marks: [Mark]) {
        for mark in marks {
            mark.colour.set()
            switch mark.kind {
            case .box(let r):
                let p = NSBezierPath(roundedRect: r, xRadius: 2, yRadius: 2)
                p.lineWidth = CGFloat(Flatten.strokeWidth)
                p.lineJoinStyle = .round
                p.stroke()
            case .arrow(let a, let b):
                let w = Flatten.strokeWidth
                let line = NSBezierPath()
                line.lineWidth = CGFloat(w)
                line.lineCapStyle = .round
                line.lineJoinStyle = .round
                line.move(to: a)
                if let (l, r) = Geometry.arrowHead(from: MarkPoint(a.x, a.y), to: MarkPoint(b.x, b.y), strokeWidth: w) {
                    // The shaft stops at the middle of the head so the tip stays sharp.
                    let mid = CGPoint(x: (l.x + r.x) / 2, y: (l.y + r.y) / 2)
                    line.line(to: mid)
                    line.stroke()
                    let head = NSBezierPath()
                    head.move(to: b)
                    head.line(to: CGPoint(x: l.x, y: l.y))
                    head.line(to: CGPoint(x: r.x, y: r.y))
                    head.close()
                    head.lineWidth = CGFloat(w) * 0.5
                    head.lineJoinStyle = .round
                    head.fill()
                    head.stroke()
                } else {
                    line.line(to: b)
                    line.stroke()
                }
            case .text(let p, let s):
                (s as NSString).draw(at: p, withAttributes: [.font: textFont, .foregroundColor: mark.colour])
            }
        }
    }

    /// The captured picture plus the marks as one picture, as sharp as the screen was.
    static func flatten(base: CGImage, pointSize: CGSize, marks: [Mark]) -> CGImage? {
        let w = base.width, h = base.height
        let space = base.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info)
            ?? CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                         space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)
        guard let ctx else { return nil }
        ctx.draw(base, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: CGFloat(w) / pointSize.width, y: -CGFloat(h) / pointSize.height)
        ctx.setShouldAntialias(true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        draw(marks)
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()
    }

    static func pngData(_ image: CGImage) -> Data? {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
}
