import Foundation

/// How sharp or round a pen's line comes out once it is lifted, as Settings chose it. `standard` is PencilKit's own line.
enum LineSmoothness: String, CaseIterable, Identifiable {
    case sharper, standard, rounder, roundest

    var id: String { rawValue }

    /// What Settings chose, read afresh at every stroke.
    static var current: LineSmoothness {
        UserDefaults.standard.string(forKey: SettingsKey.lineSmoothness).flatMap(Self.init(rawValue:)) ?? .standard
    }

    var displayName: String {
        switch self {
        case .sharper: String(localized: "Sharper")
        case .standard: String(localized: "Standard")
        case .rounder: String(localized: "Rounder")
        case .roundest: String(localized: "Roundest")
        }
    }
}
