import Foundation

/// How readily a scribble over ink erases it, as Settings chose it. `standard` is how it has always been.
enum ScribbleSensitivity: String, CaseIterable, Identifiable {
    case stricter, standard, easier

    var id: String { rawValue }

    /// What Settings chose, read afresh at every stroke.
    static var current: ScribbleSensitivity {
        UserDefaults.standard.string(forKey: SettingsKey.scribbleSensitivity).flatMap(Self.init(rawValue:)) ?? .standard
    }

    var thresholds: ScribbleRecognizer.Thresholds {
        switch self {
        case .stricter: ScribbleRecognizer.Thresholds(reversals: 7, density: 4, cover: 2.0 / 3)
        case .standard: .standard
        case .easier: ScribbleRecognizer.Thresholds(reversals: 4, density: 3.5, cover: 1.0 / 3)
        }
    }

    var displayName: String {
        switch self {
        case .stricter: String(localized: "Stricter")
        case .standard: String(localized: "Standard")
        case .easier: String(localized: "Easier")
        }
    }
}
