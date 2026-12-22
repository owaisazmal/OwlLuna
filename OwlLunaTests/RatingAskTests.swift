import XCTest
@testable import OwlLuna

/// When the App Store rating is asked for after closing a notebook.
final class RatingAskTests: XCTestCase {
    // In UTC, so a clock change doesn't take an hour off four months.
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
    private let start = Date(timeIntervalSince1970: 1_798_000_000)

    private func ownSettings() throws -> UserDefaults {
        let suite = "owlluna-tests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suite) }
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    private func day(_ n: Int, hour: Int = 10) -> Date {
        calendar.date(byAdding: DateComponents(day: n, hour: hour), to: calendar.startOfDay(for: start))!
    }

    private func closed(on date: Date, version: String = "1.0", _ defaults: UserDefaults) -> Bool {
        RatingAsk.notebookClosed(on: date, version: version, defaults: defaults, calendar: calendar)
    }

    func testItWaitsForThreeDaysOfUse() throws {
        let defaults = try ownSettings()
        XCTAssertTrue(RatingAsk.isAllowed, "only UI tests keep it off")
        XCTAssertFalse(closed(on: day(0), defaults))
        XCTAssertFalse(closed(on: day(0, hour: 18), defaults), "the same day counts once")
        XCTAssertFalse(closed(on: day(1), defaults))
        XCTAssertTrue(closed(on: day(4), defaults), "days needn't be in a row")
    }

    func testItAsksOnceAVersionAndNotWithinFourMonths() throws {
        let defaults = try ownSettings()
        for n in 0..<3 { _ = closed(on: day(n), defaults) }
        RatingAsk.asked(on: day(2), version: "1.0", defaults: defaults)
        XCTAssertFalse(closed(on: day(200), defaults), "this version asked already")
        XCTAssertFalse(closed(on: day(2 + RatingAsk.daysBetweenAsks - 1), version: "1.1", defaults), "too soon after the last time")
        XCTAssertTrue(closed(on: day(2 + RatingAsk.daysBetweenAsks), version: "1.1", defaults))
    }

    func testSettingsOpensTheReviewSheetOfThisApp() throws {
        let parts = try XCTUnwrap(URLComponents(url: RatingAsk.writeReviewURL, resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.host, "apps.apple.com")
        XCTAssertEqual(parts.path, "/app/id6821751487")
        XCTAssertEqual(parts.queryItems, [URLQueryItem(name: "action", value: "write-review")])
    }

    func testDueButNotAskedStaysDue() throws {
        let defaults = try ownSettings()
        for n in 0..<3 { _ = closed(on: day(n), defaults) }
        XCTAssertTrue(closed(on: day(2, hour: 12), defaults), "something came in front the first time")
    }

    @MainActor
    func testASavedCloseIsAskedAfterOnce() {
        let window = EditorWindow()
        XCTAssertFalse(window.takeClosedSaved())
        window.closedSaved = true
        XCTAssertTrue(window.takeClosedSaved())
        XCTAssertFalse(window.takeClosedSaved(), "a later close that says nothing, as when the editor is taken down, isn't one")
    }
}
