import XCTest
import SwiftData
import PencilKit
import UniformTypeIdentifiers
import AppleArchive
import System
@testable import OwlLuna

/// Chosen notebooks written whole into one file, and that file brought into a library without replacing anything.
@MainActor
final class NotebookFileTests: XCTestCase {
    private var containers: [ModelContainer] = []
    private let paper = PageDefaults(template: .grid, paperColor: .white, pageSize: .letter)

    private func makeStore(defaults: UserDefaults = .standard) throws -> LibraryStore {
        let schema = LibraryIndex.schema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        containers.append(container)
        return LibraryStore(root: temporaryRoot(self), context: container.mainContext, defaults: defaults)
    }

    private func ownSettings() throws -> UserDefaults {
        let suite = "owlluna-tests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suite) }
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    private func makeNotebook(_ title: String, in store: LibraryStore, folder: FolderRecord? = nil) async throws -> NotebookManifest {
        var manifest = NotebookManifest(title: title, defaults: paper, pages: (0..<2).map { _ in paper.newPage() })
        manifest.library.folderID = folder?.id
        let package = NotebookPackage(root: store.root, id: manifest.id)
        try await package.create(manifest)
        let ink = PKDrawing(strokes: [stroke(from: CGPoint(x: 40, y: 40), to: CGPoint(x: 200, y: 90))])
        let receipt = try await package.write(SaveSnapshot(manifest: manifest, ink: [manifest.pages[0].id: ink]))
        try await package.writeText("#ink:none\nmomentum", pageID: manifest.pages[0].id)
        try await package.writeThumbnail(Data([1, 2, 3]), pageID: manifest.pages[0].id, key: "cache")
        store.index(receipt.manifest)
        return receipt.manifest
    }

    private func file(of ids: [UUID], in store: LibraryStore) async throws -> URL {
        let url = try await store.makeNotebookFile(of: ids)
        addTeardownBlock { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        return url
    }

    private func library(_ id: UUID, in store: LibraryStore) async throws -> LibraryState {
        await store.finishWritingNotebooks()
        return try await NotebookPackage(root: store.root, id: id).readManifest().manifest.library
    }

    private func refusal(_ url: URL, by store: LibraryStore) async -> NotebookFile.Failure? {
        do {
            _ = try await store.importNotebooks(from: url, shelf: nil)
            return nil
        } catch {
            return error as? NotebookFile.Failure
        }
    }

    func testAFileHoldsTheChosenNotebooksWholeAndNothingElse() async throws {
        let store = try makeStore()
        let science = try XCTUnwrap(store.createFolder(name: "Science", cloth: .jade))
        let notes = try await makeNotebook("Mechanics", in: store, folder: science)
        let loose = try await makeNotebook("Recipes", in: store)
        let kept = try await makeNotebook("Diary", in: store)
        await store.finishWritingShelves()
        try FileManager.default.createDirectory(at: store.root.stickers, withIntermediateDirectories: true)
        try Data([9, 9]).write(to: store.root.stickers.appending(path: "mine.png"))

        let file = try await file(of: [notes.id, loose.id], in: store)
        XCTAssertEqual(file.lastPathComponent, "2 Notebooks.owllunanotebook")
        XCTAssertEqual(try FileHandle(forReadingFrom: file).read(upToCount: 4), Data("pbz4".utf8), "written as a backup is")
        XCTAssertTrue(NotebookFile.isOne(file))

        let fresh = try makeStore()
        let summary = try await fresh.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(summary.added, 2)
        XCTAssertEqual(Set(summary.arrived), [notes.id, loose.id])
        XCTAssertEqual(summary.copies + summary.unchanged + summary.unreadable + summary.folders + summary.stickers, 0)
        XCTAssertEqual(summary.importMessage(), "Added 2 notebooks.")
        XCTAssertNil(fresh.record(kept.id), "a notebook that wasn't chosen stays behind")
        XCTAssertEqual(fresh.record(notes.id)?.title, "Mechanics")
        XCTAssertNil(fresh.record(notes.id)?.folder)
        XCTAssertEqual(try fresh.context.fetchCount(FetchDescriptor<FolderRecord>()), 0, "the shelf it stood on doesn't come with it")
        XCTAssertFalse(FileManager.default.fileExists(atPath: fresh.root.stickers.appending(path: "mine.png").path(percentEncoded: false)))
        let package = NotebookPackage(root: fresh.root, id: notes.id)
        guard case .ink(let ink, _) = await package.readInk(notes.pages[0].id) else { return XCTFail("the ink didn't come in") }
        XCTAssertEqual(ink.strokes.count, 1)
        XCTAssertEqual(LibraryIndex.notebookIDs(matching: "momentum", in: fresh.context).contains(notes.id), true, "what was read from its pages is searchable")
        XCTAssertFalse(FileManager.default.fileExists(atPath: package.thumbURL(notes.pages[0].id, key: "cache").path(percentEncoded: false)))

        let again = try await fresh.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(again.unchanged, 2, "bringing the same file in twice adds nothing")
        XCTAssertTrue(again.arrived.isEmpty)
        XCTAssertEqual(again.importMessage(), "2 notebooks were already here.")
        XCTAssertEqual(try fresh.context.fetchCount(FetchDescriptor<NotebookRecord>()), 2)
    }

    func testANotebookComesInOnTheShelfOnShow() async throws {
        let store = try makeStore()
        let science = try XCTUnwrap(store.createFolder(name: "Science", cloth: .jade))
        let notes = try await makeNotebook("Mechanics", in: store, folder: science)
        store.setFavorite(true, for: [try XCTUnwrap(store.record(notes.id))])
        let file = try await file(of: [notes.id], in: store)
        XCTAssertEqual(file.lastPathComponent, "Mechanics.owllunanotebook")

        let fresh = try makeStore()
        let inbox = try XCTUnwrap(fresh.createFolder(name: "Inbox", cloth: .moss))
        await fresh.finishWritingShelves()
        let summary = try await fresh.importNotebooks(from: file, shelf: inbox.id)
        XCTAssertEqual(summary.importMessage(title: "Mechanics"), "Added “Mechanics”")
        XCTAssertEqual(fresh.record(notes.id)?.folder?.id, inbox.id)
        XCTAssertEqual(fresh.record(notes.id)?.isFavorite, true, "what else was filed about it comes too")
        let state = try await library(notes.id, in: fresh)
        XCTAssertEqual(state.folderID, inbox.id)
        XCTAssertNotNil(state.changedAt(.folder), "the move is stamped, so a sync carries it")
        XCTAssertEqual(try fresh.context.fetchCount(FetchDescriptor<FolderRecord>()), 1)
    }

    func testAJournalFromAFileNeverBecomesTheJournal() async throws {
        let store = try makeStore(defaults: ownSettings())
        let journal = try await store.createDailyJournal()
        let file = try await file(of: [journal], in: store)

        let other = try makeStore(defaults: ownSettings())
        let own = try await other.createDailyJournal()
        _ = try await other.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(other.dailyJournal?.id, own, "a library keeps its journal, though the file's was begun first")
        let ownMark = try await library(own, in: other).isJournal, filesMark = try await library(journal, in: other).isJournal
        XCTAssertTrue(ownMark)
        XCTAssertFalse(filesMark)

        let fresh = try makeStore(defaults: ownSettings())
        _ = try await fresh.importNotebooks(from: file, shelf: nil)
        XCTAssertNil(fresh.dailyJournal, "and a library without one doesn't take someone else's")
        let mark = try await library(journal, in: fresh).isJournal
        XCTAssertFalse(mark)

        let restoring = try makeStore(defaults: ownSettings())
        _ = try await restoring.restoreBackup(from: file)
        XCTAssertNil(restoring.dailyJournal, "nor does Restore from a Backup, given the file")
    }

    func testBringingAFileInNeverReplacesANotebook() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        let file = try await file(of: [notes.id], in: store)
        let changed = try await NotebookPackage(root: store.root, id: notes.id).updateManifest { manifest in
            manifest.title = "Mechanics, revised"
            manifest.modifiedAt = manifest.modifiedAt.addingTimeInterval(120)
            manifest.pages.append(manifest.defaults.newPage())
        }
        store.index(changed)

        let summary = try await store.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(summary.copies, 1)
        XCTAssertEqual(summary.added, 0)
        let records = try store.context.fetch(FetchDescriptor<NotebookRecord>(sortBy: [SortDescriptor(\.title)]))
        XCTAssertEqual(records.map(\.title), ["Mechanics (imported)", "Mechanics, revised"])
        XCTAssertEqual(store.record(notes.id)?.pageCount, 3, "the notebook in the library is untouched")
        let copy = try XCTUnwrap(records.first)
        XCTAssertEqual(summary.arrived, [copy.id])
        XCTAssertEqual(copy.pageCount, 2)
        XCTAssertEqual(summary.importMessage(title: copy.title), "1 notebook differs from the one in your library, so it came in as a copy.")
    }

    func testANotebookFromRecentlyDeletedComesInLive() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        store.moveToTrash([try XCTUnwrap(store.record(notes.id))])
        await store.finishWritingNotebooks()
        let file = try await file(of: [notes.id], in: store)

        let fresh = try makeStore()
        let summary = try await fresh.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(summary.added, 1)
        XCTAssertEqual(summary.trashed, 0)
        XCTAssertEqual(fresh.record(notes.id)?.isTrashed, false)
    }

