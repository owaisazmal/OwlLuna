import XCTest

/// The Shapes shortcut: tied on from Customise Tools, it brings a strip of shapes over the tray, and a drag on the
/// page draws the one picked.
@MainActor
final class ShapeStripUITests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func strokeCount(_ canvas: XCUIElement) -> Int {
        Int(((canvas.value as? String) ?? "").split(separator: " ").first ?? "") ?? 0
    }

    private func waitUntilSelected(_ element: XCUIElement, _ selected: Bool = true) {
        wait(for: [expectation(for: NSPredicate(format: "isSelected == %@", NSNumber(value: selected)), evaluatedWith: element)], timeout: 5)
    }

    private func drag(_ canvas: XCUIElement, _ from: CGVector, _ to: CGVector) {
        canvas.coordinate(withNormalizedOffset: from)
            .press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: to), withVelocity: 600, thenHoldForDuration: 0.1)
    }

    /// Opens a notebook and ties Shapes on from Customise Tools.
    private func openWithShapes(_ app: XCUIApplication, appearance: String) -> XCUIElement {
        app.launchArguments = ["-storageRoot", "shapes", "-resetStorage", "-seedLibrary", "3", "-drawingInput", "anyInput", "-freshToolPresets",
                               "-appearance", appearance]
        app.launch()
        let notebook = app.buttons["notebook.Physics II 3"]
        XCTAssertTrue(notebook.waitForExistence(timeout: 30))
        notebook.tap()
        let canvas = app.element("page.canvas.1")
        XCTAssertTrue(canvas.waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["editor.tools.extra.shapes"].exists, "Shapes isn't in the tray until it is tied on")

        app.buttons["editor.tools.customise"].tap()
        let tag = app.buttons["editor.tools.shortcut.shapes"]
        XCTAssertTrue(tag.waitForExistence(timeout: 5))
        XCTAssertFalse(tag.isSelected)
        let hint = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "rest the pen a moment before lifting")).firstMatch
        XCTAssertTrue(hint.exists, "the tags say how draw and hold works")
        tag.tap()
        waitUntilSelected(tag)
        attach(app, "\(appearance)-customise")
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.1)).tap()
        XCTAssertTrue(tag.waitForNonExistence(timeout: 5))
        return canvas
    }

    func testShapesArePickedFromTheStripAndDraggedOut() throws {
        let app = XCUIApplication()
        let canvas = openWithShapes(app, appearance: "light")
        let shapes = app.buttons["editor.tools.extra.shapes"]
        XCTAssertTrue(shapes.waitForExistence(timeout: 5))
        XCTAssertFalse(shapes.isSelected)
        shapes.tap()
        let circle = app.buttons["editor.tools.shape.circle"]
        XCTAssertTrue(circle.waitForExistence(timeout: 5), "the strip comes out over the tray")
        waitUntilSelected(circle)
        waitUntilSelected(shapes)
        XCTAssertTrue(app.element("editor.tools.shapes").frame.maxY <= app.element("editor.tools.tray").frame.minY, "above the tray")

        let before = strokeCount(canvas)
        drag(canvas, CGVector(dx: 0.15, dy: 0.2), CGVector(dx: 0.4, dy: 0.35))
        XCTAssertEqual(strokeCount(canvas), before + 1, "a drag draws the circle")
        for (kind, from, to) in [("rectangle", CGVector(dx: 0.55, dy: 0.2), CGVector(dx: 0.85, dy: 0.35)),
                                 ("triangle", CGVector(dx: 0.15, dy: 0.42), CGVector(dx: 0.4, dy: 0.58)),
                                 ("line", CGVector(dx: 0.55, dy: 0.5), CGVector(dx: 0.85, dy: 0.51)),
                                 ("arrow", CGVector(dx: 0.55, dy: 0.64), CGVector(dx: 0.85, dy: 0.58))] {
            let button = app.buttons["editor.tools.shape.\(kind)"]
            button.tap()
            waitUntilSelected(button)
            XCTAssertFalse(circle.isSelected)
            drag(canvas, from, to)
        }
        XCTAssertEqual(strokeCount(canvas), before + 5, "each drag is one stroke")
        sleep(1)
        attach(app, "light-shapes")

        app.buttons["editor.tools.shapes.undo"].tap()
        XCTAssertEqual(strokeCount(canvas), before + 4, "the strip's Undo takes the last shape away whole")

        shapes.tap()
        XCTAssertTrue(circle.waitForNonExistence(timeout: 5), "Shapes again puts the strip away")
        waitUntilSelected(shapes, false)
        drag(canvas, CGVector(dx: 0.15, dy: 0.7), CGVector(dx: 0.6, dy: 0.75))
        if strokeCount(canvas) == before + 4 { drag(canvas, CGVector(dx: 0.15, dy: 0.82), CGVector(dx: 0.6, dy: 0.86)) }
        XCTAssertEqual(strokeCount(canvas), before + 5, "and a drag writes again")
    }

    /// Issue #59: a shape started where the drag was recognised, about 10 pt after the Pencil came down.
    func testARectangleStartsWhereTheDragBegan() throws {
        let app = XCUIApplication()
        let canvas = openWithShapes(app, appearance: "light")
        app.buttons["editor.tools.extra.shapes"].tap()
        let rectangle = app.buttons["editor.tools.shape.rectangle"]
        XCTAssertTrue(rectangle.waitForExistence(timeout: 5))
        rectangle.tap()
        waitUntilSelected(rectangle)
        let before = strokeCount(canvas)
        let from = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2))
        let to = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.32))
        let blank = XCUIScreen.main.screenshot()
        from.press(forDuration: 0.05, thenDragTo: to, withVelocity: 150, thenHoldForDuration: 0.1)
        XCTAssertEqual(strokeCount(canvas), before + 1)
        let a = from.screenPoint, b = to.screenPoint
        let ink = try XCTUnwrap(drawnBox(since: blank, in: CGRect(x: a.x - 40, y: a.y - 40, width: b.x - a.x + 80, height: b.y - a.y + 80),
                                         screen: app.frame.size))
        attach(app, "rectangle-from-touch-down")
        // The line reaches as far outside the corner the drag began at as outside the one it ended at.
        XCTAssertEqual(a.x - ink.minX, ink.maxX - b.x, accuracy: 2.5, "left edge \(ink.minX), began at x \(a.x)")
        XCTAssertEqual(a.y - ink.minY, ink.maxY - b.y, accuracy: 2.5, "top edge \(ink.minY), began at y \(a.y)")
    }

    /// The box, in screen points, of what was drawn inside `region` since `blank`, once it stops changing. Portrait
    /// only: a landscape screenshot's pixels stay portrait, with a tag saying it is turned.
    private func drawnBox(since blank: XCUIScreenshot, in region: CGRect, screen: CGSize) -> CGRect? {
        guard let old = rgba(blank.image) else { return nil }
        var last: CGRect?
        for _ in 0..<20 {
            guard let new = rgba(XCUIScreen.main.screenshot().image), new.width == old.width else { return nil }
            let scale = CGFloat(new.width) / screen.width
            var (minX, minY, maxX, maxY) = (Int.max, Int.max, -1, -1)
            for y in max(Int(region.minY * scale), 0)..<min(Int(region.maxY * scale), new.height) {
                for x in max(Int(region.minX * scale), 0)..<min(Int(region.maxX * scale), new.width) {
                    let i = (y * new.width + x) * 4
                    let change = max(abs(Int(new.bytes[i]) - Int(old.bytes[i])), abs(Int(new.bytes[i + 1]) - Int(old.bytes[i + 1])),
                                     abs(Int(new.bytes[i + 2]) - Int(old.bytes[i + 2])))
                    if change > 48 { (minX, minY, maxX, maxY) = (min(minX, x), min(minY, y), max(maxX, x), max(maxY, y)) }
                }
            }
            let box = maxX < 0 ? nil : CGRect(x: CGFloat(minX) / scale, y: CGFloat(minY) / scale,
                                              width: CGFloat(maxX - minX + 1) / scale, height: CGFloat(maxY - minY + 1) / scale)
            if let box, box == last { return box }
            last = box
            usleep(250_000)
        }
        return last
    }

    private func rgba(_ image: UIImage) -> (bytes: [UInt8], width: Int, height: Int)? {
        guard let cg = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            return true
        }
        return drawn ? (bytes, cg.width, cg.height) : nil
    }

    func testTheEraserPutsTheStripAwayAndShapesBringsAPenBack() throws {
        let app = XCUIApplication()
        let canvas = openWithShapes(app, appearance: "dark")
        let shapes = app.buttons["editor.tools.extra.shapes"]
        XCTAssertTrue(shapes.waitForExistence(timeout: 5))
        shapes.tap()
        let rectangle = app.buttons["editor.tools.shape.rectangle"]
        XCTAssertTrue(rectangle.waitForExistence(timeout: 5))
        rectangle.tap()
        let before = strokeCount(canvas)
        drag(canvas, CGVector(dx: 0.2, dy: 0.25), CGVector(dx: 0.7, dy: 0.45))
        app.buttons["editor.tools.shape.circle"].tap()
        drag(canvas, CGVector(dx: 0.3, dy: 0.5), CGVector(dx: 0.6, dy: 0.68))
        XCTAssertEqual(strokeCount(canvas), before + 2)
        sleep(1)
        attach(app, "dark-shapes")

        let eraser = app.buttons["editor.tools.eraser"]
        eraser.tap()
        waitUntilSelected(eraser)
        XCTAssertTrue(rectangle.waitForNonExistence(timeout: 5), "a shape is drawn in ink, so the eraser puts the strip away")
        shapes.tap()
        XCTAssertTrue(rectangle.waitForExistence(timeout: 5))
        waitUntilSelected(app.buttons["editor.tools.shape.circle"])
        waitUntilSelected(app.buttons["editor.tools.1"])
        XCTAssertFalse(eraser.isSelected, "and Shapes takes the pen up again")
    }
}
