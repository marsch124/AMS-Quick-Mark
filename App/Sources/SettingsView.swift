import SwiftUI
import AppKit
import QuickMarkCore

struct SettingsView: View {
    var close: () -> Void
    @State var page = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $page) {
                Label("Start", systemImage: "play.circle").tag(4)
                Label("General", systemImage: "gearshape").tag(0)
                Label("Keys", systemImage: "keyboard").tag(1)
                Label("How it works", systemImage: "questionmark.circle").tag(2)
                Label("What's new", systemImage: "sparkles").tag(3)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(10)
            Divider()
            Group {
                switch page {
                case 4: StartPage()
                case 0: GeneralPage()
                case 1: KeysPage()
                case 2: GuideView()
                default: WhatsNewView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Text("AMS Quick Mark \(Guide.version) (\(Guide.build))").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Done", action: close)
                    .buttonStyle(MainButtonStyle())
                    .keyboardShortcut(.cancelAction)   // Escape
                    .keyboardShortcut(.defaultAction)
            }
            .padding(10)
        }
        .frame(width: 600, height: 600)
    }
}

private struct StartPage: View {
    @AppStorage(AppSettings.showAtStartKey) private var showAtStart = true
    private var areaKey: String { KeyWords.name(AppSettings.combo(.area)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Mark lives in the menu bar at the top right of your screen, as a small viewfinder symbol. It has no window of its own.")
                .font(.body)
            VStack(alignment: .leading, spacing: 8) {
                step("1", "Press \(areaKey) (or click the viewfinder symbol, then \u{201C}Capture area\u{201D}).")
                step("2", "Drag a frame round what you want in the picture.")
                step("3", "Mark it: A arrow, R rectangle, T text, N numbers, P pen, L line, C crop.")
                step("4", "Press Copy, then paste it anywhere with \u{2318}V. Esc closes the window.")
            }
            if AppSettings.iconVisible {
                Text("Can you not see the symbol? A crowded menu bar or a menu bar hider can cover it. The hotkey \(areaKey) works anyway.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Label("The Mac has pushed the symbol out of the menu bar (too many icons, or a menu bar hider). Close another menu bar app, or use \(areaKey).", systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(Palette.amber)
                    .accessibilityIdentifier("start-icon-hidden")
            }
            Text("First time: the Mac asks once to let Quick Mark see the screen (General page, Screen Recording permission).")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
            Toggle("Show this window when Quick Mark starts", isOn: $showAtStart).accessibilityIdentifier("set-show-at-start")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(n).font(.headline).foregroundStyle(.white).frame(width: 22, height: 22)
                .background(Circle().fill(Palette.app))
            Text(text)
        }
    }
}

private struct GeneralPage: View {
    @AppStorage(AppSettings.saveKey) private var save = false
    @AppStorage(AppSettings.soundKey) private var sound = true
    @AppStorage(AppSettings.borderKey) private var border = false
    @AppStorage(AppSettings.aidSizeKey) private var aidSize = true
    @AppStorage(AppSettings.aidCrosshairKey) private var aidCross = false
    @AppStorage(AppSettings.aidMagnifierKey) private var aidMagnifier = false
    @AppStorage(AppSettings.languageKey) private var language = TextLanguage.automatic.rawValue
    @State private var allowed = ScreenAccess.allowed

    var body: some View {
        Form {
            Section {
                Toggle("Soft sound and a tick when copied", isOn: $sound).accessibilityIdentifier("set-sound")
                Toggle("Also save a PNG in Pictures, Quick Mark", isOn: $save).accessibilityIdentifier("set-save")
                Toggle("Thin edge and soft shadow round the finished picture", isOn: $border).accessibilityIdentifier("set-border")
                Text("The picture always goes on the clipboard when you press Copy. The window stays open until Esc.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("When you copy").foregroundStyle(Palette.app) }
            Section {
                Toggle("Show the size in pixels", isOn: $aidSize).accessibilityIdentifier("set-aid-size")
                Toggle("Crosshair lines", isOn: $aidCross).accessibilityIdentifier("set-aid-cross")
                Toggle("Magnifier next to the pointer", isOn: $aidMagnifier).accessibilityIdentifier("set-aid-magnifier")
            } header: { Text("While you drag an area").foregroundStyle(Palette.arrow) }
            Section {
                Picker("Language of the text", selection: $language) {
                    ForEach(TextLanguage.allCases, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
                }
                .accessibilityIdentifier("set-language")
                Text("Text capture reads the words on this Mac, copies them, and can translate them to English or Swedish.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Text capture").foregroundStyle(Palette.text) }
            Section {
                HStack {
                    if allowed {
                        Label("The Mac allows Quick Mark to see the screen", systemImage: "checkmark.circle").foregroundStyle(Palette.ok)
                    } else {
                        Label("The Mac does not allow it yet", systemImage: "exclamationmark.triangle").foregroundStyle(Palette.amber)
                        Spacer()
                        Button("Open System Settings") { _ = CGRequestScreenCaptureAccess(); ScreenAccess.openSettings() }
                    }
                }
                .onAppear { allowed = ScreenAccess.allowed }
            } header: { Text("Screen Recording permission").foregroundStyle(Palette.box) }
        }
        .formStyle(.grouped)
    }
}

/// A box that records the next key combination you press.
private struct KeyRecorder: View {
    let action: CaptureAction
    @State private var combo: KeyCombo
    @State private var recording = false
    @State private var message = ""
    @State private var monitor: Any?

    init(action: CaptureAction) { self.action = action; _combo = State(initialValue: AppSettings.combo(action)) }

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack {
                Button { recording ? stop() : start() } label: {
                    Text(recording ? "Press the new keys…" : KeyWords.name(combo))
                        .font(.body.monospaced())
                        .frame(minWidth: 130)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Palette.app.opacity(recording ? 0.35 : 0.15)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("key-\(action.rawValue)")
            }
            if !message.isEmpty { Text(message).font(.caption).foregroundStyle(Palette.amber) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .keysChanged)) { _ in combo = AppSettings.combo(action) }
        .onDisappear { stop() }
    }

    private func start() {
        message = ""
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53 { stop(); return nil }   // Esc leaves it as it was
            let c = KeyWords.combo(from: e)
            guard c.isUsable else { message = "Use ⌃, ⌥ or ⌘ together with the key."; return nil }
            if let other = KeyRule.conflict(c, for: action, in: AppSettings.allCombos) {
                message = "\(KeyWords.name(c)) already starts “\(other.title)”."; return nil
            }
            AppSettings.setCombo(c, for: action)
            combo = c
            message = ""
            stop()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
    }
}

private struct KeysPage: View {
    var body: some View {
        Form {
            Section {
                ForEach(CaptureAction.allCases, id: \.rawValue) { a in
                    LabeledContent(a.title) { KeyRecorder(action: a) }
                }
                Button("Back to the standard keys") { AppSettings.resetKeys() }.accessibilityIdentifier("keys-reset")
                Text("Click a box, then press the new keys. They work in every app. Esc leaves a box as it was.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Keys that work in every app").foregroundStyle(Palette.app) }
        }
        .formStyle(.grouped)
    }
}
