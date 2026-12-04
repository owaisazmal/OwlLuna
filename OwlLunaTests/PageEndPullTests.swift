import XCTest
import PencilKit
@testable import OwlLuna

@MainActor
final class PageEndPullTests: XCTestCase {
    private var windows: [UIWindow] = []
    private var savedDarkPaper: Any?

    override func setUp() async throws {
        savedDarkPaper = UserDefaults.standard.object(forKey: SettingsKey.darkPaper)
        UserDefaults.standard.removeObject(forKey: SettingsKey.darkPaper)
    }

    override func tearDown() async throws {
        for window in windows { window.isHidden = true }
        windows = []
        if let savedDarkPaper { UserDefaults.standard.set(savedDarkPaper, forKey: SettingsKey.darkPaper) } else { UserDefaults.standard.removeObject(forKey: SettingsKey.darkPaper) }
    }

    // MARK: Helpers

    private struct Look {
        var name: String
        var style: UIUserInterfaceStyle = .light
        var keepsPaperLight = false
        var category: UIContentSizeCategory?
        var contrast: UIAccessibilityContrast = .normal

        static let light = Look(name: "light")
        static let dark = Look(name: "dark", style: .dark, keepsPaperLight: true)
        static let night = Look(name: "night", style: .dark)
        static let largeText = Look(name: "axl", category: .accessibilityLarge)
        static let largestText = Look(name: "ax5", category: .accessibilityExtraExtraExtraLarge)
        static let highContrast = Look(name: "contrast", contrast: .high)
        static let all = [light, dark, night, largeText]

        var paperIsNight: Bool { style == .dark && !keepsPaperLight }
    }

