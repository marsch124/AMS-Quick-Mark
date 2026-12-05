import SwiftUI
import AppKit
import QuickMarkCore

// The editor: the captured area in a borderless window exactly where it was, and a small toolbar next to it.

final class EditorState: ObservableObject {
    @Published var tool: Tool = .arrow
    @Published var colour: MarkColour = .red
    @Published var canUndo = false
    var onToolChange: () -> Void = {}
    var onUndo: () -> Void = {}
    var onCancel: () -> Void = {}
    var onDone: () -> Void = {}

    func select(_ t: Tool) { tool = t; onToolChange() }
}

/// A text box typed in place. Enter = new line, ⌘Return commits, Escape drops it.
final class MarkTextView: NSTextView {
    var onCommit: () -> Void = {}
    var onDrop: () -> Void = {}
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onDrop(); return }
        if (event.keyCode == 36 || event.keyCode == 76), event.modifierFlags.contains(.command) { onCommit(); return }
        super.keyDown(with: event)
    }
}

final class EditorCanvas: NSView, NSTextViewDelegate {
    let base: CGImage
    let state: EditorState
    private(set) var marks: [Mark] = []
    private var draft: Mark?
    private var start: CGPoint = .zero
    private var textView: MarkTextView?

    init(base: CGImage, size: CGSize, state: EditorState) {
        self.base = base
        self.state = state
        super.init(frame: NSRect(origin: .zero, size: size))
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    var isEditingText: Bool { textView != nil }

    override func resetCursorRects() { addCursorRect(bounds, cursor: state.tool == .text ? .iBeam : .crosshair) }

    override func draw(_ dirtyRect: NSRect) {
        NSImage(cgImage: base, size: bounds.size).draw(in: bounds, from: .zero, operation: .copy, fraction: 1,
                                                       respectFlipped: true, hints: nil)
        MarkDrawing.draw(marks + (draft.map { [$0] } ?? []))
        if let tv = textView {
            NSColor.systemBlue.withAlphaComponent(0.8).setStroke()
            let p = NSBezierPath(rect: tv.frame.insetBy(dx: -3, dy: -2))
            p.lineWidth = 1
            p.setLineDash([3, 2], count: 2, phase: 0)
            p.stroke()
        }
        // A thin blue edge shows where the area ends (not part of the picture).
        NSColor.systemBlue.setStroke()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        edge.lineWidth = 1
        edge.stroke()
    }

    // MARK: Drawing with the mouse

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if isEditingText { commitText(); return }   // a click outside commits
        let p = convert(event.locationInWindow, from: nil)
        start = p
        switch state.tool {
        case .text: beginText(at: p)
        case .arrow: draft = Mark(kind: .arrow(p, p), colour: state.colour.ns)
        case .box: draft = Mark(kind: .box(.zero), colour: state.colour.ns)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        switch state.tool {
        case .arrow: draft = Mark(kind: .arrow(start, p), colour: state.colour.ns)
        case .box:
            let b = Geometry.box(from: MarkPoint(start.x, start.y), to: MarkPoint(p.x, p.y))
            draft = Mark(kind: .box(CGRect(x: b.x, y: b.y, width: b.width, height: b.height)), colour: state.colour.ns)
        case .text: break
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let d = draft else { return }
        draft = nil
        let p = convert(event.locationInWindow, from: nil)
        if Geometry.isRealDrag(from: MarkPoint(start.x, start.y), to: MarkPoint(p.x, p.y)) { addMark(d) }
        needsDisplay = true
    }

    func addMark(_ m: Mark) {
        marks.append(m)
        state.canUndo = true
        needsDisplay = true
    }

    func undoLast() {
        if isEditingText { dropText(); return }
        guard !marks.isEmpty else { return }
        marks.removeLast()
        state.canUndo = !marks.isEmpty
        needsDisplay = true
    }

    // MARK: Text

    private func beginText(at p: CGPoint) {
        let width = max(60, bounds.width - p.x - 4)
        let tv = MarkTextView(frame: NSRect(x: p.x, y: p.y, width: width, height: CGFloat(Flatten.textSize) * 1.3))
        tv.isRichText = false
        tv.allowsUndo = true
        tv.drawsBackground = false
        tv.font = MarkDrawing.textFont
        tv.textColor = state.colour.ns
        tv.insertionPointColor = state.colour.ns
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = false
        tv.textContainer?.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.delegate = self
        tv.onCommit = { [weak self] in self?.commitText() }
        tv.onDrop = { [weak self] in self?.dropText() }
        addSubview(tv)
        textView = tv
        window?.makeFirstResponder(tv)
        needsDisplay = true
    }

    func textDidChange(_ notification: Notification) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        lm.ensureLayout(for: tc)
        let h = max(lm.usedRect(for: tc).height, CGFloat(Flatten.textSize) * 1.3)
        tv.setFrameSize(NSSize(width: tv.frame.width, height: h))
        needsDisplay = true
    }

    func commitText() {
        guard let tv = textView else { return }
        let s = tv.string.trimmingCharacters(in: .whitespacesAndNewlines)
        let colour = tv.textColor ?? state.colour.ns
        let origin = tv.frame.origin
        tv.removeFromSuperview()
        textView = nil
        window?.makeFirstResponder(self)
        if !s.isEmpty { addMark(Mark(kind: .text(origin, s), colour: colour)) }
        needsDisplay = true
    }

    func dropText() {
        textView?.removeFromSuperview()
        textView = nil
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    // MARK: Keys

    override func keyDown(with event: NSEvent) {
        let mods = event.modifierFlags.intersection([.command, .control, .option])
        if event.keyCode == 53 { state.onCancel(); return }
        if event.keyCode == 36 || event.keyCode == 76 { state.onDone(); return }
        if mods.isEmpty, let c = event.charactersIgnoringModifiers?.lowercased() {
            switch c {
            case "a": state.select(.arrow); return
            case "b": state.select(.box); return
            case "t": state.select(.text); return
            default: break
            }
        }
        super.keyDown(with: event)
    }

    // The standard Edit menu items reach us through the responder chain.
    @objc func copy(_ sender: Any?) { state.onDone() }
    @objc func undo(_ sender: Any?) { undoLast() }
}

/// Borderless windows must say they may take the keys.
final class EditorWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class ToolbarPanel: NSPanel {
    override var canBecomeKey: Bool { false }
}

struct ToolbarView: View {
    @ObservedObject var state: EditorState

    private func toolColour(_ t: Tool) -> Color {
        switch t {
        case .arrow: return Palette.arrow
        case .box: return Palette.box
        case .text: return Palette.text
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Tool.allCases) { t in
                Button { state.select(t) } label: {
                    HStack(spacing: 3) {
                        Image(systemName: t.symbol)
                        Text(t.title)
                        Text(t.key).font(.caption2).foregroundStyle(.secondary)
                    }
                    .foregroundStyle(toolColour(t))
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 5).fill(state.tool == t ? toolColour(t).opacity(0.18) : .clear))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(state.tool == t ? toolColour(t) : .clear, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("\(t.title) (\(t.key))")
                .accessibilityIdentifier("tool-\(t.rawValue)")
            }
            Divider().frame(height: 18)
            ForEach(MarkColour.allCases) { c in
                Button { state.colour = c } label: {
                    Circle().fill(c.swiftUI).frame(width: 14, height: 14)
                        .overlay(Circle().stroke(Color.primary, lineWidth: state.colour == c ? 2 : 0).padding(-3))
                        .padding(3)
                }
                .buttonStyle(.plain)
                .help(c.name)
                .accessibilityIdentifier("colour-\(c.rawValue)")
            }
            Divider().frame(height: 18)
            Button { state.onUndo() } label: {
                Label("Undo", systemImage: "arrow.uturn.backward").foregroundStyle(state.canUndo ? Palette.undo : Color.secondary)
            }
            .buttonStyle(.plain)
            .disabled(!state.canUndo)
            .accessibilityIdentifier("undo")
            Button { state.onCancel() } label: {
                Label("Cancel", systemImage: "xmark")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityIdentifier("cancel")
            Button { state.onDone() } label: {
                Label("Done", systemImage: "checkmark")
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Palette.done))   // always full colour, also in a window that is not in front
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("done")
        }
        .font(.callout)
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 9).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.primary.opacity(0.15), lineWidth: 1))
        .fixedSize()
    }
}

