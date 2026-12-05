import SwiftUI
import AppKit

// "How it works", "Signs in this app" and "What's new" of AMS Quick Mark. Everything to edit is in `GuideData`:
// `parts` (one picture and three one-sentence lines per part), `signs` and `releases` (newest first).
// Pictures go in App/Resources/Guide/ as "<name>-day.png" and "<name>-night.png"; until they exist a placeholder shows.

enum Guide {
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1" }
}

struct GuidePart: Identifiable {
    var id: String { title }
    let title: String
    let symbol: String
    let colour: Color
    let picture: String
    let lines: [String]
}

struct GuideSign: Identifiable {
    enum Sample { case symbol(String, Color), dot(Color), ring(Color) }
    let id = UUID()
    let sample: Sample
    let meaning: String
}

struct Release: Identifiable {
    var id: String { version }
    let version: String
    let date: String
    let sections: [(heading: String, items: [String])]
}

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Mark an area", symbol: "viewfinder", colour: Palette.general, picture: "guide-capture", lines: [
            "Press ⌃ ⌥ Q anywhere, or choose Capture in the menu bar.",
            "The screen dims; drag a rectangle over what you want.",
            "Esc cancels; the Mac must allow Screen Recording once.",
        ]),
        GuidePart(title: "Draw on it", symbol: "arrow.up.right", colour: Palette.arrow, picture: "guide-draw", lines: [
            "The area opens in place with a small toolbar: Arrow (A), Box (B), Text (T).",
            "Drag to draw an arrow or a box; click to type text, Enter is a new line.",
            "Pick one of four colours; red is first. Undo takes the last mark away.",
        ]),
        GuidePart(title: "Done", symbol: "checkmark.circle", colour: Palette.done, picture: "guide-done", lines: [
            "Done (Return or ⌘C) copies the picture, marks included, to the clipboard.",
            "It also saves a PNG in Pictures, Quick Mark, unless you switch that off in General.",
            "Cancel (Esc) throws the picture away.",
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .symbol("arrow.up.right", Palette.arrow), meaning: "Red: the Arrow tool."),
        GuideSign(sample: .symbol("rectangle", Palette.box), meaning: "Orange: the Box tool."),
        GuideSign(sample: .symbol("textformat", Palette.text), meaning: "Blue: the Text tool."),
        GuideSign(sample: .ring(.primary), meaning: "A ring round a colour: the colour used for the next mark."),
        GuideSign(sample: .symbol("checkmark", Palette.done), meaning: "Green Done: copy the picture and finish."),
        GuideSign(sample: .symbol("arrow.uturn.backward", Palette.undo), meaning: "Purple Undo: take the last mark away; grey when there is none."),
        GuideSign(sample: .dot(Palette.general), meaning: "A thin blue edge round the picture: where the area ends (it is not in the picture)."),
        GuideSign(sample: .symbol("checkmark.circle", Palette.done), meaning: "Green tick in General: the Mac allows the app to see the screen."),
        GuideSign(sample: .symbol("exclamationmark.triangle", Palette.amber), meaning: "Orange triangle: the Mac does not allow it yet."),
    ]

    /// Newest first. A new version goes at the top.
    static let releases: [Release] = [
        Release(version: "0.1", date: "5 December 2026", sections: [
            ("New", [
                "First version: mark an area of the screen, draw an arrow, a box or a text on it, and copy the picture.",
                "Key ⌃ ⌥ Q (or Capture in the menu bar) dims the screen; you drag a rectangle.",
                "The area opens in a small window at the same place, with a toolbar: Arrow, Box, Text, four colours, Undo, Cancel, Done.",
                "Keys: A, B, T pick the tool; Return or ⌘C is Done; Esc is Cancel; ⌘Z is Undo.",
                "Text is typed in place: Enter is a new line, ⌘Return or a click outside finishes it.",
                "Done copies the picture to the clipboard and saves a PNG in Pictures, Quick Mark (switch off in Settings, General).",
                "Settings: General, How it works (with Signs in this app), What's new.",
            ]),
        ]),
    ]
}

// MARK: - Views

private struct PicturePlaceholder: View {
    let name: String
    let symbol: String
    let colour: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let file = "\(name)-\(scheme == .dark ? "night" : "day")"
        if let url = Bundle.main.url(forResource: file, withExtension: "png", subdirectory: "Guide"), let img = NSImage(contentsOf: url) {
            Image(nsImage: img).resizable().scaledToFit().frame(maxHeight: 120).clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            RoundedRectangle(cornerRadius: 6).fill(colour.opacity(0.12))
                .frame(height: 70)
                .overlay(Image(systemName: symbol).font(.title2).foregroundStyle(colour))
        }
    }
}

struct GuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(GuideData.parts) { part in
                    VStack(alignment: .leading, spacing: 4) {
                        Label(part.title, systemImage: part.symbol).font(.headline).foregroundStyle(part.colour)
                        PicturePlaceholder(name: part.picture, symbol: part.symbol, colour: part.colour)
                        ForEach(Array(part.lines.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.body)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Label("Signs in this app", systemImage: "signpost.right").font(.headline).foregroundStyle(Palette.guide)
                    ForEach(GuideData.signs) { sign in
                        HStack(spacing: 8) {
                            sample(sign.sample).frame(width: 24)
                            Text(sign.meaning).font(.body)
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func sample(_ s: GuideSign.Sample) -> some View {
        switch s {
        case .symbol(let name, let c): Image(systemName: name).foregroundStyle(c)
        case .dot(let c): Circle().fill(c).frame(width: 8, height: 8)
        case .ring(let c): Circle().stroke(c, lineWidth: 2).frame(width: 14, height: 14)
        }
    }
}

struct WhatsNewView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(GuideData.releases) { r in
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Version \(r.version)  ·  \(r.date)").font(.headline).foregroundStyle(Palette.news)
                        ForEach(Array(r.sections.enumerated()), id: \.offset) { _, sec in
                            Text(sec.heading).font(.subheadline.bold())
                            ForEach(sec.items, id: \.self) { Text("•  \($0)").font(.body) }
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
