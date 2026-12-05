import Foundation

/// A point, kept free of AppKit so the rules can be tested in seconds.
public struct MarkPoint: Equatable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

/// The three marks and how their shapes are worked out.
public enum Geometry {
    /// The two end points of an arrow head (the "wings") at the tip `to`, for a line that starts at `from`.
    /// The head length grows a little with the stroke width and never passes 40 % of the line.
    /// A line shorter than 2 points has no head (returns nil).
    public static func arrowHead(from: MarkPoint, to: MarkPoint, strokeWidth: Double) -> (MarkPoint, MarkPoint)? {
        let dx = to.x - from.x, dy = to.y - from.y
        let length = (dx * dx + dy * dy).squareRoot()
        guard length >= 2 else { return nil }
        let head = min(max(strokeWidth * 4.0, 12), length * 0.4)
        let angle = atan2(dy, dx)
        let spread = Double.pi / 7   // about 25.7 degrees each side
        let a = MarkPoint(to.x - head * cos(angle - spread), to.y - head * sin(angle - spread))
        let b = MarkPoint(to.x - head * cos(angle + spread), to.y - head * sin(angle + spread))
        return (a, b)
    }

    /// The box between two corners, whichever way the mouse was dragged: (x, y, width, height), width and height never negative.
    public static func box(from: MarkPoint, to: MarkPoint) -> (x: Double, y: Double, width: Double, height: Double) {
        (min(from.x, to.x), min(from.y, to.y), abs(to.x - from.x), abs(to.y - from.y))
    }

    /// A drag shorter than this many points (in both directions) is a mis-click and draws nothing.
    public static let minimumDrag = 4.0

    public static func isRealDrag(from: MarkPoint, to: MarkPoint) -> Bool {
        abs(to.x - from.x) >= minimumDrag || abs(to.y - from.y) >= minimumDrag
    }
}
