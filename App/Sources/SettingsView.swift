import SwiftUI
import AppKit

struct SettingsView: View {
    var close: () -> Void
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $page) {
                Label("General", systemImage: "gearshape").tag(0)
                Label("How it works", systemImage: "questionmark.circle").tag(1)
                Label("What's new", systemImage: "sparkles").tag(2)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(10)
            Divider()
            Group {
                switch page {
                case 0: GeneralPage()
                case 1: GuideView()
                default: WhatsNewView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Text("AMS Quick Mark \(Guide.version) (\(Guide.build))").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Done", action: close)
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.general)
                    .keyboardShortcut(.cancelAction)   // Escape
                    .keyboardShortcut(.defaultAction)
            }
            .padding(10)
        }
        .frame(width: 560, height: 560)
    }
}

private struct GeneralPage: View {
    @AppStorage(AppSettings.saveKey) private var save = true
    @State private var allowed = ScreenAccess.allowed

    var body: some View {
        Form {
            Section {
                LabeledContent("Capture key") {
                    Text(HotKey.words).font(.body.monospaced()).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(Palette.general.opacity(0.15)))
                }
                Text("The key works in every app. It cannot be changed in this version.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Capture").foregroundStyle(Palette.general) }
            Section {
                Toggle("Also save a PNG in Pictures, Quick Mark", isOn: $save)
                Text("The picture always goes on the clipboard when you press Done.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("When you press Done").foregroundStyle(Palette.arrow) }
            Section {
                HStack {
                    if allowed {
                        Label("The Mac allows Quick Mark to see the screen", systemImage: "checkmark.circle").foregroundStyle(Palette.done)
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
