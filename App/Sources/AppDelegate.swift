import SwiftUI
import AppKit
import QuickMarkCore

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private var statusItem: NSStatusItem?
    private var hotKey: HotKey?
    private let capture = CaptureController()
    private var editor: EditorController?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppSettings.register()
        installMainMenu()
        installStatusItem()
        hotKey = HotKey { [weak self] in self?.startCapture() }
        capture.onCaptured = { [weak self] image, rect in self?.edit(image, rect) }
        if let i = CommandLine.arguments.firstIndex(of: "--demo"), i + 1 < CommandLine.arguments.count {
            let out = URL(fileURLWithPath: CommandLine.arguments[i + 1])
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.runDemo(into: out) }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return true
    }

    // MARK: Menu bar

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "viewfinder", accessibilityDescription: "AMS Quick Mark")
        let menu = NSMenu()
        let cap = NSMenuItem(title: "Capture", action: #selector(captureFromMenu), keyEquivalent: "q")
        cap.keyEquivalentModifierMask = [.control, .option]
        cap.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: nil)
        menu.addItem(cap)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        menu.addItem(settings)
        menu.addItem(NSMenuItem(title: "Quit AMS Quick Mark", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.items.forEach { if $0.action != #selector(NSApplication.terminate(_:)) { $0.target = self } }
        item.menu = menu
        statusItem = item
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
        edit.addItem(.separator())
        edit.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = edit
        NSApp.mainMenu = main
    }

    @objc private func captureFromMenu() {
        // Let the menu close first so it is not in the picture.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.startCapture() }
    }
    @objc private func openSettingsFromMenu() { openSettings() }

    // MARK: Capture and edit

    func startCapture() {
        guard editor == nil else { editor?.window.makeKeyAndOrderFront(nil); return }
        capture.begin()
    }

    private func edit(_ image: CGImage, _ rect: NSRect) {
        let e = EditorController(image: image, screenRect: rect)
        e.onClose = { [weak self] in self?.editor = nil }
        editor = e
        e.show()
    }

    func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 560),
                             styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "AMS Quick Mark"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView(close: { [weak self] in self?.settingsWindow?.close() }))
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: Demo hook (no key presses needed): `AMS Quick Mark --demo <folder>`

    /// Runs the whole path once: capture of a fixed area, the editor, an arrow, a box and a text, Done.
    /// Writes demo.log, demo.png (the flattened picture) and editor.png (the editor as drawn) into the folder, then quits.
    private func runDemo(into folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var log = ["permission: \(ScreenAccess.allowed)"]
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let rect = NSRect(x: screen.frame.minX + 200, y: screen.frame.maxY - 640, width: 520, height: 320)
        CaptureController.grab(rect) { image in
            guard let image else { log.append("capture: failed"); self.finishDemo(log, folder); return }
            self.demoEdit(image, rect, folder, log)
        }
    }

    private func demoEdit(_ image: CGImage, _ rect: NSRect, _ folder: URL, _ start: [String]) {
        var log = start
        log.append("captured: \(image.width)x\(image.height) px for \(Int(rect.width))x\(Int(rect.height)) pt")
        let e = EditorController(image: image, screenRect: rect)
        e.saveFolderOverride = folder.appendingPathComponent("saved")
        e.onClose = { [weak self] in self?.editor = nil }
        editor = e
        e.show()
        e.canvas.addMark(Mark(kind: .arrow(CGPoint(x: 60, y: 250), CGPoint(x: 220, y: 130)), colour: MarkColour.red.ns))
        e.canvas.addMark(Mark(kind: .box(CGRect(x: 240, y: 60, width: 200, height: 110)), colour: MarkColour.yellow.ns))
        e.canvas.addMark(Mark(kind: .text(CGPoint(x: 250, y: 190), "Look here\nsecond line"), colour: MarkColour.blue.ns))
        e.state.select(.box)   // as pressing B
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            if let rep = e.canvas.bitmapImageRepForCachingDisplay(in: e.canvas.bounds) {
                e.canvas.cacheDisplay(in: e.canvas.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("editor.png"))
            }
            if let v = e.toolbar.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                v.cacheDisplay(in: v.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent("toolbar.png"))
            }
            NSPasteboard.general.clearContents()
            e.state.onDone()   // as pressing Return
            let img = NSImage(pasteboard: NSPasteboard.general)
            log.append("clipboard image: \(img.map { "\(Int($0.size.width))x\(Int($0.size.height)) pt" } ?? "none")")
            log.append("saved: \(e.result?.savedTo?.path ?? "no")")
            if let url = e.result?.savedTo { try? FileManager.default.copyItem(at: url, to: folder.appendingPathComponent("demo.png")) }
            self.finishDemo(log, folder)
        }
    }

    private func finishDemo(_ log: [String], _ folder: URL) {
        try? log.joined(separator: "\n").write(to: folder.appendingPathComponent("demo.log"), atomically: true, encoding: .utf8)
        NSApp.terminate(nil)
    }
}