/// Owns one editing session: the picture window, the toolbar, and the end (Done or Cancel).
final class EditorController {
    let image: CGImage
    let screenRect: NSRect         // where the area was, in the Mac's screen coordinates
    let state = EditorState()
    let canvas: EditorCanvas
    let window: EditorWindow
    let toolbar: ToolbarPanel
    var onClose: () -> Void = {}
    /// Demo and tests save somewhere else than the real folder.
    var saveFolderOverride: URL?
    private(set) var result: (copied: Bool, savedTo: URL?)?

    init(image: CGImage, screenRect: NSRect) {
        self.image = image
        self.screenRect = screenRect
        canvas = EditorCanvas(base: image, size: screenRect.size, state: state)
        window = EditorWindow(contentRect: screenRect, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = canvas
        window.level = .floating
        window.hasShadow = true
        window.isReleasedWhenClosed = false
        window.setFrame(screenRect, display: false)

        let host = NSHostingView(rootView: ToolbarView(state: state))
        host.setFrameSize(host.fittingSize)
        toolbar = ToolbarPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                               styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        toolbar.contentView = host
        toolbar.isOpaque = false
        toolbar.backgroundColor = .clear
        toolbar.hasShadow = true
        toolbar.level = .floating
        toolbar.isReleasedWhenClosed = false
        toolbar.hidesOnDeactivate = false

        state.onToolChange = { [weak self] in
            guard let self else { return }
            self.canvas.commitText()
            self.window.invalidateCursorRects(for: self.canvas)
        }
        state.onUndo = { [weak self] in self?.canvas.undoLast() }
        state.onCancel = { [weak self] in self?.cancel() }
        state.onDone = { [weak self] in self?.done() }
    }

    func show() {
        placeToolbar()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(canvas)
        toolbar.orderFront(nil)
    }

    /// Below the area, centred; above it when there is no room below; always inside the screen.
    private func placeToolbar() {
        let screen = NSScreen.screens.first { $0.frame.intersects(screenRect) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vis = screen.visibleFrame
        let size = toolbar.frame.size
        var x = screenRect.midX - size.width / 2
        x = min(max(x, vis.minX + 4), vis.maxX - size.width - 4)
        var y = screenRect.minY - size.height - 8
        if y < vis.minY + 4 { y = screenRect.maxY + 8 }
        if y + size.height > vis.maxY - 4 { y = screenRect.minY + 8 }   // no room either side: inside the area
        toolbar.setFrameOrigin(NSPoint(x: x, y: y))
    }

    func cancel() {
        close()
    }

    /// Done: the flattened picture goes on the clipboard and (setting) into ~/Pictures/Quick Mark/.
    @discardableResult
    func done() -> Bool {
        canvas.commitText()
        guard let flat = MarkDrawing.flatten(base: image, pointSize: screenRect.size, marks: canvas.marks),
              let png = MarkDrawing.pngData(flat) else { close(); return false }
        let pb = NSPasteboard.general
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        let ok = pb.writeObjects([item])
        var saved: URL?
        let folder = saveFolderOverride ?? (AppSettings.saveToFolder ? AppSettings.folder : nil)
        if let folder {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let url = folder.appendingPathComponent(Flatten.fileName(for: Date()))
                try png.write(to: url)
                saved = url
            } catch { NSLog("Quick Mark: could not save the picture: \(error)") }
        }
        result = (ok, saved)
        close()
        return ok
    }

    private func close() {
        toolbar.orderOut(nil)
        window.orderOut(nil)
        onClose()
    }
}