    func testBringingANotebookInOutlastsAnEarlierDeleteAndLeavesASyncedCopyItsFiling() async throws {
        let store = try makeStore(defaults: ownSettings())
        let science = try XCTUnwrap(store.createFolder(name: "Science", cloth: .jade))
        let notes = try await makeNotebook("Mechanics", in: store, folder: science)
        store.setDailyJournal(notes.id)
        let exported = try await library(notes.id, in: store)
        XCTAssertTrue(exported.isJournal)
        let file = try await file(of: [notes.id], in: store)

        let fresh = try makeStore(defaults: ownSettings())
        let before = Date.now
        _ = try await fresh.importNotebooks(from: file, shelf: nil)
        let state = try await library(notes.id, in: fresh)
        XCTAssertNil(state.deletedAt)
        XCTAssertGreaterThan(try XCTUnwrap(state.changedAt(.deleted)), before.addingTimeInterval(-0.01), "coming in is stamped as leaving Recently Deleted")
        XCTAssertFalse(state.isJournal)
        XCTAssertNil(state.changedAt(.journal), "the mark is taken off unstamped")
        XCTAssertNil(state.folderID, "a shelf this library lacks is dropped")
        XCTAssertNil(state.changedAt(.folder))

        // The same notebook as sync holds it: deleted an hour ago, still the journal, still on its shelf.
        let earlier = before.addingTimeInterval(-3600)
        var synced = exported
        synced.deletedAt = earlier
        for filing in [LibraryState.Filing.deleted, .journal, .folder] { synced.setChangedAt(earlier, for: filing) }
        let settled = try XCTUnwrap(LibraryState.settled(here: state, there: synced, now: .now))
        XCTAssertNil(settled.deletedAt, "the earlier delete doesn't take the notebook back")
        XCTAssertTrue(settled.isJournal, "and the synced copy keeps its journal mark")
        XCTAssertEqual(settled.folderID, science.id, "and its shelf")

        // Back in the library it left, with its shelf still there, it stands on that shelf again.
        store.setDailyJournal(nil)
        store.moveToTrash([try XCTUnwrap(store.record(notes.id))])
        await store.finishWritingNotebooks()
        store.deletePermanently([try XCTUnwrap(store.record(notes.id))])
        await store.finishWritingNotebooks()
        XCTAssertNil(store.record(notes.id))
        _ = try await store.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(store.record(notes.id)?.folder?.id, science.id)
        XCTAssertEqual(store.record(notes.id)?.isTrashed, false)
    }

