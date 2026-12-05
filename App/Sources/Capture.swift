import AppKit
import CoreGraphics
import ScreenCaptureKit

/// The dimmed screen where you drag the rectangle.
final class OverlayView: NSView {
    var onPick: (NSRect) -> Void = { _ in }       // in this view's coordinates
    var onCancel: () -> Void = {}
    private var start: NSPoint?
    private var current: NSPoint?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    private var selection: NSRect? {
        guard let s = start, let c = current else { return nil }
        return NSRect(x: min(s.x, c.x), y: min(s.y, c.y), width: abs(c.x - s.x), height: abs(c.y - s.y))
    }

    override func draw(_ dirtyRect: NSRect) {
        let dim = NSBezierPath(rect: bounds)
        if let sel = selection { dim.append(NSBezierPath(rect: sel)); dim.windingRule = .evenOdd }
        NSColor.black.withAlphaComponent(0.35).setFill()
        dim.fill()
        if let sel = selection {
            NSColor.white.setStroke()
            let edge = NSBezierPath(rect: sel)
            edge.lineWidth = 1
            edge.stroke()
            label("\(Int(sel.width)) × \(Int(sel.height))", near: sel)
        } else {
            let text = "Drag over the area to mark. Esc cancels."
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white]
            let size = (text as NSString).size(withAttributes: attrs)
            (text as NSString).draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY), withAttributes: attrs)
        }
    }

    private func label(_ text: String, near sel: NSRect) {
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.white]
        let size = (text as NSString).size(withAttributes: attrs)
        let box = NSRect(x: sel.minX, y: max(sel.minY - size.height - 8, 2), width: size.width + 10, height: size.height + 4)
        NSColor.black.withAlphaComponent(0.7).setFill()
        NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
        (text as NSString).draw(at: NSPoint(x: box.minX + 5, y: box.minY + 2), withAttributes: attrs)
    }

    override func mouseDown(with event: NSEvent) {
        start = convert(event.locationInWindow, from: nil)
        current = start
        needsDisplay = true
    }
    override func mouseDragged(with event: NSEvent) {
        current = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        current = convert(event.locationInWindow, from: nil)
        if let sel = selection, sel.width >= 5, sel.height >= 5 { onPick(sel) } else { onCancel() }
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onCancel() } else { super.keyDown(with: event) }
    }
}

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

enum ScreenAccess {
    static var allowed: Bool { CGPreflightScreenCaptureAccess() }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Plain words when the Mac does not let the app see the screen.
    static func explain() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Quick Mark cannot see the screen yet"
        alert.informativeText = "The Mac must allow it once. Open System Settings, Privacy & Security, Screen & System Audio Recording, and switch on AMS Quick Mark. Then press the key again."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { openSettings() }
    }
}

/// Dim the screen, let the user drag a rectangle, take the picture of it.
final class CaptureController {
    private var windows: [OverlayWindow] = []
    var onCaptured: (CGImage, NSRect) -> Void = { _, _ in }
    var busy: Bool { !windows.isEmpty }

    func begin() {
        guard !busy else { return }
        if !ScreenAccess.allowed {
            _ = CGRequestScreenCaptureAccess()   // puts the app in the Mac's list
            ScreenAccess.explain()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        for screen in NSScreen.screens {
            let w = OverlayWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            w.setFrame(screen.frame, display: false)
            w.level = .screenSaver
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = false
            w.isReleasedWhenClosed = false
            let v = OverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))
            v.onCancel = { [weak self] in self?.end() }
            v.onPick = { [weak self, weak w, weak v] sel in
                guard let self, let w, let v else { return }
                let global = w.convertToScreen(v.convert(sel, to: nil))
                self.end()
                // A moment for the dimming to leave the screen, then the picture.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.capture(global) }
            }
            w.contentView = v
            windows.append(w)
            w.orderFrontRegardless()
            if NSMouseInRect(mouse, screen.frame, false) { w.makeKeyAndOrderFront(nil); w.makeFirstResponder(v) }
        }
    }

    func end() {
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }

    /// `rect` is in the Mac's screen coordinates (origin bottom left of the main screen).
    func capture(_ rect: NSRect) {
        Self.grab(rect) { [weak self] image in
            if let image { self?.onCaptured(image, rect) } else { ScreenAccess.explain() }
        }
    }

    /// The picture of a screen area, as sharp as the screen (Retina pixels), with no cursor.
    static func grab(_ rect: NSRect, completion: @escaping (CGImage?) -> Void) {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSPoint(x: rect.midX, y: rect.midY), $0.frame, false) }),
              let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
            completion(nil); return
        }
        let scale = screen.backingScaleFactor
        // Inside the display, from its top left corner.
        let local = CGRect(x: rect.minX - screen.frame.minX, y: screen.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let display = content.displays.first(where: { $0.displayID == number }) else { completion(nil); return }
                let filter = SCContentFilter(display: display, excludingWindows: [])
                let config = SCStreamConfiguration()
                config.sourceRect = local
                config.width = Int((rect.width * scale).rounded())
                config.height = Int((rect.height * scale).rounded())
                config.showsCursor = false
                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                await MainActor.run { completion(image) }
            } catch {
                NSLog("Quick Mark: capture failed: \(error)")
                await MainActor.run { completion(nil) }
            }
        }
    }
}
