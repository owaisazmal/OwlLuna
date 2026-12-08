import XCTest
import PencilKit
@testable import OwlLuna

/// Selecting several pages: the ticks, where a bunch of pages goes, and what the notebook and the editor do with a bunch.
@MainActor
final class PageSelectionTests: XCTestCase {
    private let portrait = CGSize(width: 834, height: 1194)

    override func setUp() async throws {
        let saved = UserDefaults.standard.object(forKey: SettingsKey.pageFlow)
        addTeardownBlock { UserDefaults.standard.set(saved, forKey: SettingsKey.pageFlow) }
    }

    private func ids(_ count: Int) -> [UUID] { (0..<count).map { _ in UUID() } }

    // MARK: Ticks

    func testTogglingTicksAndUnticksAndTheAnchorIsThePageTickedLast() {
        let p = ids(5)
        var selection = PageSelection()
        XCTAssertTrue(selection.isEmpty)
        selection.toggle(p[1])
        selection.toggle(p[3])
        XCTAssertEqual(selection.ids, [p[1], p[3]])
        XCTAssertEqual(selection.count, 2)
        XCTAssertEqual(selection.anchor, p[3])
        XCTAssertTrue(selection.contains(p[1]))
        XCTAssertFalse(selection.contains(p[0]))

        selection.toggle(p[1])
        XCTAssertEqual(selection.ids, [p[3]])
        XCTAssertEqual(selection.anchor, p[3], "unticking another page leaves the anchor")
        selection.toggle(p[3])
        XCTAssertTrue(selection.isEmpty)
        XCTAssertNil(selection.anchor, "unticking the anchor lets it go")

        XCTAssertEqual(PageSelection([p[0], p[0], p[2]]).count, 2)
        XCTAssertNil(PageSelection([p[0]]).anchor, "pages ticked together have no run to extend from")
    }

    func testExtendTicksTheRunFromTheAnchorForwardsAndBackwards() {
        let p = ids(8)
        var selection = PageSelection()
        selection.toggle(p[2])
        selection.extend(to: p[5], in: p)
        XCTAssertEqual(selection.ids, Set(p[2...5]))
        XCTAssertEqual(selection.anchor, p[5], "the next run starts where this one ended")

        selection.extend(to: p[7], in: p)
        XCTAssertEqual(selection.ids, Set(p[2...7]))
        selection.extend(to: p[6], in: p)
        XCTAssertEqual(selection.ids, Set(p[2...7]), "a run never unticks")
        XCTAssertEqual(selection.anchor, p[6])

        var backwards = PageSelection()
        backwards.toggle(p[6])
        backwards.extend(to: p[3], in: p)
        XCTAssertEqual(backwards.ids, Set(p[3...6]))
        XCTAssertEqual(backwards.anchor, p[3])
        backwards.extend(to: p[0], in: p)
        XCTAssertEqual(backwards.ids, Set(p[0...6]))

        var apart = PageSelection()
        apart.toggle(p[0])
        apart.toggle(p[1])
        apart.toggle(p[1])
        apart.toggle(p[6])
        apart.extend(to: p[4], in: p)
        XCTAssertEqual(apart.ids, Set([p[0]] + p[4...6]), "a run from the last page ticked leaves earlier ticks alone")
    }

    func testExtendWithNoAnchorTicksThePageAloneAndASomethingNotInTheListTicksNothing() {
        let p = ids(6)
        var selection = PageSelection()
        selection.extend(to: p[3], in: p)
        XCTAssertEqual(selection.ids, [p[3]])
        XCTAssertEqual(selection.anchor, p[3])

        var unticked = PageSelection()
        unticked.toggle(p[1])
        unticked.toggle(p[1])
        unticked.extend(to: p[4], in: p)
        XCTAssertEqual(unticked.ids, [p[4]], "with the anchor let go the run has no start")

        var gone = PageSelection()
        gone.toggle(UUID())
        gone.extend(to: p[2], in: p)
        XCTAssertTrue(gone.contains(p[2]))
        XCTAssertFalse(gone.contains(p[1]) || gone.contains(p[3]), "an anchor that is no longer a page starts no run")

        let before = selection
        selection.extend(to: UUID(), in: p)
        XCTAssertEqual(selection, before, "a page that isn't in the list changes nothing")
        var empty = PageSelection()
        empty.extend(to: p[0], in: [])
        XCTAssertTrue(empty.isEmpty)
    }

    func testSelectAllClearAndKeepOnly() {
        let p = ids(6)
        var selection = PageSelection()
        selection.toggle(p[1])
        selection.selectAll(p)
        XCTAssertEqual(selection.ids, Set(p))
        selection.clear()
        XCTAssertTrue(selection.isEmpty)
        XCTAssertNil(selection.anchor)

        selection.toggle(p[1])
        selection.toggle(p[2])
        selection.toggle(p[4])
        selection.keep(only: p)
        XCTAssertEqual(selection.ids, [p[1], p[2], p[4]])
        XCTAssertEqual(selection.anchor, p[4], "nothing was lost, so the anchor stays")
        selection.keep(only: Array(p[0...2]))
        XCTAssertEqual(selection.ids, [p[1], p[2]], "a deleted page leaves the ticks")
        XCTAssertNil(selection.anchor, "and the anchor with it")
        selection.keep(only: [])
        XCTAssertTrue(selection.isEmpty)
    }