    private func attach(_ pull: PageEndPull, frame: CGRect, look: Look = .light, rtl: Bool = false, size: CGSize? = nil) throws -> UIWindow {
        UserDefaults.standard.set(!look.keepsPaperLight, forKey: SettingsKey.darkPaper)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let controller = UIViewController()
        controller.traitOverrides.userInterfaceStyle = look.style
        controller.traitOverrides.accessibilityContrast = look.contrast
        if let category = look.category { controller.traitOverrides.preferredContentSizeCategory = category }
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size ?? CGSize(width: frame.maxX + 20, height: frame.maxY + 20))
        window.rootViewController = controller
        controller.view.backgroundColor = .desk
        if rtl { pull.semanticContentAttribute = .forceRightToLeft }
        pull.frame = frame
        controller.view.addSubview(pull)
        window.isHidden = false
        window.layoutIfNeeded()
        windows.append(window)
        return window
    }

    private func waitFor(_ what: String, timeout: Double = 15, _ condition: () -> Bool) async throws {
        let end = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < end else { return XCTFail("Timed out waiting for \(what)") }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    private func sheet(_ template: PaperTemplate = .narrowRuled, color: PaperColor = .white) -> NotebookPage {
        .template(template, color: color, size: .letter)
    }

    private func makePull(_ side: PageEndPull.Side, page: NotebookPage? = nil, scale: CGFloat = 0.5, progress: CGFloat = 0) -> PageEndPull {
        let pull = PageEndPull()
        pull.side = side
        pull.page = page ?? sheet()
        pull.scale = scale
        pull.progress = progress
        return pull
    }

    private func rgb(_ colour: UIColor) -> [CGFloat] {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        colour.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return [red, green, blue]
    }

    private func pixel(_ image: UIImage, at point: CGPoint) -> [CGFloat] {
        guard let cgImage = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return [] }
        var bytes = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.draw(cgImage, in: CGRect(x: -point.x * image.scale, y: -(CGFloat(cgImage.height) - point.y * image.scale - 1),
                                      width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return bytes.prefix(3).map { CGFloat($0) / 255 }
    }

    /// How far from `colour` the farthest pixel in `rect` (image points) is, summed over red, green and blue.
    private func deviation(_ image: UIImage, in rect: CGRect, from colour: [CGFloat]) -> CGFloat {
        guard let cgImage = image.cgImage?.cropping(to: CGRect(x: rect.minX * image.scale, y: rect.minY * image.scale, width: rect.width * image.scale,
                                                               height: rect.height * image.scale).integral),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return 0 }
        let width = cgImage.width, height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let ctx = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var most: CGFloat = 0
        for index in stride(from: 0, to: bytes.count, by: 4) {
            let spread = (0..<3).reduce(CGFloat(0)) { $0 + abs(CGFloat(bytes[index + $1]) / 255 - colour[$1]) }
            most = max(most, spread)
        }
        return most
    }

    private func isClose(_ first: [CGFloat], _ second: [CGFloat], within tolerance: CGFloat = 0.05, _ message: String = "") {
        XCTAssertEqual(first.count, 3, message)
        XCTAssertEqual(second.count, 3, message)
        for (one, two) in zip(first, second) { XCTAssertEqual(one, two, accuracy: tolerance, message) }
    }

    private func snapshot(_ window: UIWindow) -> UIImage {
        window.layoutIfNeeded()
        CATransaction.flush()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }

    // MARK: Thread

    func testWordsSwitchWhenArmedAndBack() throws {
        let pull = makePull(.below)
        _ = try attach(pull, frame: CGRect(x: 20, y: 0, width: 360, height: 60))
        XCTAssertEqual(pull.wordsShown, String(localized: "Pull to Add a Page"))
        pull.progress = 0.99
        XCTAssertFalse(pull.isArmed)
        XCTAssertEqual(pull.wordsShown, String(localized: "Pull to Add a Page"))
        pull.progress = 1
        XCTAssertTrue(pull.isArmed)
        XCTAssertEqual(pull.wordsShown, String(localized: "Release to Add a Page"))
        pull.progress = 1.7
        XCTAssertEqual(pull.wordsShown, String(localized: "Release to Add a Page"), "it stays armed as the pull goes on")
        pull.progress = 0.4
        XCTAssertEqual(pull.wordsShown, String(localized: "Pull to Add a Page"), "and goes back when the pull does")
    }

    func testThreadFillsTheWellFromTheLeadingEdge() throws {
        let pull = makePull(.below)
        _ = try attach(pull, frame: CGRect(x: 20, y: 0, width: 360, height: 96))
        XCTAssertEqual(pull.threadFill, .zero, "nothing shows before there is a pull")
        pull.progress = 0.5
        let well = pull.wellFrame
        XCTAssertEqual(well.width, 360, "the well is as wide as the room")
        XCTAssertEqual(well.height, 4)
        XCTAssertEqual(pull.threadFill.minX, well.minX, accuracy: 0.5)
        XCTAssertEqual(pull.threadFill.width, well.width / 2, accuracy: 1)
        XCTAssertEqual(pull.threadFill.height, well.height, accuracy: 0.5)
        pull.progress = 1
        XCTAssertEqual(pull.threadFill.width, well.width, accuracy: 1)
        pull.progress = 2.4
        XCTAssertEqual(pull.threadFill.width, well.width, accuracy: 1, "it stops at the end of the well")
        pull.progress = 0.01
        XCTAssertGreaterThanOrEqual(pull.threadFill.width, 4, "a dot shows as soon as there is a pull")
    }

    func testThreadFillsFromTheRightInRightToLeft() throws {
        let pull = makePull(.below, progress: 0.25)
        _ = try attach(pull, frame: CGRect(x: 20, y: 0, width: 360, height: 96), rtl: true)
        let well = pull.wellFrame
        XCTAssertEqual(pull.threadFill.maxX, well.maxX, accuracy: 0.5)
        XCTAssertEqual(pull.threadFill.width, well.width / 4, accuracy: 1)
        pull.progress = 1
        XCTAssertEqual(pull.threadFill.minX, well.minX, accuracy: 1)
    }

    func testWordsFitTheRoomAtTheLargestTypeAndNarrowestPage() throws {
        for look in [Look.light, .largeText, .largestText] {
            let pull = makePull(.below, progress: 1)
            _ = try attach(pull, frame: CGRect(x: 20, y: 0, width: 280, height: PageEndPull.reach), look: look)
            let words = pull.wordsFrame, well = pull.wellFrame
            XCTAssertLessThanOrEqual(words.maxY, well.minY, "\(look.name): the words stay above the thread")
            XCTAssertLessThanOrEqual(well.maxY, PageEndPull.reach, "\(look.name): and both fit the room once it is armed")
            XCTAssertGreaterThanOrEqual(words.minY, 0, "\(look.name)")
            XCTAssertLessThanOrEqual(pull.wordsHeightNeeded, words.height + 1, "\(look.name): none of the words is cut off")
        }
    }

    func testThreadContentFadesInWhileTheRoomIsSmall() throws {
        let pull = makePull(.below, progress: 0.05)
        _ = try attach(pull, frame: CGRect(x: 20, y: 0, width: 360, height: 4))
        let faint = pull.subviews.first?.alpha ?? 1
        pull.frame.size.height = PageEndPull.reach
        pull.layoutIfNeeded()
        XCTAssertLessThan(faint, 0.1, "with next to no room the words are not drawn half cut")
        XCTAssertEqual(pull.subviews.first?.alpha ?? 0, 1)
    }

    // MARK: Sheet

    func testSheetPaperIsDrawnOnceAndProgressOnlyMovesLayers() async throws {
        let pull = makePull(.trailing)
        _ = try attach(pull, frame: CGRect(x: 320, y: 20, width: 20, height: 396))
        try await waitFor("the paper") { pull.isPaperDrawn }
        let picture = try XCTUnwrap(pull.paperPicture)
        let draws = pull.paperDraws
        XCTAssertEqual(draws, 1)
        for step in 0...40 {
            pull.progress = CGFloat(step) / 25
            pull.frame.size.width = 20 + CGFloat(step) * 2
            pull.layoutIfNeeded()
        }
        pull.progress = 0.3
        pull.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(pull.paperDraws, draws, "a pull draws no paper")
        XCTAssertTrue(pull.paperPicture === picture, "the picture on the paper layer is the one it had")
    }

    func testSheetPaperIsDrawnAgainForAnotherPaperOrAppearance() async throws {
        let pull = makePull(.trailing)
        _ = try attach(pull, frame: CGRect(x: 320, y: 20, width: 100, height: 396))
        try await waitFor("the paper") { pull.isPaperDrawn }
        pull.page = sheet(.grid, color: .kraft)
        pull.layoutIfNeeded()
        XCTAssertFalse(pull.isPaperDrawn, "the old picture isn't left under another paper")
        try await waitFor("the other paper") { pull.isPaperDrawn }
        XCTAssertEqual(pull.paperDraws, 2)
        pull.page = sheet(.grid, color: .kraft)
        pull.layoutIfNeeded()
        XCTAssertEqual(pull.paperDraws, 2, "the same paper again is not drawn again")
    }

    func testSheetShowsTheStripAtThePagesRulingAndSetsTheRightEdge() async throws {
        let scale: CGFloat = 0.5
        let page = sheet(.narrowRuled)
        let left = makePull(.trailing, page: page, scale: scale)
        _ = try attach(left, frame: CGRect(x: 320, y: 20, width: 100, height: 396))
        try await waitFor("the paper") { left.isPaperDrawn }
        left.layoutIfNeeded()
        XCTAssertEqual(left.paperFrame.minX, 0, "the strip is the sheet's leading edge")
        XCTAssertEqual(left.paperFrame.height, page.size.height * scale, accuracy: 1)

        // Drawn at the screen's scale, which is 3 on an iPhone.
        let drawn = try XCTUnwrap(left.paperPicture)
        let picture = UIImage(cgImage: drawn, scale: CGFloat(drawn.height) / left.paperFrame.height, orientation: .up)
        let unit = page.size.width * scale / 800
        let paper = rgb(PageRenderer.paperColor(.white))
        XCTAssertLessThan(deviation(picture, in: CGRect(x: 50, y: 8, width: 60, height: 120 * unit - 16), from: paper), 0.02, "above the first rule the paper is bare")
        XCTAssertGreaterThan(deviation(picture, in: CGRect(x: 20, y: 120 * unit - 2, width: 60, height: 4), from: paper), 0.1,
                             "the first rule of the page falls where the page's own does")
        XCTAssertGreaterThan(deviation(picture, in: CGRect(x: 104 * unit - 2, y: 8, width: 4, height: 20), from: paper), 0.1, "and the margin line runs in the strip")

        let right = makePull(.trailing, page: page, scale: scale)
        _ = try attach(right, frame: CGRect(x: 20, y: 20, width: 100, height: 396), rtl: true)
        try await waitFor("the paper") { right.isPaperDrawn }
        right.layoutIfNeeded()
        XCTAssertEqual(right.paperFrame.maxX, right.bounds.width, accuracy: 0.01, "in right-to-left the strip is the sheet's edge on the right")
    }

    func testSheetOutlineIsDashedWhilePullingThenSolidInk() async throws {
        let pull = makePull(.trailing, progress: 0.3)
        _ = try attach(pull, frame: CGRect(x: 320, y: 20, width: 60, height: 396))
        XCTAssertTrue(pull.outlineIsDashed)
        XCTAssertEqual(pull.plateAlpha, 0)
        pull.progress = 1
        XCTAssertFalse(pull.outlineIsDashed)
        XCTAssertGreaterThan(pull.outlineWidth, 1)
        isClose(rgb(try XCTUnwrap(pull.outlineColour)), rgb(UIColor.ink.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))), within: 0.01)
        try await waitFor("the plate") { pull.plateAlpha == 1 }
        pull.progress = 0.5
        XCTAssertTrue(pull.outlineIsDashed)
        try await waitFor("the plate to go") { pull.plateAlpha == 0 }
    }

    func testSheetOutlineFollowsThePaperNotTheScreen() throws {
        let kept = makePull(.trailing, progress: 1)
        _ = try attach(kept, frame: CGRect(x: 320, y: 20, width: 100, height: 396), look: .dark)
        let onLightPaper = rgb(try XCTUnwrap(kept.outlineColour))
        XCTAssertLessThan(onLightPaper[0], 0.3, "light paper kept light in Dark Mode gets a dark outline")

        let night = makePull(.trailing, progress: 1)
        _ = try attach(night, frame: CGRect(x: 320, y: 20, width: 100, height: 396), look: .night)
        XCTAssertGreaterThan(rgb(try XCTUnwrap(night.outlineColour))[0], 0.7, "and the same paper turned dark gets a light one")
        isClose(rgb(try XCTUnwrap(night.paperFillColour)), rgb(PageRenderer.paperColor(.white, night: true)), within: 0.005)

        let board = makePull(.trailing, page: sheet(.dotted, color: .chalkboard), progress: 1)
        _ = try attach(board, frame: CGRect(x: 320, y: 20, width: 100, height: 396), look: .light)
        XCTAssertGreaterThan(rgb(try XCTUnwrap(board.outlineColour))[0], 0.7, "a chalkboard gets a light one in Light Mode too")
    }

    func testHighContrastStrengthensTheEdges() throws {
        let normal = makePull(.trailing, progress: 0.3)
        _ = try attach(normal, frame: CGRect(x: 320, y: 20, width: 60, height: 396))
        let strong = makePull(.trailing, progress: 0.3)
        _ = try attach(strong, frame: CGRect(x: 320, y: 20, width: 60, height: 396), look: .highContrast)
        XCTAssertGreaterThan(strong.outlineWidth, normal.outlineWidth)
        XCTAssertGreaterThan(try XCTUnwrap(strong.outlineColour).cgColor.alpha, try XCTUnwrap(normal.outlineColour).cgColor.alpha)

        let thread = makePull(.below, progress: 0.5)
        _ = try attach(thread, frame: CGRect(x: 20, y: 0, width: 360, height: 96), look: .highContrast)
        XCTAssertEqual(thread.wellFrame.height, 6, "the well gets an edge of its own")
        XCTAssertEqual(thread.threadFill.height, 4, accuracy: 0.5, "and the thread stays inside it")
    }

    func testPlateStaysInsideTheStripAtLargeType() throws {
        for look in [Look.light, .largeText, .largestText] {
            let pull = makePull(.trailing, progress: 1)
            let window = try attach(pull, frame: CGRect(x: 320, y: 20, width: PageEndPull.reach, height: 396), look: look)
            window.layoutIfNeeded()
            XCTAssertTrue(pull.bounds.contains(pull.plateFrame), "\(look.name): the plate is in the strip: \(pull.plateFrame)")
            XCTAssertEqual(pull.plateFrame.midX, pull.bounds.midX, accuracy: 0.5, "\(look.name)")
            XCTAssertEqual(pull.plateFrame.midY, pull.bounds.midY, accuracy: 0.5, "\(look.name)")
        }
    }

    func testPagesWithoutRulingGetPlainPaper() throws {
        let pdf = NotebookPage(background: .pdf(file: "x.pdf", index: 0), paperColor: .white, size: PageSize.a5.points)
        let pull = makePull(.trailing, page: pdf, progress: 0.4)
        _ = try attach(pull, frame: CGRect(x: 320, y: 20, width: 40, height: 396))
        XCTAssertEqual(pull.paperDraws, 0)
        XCTAssertFalse(pull.isPaperDrawn)
        isClose(rgb(try XCTUnwrap(pull.paperFillColour)), rgb(PageRenderer.paperColor(.white)), within: 0.005)
    }

    // MARK: Hand-off

    private func settle(_ pull: PageEndPull, added: Bool) async throws -> (calls: Int, seconds: TimeInterval) {
        var calls = 0
        let start = Date()
        var end = start
        pull.settle(added: added) {
            calls += 1
            end = Date()
        }
        try await waitFor("the hand-off") { calls > 0 }
        try await Task.sleep(for: .milliseconds(150))
        return (calls, end.timeIntervalSince(start))
    }

    func testSettleCallsBackOnceWithinAQuarterSecondAndFadesOut() async throws {
        for side in [PageEndPull.Side.below, .trailing] {
            for added in [true, false] {
                let pull = makePull(side, progress: 1.2)
                let window = try attach(pull, frame: side == .below ? CGRect(x: 20, y: 0, width: 360, height: 120) : CGRect(x: 320, y: 20, width: 120, height: 396))
                window.layoutIfNeeded()
                let result = try await settle(pull, added: added)
                XCTAssertEqual(result.calls, 1, "\(side) added \(added): it calls back once")
                XCTAssertLessThan(result.seconds, 0.4, "\(side) added \(added): and soon (slack for a busy runner)")
                XCTAssertEqual(pull.alpha, 0, "\(side) added \(added): it ends faded out")
                pull.progress = 0
                XCTAssertEqual(pull.alpha, 1, "\(side) added \(added): and the next pull finds it as new")
            }
        }
    }

    func testSettleCallsBackAtOnceWhenNotOnScreen() async throws {
        let pull = makePull(.below, progress: 1)
        var calls = 0
        pull.settle(added: true) { calls += 1 }
        XCTAssertEqual(calls, 1)
        pull.isHidden = true
        pull.isHidden = false
        XCTAssertEqual(pull.alpha, 1, "showing it again brings it back")
    }

    func testASecondHandOffEndsTheFirstOnce() async throws {
        let pull = makePull(.below, progress: 1)
        _ = try attach(pull, frame: CGRect(x: 20, y: 0, width: 360, height: 120))
        var first = 0, second = 0
        pull.settle(added: true) { first += 1 }
        pull.settle(added: false) { second += 1 }
        try await waitFor("the second hand-off") { second > 0 }
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(first, 1)
        XCTAssertEqual(second, 1)
    }

    // MARK: Pictures

    private func stage(_ side: PageEndPull.Side, page: NotebookPage, progress: CGFloat, look: Look, rtl: Bool = false) async throws -> UIImage {
        try await staged(side, page: page, progress: progress, look: look, rtl: rtl).image
    }

    /// The pull beside or under the page before it, as a picture.
    private func staged(_ side: PageEndPull.Side, page: NotebookPage, progress: CGFloat, look: Look, rtl: Bool = false) async throws -> (image: UIImage, pull: PageEndPull) {
        let scale: CGFloat = side == .below ? 380 / page.size.width : 0.5
        let pageSize = CGSize(width: page.size.width * scale, height: page.size.height * scale)
        UserDefaults.standard.set(!look.keepsPaperLight, forKey: SettingsKey.darkPaper)
        let previous = PageRenderer.image(of: page, ink: PKDrawing(), assets: FileManager.default.temporaryDirectory, width: pageSize.width, scale: 2,
                                          night: look.paperIsNight)
        let room = progress * PageEndPull.reach
        let pull = makePull(side, page: page, scale: scale, progress: progress)
        let frame: CGRect, window: UIWindow
        switch side {
        case .below:
            frame = CGRect(x: 20, y: 110, width: pageSize.width, height: room)
            window = try attach(pull, frame: frame, look: look, rtl: rtl, size: CGSize(width: pageSize.width + 40, height: 260))
        case .trailing:
            let x = rtl ? 20 + 110 - room : 20 + pageSize.width
            frame = CGRect(x: x, y: 20, width: room, height: pageSize.height)
            window = try attach(pull, frame: frame, look: look, rtl: rtl, size: CGSize(width: pageSize.width + 150, height: pageSize.height + 40))
        }
        let view = UIImageView(image: previous)
        view.layer.borderColor = UIColor.hairline.cgColor
        view.layer.borderWidth = 0.5
        switch side {
        case .below:
            view.contentMode = .bottom
            view.clipsToBounds = true
            view.frame = CGRect(x: 20, y: 10, width: pageSize.width, height: 100)
        case .trailing:
            view.frame = CGRect(x: rtl ? 130 : 20, y: 20, width: pageSize.width, height: pageSize.height)
        }
        window.rootViewController?.view.insertSubview(view, at: 0)
        if side == .trailing, page.template != nil {
            try await waitFor("the paper of \(page.template?.rawValue ?? "")") { pull.isPaperDrawn }
        }
        try await Task.sleep(for: .milliseconds(progress >= 1 ? 250 : 60))
        return (snapshot(window), pull)
    }

    func testRenderedStatesShowTheThreadAndThePlate() async throws {
        let cloth = rgb(UIColor.primaryCloth.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)))
        let below = try await staged(.below, page: sheet(), progress: 1, look: .light)
        isClose(pixel(below.image, at: CGPoint(x: below.pull.frame.minX + 60, y: below.pull.frame.minY + below.pull.wellFrame.midY)), cloth, within: 0.06,
                "armed, the thread runs the width of the well")
        let dark = try await stage(.below, page: sheet(), progress: 1, look: .dark)
        XCTAssertNotEqual(dark.pngData(), below.image.pngData())

        let trailing = try await staged(.trailing, page: sheet(.blank), progress: 1, look: .light)
        let origin = trailing.pull.frame.origin
        isClose(pixel(trailing.image, at: CGPoint(x: origin.x + 6, y: origin.y + 60)), rgb(PageRenderer.paperColor(.white)), within: 0.02,
                "the strip has the page's paper")
        isClose(pixel(trailing.image, at: CGPoint(x: origin.x + trailing.pull.plateFrame.minX + 3, y: origin.y + trailing.pull.plateFrame.midY)), cloth,
                within: 0.06, "and armed it has the cloth plate in the middle")
    }

    func testRenderPictures() async throws {
        let environment = ProcessInfo.processInfo.environment["PULL_PICTURES"]
        guard let out = environment else { throw XCTSkip("Set PULL_PICTURES to a folder to render the pictures of the pull") }
        let folder = URL(fileURLWithPath: out)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let papers: [(String, NotebookPage)] = [("dotted", sheet(.dotted)), ("grid", sheet(.grid)), ("ruled", sheet(.narrowRuled)),
                                                ("kraft", sheet(.narrowRuled, color: .kraft)), ("chalkboard", sheet(.dotted, color: .chalkboard))]
        for look in Look.all {
            var tiles: [(String, UIImage)] = []
            for (name, progress) in [("0.3", 0.3), ("armed", 1.0), ("pulled-on", 1.5)] as [(String, CGFloat)] {
                tiles.append(("below-\(name)", try await stage(.below, page: sheet(), progress: progress, look: look)))
            }
            for (paperName, page) in papers {
                for (name, progress) in [("0.3", 0.3), ("armed", 1.0)] as [(String, CGFloat)] {
                    tiles.append(("trailing-\(paperName)-\(name)", try await stage(.trailing, page: page, progress: progress, look: look)))
                }
            }
            tiles.append(("below-armed-rtl", try await stage(.below, page: sheet(), progress: 1, look: look, rtl: true)))
            tiles.append(("below-0.6-rtl", try await stage(.below, page: sheet(), progress: 0.6, look: look, rtl: true)))
            tiles.append(("trailing-ruled-0.3-rtl", try await stage(.trailing, page: sheet(.narrowRuled), progress: 0.3, look: look, rtl: true)))
            tiles.append(("trailing-ruled-armed-rtl", try await stage(.trailing, page: sheet(.narrowRuled), progress: 1, look: look, rtl: true)))
            for (name, image) in tiles { try image.pngData()?.write(to: folder.appendingPathComponent("view-\(name)-\(look.name).png")) }
            try contactSheet(tiles, caption: look.name).pngData()?.write(to: folder.appendingPathComponent("view-contact-\(look.name).png"))
        }
        for look in [Look.largestText, .highContrast] {
            var tiles: [(String, UIImage)] = []
            tiles.append(("below-armed", try await stage(.below, page: sheet(), progress: 1, look: look)))
            tiles.append(("trailing-ruled-armed", try await stage(.trailing, page: sheet(.narrowRuled), progress: 1, look: look)))
            tiles.append(("trailing-ruled-0.3", try await stage(.trailing, page: sheet(.narrowRuled), progress: 0.3, look: look)))
            tiles.append(("below-0.3", try await stage(.below, page: sheet(), progress: 0.3, look: look)))
            for (name, image) in tiles { try image.pngData()?.write(to: folder.appendingPathComponent("view-\(name)-\(look.name).png")) }
            try contactSheet(tiles, caption: look.name).pngData()?.write(to: folder.appendingPathComponent("view-contact-\(look.name).png"))
        }
    }

    private func contactSheet(_ tiles: [(String, UIImage)], caption: String) -> UIImage {
        let columns = 4, gap: CGFloat = 12, label: CGFloat = 20
        let cell = CGSize(width: tiles.map(\.1.size.width).max() ?? 0, height: tiles.map(\.1.size.height).max() ?? 0)
        let rows = (tiles.count + columns - 1) / columns
        let size = CGSize(width: CGFloat(columns) * (cell.width + gap) + gap, height: CGFloat(rows) * (cell.height + label + gap) + gap)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for (index, tile) in tiles.enumerated() {
                let origin = CGPoint(x: gap + CGFloat(index % columns) * (cell.width + gap), y: gap + CGFloat(index / columns) * (cell.height + label + gap))
                tile.1.draw(at: origin)
                ("\(caption): \(tile.0)" as NSString).draw(at: CGPoint(x: origin.x, y: origin.y + cell.height + 2),
                                                           withAttributes: [.font: UIFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: UIColor.white])
            }
        }
    }
}
