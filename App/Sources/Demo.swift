import SwiftUI
import AppKit
import QuickMarkCore

/// The demo hooks (no key presses needed):
///   `"AMS Quick Mark" --demo <folder>`  runs the whole path once and writes demo.log and pictures into the folder.
///   `"AMS Quick Mark" --guide <folder>` draws the pictures of "How it works" (day and night) from invented content.
final class DemoRunner {
    unowned let app: AppDelegate
    let folder: URL
    private var log: [String] = []

    init(app: AppDelegate, folder: URL) {
        self.app = app
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    // MARK: A made-up screen (no real content in any picture)

    static func sampleImage(width: Double = 560, height: Double = 330, scale: Double = 2) -> CGImage {
        let w = Int(width * scale), h = Int(height * scale)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        func rgb(_ r: Double, _ g: Double, _ b: Double) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
        rgb(0.97, 0.97, 0.98).setFill(); NSRect(x: 0, y: 0, width: width, height: height).fill()
        rgb(0.90, 0.90, 0.92).setFill(); NSRect(x: 0, y: 0, width: width, height: 26).fill()
        for (i, c) in [rgb(1, 0.37, 0.34), rgb(1, 0.74, 0.18), rgb(0.16, 0.79, 0.25)].enumerated() {
            c.setFill(); NSBezierPath(ovalIn: NSRect(x: 10 + Double(i) * 18, y: 8, width: 11, height: 11)).fill()
        }
        rgb(0.93, 0.93, 0.95).setFill(); NSRect(x: 0, y: 26, width: 120, height: height - 26).fill()
        let side = [NSColor.darkGray, .gray, .gray, .gray]
        for (i, t) in ["Overview", "Orders", "Invoices", "Reports"].enumerated() {
            (t as NSString).draw(at: NSPoint(x: 14, y: 44 + Double(i) * 26), withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: i == 0 ? .semibold : .regular), .foregroundColor: side[i]])
        }
        ("Quarterly overview" as NSString).draw(at: NSPoint(x: 140, y: 40), withAttributes: [.font: NSFont.systemFont(ofSize: 26, weight: .bold), .foregroundColor: NSColor.black])
        let bars: [(Double, NSColor)] = [(60, rgb(0.55, 0.78, 0.35)), (95, rgb(0.40, 0.65, 0.95)), (78, rgb(0.95, 0.65, 0.30)), (112, rgb(0.55, 0.78, 0.35)), (86, rgb(0.40, 0.65, 0.95))]
        for (i, b) in bars.enumerated() {
            b.1.setFill(); NSRect(x: 150 + Double(i) * 56, y: 190 - b.0, width: 40, height: b.0).fill()
        }
        let rows = ["Order 4711 shipped to Norrköping", "Invoice 2026-118 paid in full", "Beställning 4712 skickad"]
        for (i, r) in rows.enumerated() {
            (r as NSString).draw(at: NSPoint(x: 140, y: 214 + Double(i) * 30), withAttributes: [.font: NSFont.systemFont(ofSize: 17), .foregroundColor: NSColor.black])
        }
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()!
    }

    private func finish() {
        try? log.joined(separator: "\n").write(to: folder.appendingPathComponent("demo.log"), atomically: true, encoding: .utf8)
        NSApp.terminate(nil)
    }

    private func png(_ view: NSView, _ name: String) {
        if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name))
        }
    }

    // MARK: --demo

    func run() {
        log.append("version: \(Guide.version) (\(Guide.build))")
        log.append("permission: \(ScreenAccess.allowed)")
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let rect = NSRect(x: screen.frame.minX + 200, y: screen.frame.maxY - 640, width: 520, height: 320)
        CaptureController.grab(rect) { image in
            if let image { self.log.append("area capture: \(image.width)x\(image.height) px for \(Int(rect.width))x\(Int(rect.height)) pt") }
            else { self.log.append("area capture: failed") }
            let wins = CaptureController.pickableWindows()
            self.log.append("pickable windows: \(wins.count)")
            if let w = wins.first {
                self.log.append("window capture target: \(Int(w.rect.width))x\(Int(w.rect.height)) pt")
                self.app.capture.onCaptured = { img, r in
                    self.log.append("window capture: \(img.width)x\(img.height) px for \(Int(r.width))x\(Int(r.height)) pt")
                    self.stepEditor()
                }
                self.app.capture.captureWindow(w)
            } else { self.stepEditor() }
        }
    }

    private func stepEditor() {
        app.capture.onCaptured = { [weak app] i, r in app?.edit(i, r) }
        let base = Self.sampleImage()
        let rect = NSRect(x: 100, y: 300, width: 560, height: 330)
        app.edit(base, rect)
        guard let e = app.editor else { log.append("editor: none"); return finish() }
        e.saveFolderOverride = folder.appendingPathComponent("saved")
        let s = e.state
        s.add(Mark(kind: .arrow(CGPoint(x: 60, y: 300), CGPoint(x: 150, y: 60)), colour: MarkColour.red.ns, width: 4))
        s.add(Mark(kind: .rect(CGRect(x: 140, y: 80, width: 300, height: 120), filled: true, rounded: true), colour: MarkColour.orange.ns, width: 4))
        s.add(Mark(kind: .line(CGPoint(x: 140, y: 210), CGPoint(x: 440, y: 210), dashed: true, cap: .dot), colour: MarkColour.black.ns, width: 4))
        s.add(Mark(kind: .pen([CGPoint(x: 450, y: 60), CGPoint(x: 470, y: 90), CGPoint(x: 500, y: 70), CGPoint(x: 520, y: 110), CGPoint(x: 540, y: 80)]), colour: MarkColour.green.ns, width: 4))
        s.add(Mark(kind: .text(origin: CGPoint(x: 330, y: 240), "Check this total", size: 18, bold: true, box: true), colour: MarkColour.yellow.ns))
        for p in [CGPoint(x: 170, y: 140), CGPoint(x: 260, y: 140), CGPoint(x: 350, y: 140)] {
            s.checkpoint()
            s.marks.append(Mark(kind: .counter(centre: p, label: s.counter.take(), radius: 13), colour: MarkColour.red.ns))
        }
        log.append("counter after 3 circles: next = \(s.counter.next)")
        s.undo()
        log.append("counter after undo: next = \(s.counter.next), marks = \(s.marks.count)")
        s.redo()
        log.append("counter after redo: next = \(s.counter.next), marks = \(s.marks.count)")
        s.checkpoint(); s.crop = CGRect(x: 0, y: 0, width: 560, height: 300)
        s.select(.select)
        s.selection = s.marks.first { if case .rect = $0.kind { return true }; return false }?.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            self.png(e.canvas, "editor.png")
            if let v = e.toolbar.contentView { self.png(v, "toolbar.png") }
            NSPasteboard.general.clearContents()
            e.state.onDone()   // as pressing Return
            let img = NSImage(pasteboard: NSPasteboard.general)
            self.log.append("clipboard image: \(img.map { "\(Int($0.size.width))x\(Int($0.size.height)) pt" } ?? "none") (cropped 560x300 pt = 1120x600 px expected)")
            self.log.append("stays open after copy: \(e.window.isVisible), finished: \(e.state.finished)")
            self.log.append("saved: \(e.result?.savedTo?.path ?? "no")")
            if let url = e.result?.savedTo { try? FileManager.default.copyItem(at: url, to: self.folder.appendingPathComponent("demo.png")) }
            self.log.append("recent pictures: \(Recents.list().count)")
            self.log.append("Hand Over installed: \(NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.schabbauer.AMSHandOverMac") != nil)")
            self.stepOCR(e)
        }
    }

    private func stepOCR(_ e: EditorController) {
        e.cancel()
        let base = Self.sampleImage()
        TextReader.read(base, language: .automatic) { auto in
            self.log.append("OCR automatic: \(auto.replacingOccurrences(of: "\n", with: " | "))")
            TextReader.read(base, language: .swedish) { sv in
                self.log.append("OCR Swedish: \(sv.replacingOccurrences(of: "\n", with: " | "))")
                let tc = TextCaptureController()
                tc.present(auto, near: NSRect(x: 200, y: 400, width: 300, height: 100))
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    if let p = NSApp.windows.first(where: { $0 is TextPanel }), let v = p.contentView { self.png(v, "text-panel.png") }
                    self.log.append("text panel shown: \(NSApp.windows.contains { $0 is TextPanel && $0.isVisible })")
                    self.finish()
                }
            }
        }
    }

    // MARK: --guide

    private let badgeColour = Palette.badgeNS

    private func badge(_ n: Int, at p: CGPoint, in size: CGSize) {
        let r: CGFloat = 11
        let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
        NSColor.white.setFill(); NSBezierPath(ovalIn: rect.insetBy(dx: -2, dy: -2)).fill()
        badgeColour.setFill(); NSBezierPath(ovalIn: rect).fill()
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .bold), .foregroundColor: NSColor.white]
        let s = "\(n)" as NSString
        let sz = s.size(withAttributes: attrs)
        s.draw(at: CGPoint(x: p.x - sz.width / 2, y: p.y - sz.height / 2), withAttributes: attrs)
    }

    /// Draws a composite picture in a flipped bitmap and writes it as PNG.
    private func compose(_ size: CGSize, name: String, _ draw: () -> Void) {
        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale), bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = size
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!
        let flipped = NSGraphicsContext(cgContext: ctx.cgContext, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = flipped
        ctx.cgContext.translateBy(x: 0, y: size.height); ctx.cgContext.scaleBy(x: 1, y: -1)
        draw()
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name))
    }

    private func image(of view: NSView) -> NSImage? {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        let img = NSImage(size: view.bounds.size)
        img.addRepresentation(rep)
        return img
    }

    func makeGuidePictures() {
        AppSettings.register()
        UserDefaults.standard.set(true, forKey: AppSettings.aidSizeKey)
        UserDefaults.standard.set(false, forKey: AppSettings.aidMagnifierKey)
        UserDefaults.standard.set(false, forKey: AppSettings.aidCrosshairKey)
        // The editor with made-up marks, built once and drawn day and night.
        let base = Self.sampleImage()
        let rect = NSRect(x: 80, y: 260, width: 560, height: 330)
        app.edit(base, rect)
        guard let e = app.editor else { return finish() }
        let s = e.state
        s.add(Mark(kind: .arrow(CGPoint(x: 70, y: 290), CGPoint(x: 150, y: 70)), colour: MarkColour.red.ns, width: 4))
        s.add(Mark(kind: .rect(CGRect(x: 140, y: 82, width: 300, height: 112), filled: false, rounded: true), colour: MarkColour.orange.ns, width: 4))
        s.add(Mark(kind: .text(origin: CGPoint(x: 330, y: 236), "Check this total", size: 18, bold: true, box: true), colour: MarkColour.blue.ns))
        for p in [CGPoint(x: 124, y: 229), CGPoint(x: 124, y: 259), CGPoint(x: 124, y: 289)] {
            s.checkpoint(); s.marks.append(Mark(kind: .counter(centre: p, label: s.counter.take(), radius: 12), colour: MarkColour.red.ns))
        }
        s.select(.rectangle)
        let initial = s.marks
        let schemes: [(String, NSAppearance.Name)] = [("day", .aqua), ("night", .darkAqua)]
        var step = 0
        func next() {
            guard step < schemes.count else { return self.finish() }
            let (label, name) = schemes[step]; step += 1
            NSApp.appearance = NSAppearance(named: name)
            e.window.appearance = NSAppearance(named: name); e.toolbar.appearance = NSAppearance(named: name)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                s.marks = initial; s.crop = nil; s.selection = nil; s.select(.rectangle); e.canvas.clearTick()
                self.drawGuide(label, e, base)
                next()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { next() }
    }

    private func drawGuide(_ label: String, _ e: EditorController, _ base: CGImage) {
        let size = CGSize(width: 560, height: 330)
        let page = label == "day" ? NSColor(white: 0.93, alpha: 1) : NSColor(white: 0.16, alpha: 1)

        // 1. Capture: dimmed screen, a clear area, its size.
        let ov = OverlayView(frame: NSRect(origin: .zero, size: size))
        ov.scale = 2; ov.start = NSPoint(x: 120, y: 80); ov.current = NSPoint(x: 440, y: 250); ov.mouse = ov.current
        let ovImg = image(of: ov)
        compose(size, name: "guide-capture-\(label).png") {
            NSImage(cgImage: base, size: size).draw(in: CGRect(origin: .zero, size: size), from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
            ovImg?.draw(in: CGRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            self.badge(1, at: CGPoint(x: 40, y: 50), in: size); self.badge(2, at: CGPoint(x: 280, y: 165), in: size); self.badge(3, at: CGPoint(x: 226, y: 268), in: size)
        }

        // 2. Window: the window under the pointer is green.
        let ow = OverlayView(frame: NSRect(origin: .zero, size: size))
        ow.mode = .window; ow.scale = 2
        let hover = PickableWindow(id: 0, rect: NSRect(x: 130, y: 40, width: 380, height: 250))
        ow.hover = hover; ow.windows = [hover]
        let owImg = image(of: ow)
        compose(size, name: "guide-window-\(label).png") {
            NSImage(cgImage: base, size: size).draw(in: CGRect(origin: .zero, size: size), from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
            owImg?.draw(in: CGRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            self.badge(1, at: CGPoint(x: 134, y: 44), in: size); self.badge(2, at: CGPoint(x: 40, y: 150), in: size); self.badge(3, at: CGPoint(x: 520, y: 300), in: size)
        }

        // 3. Mark it: the picture and the toolbar below it.
        let canvasImg = image(of: e.canvas)
        let toolbarImg = e.toolbar.contentView.flatMap { image(of: $0) }
        let tb = toolbarImg?.size ?? CGSize(width: 640, height: 110)
        let both = CGSize(width: max(560, tb.width) + 48, height: 330 + tb.height + 36)
        compose(both, name: "guide-mark-\(label).png") {
            page.setFill(); NSRect(origin: .zero, size: both).fill()
            canvasImg?.draw(in: CGRect(x: 36, y: 12, width: 560, height: 330), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            toolbarImg?.draw(in: CGRect(x: 36, y: 354, width: tb.width, height: tb.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            self.badge(1, at: CGPoint(x: 16, y: 354 + tb.height * 0.14), in: both)
            self.badge(2, at: CGPoint(x: 16, y: 354 + tb.height * 0.50), in: both)
            self.badge(3, at: CGPoint(x: 16, y: 354 + tb.height * 0.86), in: both)
        }

        // 4. Select, move, crop: a selected, turned rectangle, and a crop frame.
        let s = e.state
        if let id = s.marks.first(where: { if case .rect = $0.kind { return true }; return false })?.id,
           let i = s.marks.firstIndex(where: { $0.id == id }) { s.marks[i].angle = -0.12 }
        s.crop = CGRect(x: 0, y: 0, width: 560, height: 300)
        s.select(.select)
        s.selection = s.marks.first(where: { if case .rect = $0.kind { return true }; return false })?.id
        e.canvas.display()
        let selImg = image(of: e.canvas)
        compose(size, name: "guide-select-\(label).png") {
            selImg?.draw(in: CGRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            self.badge(1, at: CGPoint(x: 296, y: 74), in: size); self.badge(2, at: CGPoint(x: 140, y: 56), in: size); self.badge(3, at: CGPoint(x: 280, y: 312), in: size)
        }

        // 5. Read text.
        let panel = TextCaptureController()
        panel.present("Order 4711 shipped to Norrköping\nInvoice 2026-118 paid in full", near: NSRect(x: 400, y: 200, width: 100, height: 40))
        if let p = NSApp.windows.first(where: { $0 is TextPanel }) {
            p.appearance = NSAppearance(named: label == "day" ? .aqua : .darkAqua)
            p.contentView?.displayIfNeeded()
            let timg = p.contentView.flatMap { image(of: $0) }
            let ts = timg?.size ?? CGSize(width: 380, height: 200)
            let cs = CGSize(width: ts.width + 24, height: ts.height + 24)
            compose(cs, name: "guide-text-\(label).png") {
                page.setFill(); NSRect(origin: .zero, size: cs).fill()
                timg?.draw(in: CGRect(x: 12, y: 12, width: ts.width, height: ts.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                self.badge(1, at: CGPoint(x: 14, y: 26), in: cs); self.badge(2, at: CGPoint(x: 14, y: 90), in: cs); self.badge(3, at: CGPoint(x: 14, y: cs.height - 26), in: cs)
            }
            p.orderOut(nil)
        }

        // 6. After: Copy, Send, Save, Drag, Close, and the "Copied" tick.
        s.crop = nil; s.selection = nil; s.select(.select)
        e.canvas.showTick("Copied")
        e.canvas.display()
        let tickImg = image(of: e.canvas)
        compose(both, name: "guide-after-\(label).png") {
            page.setFill(); NSRect(origin: .zero, size: both).fill()
            tickImg?.draw(in: CGRect(x: 36, y: 12, width: 560, height: 330), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            toolbarImg?.draw(in: CGRect(x: 36, y: 354, width: tb.width, height: tb.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            self.badge(1, at: CGPoint(x: 16, y: 354 + tb.height * 0.86), in: both)
            self.badge(2, at: CGPoint(x: 420, y: 354 + tb.height * 0.62), in: both)
            self.badge(3, at: CGPoint(x: both.width - 14, y: 354 + tb.height * 0.86), in: both)
        }

        // 7. Keys page of Settings.
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        w.contentView = NSHostingView(rootView: SettingsView(close: {}, page: 1))
        w.appearance = NSAppearance(named: label == "day" ? .aqua : .darkAqua)
        w.orderFrontRegardless()
        w.contentView?.layoutSubtreeIfNeeded()
        if let v = w.contentView, let img = image(of: v) {
            // Only the top half: the five keys.
            let crop = CGSize(width: 600, height: 360)
            compose(crop, name: "guide-keys-\(label).png") {
                img.draw(in: CGRect(origin: .zero, size: CGSize(width: 600, height: 600)), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                self.badge(1, at: CGPoint(x: 24, y: 109), in: crop); self.badge(2, at: CGPoint(x: 416, y: 109), in: crop); self.badge(3, at: CGPoint(x: 416, y: 265), in: crop)
            }
        }
        w.orderOut(nil)
        if label == "day" {
            let g = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
            g.contentView = NSHostingView(rootView: SettingsView(close: {}, page: 2))
            g.appearance = NSAppearance(named: .aqua)
            g.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if let v = g.contentView { self.png(v, "check-guide.png") }; g.orderOut(nil) }
        }
        log.append("guide pictures \(label): written")
    }
}