    func testOrderedFollowsTheNotebookNotTheTicks() {
        let p = ids(6)
        var selection = PageSelection()
        for page in [p[4], p[1], p[3], UUID()] { selection.toggle(page) }
        XCTAssertEqual(selection.ordered(in: p), [p[1], p[3], p[4]])
        XCTAssertEqual(selection.ordered(in: p.reversed()), [p[4], p[3], p[1]])
        XCTAssertEqual(selection.ordered(in: []), [])
        XCTAssertEqual(PageSelection().ordered(in: p), [])
    }

    // MARK: Where pages go

    /// The order after a move, as positions in the notebook it started as.
    private func moved(_ lifted: [Int], toSlot slot: Int, of count: Int = 6) -> [Int] {
        let p = ids(count)
        return PageOrder.moving(Set(lifted.map { p[$0] }), toSlot: slot, in: p).map { p.firstIndex(of: $0)! }
    }

    func testPagesLiftedTogetherLandInTheGapAtTheSlotInTheirOwnOrder() {
        XCTAssertEqual(moved([1, 2], toSlot: 0), [1, 2, 0, 3, 4, 5], "slot 0 is before the first page")
        XCTAssertEqual(moved([1, 2], toSlot: 6), [0, 3, 4, 5, 1, 2], "slot count is after the last")
        XCTAssertEqual(moved([1, 2], toSlot: 4), [0, 3, 1, 2, 4, 5])
        XCTAssertEqual(moved([0], toSlot: 2), [1, 0, 2, 3, 4, 5], "slots are counted in the order before the move")
        XCTAssertEqual(moved([5], toSlot: 0), [5, 0, 1, 2, 3, 4])
        XCTAssertEqual(moved([0], toSlot: 6), [1, 2, 3, 4, 5, 0])
    }

    func testASlotInsideOrBesideTheLiftedRunLeavesTheOrderAlone() {
        let identity = Array(0..<6)
        for slot in 1...3 { XCTAssertEqual(moved([1, 2], toSlot: slot), identity, "slot \(slot)") }
        XCTAssertEqual(moved([0, 1], toSlot: 0), identity)
        XCTAssertEqual(moved([0, 1], toSlot: 1), identity)
        XCTAssertEqual(moved([4, 5], toSlot: 6), identity)
        XCTAssertEqual(moved([0, 1, 2, 3, 4, 5], toSlot: 3), identity, "every page lifted goes back as it was")
        XCTAssertEqual(moved([], toSlot: 3), identity)
        let p = ids(4)
        XCTAssertEqual(PageOrder.moving([UUID()], toSlot: 1, in: p), p, "a page that isn't there lifts nothing")
    }

    func testSlotsOutOfRangeClamp() {
        XCTAssertEqual(moved([2, 3], toSlot: -7), moved([2, 3], toSlot: 0))
        XCTAssertEqual(moved([2, 3], toSlot: 99), moved([2, 3], toSlot: 6))
        XCTAssertEqual(PageOrder.moving([], toSlot: 5, in: [UUID]()), [])
    }

    func testPagesThatAreNotNextToEachOtherComeTogetherInTheirOwnOrder() {
        XCTAssertEqual(moved([4, 1], toSlot: 3), [0, 2, 1, 4, 3, 5])
        XCTAssertEqual(moved([1, 4], toSlot: 0), [1, 4, 0, 2, 3, 5])
        XCTAssertEqual(moved([0, 2, 4], toSlot: 6), [1, 3, 5, 0, 2, 4])
        XCTAssertEqual(moved([0, 5], toSlot: 3), [1, 2, 0, 5, 3, 4])
        XCTAssertEqual(moved([1, 4], toSlot: 4), [0, 2, 3, 1, 4, 5], "a slot between them closes the gap")
    }

    func testDroppingOnAPageLandsAfterItWhenTheStackComesFromBeforeAndBeforeItOtherwise() {
        let p = ids(6)
        func dropped(_ lifted: [Int], on target: Int) -> [Int] {
            let set = Set(lifted.map { p[$0] })
            return PageOrder.moving(set, toSlot: PageOrder.slot(droppingOn: target, moving: set, in: p), in: p).map { p.firstIndex(of: $0)! }
        }
        XCTAssertEqual(dropped([1, 2], on: 4), [0, 3, 4, 1, 2, 5], "dragged forwards, after the page dropped on")
        XCTAssertEqual(dropped([3, 4], on: 1), [0, 3, 4, 1, 2, 5], "dragged backwards, before it")
        XCTAssertEqual(dropped([1, 4], on: 2), [0, 2, 1, 4, 3, 5])
        XCTAssertEqual(dropped([1, 2], on: 5), [0, 3, 4, 5, 1, 2])
        XCTAssertEqual(dropped([3, 4], on: 0), [3, 4, 0, 1, 2, 5])
        XCTAssertEqual(PageOrder.slot(droppingOn: 3, moving: [], in: p), 3, "with nothing lifted the drop is where it fell")
        XCTAssertEqual(PageOrder.slot(droppingOn: 3, moving: [p[3]], in: p), 3)
        XCTAssertEqual(dropped([3], on: 3), Array(0..<6), "one page dropped on itself stays")
    }

