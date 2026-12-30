import Foundation

/// The zooms the zoom control offers, in per cent: at 100 the page fills the width.
enum ZoomLevels {
    static let all = [25, 50, 75, 90, 100, 125, 150, 200, 300, 400, 500]
}

/// The notebooks whose zoom is locked on this device, each with the zoom its pages are kept at, and its whiteboards.
enum ZoomLocks {
    private static let pages = "pages"

    private static func all(_ defaults: UserDefaults) -> [String: [String: Double]] {
        (defaults.dictionary(forKey: SettingsKey.lockedZooms) ?? [:]).compactMapValues { $0 as? [String: Double] }
    }

    /// A number no zoom can have, as from a damaged file, is taken for the nearest one that can.
    static func zoom(for notebook: UUID, board: UUID? = nil, in defaults: UserDefaults = .standard) -> CGFloat? {
        guard let zoom = all(defaults)[notebook.uuidString]?[board?.uuidString ?? pages], !zoom.isNaN else { return nil }
        return min(max(CGFloat(zoom), Whiteboard.minimumZoom), 5)
    }

    static func keep(_ zoom: CGFloat, for notebook: UUID, board: UUID? = nil, in defaults: UserDefaults = .standard) {
        guard self.zoom(for: notebook, board: board, in: defaults) != zoom else { return }
        var all = all(defaults)
        all[notebook.uuidString, default: [:]][board?.uuidString ?? pages] = Double(zoom)
        defaults.set(all, forKey: SettingsKey.lockedZooms)
    }

    static func unlock(_ notebook: UUID, in defaults: UserDefaults = .standard) {
        var all = all(defaults)
        guard all.removeValue(forKey: notebook.uuidString) != nil else { return }
        defaults.set(all, forKey: SettingsKey.lockedZooms)
    }
}