    func testAFileBringsBackANotebookLeftInRecentlyDeleted() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        let file = try await file(of: [notes.id], in: store)
        store.moveToTrash([try XCTUnwrap(store.record(notes.id))])
        await store.finishWritingNotebooks()
        XCTAssertEqual(store.record(notes.id)?.isTrashed, true)

        let before = Date.now
        let summary = try await store.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(summary.arrived, [notes.id])
        XCTAssertEqual(summary.importMessage(title: "Mechanics"), "Added “Mechanics”")
        XCTAssertEqual(store.record(notes.id)?.isTrashed, false, "unchanged in Recently Deleted, it is put back rather than called already here")
        let state = try await library(notes.id, in: store)
        XCTAssertGreaterThan(try XCTUnwrap(state.changedAt(.deleted)), before.addingTimeInterval(-0.01))
        XCTAssertEqual(store.root.packageIDs(), [notes.id])
    }

    func testANotebookFromANewerVersionComesInWithTheRest() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        var newer = NotebookManifest(title: "Chemistry", defaults: paper, pages: [paper.newPage()])
        newer.schemaVersion = NotebookManifest.currentSchemaVersion + 7
        let package = NotebookPackage(root: store.root, id: newer.id)
        try FileManager.default.createDirectory(at: package.url, withIntermediateDirectories: true)
        try ManifestCodec.encode(newer).write(to: package.manifestURL)
        store.index(newer)
        let file = try await file(of: [notes.id, newer.id], in: store)

        let fresh = try makeStore()
        let summary = try await fresh.importNotebooks(from: file, shelf: nil)
        XCTAssertEqual(summary.added, 2)
        XCTAssertEqual(summary.unreadable, 0)
        XCTAssertEqual(Set(fresh.root.packageIDs()), [notes.id, newer.id])
        XCTAssertEqual(fresh.record(newer.id)?.title, "Chemistry")
        let written = try JSONValue.parse(Data(contentsOf: NotebookPackage(root: fresh.root, id: newer.id).manifestURL))
        XCTAssertEqual(written["schemaVersion"], .number(Double(NotebookManifest.currentSchemaVersion + 7)), "only its filing was rewritten")
    }

    func testAFileBringsNotebooksAndNothingElseItWasMadeToHold() async throws {
        let store = try makeStore(defaults: ownSettings())
        let notes = try await makeNotebook("Mechanics", in: store)
        let made = try LibraryBackup.create(root: store.root, journal: notes.id, only: [notes.id], named: "Mechanics.owllunanotebook")
        addTeardownBlock { try? FileManager.default.removeItem(at: made.deletingLastPathComponent()) }
        let crafted = made.deletingLastPathComponent().appending(path: "Crafted.owllunanotebook")

        // The file again, with a sticker added that no file of notebooks holds.
        let source = try XCTUnwrap(ArchiveByteStream.fileStream(path: FilePath(made.path(percentEncoded: false)), mode: .readOnly, options: [],
                                                                permissions: FilePermissions(rawValue: 0o644)))
        let decompress = try XCTUnwrap(ArchiveByteStream.decompressionStream(readingFrom: source))
        let decode = try XCTUnwrap(ArchiveStream.decodeStream(readingFrom: decompress))
        let file = try XCTUnwrap(ArchiveByteStream.fileStream(path: FilePath(crafted.path(percentEncoded: false)), mode: .writeOnly,
                                                              options: [.create, .truncate], permissions: FilePermissions(rawValue: 0o644)))
        let compress = try XCTUnwrap(ArchiveByteStream.compressionStream(using: .lz4, writingTo: file))
        let encode = try XCTUnwrap(ArchiveStream.encodeStream(writingTo: compress))
        _ = try ArchiveStream.process(readingFrom: decode, writingTo: encode)
        let header = ArchiveHeader()
        header.append(.uint(key: ArchiveHeader.FieldKey("TYP"), value: UInt64(ArchiveHeader.EntryType.regularFile.rawValue)))
        header.append(.string(key: ArchiveHeader.FieldKey("PAT"), value: "Stickers/extra.png"))
        header.append(.blob(key: ArchiveHeader.FieldKey("DAT"), size: 3))
        try encode.writeHeader(header)
        try [UInt8]([1, 2, 3]).withUnsafeBytes { try encode.writeBlob(key: ArchiveHeader.FieldKey("DAT"), from: $0) }
        for stream in [encode.close, compress.close, file.close, decode.close, decompress.close, source.close] { try stream() }

        let fresh = try makeStore(defaults: ownSettings())
        let summary = try await fresh.importNotebooks(from: crafted, shelf: nil)
        XCTAssertEqual(summary.added, 1)
        XCTAssertEqual(summary.stickers, 0)
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: fresh.root.stickers.path(percentEncoded: false))) ?? [], [])

        let restoring = try makeStore(defaults: ownSettings())
        let restored = try await restoring.restoreBackup(from: crafted)
        XCTAssertEqual(restored.added, 1)
        XCTAssertNil(restored.journal, "a file names no journal for the library")
        XCTAssertNil(restoring.dailyJournal)
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: restoring.root.stickers.path(percentEncoded: false))) ?? [], [])
    }

    func testAFileIsNotWrittenWhenAChosenNotebookHasGone() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        do {
            let url = try await store.makeNotebookFile(of: [notes.id, UUID()])
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            XCTFail("a file was written short of a chosen notebook")
        } catch {
            XCTAssertEqual(error as? NotebookFile.Failure, .notWritten)
        }
    }

    func testFilesOpenedTogetherAreToldOfOnOneSlipAndAPickedFileStays() async throws {
        let store = try makeStore()
        let first = try await makeNotebook("Mechanics", in: store), second = try await makeNotebook("Optics", in: store)
        let one = try await file(of: [first.id], in: store), two = try await file(of: [second.id], in: store)

        let fresh = try makeStore()
        let desk = IncomingPDFDesk()
        desk.bringIn([one], shelf: nil, store: fresh)
        desk.bringIn([two], shelf: nil, store: fresh)
        for _ in 0..<400 where desk.added == nil { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(desk.added?.message, "Added 2 notebooks.")
        XCTAssertNil(desk.added?.notebook, "with two there is no one notebook to open")
        XCTAssertEqual(desk.added?.stays, false)
        XCTAssertEqual(Set(fresh.root.packageIDs()), [first.id, second.id])
        XCTAssertTrue(FileManager.default.fileExists(atPath: one.path(percentEncoded: false)), "a file chosen in Files is not the app's to remove")
    }

    func testTheLibraryRefusesAWholeBackupAndSettingsTakesAFile() async throws {
        let store = try makeStore()
        let science = try XCTUnwrap(store.createFolder(name: "Science", cloth: .jade))
        let notes = try await makeNotebook("Mechanics", in: store, folder: science)
        await store.finishWritingShelves()
        let backup = try await store.makeBackup()
        addTeardownBlock { try? FileManager.default.removeItem(at: backup.deletingLastPathComponent()) }
        let unnamed = backup.deletingLastPathComponent().appending(path: "Library.data")
        try FileManager.default.copyItem(at: backup, to: unnamed)

        let fresh = try makeStore()
        let byName = await refusal(backup, by: fresh), byWhatItHolds = await refusal(unnamed, by: fresh)
        XCTAssertEqual(byName, .isBackup)
        XCTAssertEqual(byWhatItHolds, .isBackup, "a backup under another name is still told by what it says it is")
        XCTAssertEqual(fresh.root.packageIDs(), [], "and nothing of it comes in")
        XCTAssertEqual(try fresh.context.fetchCount(FetchDescriptor<FolderRecord>()), 0)

        let file = try await file(of: [notes.id], in: store)
        let summary = try await fresh.restoreBackup(from: file)
        XCTAssertEqual(summary.added, 1, "Restore from a Backup takes a file of notebooks too")
        XCTAssertEqual(fresh.record(notes.id)?.title, "Mechanics")
        XCTAssertNil(fresh.record(notes.id)?.folder)
    }

    func testAFileThatIsNotOneChangesNothing() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        let file = try await file(of: [notes.id], in: store)
        let folder = file.deletingLastPathComponent()
        let other = folder.appending(path: "Holiday.owllunanotebook"), cut = folder.appending(path: "Cut.owllunanotebook")
        try Data("not an archive at all".utf8).write(to: other)
        let whole = try Data(contentsOf: file)
        try whole.prefix(whole.count / 2).write(to: cut)

        let fresh = try makeStore()
        let notOne = await refusal(other, by: fresh), damaged = await refusal(cut, by: fresh)
        XCTAssertEqual(notOne, .notOne)
        XCTAssertEqual(damaged, .unreadable)
        XCTAssertEqual(fresh.root.packageIDs(), [])
        XCTAssertEqual(NotebookFile.Failure.notOne.localizedDescription, "This file isn't an OwlLuna notebook file.")
    }

    func testAFileWaitsUntilItsOpenNotebooksAreSaved() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        let other = try await makeNotebook("Recipes", in: store)
        let document = try await DocumentRegistry.shared.open(notes.id, root: store.root, scene: nil) { _ in }
        addTeardownBlock { @MainActor in DocumentRegistry.shared.unregister(notes.id, document: document) }
        document.retryBase = .seconds(60)
        let page = notes.pages[0].id
        _ = await document.ink(page)
        let blocker = document.package.inkDirectory
        try FileManager.default.removeItem(at: blocker)
        try Data("blocker".utf8).write(to: blocker)
        document.canvasDidChangeInk(page, to: PKDrawing(strokes: [stroke(from: CGPoint(x: 40, y: 40), to: CGPoint(x: 200, y: 90)),
                                                                  stroke(from: CGPoint(x: 40, y: 140), to: CGPoint(x: 200, y: 190))]))

        do {
            let file = try await store.makeNotebookFile(of: [notes.id])
            ExportFolder.discard([file])
            XCTFail("a file was made without the notebook's latest changes")
        } catch {
            XCTAssertEqual(error.localizedDescription,
                           "Your latest changes to “Mechanics” couldn't be saved, so the file would be missing them. Try again once they're saved.")
        }
        _ = try await file(of: [other.id], in: store)

        try FileManager.default.removeItem(at: blocker)
        let file = try await file(of: [notes.id], in: store)
        let fresh = try makeStore()
        _ = try await fresh.importNotebooks(from: file, shelf: nil)
        guard case .ink(let ink, _) = await NotebookPackage(root: fresh.root, id: notes.id).readInk(page) else { return XCTFail("the ink didn't come in") }
        XCTAssertEqual(ink.strokes.count, 2, "once it saves, the file has the latest changes")
    }

    func testAnExportLeavesOutLockedNotebooksNobodyUnlocks() async throws {
        let store = try makeStore()
        let notes = try await makeNotebook("Mechanics", in: store)
        let diary = try await makeNotebook("Diary", in: store)
        let lock = NotebookLock.shared, usual = lock.authenticator
        addTeardownBlock { @MainActor in lock.authenticator = usual }
        lock.authenticator = ScriptedAuthenticator(passes: 0)
        store.setLocked(true, for: [try XCTUnwrap(store.record(diary.id))])
        let records = [try XCTUnwrap(store.record(notes.id)), try XCTUnwrap(store.record(diary.id))]

        let job = await ExportJob.notebookFile(of: records, store: store)
        XCTAssertEqual(job.notebookCount, 1)
        XCTAssertEqual(job.skipped, 1)
        XCTAssertTrue(job.isSeveral)
        for _ in 0..<200 where job.state == .running { try await Task.sleep(for: .milliseconds(50)) }
        guard case .finished(let files) = job.state else { return XCTFail("\(job.state)") }
        XCTAssertEqual(files.map(\.lastPathComponent), ["Mechanics.owllunanotebook"])
        let fresh = try makeStore()
        let summary = try await fresh.importNotebooks(from: try XCTUnwrap(files.first), shelf: nil)
        XCTAssertEqual(summary.arrived, [notes.id], "the locked notebook's pages never left")
        job.close()

        let alone = await ExportJob.notebookFile(of: [records[1]], store: store)
        XCTAssertEqual(alone.notebookCount, 0)
        XCTAssertEqual(alone.state, .finished([]))

        lock.authenticator = ScriptedAuthenticator(passes: nil)
        let unlocked = await ExportJob.notebookFile(of: records, store: store)
        XCTAssertEqual(unlocked.notebookCount, 2)
        for _ in 0..<200 where unlocked.state == .running { try await Task.sleep(for: .milliseconds(50)) }
        guard case .finished(let both) = unlocked.state else { return XCTFail("\(unlocked.state)") }
        XCTAssertEqual(both.map(\.lastPathComponent), ["2 Notebooks.owllunanotebook"])
        unlocked.close()
    }

    func testAFileIsNamedAndToldApartFromOtherFiles() throws {
        XCTAssertEqual(NotebookFile.fileName(titles: ["Cell: Biology/1"]), "Cell- Biology-1.owllunanotebook")
        XCTAssertEqual(NotebookFile.fileName(titles: [""]), "Untitled.owllunanotebook")
        XCTAssertEqual(NotebookFile.fileName(titles: ["A", "B", "C"]), "3 Notebooks.owllunanotebook")
        XCTAssertTrue(NotebookFile.isOne(URL(filePath: "/tmp/Notes.OwlLunaNotebook")))
        XCTAssertFalse(NotebookFile.isOne(URL(filePath: "/tmp/Notes.pdf")))
        XCTAssertFalse(NotebookFile.isOne(try XCTUnwrap(URL(string: "owlluna://open"))))
        XCTAssertTrue(NotebookFile.isBackup(URL(filePath: "/tmp/OwlLuna Backup.owllunabackup")))
        XCTAssertEqual(UTType(filenameExtension: NotebookFile.fileExtension), .owlLunaNotebooks)
        let unknown = try XCTUnwrap(UTType(filenameExtension: "unregistered-owlluna-notebooks", conformingTo: .data))
        for type in [UTType.owlLunaNotebooks, .appleArchive, .data, unknown] {
            XCTAssertTrue(NotebookFile.importContentTypes.contains { type.conforms(to: $0) }, "a file reported as \(type.identifier) must be selectable")
        }
        XCTAssertFalse(NotebookFile.importContentTypes.contains { UTType.folder.conforms(to: $0) })
    }

    func testTheFileMessagesReadInEveryLanguage() throws {
        let messages: [String.LocalizationValue] = [
            "This file isn't an OwlLuna notebook file.",
            "This file is a backup of a whole library. Restore it in Settings › Backup.",
            "This file was made by a newer version of OwlLuna. Update the app, then import it.",
            "This file couldn't be read. It may be damaged or not fully downloaded yet.",
            "Your latest changes to \("„Physik“") couldn't be saved, so the file would be missing them. Try again once they're saved.",
            "Added “\("Physik")”",
            "Added \(2) notebooks.",
            "\(2) notebooks differ from the ones in your library, so they came in as copies.",
            "\(2) notebooks were already here, and took in flashcards and reviews from the file.",
            "\(2) notebooks in the file couldn't be read and were left out.",
            "The file had no notebooks in it.",
            "\("Physik") (imported)",
            "\(3) Notebooks",
            "Your notebook file is ready.",
            "Your file of \(3) notebooks is ready.",
            "The file holds every page, recording and flashcard. Open it on a device with OwlLuna, or choose Import Notebooks… in the library's New menu.",
            "Export as OwlLuna Notebook",
            "As OwlLuna Notebooks",
            "Import Notebooks…",
            "\(1) of \(3) files imported",
        ]
        for code in ["de", "es", "fr", "zh-Hans", "zh-Hant"] {
            let bundle = try XCTUnwrap(Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)))
            for message in messages {
                let english = String(localized: message, bundle: .main, locale: Locale(identifier: "en"))
                XCTAssertNotEqual(String(localized: message, bundle: bundle, locale: Locale(identifier: code)), english, "\(code): \(english)")
            }
        }
        var summary = LibraryBackup.Summary()
        summary.added = 1
        summary.copies = 1
        XCTAssertEqual(summary.importMessage(title: "Physik"), "Added 1 notebook. 1 notebook differs from the one in your library, so it came in as a copy.")
        XCTAssertEqual(LibraryBackup.Summary().importMessage(), "The file had no notebooks in it.")
    }

    func testPhrasesAndSentencesAreJoinedAsTheLanguageDoes() throws {
        XCTAssertEqual(["3 notebooks sent", "2 notebooks received", "1 deletion held back"].commaJoined, "3 notebooks sent, 2 notebooks received, 1 deletion held back")
        XCTAssertEqual(["Added 1 notebook.", "1 notebook was already here."].asSentences, "Added 1 notebook. 1 notebook was already here.")
        XCTAssertEqual([String]().commaJoined, "")
        XCTAssertEqual(["One."].asSentences, "One.")
        for code in ["zh-Hans", "zh-Hant"] {
            let bundle = try XCTUnwrap(Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)), code)
            XCTAssertEqual(String(localized: "\("已发送") \("已接收")", bundle: bundle), "已发送已接收", "\(code): nothing between two sentences")
            XCTAssertEqual(String(localized: "\("窄横线"), \("象牙白")", bundle: bundle), "窄横线，象牙白", "\(code): its own comma")
        }
    }
}
