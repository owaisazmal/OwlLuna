import XCTest
import SwiftData
import SwiftUI
@testable import OwlLuna

/// Words misread by a letter or two, as handwriting often is, are still found when nothing has them exactly.
@MainActor
final class NearSearchTests: XCTestCase {
    private var container: ModelContainer?
    private let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)

    private func makeStore() throws -> LibraryStore {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        self.container = container
        return LibraryStore(root: temporaryRoot(self), context: container.mainContext)
    }

    private func makeNotebook(_ title: String, pages texts: [String], in store: LibraryStore) async throws -> NotebookManifest {
        let manifest = NotebookManifest(title: title, defaults: paper, pages: texts.map { _ in paper.newPage() })
        let package = NotebookPackage(root: store.root, id: manifest.id)
        try await package.create(manifest)
        store.index(manifest)
        for (page, text) in zip(manifest.pages, texts) { try await package.writeText("#ink:none\n" + text, pageID: page.id) }
        store.updateSearchText(LibraryIndex.searchText(in: package.textDirectory), for: manifest.id)
        return manifest
    }

    private func near(_ term: String, _ text: String) -> [String] {
        NearText.ranges(of: term, in: text).map { String(text[$0]) }
    }

    func testLongerWordsMayBeALetterOrTwoOff() {
        XCTAssertEqual(NearText.allowance(for: "cell"), 0)
        XCTAssertEqual(NearText.allowance(for: "Aufsatz"), 1)
        XCTAssertEqual(NearText.allowance(for: "Zellkern"), 2)
        XCTAssertEqual(NearText.allowance(for: "l'été!"), 0, "only letters and digits count")
        XCTAssertEqual(NearText.allowance(for: "cafe\u{301}"), 0, "a mark on a letter isn't one")

        XCTAssertTrue(NearText.contains("Zellkern", in: "der Zellhern steuert"), "a letter read as another")
        XCTAssertTrue(NearText.contains("Zellkern", in: "der Zelken steuert"), "two letters missed")
        XCTAssertTrue(NearText.contains("Valjean", in: "Jean Valean vole"), "one missed")
        XCTAssertFalse(NearText.contains("Aufsatz", in: "ein Aysatz"), "two off is too many for seven letters")
        XCTAssertFalse(NearText.contains("cell", in: "the cull"), "short words only exactly")
        XCTAssertTrue(NearText.contains("MAGNÉSIUM", in: "le magnesiun"), "case and accents set aside")
        XCTAssertFalse(NearText.contains("kleinste Einheit", in: "die kleinste\nEinheit"), "never over a line break")
        XCTAssertTrue(NearText.contains("kleinste Einheit", in: "die Pleinste Einheit"))
        XCTAssertTrue(NearText.contains("Maße", in: "die Masse"), "ß is ss")
        XCTAssertTrue(NearText.contains("fit", in: "\u{FB01}t and well"), "a ligature is its letters")
    }

    func testANearMatchIsAWholeWordNotAPieceOfOne() {
        XCTAssertFalse(NearText.contains("zebra", in: "linear algebra"))
        XCTAssertFalse(NearText.contains("steak", in: "instead of"))
        XCTAssertFalse(NearText.contains("trees", in: "down the street"))
        XCTAssertTrue(NearText.contains("Zellkern", in: "der Zellhern."), "a misread word")
        XCTAssertTrue(NearText.contains("Zellkern", in: "die Zellherns"), "with its ending")
        XCTAssertTrue(NearText.contains("Zellkern", in: "der Zell kern"), "read as two words")
        XCTAssertTrue(NearText.contains("gebra", in: "linear algebra"), "exactly, anywhere, as the plain search finds it")
        XCTAssertTrue(NearText.contains("细胞核分裂", in: "关于细胞核分列的研究"), "scripts without spaces have an edge at every letter")
        XCTAssertTrue(near("zebra", "linear algebra").isEmpty)
        XCTAssertTrue(near("trees", "down the street").isEmpty)
        XCTAssertEqual(near("Zellkern", "die Zellherns und der Zellhern"), ["Zellherns", "Zellhern"])
        XCTAssertEqual(near("Strasse", "in der Straße und der Strase"), ["Straße", "Strase"])
    }

    func testANearWordIsMarkedWhereItIs() {
        XCTAssertEqual(near("Zellkern", "Der Zellhern steuert die Zelle"), ["Zellhern"])
        XCTAssertEqual(near("Brücke", "über die Brüche und die Brucke"), ["Brüche", "Brucke"])
        XCTAssertEqual(near("magnésium", "Le magnésien brûle"), ["magnésien"])
        XCTAssertEqual(near("Valjean", "Valean\nValjean"), ["Valean", "Valjean"], "each line on its own")
        XCTAssertTrue(near("Zellkern", "nothing like it").isEmpty)
        let bridges = "über die Brüche und die Brucke"
        XCTAssertEqual(NearText.ranges(of: "Brücke", in: bridges, limit: 1).map { String(bridges[$0]) }, ["Brüche"], "only the first when asked")
        let marked = "Café ☕️ und der Zellhern"
        XCTAssertEqual(NearText.ranges(of: "zellkern", in: marked).map { String(marked[$0]) }, ["Zellhern"], "after letters of more than one byte")
    }

    func testANearSearchMatchesOnlyWhenAsked() {
        let text = "Der Zellhern steuert die Zelle"
        XCTAssertFalse(SearchQuery("zellkern").matches(text))
        XCTAssertTrue(SearchQuery("zellkern").nearly.matches(text))
        XCTAssertFalse(SearchQuery("zellkern zebra").nearly.matches(text), "every term still has to be there")
        XCTAssertTrue(SearchQuery("zellkern steuert").nearly.matches(text), "one exactly, one nearly")
        let long = String(repeating: "abcdefghij", count: 7)
        XCTAssertTrue(SearchQuery(long).nearly.matches("before \(long.uppercased()) after"), "a term too long to look for nearly is still found exactly")
        XCTAssertFalse(SearchQuery(long).nearly.matches("before \(long.dropLast()) after"))
        XCTAssertFalse(SearchQuery("cell").canBeNear)
        XCTAssertTrue(SearchQuery("cell nucleus").canBeNear)
        XCTAssertEqual(SearchQuery("zellkern").nearly.focus(in: text).map { String(text[$0]) }, "Zellhern")

        func marked(_ snippet: String, _ query: String, near: Bool) -> [String] {
            let text = PageSearch.highlighted(snippet, query: query, near: near)
            return text.runs.filter { $0[AttributeScopes.SwiftUIAttributes.BackgroundColorAttribute.self] != nil }.map { String(text[$0.range].characters) }
        }
        XCTAssertEqual(marked(text, "zellkern zelle", near: true), ["Zellhern", "Zelle"])
        XCTAssertEqual(marked(text, "zellkern zelle", near: false), ["Zelle"])
    }

    func testPagesAreListedNearlyOnlyWhenSearchedNearly() async throws {
        let store = try makeStore()
        let biology = try await makeNotebook("Biologie", pages: ["Der Zellhern steuert die Zelle", "Mitose und Meiose", "Der Zellkern teilt sich"], in: store)
        let history = try await makeNotebook("Geschichte", pages: ["Der Zelken ist rund", "Die Brüche über den Fluss"], in: store)

        let exact = await PageSearch.hits(for: "Zellkern", in: [history.id, biology.id], root: store.root)
        XCTAssertNil(exact.pages[history.id])
        XCTAssertEqual(exact.pages[biology.id]?.map(\.index), [2], "a page with the word exactly is all that's listed")
        XCTAssertEqual(exact.pages[biology.id]?.map(\.isNear), [false])

        let nearly = await PageSearch.hits(for: SearchQuery("Zellkern").nearly, in: [history.id, biology.id], root: store.root)
        XCTAssertEqual(nearly.pages[history.id]?.map(\.index), [0])
        XCTAssertEqual(nearly.pages[history.id]?.map(\.isNear), [true])
        XCTAssertEqual(nearly.pages[biology.id]?.map(\.index), [0, 2], "the word exactly counts nearly too")

        let bridge = await PageSearch.hits(for: SearchQuery("Brücke Fluss").nearly, in: [biology.id, history.id], root: store.root)
        XCTAssertNil(bridge.pages[biology.id], "no wrong pages")
        XCTAssertEqual(bridge.pages[history.id]?.map(\.index), [1])
        let short = await PageSearch.hits(for: SearchQuery("Zell").nearly, in: [history.id], root: store.root)
        XCTAssertNil(short.pages[history.id], "a short word is found only exactly")
    }

    func testTheLibraryIsSearchedNearlyOnlyWhenNothingFoundWouldBeShown() async throws {
        let store = try makeStore()
        let biology = try await makeNotebook("Biologie", pages: ["Die Biolagie der Zelle", "Der Zellkern teilt sich"], in: store)
        let history = try await makeNotebook("Geschichte", pages: ["Der Zelken ist rund"], in: store)
        let container = try XCTUnwrap(container)

        let named = await PageSearch.notebookIDs(matching: "Biologie", in: container) { found, _ in !found.isEmpty }
        XCTAssertEqual(named.ids, [biology.id])
        XCTAssertFalse(named.search.isNear)
        let pages = await PageSearch.hits(for: named.search, in: [biology.id], root: store.root)
        XCTAssertTrue(pages.pages.isEmpty, "a notebook found by its name lists no pages a letter or two off")

        let shown = await PageSearch.notebookIDs(matching: "Zellkern", in: container) { found, _ in !found.isEmpty }
        XCTAssertEqual(shown.ids, [biology.id])
        XCTAssertFalse(shown.search.isNear)
        let elsewhere = await PageSearch.notebookIDs(matching: "Zellkern", in: container) { found, _ in found.contains(history.id) }
        XCTAssertEqual(elsewhere.ids, [biology.id, history.id], "found only where the shelf doesn't show, it looks nearly")
        XCTAssertTrue(elsewhere.search.isNear)
    }

    func testNotebooksWithTheWordsNearlyAreFound() async throws {
        let store = try makeStore()
        let biology = try await makeNotebook("Biologie", pages: ["Der Zellhern steuert die Zelle"], in: store)
        let literature = try await makeNotebook("Littérature", pages: ["Jean Valean vole le pain"], in: store)
        _ = try await makeNotebook("Physik", pages: ["Die Kraft ist Masse mal Beschleunigung"], in: store)
        let photosynthesis = try await makeNotebook("Photosynthese", pages: ["Licht und Wasser"], in: store)
        let container = try XCTUnwrap(container)
        let context = ModelContext(container)
        XCTAssertEqual(PageSearch.nearNotebookIDs(matching: "Zellkern", in: context), [biology.id])
        XCTAssertEqual(PageSearch.nearNotebookIDs(matching: "valjean pain", in: context), [literature.id])
        XCTAssertEqual(PageSearch.nearNotebookIDs(matching: "Fotosynthese", in: context), [photosynthesis.id], "titles too")
        XCTAssertTrue(PageSearch.nearNotebookIDs(matching: "Zellkern Kraft", in: context).isEmpty, "every term in one notebook")
        XCTAssertTrue(PageSearch.nearNotebookIDs(matching: "Zell", in: context).isEmpty)

        let look = Task { PageSearch.nearNotebookIDs(matching: "Zellkern", in: ModelContext(container)) }
        look.cancel()
        let cancelled = await look.value
        XCTAssertTrue(cancelled.isEmpty, "a cancelled look stops")
    }

    func testFindLooksAgainNearlyOnlyWhenNothingHasTheWords() async throws {
        func box(_ string: String) -> PageItem {
            PageItem(content: .text(TextBox(string: string)), center: CGPoint(x: 200, y: 100), size: CGSize(width: 200, height: 40))
        }
        var pages = [paper.newPage(), paper.newPage(), paper.newPage()]
        pages[0].items = [box("Der Zellhern steuert")]
        pages[1].items = [box("Mitose und Meiose")]
        pages[2].items = [box("Der Zellkern teilt sich")]
        let root = temporaryRoot(self)
        let manifest = NotebookManifest(title: "Find", defaults: paper, pages: pages)
        try await NotebookPackage(root: root, id: manifest.id).create(manifest)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        let finder = NotebookFinder(document: document)
        finder.delay = .zero
        func look(_ query: String) async -> [Int] {
            finder.search(query)
            for _ in 0..<400 where finder.isSearching { try? await Task.sleep(for: .milliseconds(25)) }
            return finder.matches.map(\.page)
        }
        let exactly = await look("zellkern")
        XCTAssertEqual(exactly, [2])
        let nearly = await look("zellkern steuert")
        XCTAssertEqual(nearly, [0])
        let nothing = await look("zellkern photosynthese")
        XCTAssertTrue(nothing.isEmpty)
    }
}
