import XCTest
@testable import OwlLuna

@MainActor
final class AddPageBeforeTests: XCTestCase {
    private func makeDocument(_ pages: [NotebookPage]) async throws -> NotebookDocument {
        let root = temporaryRoot(self), id = UUID()
        let package = NotebookPackage(root: root, id: id)
        let manifest = NotebookManifest(id: id, title: "Before", defaults: PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter),
                                        pages: pages)
        try await package.create(manifest)
        let document = try await NotebookDocument.open(id, root: root)
        document.saveDelay = .milliseconds(20)
        document.undoManager.groupsByEvent = false
        return document
    }

    private func step(_ document: NotebookDocument, _ action: () -> Void) {
        document.undoManager.beginUndoGrouping()
        action()
        document.undoManager.endUndoGrouping()
    }

    func testAddsAPageLikeTheCurrentOneInFrontOfItAndMakesItCurrent() async throws {
        let pages = [NotebookPage.template(.narrowRuled, color: .white, size: .letter), .template(.grid, color: .kraft, size: .a5),
                     .template(.dotted, color: .sage, size: .a4)]
        let document = try await makeDocument(pages)
        let session = EditorSession(document: document)
        step(document) { session.addPage(before: 1) }
        XCTAssertEqual(document.pages.count, 4)
        XCTAssertEqual(document.pages[1].template, .grid)
        XCTAssertEqual(document.pages[1].paperColor, .kraft)
        XCTAssertEqual(document.pages[1].size, PageSize.a5.points)
        XCTAssertFalse(pages.map(\.id).contains(document.pages[1].id))
        XCTAssertEqual(document.pages.map(\.id).filter { $0 != document.pages[1].id }, pages.map(\.id), "the others keep their order")
        XCTAssertEqual(session.currentPage, 1)
        XCTAssertEqual(document.undoManager.undoActionName, "Add Page")

        document.undoManager.undo()
        XCTAssertEqual(document.pages.map(\.id), pages.map(\.id), "one Undo takes the page away")
    }

    func testAddsInFrontOfTheFirstPage() async throws {
        let pages = [NotebookPage.template(.grid, color: .chalkboard, size: .a4), .template(.narrowRuled, color: .white, size: .letter)]
        let document = try await makeDocument(pages)
        let session = EditorSession(document: document)
        step(document) { session.addPage(before: 0) }
        XCTAssertEqual(document.pages.count, 3)
        XCTAssertEqual(document.pages[0].template, .grid)
        XCTAssertEqual(document.pages[0].paperColor, .chalkboard)
        XCTAssertEqual(document.pages[1].id, pages[0].id)
        XCTAssertEqual(session.currentPage, 0)
    }

    func testInFrontOfAWhiteboardItTakesTheNotebooksPaper() async throws {
        let pages = [NotebookPage.template(.dotted, color: .sage, size: .a4), .board(template: .grid, color: .chalkboard)]
        let document = try await makeDocument(pages)
        let session = EditorSession(document: document)
        step(document) { session.addPage(before: 1) }
        XCTAssertEqual(document.pages.count, 3)
        XCTAssertFalse(document.pages[1].isBoard)
        XCTAssertEqual(document.pages[1].template, .narrowRuled)
        XCTAssertEqual(document.pages[1].paperColor, .white)
        XCTAssertTrue(document.pages[2].isBoard)
        XCTAssertEqual(session.currentPage, 1)
    }
}
