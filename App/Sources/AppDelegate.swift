import SwiftUI
import AppKit
import QuickMarkCore

/// A see-through view over the menu bar icon that takes pictures dropped on it.
final class DropButtonView: NSView {
    var onDrop: (URL) -> Void = { _ in }
    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }   // clicks still reach the button below
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let url = (sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingContentsConformToTypes: ["public.image"]]) as? [URL])?.first else { return false }
        onDrop(url)
        return true
    }
}

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private var statusItem: NSStatusItem?
    private var hotKeys: HotKeyCenter?
    let capture = CaptureController()
    private let textCapture = TextCaptureController()
    var editor: EditorController?
    private var settingsWindow: NSWindow?
    private var demo: DemoRunner?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppSettings.register()
        installMainMenu()
        installStatusItem()
        hotKeys = HotKeyCenter { [weak self] in self?.run($0) }
        capture.onCaptured = { [weak self] image, rect in self?.edit(image, rect) }
        capture.onTextCaptured = { [weak self] image, rect in self?.textCapture.show(image: image, near: rect, language: AppSettings.language) }
        // A covered symbol is not a failure, but he must be told: check where macOS put it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self, let w = self.statusItem?.button?.window else { return }
            let onScreen = NSScreen.screens.contains { $0.frame.intersects(w.frame) } && w.occlusionState.contains(.visible)
            AppSettings.iconVisible = onScreen
            if !onScreen, !AppSettings.showAtStart { self.openSettings(page: 4) }
        }
        let args = CommandLine.arguments
        if AppSettings.showAtStart, !args.contains("--demo"), !args.contains("--guide") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.openSettings(page: 4) }
        }
        if let i = args.firstIndex(of: "--demo"), i + 1 < args.count {
            let out = URL(fileURLWithPath: args[i + 1])
            demo = DemoRunner(app: self, folder: out)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.demo?.run() }
        } else if let i = args.firstIndex(of: "--guide"), i + 1 < args.count {
            let out = URL(fileURLWithPath: args[i + 1])
            demo = DemoRunner(app: self, folder: out)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.demo?.makeGuidePictures() }
        }
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === settingsWindow { NSApp.setActivationPolicy(.accessory) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    // MARK: Menu bar

    private func installStatusItem() {
        // A full menu bar pushes a new symbol behind the notch: ask for a place near the right edge (once; a drag by him wins).
        let placeKey = "NSStatusItem Preferred Position quickMark"
        if UserDefaults.standard.object(forKey: placeKey) == nil { UserDefaults.standard.set(150.0, forKey: placeKey) }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "quickMark"
        item.button?.image = NSImage(systemSymbolName: "viewfinder", accessibilityDescription: "AMS Quick Mark")
        if let button = item.button {
            let drop = DropButtonView(frame: button.bounds)
            drop.autoresizingMask = [.width, .height]
            drop.onDrop = { [weak self] url in self?.openPicture(url) }
            button.addSubview(drop)
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        rebuildMenu(menu)
    }

    func menuNeedsUpdate(_ menu: NSMenu) { rebuildMenu(menu) }

    private func addAction(_ menu: NSMenu, _ a: CaptureAction, symbol: String) {
        let item = NSMenuItem(title: a.title, action: #selector(menuAction(_:)), keyEquivalent: "")
        item.representedObject = a.rawValue
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        let c = AppSettings.combo(a)
        let name = KeyWords.keyName(c.keyCode).lowercased()
        if name.count == 1 {
            item.keyEquivalent = name
            var m: NSEvent.ModifierFlags = []
            if c.modifiers & KeyCombo.control != 0 { m.insert(.control) }
            if c.modifiers & KeyCombo.option != 0 { m.insert(.option) }
            if c.modifiers & KeyCombo.command != 0 { m.insert(.command) }
            if c.modifiers & KeyCombo.shift != 0 { m.insert(.shift) }
            item.keyEquivalentModifierMask = m
        }
        menu.addItem(item)
    }

    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        addAction(menu, .area, symbol: "camera.viewfinder")
        addAction(menu, .window, symbol: "macwindow")
        addAction(menu, .fullScreen, symbol: "rectangle.dashed")
        addAction(menu, .text, symbol: "text.viewfinder")
        addAction(menu, .repeatArea, symbol: "arrow.counterclockwise")
        menu.addItem(.separator())
        let open = NSMenuItem(title: "Open picture…", action: #selector(openPictureFromMenu), keyEquivalent: "o")
        open.target = self
        open.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        menu.addItem(open)
        let recents = Recents.list()
        let recentItem = NSMenuItem(title: "Recent pictures", action: nil, keyEquivalent: "")
        recentItem.image = NSImage(systemSymbolName: "clock", accessibilityDescription: nil)
        let sub = NSMenu()
        if recents.isEmpty {
            let none = NSMenuItem(title: "No pictures yet", action: nil, keyEquivalent: "")
            none.isEnabled = false
            sub.addItem(none)
        }
        let df = DateFormatter(); df.dateFormat = "d MMM HH:mm"
        for r in recents {
            let mi = NSMenuItem(title: df.string(from: r.date), action: #selector(openRecent(_:)), keyEquivalent: "")
            mi.representedObject = r.url
            mi.target = self
            if let img = NSImage(contentsOf: r.url) {
                let k = 28 / max(img.size.width, img.size.height)
                img.size = NSSize(width: img.size.width * k, height: img.size.height * k)
                mi.image = img
            }
            sub.addItem(mi)
        }
        recentItem.submenu = sub
        menu.addItem(recentItem)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(NSMenuItem(title: "Quit AMS Quick Mark", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    /// An accessory app shows no menu bar, but the Edit keys (⌘C, ⌘V, ⌘Z …) need these items to work.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Quit AMS Quick Mark", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(redo)
        edit.addItem(.separator())
        edit.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = edit
        NSApp.mainMenu = main
    }

    @objc private func menuAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let a = CaptureAction(rawValue: raw) else { return }
        // Let the menu close first so it is not in the picture.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.run(a) }
    }
    @objc private func openSettingsFromMenu() { openSettings() }
    @objc private func openRecent(_ sender: NSMenuItem) { if let url = sender.representedObject as? URL { openPicture(url) } }

    @objc private func openPictureFromMenu() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            NSApp.activate(ignoringOtherApps: true)
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.image]
            panel.allowsMultipleSelection = false
            panel.title = "Open a picture to mark"
            if panel.runModal() == .OK, let url = panel.url { self.openPicture(url) }
        }
    }

    // MARK: Capture and edit

    func run(_ a: CaptureAction) {
        if !readyForNewPicture() { return }
        switch a {
        case .area: capture.begin(.area)
        case .window: capture.begin(.window)
        case .fullScreen: capture.captureFullScreen()
        case .text: capture.begin(.text)
        case .repeatArea: capture.repeatLast()
        }
    }

    /// A finished (or untouched) editor makes room for the next picture; one with marks not yet copied is brought to the front instead.
    private func readyForNewPicture() -> Bool {
        guard let e = editor else { return true }
        if e.state.finished || e.state.marks.isEmpty { e.cancel(); return true }
        e.window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return false
    }

    func edit(_ image: CGImage, _ rect: NSRect) {
        let e = EditorController(image: image, screenRect: rect)
        e.onClose = { [weak self, weak e] in if self?.editor === e { self?.editor = nil } }
        editor = e
        e.show()
    }

    /// Opens a picture from the disk: shown at its natural size (Retina pictures at half the pixels), or smaller to fit the screen.
    func openPicture(_ url: URL) {
        guard readyForNewPicture() else { return }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "That file is not a picture Quick Mark can open"
            a.runModal()
            return
        }
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let k = screen.backingScaleFactor
        var w = CGFloat(image.width) / k, h = CGFloat(image.height) / k
        let vis = screen.visibleFrame
        let fit = min(1, (vis.width * 0.9) / w, (vis.height * 0.8) / h)
        w *= fit; h *= fit
        let rect = NSRect(x: vis.midX - w / 2, y: vis.midY - h / 2 + 30, width: w, height: h)
        edit(image, rect)
    }

    func openSettings(page: Int = 0) {
        if settingsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 600),
                             styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "AMS Quick Mark"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView(close: { [weak self] in self?.settingsWindow?.close() }, page: page))
            w.center()
            w.delegate = self
            settingsWindow = w
        }
        NSApp.setActivationPolicy(.regular)   // a Dock icon while the window is open, so the app is never invisible
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
