import Foundation

/// The few settings of the app. Kept in the app's own preferences.
enum AppSettings {
    static let saveKey = "saveToFolder"

    static func register() {
        UserDefaults.standard.register(defaults: [saveKey: true])
    }

    /// Done also saves a PNG in the Quick Mark folder (on from the start).
    static var saveToFolder: Bool { UserDefaults.standard.bool(forKey: saveKey) }

    /// ~/Pictures/Quick Mark/
    static var folder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/Quick Mark", isDirectory: true)
    }
}
