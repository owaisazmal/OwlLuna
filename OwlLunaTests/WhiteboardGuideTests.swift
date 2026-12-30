import XCTest
import UIKit
@testable import OwlLuna

/// The whiteboard guide names each control where the editor's layout keeps it.
@MainActor
final class WhiteboardGuideTests: XCTestCase {
    private let layouts: [WhiteboardGuide.Layout] = [.bar, .narrow, .rail, .band]
    private let strips: [WhiteboardGuide.Layout] = [.rail, .band]

    private func part(_ title: String, in layout: WhiteboardGuide.Layout) -> WhiteboardGuide.Part? {
        WhiteboardGuide.parts(for: layout).first { $0.title == title }
    }

    private func titles(_ title: String, in layout: WhiteboardGuide.Layout) -> [String] {
        part(title, in: layout)?.entries.map(\.title) ?? []
    }

    private func entryTitles(in layout: WhiteboardGuide.Layout) -> [String] {
        WhiteboardGuide.parts(for: layout).flatMap(\.entries).map(\.title)
    }

    private func everyWord(in layout: WhiteboardGuide.Layout) -> String {
        WhiteboardGuide.parts(for: layout).flatMap { [$0.title] + $0.entries.flatMap { [$0.title, $0.detail] } }.joined(separator: "\n").lowercased()
    }

    func testBarLayoutIsTheBarAndTrayGuide() {
        XCTAssertEqual(WhiteboardGuide.parts(for: .bar).map(\.title), ["Moving Around", "The Whiteboard Button", "At the Top", "Pen Tray"])
        XCTAssertEqual(titles("The Whiteboard Button", in: .bar), ["Whiteboard", "Show Everything", "Actual Size", "Pages"])
        XCTAssertEqual(titles("At the Top", in: .bar), ["Library", "Back to Pages", "Undo and Redo", "Add", "Record Audio", "Recordings", "Tools", "More", "Bookmark", "Page Number"])
        XCTAssertEqual(titles("Pen Tray", in: .bar), ["Pens", "New Pen", "Eraser", "Lasso", "Customise Tools", "Shapes"])
    }

    func testNarrowLayoutKeepsTheWhiteboardRowsInMore() {
        let parts = WhiteboardGuide.parts(for: .narrow)
        XCTAssertEqual(parts.map(\.title), ["Moving Around", "At the Top", "In More, Under Whiteboard", "Also in More", "Pen Tray"])
        XCTAssertNil(part("The Whiteboard Button", in: .narrow), "a narrow bar has no button for the whiteboard")
        XCTAssertEqual(titles("In More, Under Whiteboard", in: .narrow), ["Back to Pages", "Show Everything", "Actual Size", "Pages", "Whiteboard Guide"])
        XCTAssertEqual(titles("At the Top", in: .narrow), ["Library", "Undo and Redo", "Add", "More", "Bookmark", "Page Number"])
        XCTAssertEqual(titles("Also in More", in: .narrow), ["Record Audio", "Recordings", "Tools", "Export"])
        XCTAssertEqual(titles("Pen Tray", in: .narrow), ["Pens", "New Pen", "Eraser", "Lasso", "Customise Tools", "Shapes"], "the tray is still there")
        XCTAssertFalse(everyWord(in: .narrow).contains("at the top while a whiteboard is open"))
    }

    func testStripLayoutsHaveTheControlsInTheColumnAndTheRowInOrder() {
        for layout in strips {
            let column = layout == .rail ? "In the Column" : "Across the Top"
            XCTAssertEqual(titles(column, in: layout), ["Library", "Undo and Redo", "Pens", "New Pen", "Eraser", "Lasso", "Tools", "Add", "More"], "\(layout)")
            XCTAssertEqual(titles("Over the Page", in: layout), ["Page Number"], "\(layout): the title and page number are a running head")
            XCTAssertEqual(titles("In More, Under Whiteboard", in: layout), ["Back to Pages", "Show Everything", "Actual Size", "Pages", "Whiteboard Guide"], "\(layout)")
            XCTAssertEqual(titles("Also in More", in: layout), ["Record Audio", "Recordings", "Tools", "Export", "Bookmark Page"], "\(layout): bookmarks are under Page in More")
            XCTAssertNil(part("The Whiteboard Button", in: layout), "\(layout)")
        }
    }

