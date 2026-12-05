import SwiftUI
import AppKit

/// The colours of the app, each pleasing by day and by night. Never teal or cyan.
enum Palette {
    private static func dynamic(day: (CGFloat, CGFloat, CGFloat), night: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(nsColor: nsDynamic(day: day, night: night))
    }

    static func nsDynamic(day: (CGFloat, CGFloat, CGFloat), night: (CGFloat, CGFloat, CGFloat)) -> NSColor {
        NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? night : day
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        }
    }

    /// Each tool has its own colour: arrow red, box orange, text blue.
    static let arrow = dynamic(day: (0.90, 0.16, 0.16), night: (1.0, 0.36, 0.34))
    static let box = dynamic(day: (0.85, 0.42, 0.0), night: (1.0, 0.62, 0.10))
    static let text = dynamic(day: (0.0, 0.42, 0.95), night: (0.30, 0.64, 1.0))
    /// The main button (Done): always full colour.
    static let done = dynamic(day: (0.10, 0.58, 0.20), night: (0.25, 0.82, 0.38))
    static let undo = dynamic(day: (0.55, 0.25, 0.85), night: (0.78, 0.50, 1.0))

    /// The heading colour of each Settings page.
    static let general = dynamic(day: (0.0, 0.42, 0.95), night: (0.30, 0.64, 1.0))
    static let guide = dynamic(day: (0.10, 0.58, 0.20), night: (0.25, 0.82, 0.38))
    static let news = dynamic(day: (0.84, 0.23, 0.45), night: (1.0, 0.55, 0.71))
    static let amber = dynamic(day: (0.86, 0.55, 0.0), night: (1.0, 0.70, 0.16))
}

/// The four drawing colours. Red to start with.
enum MarkColour: String, CaseIterable, Identifiable {
    case red, yellow, blue, black
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var ns: NSColor {
        switch self {
        case .red: return NSColor(srgbRed: 0.93, green: 0.12, blue: 0.12, alpha: 1)
        case .yellow: return NSColor(srgbRed: 1.0, green: 0.80, blue: 0.0, alpha: 1)
        case .blue: return NSColor(srgbRed: 0.0, green: 0.42, blue: 0.95, alpha: 1)
        case .black: return NSColor(srgbRed: 0.05, green: 0.05, blue: 0.05, alpha: 1)
        }
    }
    var swiftUI: Color { Color(nsColor: ns) }
}
