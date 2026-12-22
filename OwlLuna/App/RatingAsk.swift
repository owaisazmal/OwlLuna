import Foundation

/// When to ask for a rating on the App Store: back in the library after closing a notebook, once a notebook has been
/// closed on a few different days. At most once a version and not again within four months; the system shows the
/// question at most three times a year, and never in TestFlight.
enum RatingAsk {
    static let daysOfUse = 3
    static let daysBetweenAsks = 120

    /// UI tests close notebooks all the time and a rating card would cover their screens.
    static let isAllowed: Bool = {
        #if DEBUG || BENCH
        return !LaunchOptions.usesTestStorage
        #else
        return true
        #endif
    }()

    static var appVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    /// The App Store's page with its review sheet open, for Settings › About.
    static let writeReviewURL = URL(string: "https://apps.apple.com/app/id6821751487?action=write-review")!

    /// Counts the day a notebook was closed on, and says whether to ask now.
    static func notebookClosed(on date: Date = .now, version: String = appVersion, defaults: UserDefaults = .standard,
                               calendar: Calendar = .current) -> Bool {
        let last = defaults.object(forKey: SettingsKey.ratingLastDayUsed) as? Date
        if last.map({ !calendar.isDate($0, inSameDayAs: date) }) ?? true {
            defaults.set(defaults.integer(forKey: SettingsKey.ratingDaysUsed) + 1, forKey: SettingsKey.ratingDaysUsed)
            defaults.set(date, forKey: SettingsKey.ratingLastDayUsed)
        }
        guard defaults.integer(forKey: SettingsKey.ratingDaysUsed) >= daysOfUse,
              defaults.string(forKey: SettingsKey.ratingAskedVersion) != version else { return false }
        guard let asked = defaults.object(forKey: SettingsKey.ratingAskedAt) as? Date else { return true }
        return date.timeIntervalSince(asked) >= Double(daysBetweenAsks) * 86_400
    }

    static func asked(on date: Date = .now, version: String = appVersion, defaults: UserDefaults = .standard) {
        defaults.set(version, forKey: SettingsKey.ratingAskedVersion)
        defaults.set(date, forKey: SettingsKey.ratingAskedAt)
    }
}