    func testOnePageDroppedOnAPageTakesItsPlaceAsMovePageAlwaysDid() {
        let p = ids(6)
        for source in p.indices {
            for target in p.indices {
                var expected = p
                expected.insert(expected.remove(at: source), at: target)
                let lifted: Set = [p[source]]
                let slot = PageOrder.slot(droppingOn: target, moving: lifted, in: p)
                XCTAssertEqual(PageOrder.moving(lifted, toSlot: slot, in: p), expected, "from \(source) to \(target)")
            }
        }
    }

    // MARK: Documents

    private func makeDocument(pages count: Int = 6, readOnly: Bool = false, root: StorageRoot? = nil) async throws -> NotebookDocument {
        let root = root ?? temporaryRoot(self)
        var manifest = NotebookManifest(title: "Pages", defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter),
                                        pages: (0..<count).map { _ in .template(.narrowRuled, color: .white, size: .letter) })
        let package = NotebookPackage(root: root, id: manifest.id)
        if readOnly {
            manifest.schemaVersion = 99
            try FileManager.default.createDirectory(at: package.url, withIntermediateDirectories: true)
            try ManifestCodec.encode(manifest).write(to: package.manifestURL)
        } else {
            try await package.create(manifest)
        }
        let document = try await NotebookDocument.open(manifest.id, root: root)
        document.undoManager.groupsByEvent = false
        document.saveDelay = .milliseconds(20)
        XCTAssertEqual(document.isReadOnly, readOnly)
        return document
    }

    private func ink(_ count: Int) -> PKDrawing {
        PKDrawing(strokes: (0..<count).map { dot(at: CGPoint(x: 60 + CGFloat($0) * 25, y: 80)) })
    }

    @discardableResult
    private func step<T>(_ document: NotebookDocument, _ action: () -> T) -> T {
        document.undoManager.beginUndoGrouping()
        defer { document.undoManager.endUndoGrouping() }
        return action()
    }

    @discardableResult
    private func step<T>(_ document: NotebookDocument, _ action: () async -> T) async -> T {
        document.undoManager.beginUndoGrouping()
        defer { document.undoManager.endUndoGrouping() }
        return await action()
    }

    /// Gives page `n` of the notebook `n + 1` strokes, and forgets the steps that took.
    private func drawOnEveryPage(_ document: NotebookDocument) async {
        for (index, page) in document.pages.enumerated() {
            _ = await document.ink(page.id)
            step(document) { document.canvasDidChangeInk(page.id, to: ink(index + 1)) }
        }
        document.undoManager.removeAllActions()
    }

    private func order(_ document: NotebookDocument) -> [UUID] { document.pages.map(\.id) }

    private func strokeCounts(_ ids: [UUID], in document: NotebookDocument) async -> [Int] {
        var counts: [Int] = []
        for id in ids { counts.append(await document.ink(id).strokes.count) }
        return counts
    }

    /// Lets the main actor run what is queued on it now, and no later work. Task.yield() comes back through the
    /// global pool, so on a busy machine an ink load started meanwhile can finish first.
    private func turnOfTheMainQueue() async {
        await withCheckedContinuation { continuation in DispatchQueue.main.async { continuation.resume() } }
    }

    func testMovePagesIsOneUndoStepAndInkBookmarksTagsAndLinksFollowTheirPages() async throws {
        let document = try await makeDocument()
        let original = order(document)
        await drawOnEveryPage(document)
        step(document) { document.setBookmark("Answers", forPage: original[1]) }
        step(document) { document.setTags([original[3]: ["exam"]]) }
        let link = PageLink(target: original[3])
        step(document) {
            document.updateItems(onPage: original[0], actionName: "Add Link") {
                $0.append(PageItem(content: .link(link), center: CGPoint(x: 100, y: 100), size: CGSize(width: 100, height: 30)))
            }
        }
        document.undoManager.removeAllActions()
        XCTAssertEqual(LinkTitles(pages: document.pages).title(for: link), "Page 4")

        let changed = step(document) { document.movePages([original[3], original[1]], toSlot: 6) }
        let expected = [0, 2, 4, 5, 1, 3].map { original[$0] }
        XCTAssertTrue(changed)
        XCTAssertEqual(order(document), expected, "the two go to the end in their own order")
        XCTAssertEqual(document.undoManager.undoActionName, "Move Pages")
        for (index, id) in original.enumerated() { XCTAssertEqual(document.loadedInk(id)?.strokes.count, index + 1, "ink of page \(index)") }
        XCTAssertEqual(document.pages[try XCTUnwrap(document.index(of: original[1]))].bookmark, "Answers")
        XCTAssertEqual(document.pages[try XCTUnwrap(document.index(of: original[3]))].tags, ["exam"])
        XCTAssertEqual(LinkTitles(pages: document.pages).title(for: link), "Page 6", "a link follows the page it opens")
        XCTAssertEqual(document.pages[0].items.first?.link, link)

        document.undoManager.undo()
        XCTAssertEqual(order(document), original, "one undo puts every page back")
        XCTAssertFalse(document.undoManager.canUndo)
        XCTAssertEqual(LinkTitles(pages: document.pages).title(for: link), "Page 4")
        document.undoManager.redo()
        XCTAssertEqual(order(document), expected, "one redo moves them again")
        XCTAssertFalse(document.undoManager.canRedo)
        XCTAssertEqual(document.undoManager.undoActionName, "Move Pages")
        document.undoManager.undo()
        document.undoManager.redo()
        document.undoManager.undo()
        XCTAssertEqual(order(document), original)
        for (index, id) in original.enumerated() { XCTAssertEqual(document.loadedInk(id)?.strokes.count, index + 1) }
    }

    func testMovingOnePageThroughMovePagesIsNamedForOnePage() async throws {
        let document = try await makeDocument()
        let original = order(document)
        XCTAssertTrue(step(document) { document.movePages([original[0]], toSlot: 3) })
        XCTAssertEqual(order(document), [1, 2, 0, 3, 4, 5].map { original[$0] })
        XCTAssertEqual(document.undoManager.undoActionName, "Move Page")
    }

    func testMovePagesThatChangeNothingRegisterNoUndoStep() async throws {
        let document = try await makeDocument()
        let original = order(document)
        let registrations = document.undoManager.registrations
        let attempts: [([UUID], Int)] = [([original[1], original[2]], 1), ([original[1], original[2]], 2), ([original[1], original[2]], 3),
                                          ([], 2), ([UUID()], 0), (original, 3), ([original[5]], 6), ([original[0]], -4), ([original[0]], 1)]
        for (ids, slot) in attempts {
            XCTAssertFalse(step(document) { document.movePages(ids, toSlot: slot) }, "\(ids.count) pages to slot \(slot)")
        }
        XCTAssertEqual(order(document), original)
        XCTAssertEqual(document.undoManager.registrations, registrations, "nothing was registered")
        XCTAssertFalse(document.hasUnsavedChanges, "and nothing is left to save")
    }

    func testAReadOnlyNotebookRefusesToMoveDuplicateTagOrDeleteSeveralPages() async throws {
        let document = try await makeDocument(readOnly: true)
        let original = order(document)
        XCTAssertFalse(document.movePages([original[0], original[1]], toSlot: 6))
        let position = await document.duplicatePages([original[0], original[1]])
        XCTAssertNil(position)
        document.setTags([original[0]: ["x"], original[1]: ["x"]])
        document.removePages([original[0], original[1]])
        document.editTags(TagEdit(adding: ["x"]), forPages: original)
        XCTAssertEqual(order(document), original)
        XCTAssertTrue(document.pages.allSatisfy { $0.tags.isEmpty })
        XCTAssertFalse(document.undoManager.canUndo)
    }

    func testMoveUndoAndRedoStillWorkAfterOtherPagesCameAndWent() async throws {
        let document = try await makeDocument()
        let original = order(document)
        step(document) { document.movePages([original[1], original[2]], toSlot: 6) }
        let inserted = NotebookPage.template(.grid, color: .white, size: .letter)
        step(document) { document.insertPages([inserted], at: 1) }
        step(document) { document.removePages([original[4]]) }
        let final = order(document)
        XCTAssertEqual(final, [original[0], inserted.id, original[3], original[5], original[1], original[2]])

        document.undoManager.undo()
        XCTAssertEqual(order(document), [original[0], inserted.id, original[3], original[4], original[5], original[1], original[2]])
        document.undoManager.undo()
        document.undoManager.undo()
        XCTAssertEqual(order(document), original, "the move undoes last, to the notebook as it was before")
        document.undoManager.redo()
        XCTAssertEqual(order(document), [original[0], original[3], original[4], original[5], original[1], original[2]])
        document.undoManager.redo()
        document.undoManager.redo()
        XCTAssertEqual(order(document), final, "and redo comes back through the same steps")
        XCTAssertFalse(document.undoManager.canRedo)
    }

    func testAnUndoThatMeetsPagesItDoesNotKnowKeepsThemAtTheEnd() async throws {
        let document = try await makeDocument(pages: 4)
        let original = order(document)
        step(document) { document.movePages([original[0]], toSlot: 4) }
        let stray = NotebookPage.template(.grid, color: .white, size: .letter)
        document.applyLibraryChange { $0.pages.insert(stray, at: 1) }
        document.undoManager.undo()
        XCTAssertEqual(Set(order(document)), Set(original + [stray.id]), "no page is lost")
        XCTAssertEqual(order(document).filter { original.contains($0) }, original, "the pages it knows are back in order")
        XCTAssertTrue(document.undoManager.canRedo)
    }

    // MARK: Duplicating

    func testDuplicatePagesStandTogetherAfterTheLastChosenPageEachWithItsInk() async throws {
        let document = try await makeDocument()
        let original = order(document)
        await drawOnEveryPage(document)
        step(document) { document.canvasDidChangeInk(original[2], to: PKDrawing()) }
        step(document) { document.setBookmark("Answers", forPage: original[1]) }
        step(document) { document.setTags([original[4]: ["exam"]]) }
        document.undoManager.removeAllActions()

        let position = await step(document) { await document.duplicatePages([original[4], original[1], original[2]]) }
        XCTAssertEqual(position, 5, "where the first copy went")
        let pages = order(document)
        XCTAssertEqual(pages.count, 9)
        XCTAssertEqual(Array(pages[0...4]), Array(original[0...4]))
        XCTAssertEqual(pages[8], original[5], "the page after the last chosen one stays after the copies")
        let copies = Array(pages[5...7])
        XCTAssertTrue(Set(copies).isDisjoint(with: original))
        XCTAssertEqual(document.undoManager.undoActionName, "Duplicate Pages")
        let counts = await strokeCounts(copies, in: document)
        XCTAssertEqual(counts, [2, 0, 5], "in page order, each with its own ink, whatever order they were chosen in")
        XCTAssertNil(document.pages[5].bookmark, "a bookmark stays with its page")
        XCTAssertEqual(document.pages[1].bookmark, "Answers")
        XCTAssertEqual(document.pages[7].tags, ["exam"])
        XCTAssertEqual(document.pages[5].template, document.pages[1].template)
        for (index, id) in original.enumerated() { XCTAssertEqual(document.loadedInk(id)?.strokes.count, index == 2 ? 0 : index + 1, "the originals keep theirs") }

        document.undoManager.undo()
        XCTAssertEqual(order(document), original, "one undo takes every copy away")
        XCTAssertFalse(document.undoManager.canUndo)
        document.undoManager.redo()
        XCTAssertEqual(Array(order(document)[5...7]), copies, "and one redo brings the same copies back")
    }

    func testDuplicatedInkIsSavedWithTheCopiesAndComesBackWhenTheNotebookIsOpenedAgain() async throws {
        let root = temporaryRoot(self)
        let document = try await makeDocument(pages: 4, root: root)
        let original = order(document)
        await drawOnEveryPage(document)
        let position = await step(document) { await document.duplicatePages([original[3], original[1]]) }
        XCTAssertEqual(position, 4)
        let copies = Array(order(document)[4...5])
        let saved = await document.flush()
        XCTAssertTrue(saved)

        let reopened = try await NotebookDocument.open(document.id, root: root)
        XCTAssertEqual(order(reopened), order(document))
        let counts = await strokeCounts(copies, in: reopened)
        XCTAssertEqual(counts, [2, 4])
    }

    func testDuplicatingOnePageThroughDuplicatePagesIsNamedForOnePage() async throws {
        let document = try await makeDocument()
        let original = order(document)
        let position = await step(document) { await document.duplicatePages([original[5]]) }
        XCTAssertEqual(position, 6)
        XCTAssertEqual(document.pages.count, 7)
        XCTAssertEqual(document.undoManager.undoActionName, "Duplicate Page")

        let registrations = document.undoManager.registrations
        let none = await step(document) { await document.duplicatePages([UUID()]) }
        XCTAssertNil(none)
        let empty = await step(document) { await document.duplicatePages([]) }
        XCTAssertNil(empty)
        XCTAssertEqual(document.undoManager.registrations, registrations)
    }

    func testAChosenPageDeletedWhileTheInkOfOthersLoadsIsNotCopied() async throws {
        let root = temporaryRoot(self)
        let id = try await V2StressFixture.write(pages: 6, strokes: { _ in 4 }, root: root)
        let document = try await NotebookDocument.open(id, root: root)
        let original = order(document)
        XCTAssertNil(document.loadedInk(original[1]), "the ink is still on disk")

        let first = Task { await document.duplicatePages([original[1], original[3], original[4]]) }
        await turnOfTheMainQueue()
        document.removePages([original[3]])
        let position = await first.value
        XCTAssertEqual(position, 4, "after the last chosen page that is still there")
        XCTAssertEqual(document.pages.count, 7)
        XCTAssertEqual(Array(order(document)[0...3]), [original[0], original[1], original[2], original[4]])
        let copies = Array(order(document)[4...5])
        XCTAssertEqual(order(document)[6], original[5])
        let counts = await strokeCounts(copies, in: document)
        XCTAssertEqual(counts, [4, 4], "copies of the two pages that stayed")

        XCTAssertNil(document.loadedInk(original[2]))
        let second = Task { await document.duplicatePages([original[1], original[2]]) }
        await turnOfTheMainQueue()
        document.removePages([original[1], original[2]])
        let gone = await second.value
        XCTAssertNil(gone, "with every chosen page deleted there is nothing to copy")
        XCTAssertEqual(document.pages.count, 5)
    }

    func testAChosenPageChangedWhileTheInkOfOthersLoadsIsCopiedAsItIsNow() async throws {
        let root = temporaryRoot(self)
        let id = try await V2StressFixture.write(pages: 4, strokes: { _ in 4 }, root: root)
        let document = try await NotebookDocument.open(id, root: root)
        let original = order(document)

        let task = Task { await document.duplicatePages([original[0], original[2]]) }
        await turnOfTheMainQueue()
        document.setTags([original[2]: ["late"]])
        document.setPaper(template: .dotted, color: .yellow, forPage: original[0])
        let position = await task.value
        XCTAssertEqual(position, 3)
        XCTAssertEqual(document.pages[3].template, .dotted, "the copy is of the page as it stands when the copies are made")
        XCTAssertEqual(document.pages[3].paperColor, .yellow)
        XCTAssertEqual(document.pages[4].tags, ["late"])
    }

    // MARK: Deleting

    func testDeletingEveryPageLeavesOneBlankPageAndUndoBringsAllBackInOrder() async throws {
        let document = try await makeDocument()
        let original = order(document)
        await drawOnEveryPage(document)

        step(document) { document.removePages(original.reversed()) }
        XCTAssertEqual(document.pages.count, 1)
        let blank = document.pages[0]
        XCTAssertFalse(original.contains(blank.id))
        XCTAssertEqual(document.undoManager.undoActionName, "Delete Page")
        document.undoManager.undo()
        XCTAssertEqual(order(document), original)
        for (index, id) in original.enumerated() { XCTAssertEqual(document.loadedInk(id)?.strokes.count, index + 1) }
        document.undoManager.redo()
        XCTAssertEqual(order(document), [blank.id], "redo leaves the same blank page")
        document.undoManager.undo()
        XCTAssertEqual(order(document), original)

        step(document) { document.removePages([original[4], original[1], original[2]]) }
        XCTAssertEqual(order(document), [original[0], original[3], original[5]])
        document.undoManager.undo()
        XCTAssertEqual(order(document), original, "pages come back to where they were whatever order they were named in")
        XCTAssertFalse(document.undoManager.canUndo)
    }

    func testDeletingHalfOfSixHundredPagesIsQuickAndUndoPutsThemBack() async throws {
        let document = try await makeDocument(pages: 600)
        let original = order(document)
        let odd = original.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)

        var start = CFAbsoluteTimeGetCurrent()
        step(document) { document.removePages(odd) }
        let deleting = (CFAbsoluteTimeGetCurrent() - start) * 1000
        XCTAssertEqual(order(document), original.enumerated().filter { $0.offset % 2 == 0 }.map(\.element))
        start = CFAbsoluteTimeGetCurrent()
        document.undoManager.undo()
        let undoing = (CFAbsoluteTimeGetCurrent() - start) * 1000
        XCTAssertEqual(order(document), original)
        print("PERF pages delete 300 of 600: \(String(format: "%.1f", deleting)) ms, undo \(String(format: "%.1f", undoing)) ms")
        XCTAssertLessThan(deleting, 1500)
        XCTAssertLessThan(undoing, 1500)
    }

    func testDeletingHalfOfSixHundredPagesUnderTheEditorIsQuickAndKeepsTheNextPageOnShow() async throws {
        let pages = (0..<600).map { _ in letter() }
        let (session, controller) = try await open(pages, flow: .continuous, at: 300)
        let document = session.document, p = pages.map(\.id)
        let even = p.enumerated().filter { $0.offset % 2 == 0 }.map(\.element)

        var start = CFAbsoluteTimeGetCurrent()
        step(document) { document.removePages(even) }
        let deleting = (CFAbsoluteTimeGetCurrent() - start) * 1000
        XCTAssertEqual(document.pages.count, 300)
        assertShowing(p[301], session, controller, "the page on show was among those deleted")
        start = CFAbsoluteTimeGetCurrent()
        document.undoManager.undo()
        let undoing = (CFAbsoluteTimeGetCurrent() - start) * 1000
        XCTAssertEqual(order(document), p)
        assertShowing(p[301], session, controller, "and stays when they come back")
        print("PERF pages under the editor, delete 300 of 600: \(String(format: "%.1f", deleting)) ms, undo \(String(format: "%.1f", undoing)) ms")
        XCTAssertLessThan(deleting, 2000)
        XCTAssertLessThan(undoing, 2000)
    }

    // MARK: Tags

    func testTagsSetOnSeveralPagesAreOneUndoStepAndPagesNotNamedKeepTheirs() async throws {
        let document = try await makeDocument()
        let p = order(document)
        step(document) { document.setTags([p[0]: ["a"], p[1]: ["a", "b"], p[3]: ["c"]]) }
        document.undoManager.removeAllActions()

        step(document) { document.editTags(TagEdit(adding: ["x"], removing: ["a"]), forPages: [p[0], p[1], p[2]]) }
        XCTAssertEqual(document.pages[0].tags, ["x"])
        XCTAssertEqual(document.pages[1].tags, ["b", "x"], "each keeps the other tags it has")
        XCTAssertEqual(document.pages[2].tags, ["x"])
        XCTAssertEqual(document.pages[3].tags, ["c"], "a page that wasn't named is left alone")
        XCTAssertEqual(document.undoManager.undoActionName, "Tag Pages")
        document.undoManager.undo()
        XCTAssertEqual(document.pages.map(\.tags), [["a"], ["a", "b"], [], ["c"], [], []])
        XCTAssertFalse(document.undoManager.canUndo, "one undo for every page")
        document.undoManager.redo()
        XCTAssertEqual(document.pages.map(\.tags), [["x"], ["b", "x"], ["x"], ["c"], [], []])
        XCTAssertFalse(document.undoManager.canRedo)
    }

    func testTagsOnlySomeOfThePagesHadStayWhereTheyWere() async throws {
        let document = try await makeDocument()
        let p = order(document)
        step(document) { document.setTags([p[0]: ["a"], p[1]: ["a", "b"]]) }
        document.undoManager.removeAllActions()

        let chosen = [p[0], p[1], p[2]]
        let shared = TagEdit.shared(chosen.map { id in document.pages[document.index(of: id)!].tags })
        XCTAssertEqual(shared.common, [])
        XCTAssertEqual(shared.mixed, ["a", "b"])
        step(document) { document.editTags(TagEdit(before: shared, tags: ["x"], stillMixed: ["a", "b"]), forPages: chosen) }
        XCTAssertEqual(document.pages.prefix(3).map(\.tags), [["a", "x"], ["a", "b", "x"], ["x"]], "the sheet added one tag and left the mixed ones")
        document.undoManager.undo()
        step(document) { document.editTags(TagEdit(before: shared, tags: [], stillMixed: ["a"]), forPages: chosen) }
        XCTAssertEqual(document.pages.prefix(3).map(\.tags), [["a"], ["a"], []], "b, taken off the list, goes from the page that had it")
    }

    func testTaggingThatChangesNothingRegistersNoUndoStep() async throws {
        let document = try await makeDocument()
        let p = order(document)
        step(document) { document.setTags([p[0]: ["a"], p[1]: ["a", "b"]]) }
        document.undoManager.removeAllActions()
        let registrations = document.undoManager.registrations

        step(document) { document.editTags(TagEdit(), forPages: p) }
        step(document) { document.editTags(TagEdit(adding: ["a"]), forPages: [p[0]]) }
        step(document) { document.editTags(TagEdit(removing: ["zzz"]), forPages: p) }
        step(document) { document.editTags(TagEdit(adding: ["A"]), forPages: [p[0], p[1]]) }
        step(document) { document.editTags(TagEdit(adding: ["x"]), forPages: [UUID()]) }
        step(document) { document.editTags(TagEdit(adding: ["x"]), forPages: []) }
        step(document) { document.setTags([p[0]: ["a"], p[1]: ["b", "a"], UUID(): ["q"]]) }
        step(document) { document.setTags([:]) }
        XCTAssertEqual(document.undoManager.registrations, registrations)
        XCTAssertEqual(document.pages.prefix(2).map(\.tags), [["a"], ["a", "b"]])
    }

    func testThePagesTagTargetNamesItsPagesInOrder() {
        let p = ids(3)
        XCTAssertEqual(TagTarget.pages(p).id, p.map(\.uuidString).joined(separator: ","))
        XCTAssertNotEqual(TagTarget.pages(p), TagTarget.pages(p.reversed()))
    }

    // MARK: What the editor shows

    private func letter() -> NotebookPage { .template(.narrowRuled, color: .white, size: .letter) }

    private func open(_ pages: [NotebookPage], flow: PageFlow, at page: Int) async throws -> (EditorSession, PageStackController) {
        UserDefaults.standard.set(flow.rawValue, forKey: SettingsKey.pageFlow)
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Shown", defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter), pages: pages)
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        document.undoManager.groupsByEvent = false
        let session = EditorSession(document: document, initialPageID: pages[page].id)
        XCTAssertEqual(session.pageFlow, flow)
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: portrait)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in window.isHidden = true }
        controller.view.layoutIfNeeded()
        for _ in 0..<100 where controller.canvas(forPage: page)?.isLoaded != true { try? await Task.sleep(for: .seconds(0.05)) }
        XCTAssertEqual(session.currentPage, page, "\(flow): the notebook opens on its page")
        XCTAssertEqual(controller.currentPage, page, "\(flow): and shows it")
        return (session, controller)
    }

    private let flows: [PageFlow] = [.continuous, .single]

    /// Both the editor's own page number and the page the stack shows are on `expected`, which is a page of `document`.
    private func assertShowing(_ expected: UUID, _ session: EditorSession, _ controller: PageStackController, _ message: String, line: UInt = #line) {
        let document = session.document
        XCTAssertEqual(session.currentPage, document.index(of: expected), "\(message): the editor's page number", line: line)
        XCTAssertEqual(controller.currentPage, document.index(of: expected), "\(message): the page on show", line: line)
    }

    func testThePageOnShowStaysOnShowWhenItIsMovedWithOthers() async throws {
        for flow in flows {
            let pages = (0..<8).map { _ in letter() }
            let (session, controller) = try await open(pages, flow: flow, at: 3)
            let document = session.document, p = pages.map(\.id)

            XCTAssertTrue(step(document) { document.movePages([p[1], p[3], p[5]], toSlot: 8) })
            XCTAssertEqual(document.index(of: p[3]), 6)
            assertShowing(p[3], session, controller, "\(flow) moved to the end with two others")
            step(document) { document.movePages([p[3], p[7]], toSlot: 0) }
            assertShowing(p[3], session, controller, "\(flow) moved to the start")
            XCTAssertEqual(session.currentPage, 1, "behind page 8, which was lifted with it and comes first")
            document.undoManager.undo()
            document.undoManager.undo()
            XCTAssertEqual(order(document), p)
            assertShowing(p[3], session, controller, "\(flow) after the undo")
            XCTAssertEqual(session.currentPage, 3)

            step(document) { document.movePage(from: 3, to: 6) }
            assertShowing(p[3], session, controller, "\(flow) moved alone")
            XCTAssertEqual(session.currentPage, 6)
        }
    }

    func testThePageOnShowStaysOnShowWhenPagesBeforeItGoOrMoveAfterIt() async throws {
        for flow in flows {
            let pages = (0..<8).map { _ in letter() }
            let (session, controller) = try await open(pages, flow: flow, at: 5)
            let document = session.document, p = pages.map(\.id)

            step(document) { document.removePages([p[0], p[1], p[2]]) }
            XCTAssertEqual(session.currentPage, 2)
            assertShowing(p[5], session, controller, "\(flow) three pages before it deleted")
            document.undoManager.undo()
            assertShowing(p[5], session, controller, "\(flow) and brought back")
            XCTAssertEqual(session.currentPage, 5)

            step(document) { document.movePages([p[0], p[2], p[4]], toSlot: 8) }
            XCTAssertEqual(session.currentPage, 2)
            assertShowing(p[5], session, controller, "\(flow) three pages before it moved after it")
            step(document) { document.movePages([p[6], p[7]], toSlot: 0) }
            assertShowing(p[5], session, controller, "\(flow) two pages after it moved before it")
            XCTAssertEqual(session.currentPage, 4)
        }
    }

    func testDeletingThePageOnShowWithOthersShowsTheNearestPageAfterItElseTheOneBefore() async throws {
        let cases: [(shown: Int, deleted: [Int], shows: Int, note: String)] = [
            (3, [2, 3, 4], 5, "the page after the run"),
            (3, [0, 1, 3], 4, "the page just after it, some before it deleted"),
            (3, [0, 3, 5], 4, "the nearest page after it that stays"),
            (3, [3, 4, 5], 6, "past a run of deleted pages after it"),
            (5, [5, 6, 7], 4, "nothing after it, so the one before"),
            (5, [4, 5, 7], 6, "the one after, the one before it deleted too"),
            (7, [3, 5, 6, 7], 4, "the last page deleted with others before it"),
            (0, [0, 1], 2, "the first page deleted"),
        ]
        for flow in flows {
            for item in cases {
                let pages = (0..<8).map { _ in letter() }
                let (session, controller) = try await open(pages, flow: flow, at: item.shown)
                let document = session.document, p = pages.map(\.id)
                step(document) { document.removePages(item.deleted.map { p[$0] }) }
                assertShowing(p[item.shows], session, controller, "\(flow) \(item.note)")
            }
        }
    }

    func testDeletingEveryPageShowsTheBlankPageThatTakesTheirPlace() async throws {
        for flow in flows {
            let pages = (0..<5).map { _ in letter() }
            let (session, controller) = try await open(pages, flow: flow, at: 3)
            let document = session.document
            step(document) { document.removePages(pages.map(\.id)) }
            XCTAssertEqual(document.pages.count, 1)
            XCTAssertEqual(session.currentPage, 0, "\(flow)")
            XCTAssertEqual(controller.currentPage, 0, "\(flow)")
            document.undoManager.undo()
            XCTAssertEqual(document.pages.count, 5)
            XCTAssertTrue((0..<5).contains(session.currentPage), "\(flow): after the undo the page on show is one that exists")
            XCTAssertEqual(session.currentPage, controller.currentPage, "\(flow)")
        }
    }

    func testDeletingTheWhiteboardOnShowWithOthersShowsTheNearestPageAfterIt() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let pages = [letter(), letter(), letter(), board, letter(), letter()]
        for flow in flows {
            let (session, controller) = try await open(pages, flow: flow, at: 1)
            let document = session.document, p = pages.map(\.id)
            session.go(to: 3, animated: false)
            XCTAssertEqual(controller.openBoardID, board.id)
            step(document) { document.removePages([p[0], p[1], p[3]]) }
            XCTAssertNil(controller.openBoardID, "\(flow)")
            assertShowing(p[4], session, controller, "\(flow) the board and two pages before it deleted")
        }
    }

    func testDeletingThePageOnShowLeavesAWhiteboardAfterItClosed() async throws {
        let board = NotebookPage.board(template: .dotted, color: .white)
        let pages = [letter(), letter(), board, letter()]
        for flow in flows {
            let (session, controller) = try await open(pages, flow: flow, at: 1)
            let document = session.document, p = pages.map(\.id)
            step(document) { document.removePages([p[1]]) }
            XCTAssertNil(controller.openBoardID, "\(flow): the board that takes the page's place stays a card among the pages")
            assertShowing(board.id, session, controller, "\(flow) the page before a board deleted")
        }
    }

    func testDeletingTheLastPagesOnShowWithOthersShowsTheOneBefore() async throws {
        for flow in flows {
            let pages = (0..<6).map { _ in letter() }
            let (session, controller) = try await open(pages, flow: flow, at: 5)
            let document = session.document, p = pages.map(\.id)
            step(document) { document.removePages([p[1], p[3], p[5]]) }
            assertShowing(p[4], session, controller, "\(flow) the last page and two others deleted")
        }
    }

    func testPagesOfDifferentHeightsKeepTheOneOnShowOnShow() async throws {
        var tall = letter()
        tall.size = CGSize(width: 612, height: 1400)
        var short = letter()
        short.size = CGSize(width: 612, height: 300)
        let pages = [letter(), short, tall, letter(), short, tall, letter()]
        let (session, controller) = try await open(pages, flow: .continuous, at: 3)
        let document = session.document, p = pages.map(\.id)
        step(document) { document.movePages([p[0], p[2]], toSlot: 7) }
        assertShowing(p[3], session, controller, "moved with others among pages of other heights")
        step(document) { document.removePages([p[3], p[4], p[5]]) }
        assertShowing(p[6], session, controller, "deleted with others, the next page that stays shows")
    }
}
