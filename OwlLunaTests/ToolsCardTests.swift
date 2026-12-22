import XCTest
@testable import OwlLuna

/// The Tools card on an iPhone Duo's rail and band: what it holds, when its plate is mustard, and where the shapes stand.
@MainActor
final class ToolsCardTests: XCTestCase {
    private func freshDefaults() throws -> UserDefaults {
        let suite = "ToolsCardTests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    func testTheCardHoldsEveryShortcutOnceHelpersFirst() {
        XCTAssertEqual(ToolExtra.helpers, [.ruler, .shapes, .typing, .zoomWindow])
        XCTAssertEqual(ToolExtra.additions, [.picture, .text, .sticker, .link, .voice, .tape])
        XCTAssertEqual(Set(ToolExtra.helpers + ToolExtra.additions), Set(ToolExtra.allCases), "nothing is left to customise")
        XCTAssertEqual((ToolExtra.helpers + ToolExtra.additions).count, ToolExtra.allCases.count)
        XCTAssertEqual(ToolExtra.allCases.filter(\.changesThePen), [.ruler, .typing, .shapes], "the zoom window leaves the pen as it is")
    }

    func testThePlateIsMustardWhileAHelperChangesThePen() throws {
        let toolbox = Toolbox(defaults: try freshDefaults())
        XCTAssertEqual(toolbox.penHelpersOn, [])

        toolbox.isRulerActive = true
        XCTAssertEqual(toolbox.penHelpersOn, [.ruler])
        toolbox.typesHandwriting = true
        XCTAssertEqual(toolbox.penHelpersOn, [.ruler, .typing])

        toolbox.setShapesOut(true)
        XCTAssertEqual(toolbox.penHelpersOn, [.shapes, .typing], "the shapes put the ruler away, and stand before typing as the card lists them")

        toolbox.setShapesOut(false)
        toolbox.typesHandwriting = false
        XCTAssertEqual(toolbox.penHelpersOn, [])
    }

    func testARowIsCheckedWhileItsHelperIsOn() throws {
        let toolbox = Toolbox(defaults: try freshDefaults())
        for extra in ToolExtra.allCases { XCTAssertFalse(toolbox.isOn(extra), "\(extra) starts off") }
        XCTAssertTrue(toolbox.isOn(.zoomWindow, zoomWindowOpen: true))
        XCTAssertFalse(toolbox.isOn(.ruler, zoomWindowOpen: true))

        toolbox.isRulerActive = true
        toolbox.typesHandwriting = true
        XCTAssertTrue(toolbox.isOn(.ruler))
        XCTAssertTrue(toolbox.isOn(.typing))
        toolbox.pick(.arrow)
        XCTAssertTrue(toolbox.isOn(.shapes))
        XCTAssertFalse(toolbox.isOn(.ruler))
        for extra in ToolExtra.additions { XCTAssertFalse(toolbox.isOn(extra, zoomWindowOpen: true), "\(extra) is only ever added") }
    }

    func testTheHelpersNeedNoShortcutsTiedOn() throws {
        let toolbox = Toolbox(defaults: try freshDefaults())
        XCTAssertFalse(toolbox.extras.contains(.shapes))
        toolbox.setShapesOut(true)
        toolbox.isRulerActive = true
        XCTAssertEqual(toolbox.penHelpersOn, [.ruler], "the card turns them on whatever the iPad's tray holds")
        XCTAssertFalse(toolbox.extras.contains(.ruler), "and doesn't change what the tray holds")
    }

    func testTheStripStandsLevelWithThePlateAndWithinItsRoom() {
        let length = ShapeStrip.length()
        XCTAssertEqual(length, 6 * 44 + 1 + 32, "five shapes and Undo, a rule and the board's ends")
        XCTAssertEqual(ShapeStrip.start(at: 300, length: length, within: 600), 300 - length / 2, "centred where there is room")
        XCTAssertEqual(ShapeStrip.start(at: 40, length: length, within: 600), 0, "never above the rail's top")
        XCTAssertEqual(ShapeStrip.start(at: 580, length: length, within: 600), 600 - length, "nor past its foot")
        XCTAssertEqual(ShapeStrip.start(at: 100, length: length, within: 200), 0, "from the top when it can't fit")
    }
}