    func testStripLayoutsHaveNoTopBottomOrTrayWording() {
        for layout in strips {
            let parts = WhiteboardGuide.parts(for: layout)
            XCTAssertFalse(parts.map(\.title).contains("At the Top"), "\(layout)")
            XCTAssertFalse(parts.map(\.title).contains("Pen Tray"), "\(layout)")
            let words = everyWord(in: layout)
            for phrase in ["at the top", "at the bottom", "tray", "customise tools", "whiteboard button"] {
                XCTAssertFalse(words.contains(phrase), "\(layout) says \"\(phrase)\"")
            }
        }
    }

    func testEveryLayoutSaysHowTheZoomIsSetAndLocked() throws {
        for layout in layouts {
            let zoom = try XCTUnwrap(part("Moving Around", in: layout)?.entries.first { $0.title == "Zoom" }, "\(layout)")
            for word in ["percentage", "beside the title", "in More under View", "lock"] { XCTAssertTrue(zoom.detail.contains(word), "\(layout): \(word)") }
        }
    }

    func testToolsPlateStandsAfterTheLassoAndNamesWhatItOpens() throws {
        for layout in strips {
            let column = try XCTUnwrap(WhiteboardGuide.parts(for: layout).dropFirst().first, "\(layout)")
            let plate = try XCTUnwrap(column.entries.first { $0.title == "Tools" }, "\(layout)")
            XCTAssertEqual(plate.symbol, "pencil.and.ruler", "\(layout)")
            XCTAssertEqual(column.entries.firstIndex(of: plate), column.entries.firstIndex { $0.title == "Lasso" }.map { $0 + 1 }, "\(layout): after the lasso")
            for name in ["Ruler", "Shapes", "Handwriting to Text", "Zoom Window", "Picture", "Text Box", "Sticker", "Link", "Study Tape"] {
                XCTAssertTrue(plate.detail.contains(name), "\(layout): the plate opens \(name)")
            }
        }
    }

    func testShapesAreOneSeparateListInTheStripLayouts() {
        for layout in strips {
            let parts = WhiteboardGuide.parts(for: layout)
            XCTAssertEqual(parts.last?.title, "Drawing Shapes", "\(layout)")
            XCTAssertEqual(parts.last?.entries, WhiteboardGuide.stripShapes(for: layout), "\(layout)")
            XCTAssertEqual(WhiteboardGuide.stripShapes(for: layout).map(\.title), ["Shapes"], "\(layout)")
            XCTAssertFalse(parts.dropLast().flatMap(\.entries).map(\.title).contains("Shapes"), "\(layout)")
        }
        XCTAssertTrue(WhiteboardGuide.stripShapes(for: .rail)[0].detail.contains("beside the column"))
        XCTAssertTrue(WhiteboardGuide.stripShapes(for: .band)[0].detail.contains("under the row"))
    }

    func testRailAndBandDifferOnlyInTheNameOfTheirControlsAndWhereShapesStand() {
        let rail = WhiteboardGuide.parts(for: .rail), band = WhiteboardGuide.parts(for: .band)
        XCTAssertEqual(rail.count, band.count)
        for (left, right) in zip(rail, band) where left.title != "In the Column" && left.title != "Drawing Shapes" {
            XCTAssertEqual(left, right)
        }
        XCTAssertEqual(rail.first { $0.title == "In the Column" }?.entries, band.first { $0.title == "Across the Top" }?.entries)
        XCTAssertNotEqual(rail.last?.entries, band.last?.entries)
    }

    func testEveryLayoutKeepsMovingAroundAndCustomiseToolsOnlyWithATray() {
        for layout in layouts {
            XCTAssertEqual(WhiteboardGuide.parts(for: layout).first?.title, "Moving Around", "\(layout)")
            XCTAssertEqual(titles("Moving Around", in: layout), ["Move", "Zoom"], "\(layout)")
            XCTAssertEqual(entryTitles(in: layout).contains("Customise Tools"), !strips.contains(layout), "\(layout)")
        }
    }

    func testPartsAndEntriesAreWellFormed() {
        for layout in layouts {
            let parts = WhiteboardGuide.parts(for: layout)
            XCTAssertEqual(Set(parts.map(\.id)).count, parts.count, "\(layout): a part is named twice")
            for part in parts {
                XCTAssertFalse(part.entries.isEmpty, "\(layout): \(part.title)")
                XCTAssertEqual(Set(part.entries.map(\.id)).count, part.entries.count, "\(layout): \(part.title) names an entry twice")
                for entry in part.entries {
                    XCTAssertFalse(entry.detail.isEmpty, "\(layout): \(entry.title)")
                    XCTAssertNotNil(UIImage(systemName: entry.symbol), "\(layout): \(entry.title) has no symbol called \(entry.symbol)")
                }
            }
        }
    }
}
