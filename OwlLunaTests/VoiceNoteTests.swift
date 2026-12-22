import XCTest
import AVFoundation
import PencilKit
@testable import OwlLuna

/// Voice notes: kept on the page, recorded onto it, played from it and drawn as a label.
@MainActor
final class VoiceNoteTests: XCTestCase {
    private let paper = PageDefaults(template: .blank, paperColor: .white, pageSize: .letter)
    private let ink: [UInt8] = [0x1B, 0x22, 0x30], board: [UInt8] = [0xFA, 0xF7, 0xF0]

    private func waitUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) async {
        let deadline = Date.now.addingTimeInterval(timeout)
        while !condition(), Date.now < deadline { try? await Task.sleep(for: .milliseconds(20)) }
    }

    /// Keeps the main thread busy, as a long layout or a save does.
    private func holdUp(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    private func defaults() -> UserDefaults {
        let name = "voice-note-tests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }

    /// A notebook of two pages with `files` of silence among its assets, opened after `change` is made to its manifest.
    private func notebook(files: [String: TimeInterval] = [:],
                          _ change: (inout NotebookManifest, StorageRoot) -> Void = { _, _ in }) async throws -> NotebookDocument {
        let root = temporaryRoot(self)
        var manifest = NotebookManifest(title: "Seminar", defaults: paper, pages: [paper.newPage(), paper.newPage()])
        let package = NotebookPackage(root: root, id: manifest.id)
        try await package.create(manifest)
        try FileManager.default.createDirectory(at: package.assetsDirectory, withIntermediateDirectories: true)
        for (file, seconds) in files { try ReplaySeed.silence(seconds: seconds).write(to: package.assetURL(file)) }
        change(&manifest, root)
        _ = try await package.write(SaveSnapshot(manifest: manifest, ink: [:]))
        return try await NotebookDocument.open(manifest.id, root: root)
    }

    private func label(_ note: VoiceNote = VoiceNote(file: "", duration: 0), at centre: CGPoint = CGPoint(x: 220, y: 240)) -> PageItem {
        PageItem(content: .voice(note), center: centre, size: VoiceNoteArt.size(for: note))
    }

    private func exists(_ file: String, in document: NotebookDocument) -> Bool {
        FileManager.default.fileExists(atPath: document.package.assetURL(file).path(percentEncoded: false))
    }

    private func pixel(of image: CGImage, x: CGFloat, y: CGFloat) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.translateBy(x: -x.rounded(.down), y: y.rounded(.down) - CGFloat(image.height) + 1)
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Array(bytes.prefix(3))
    }

    private func assertColour(_ got: [UInt8], _ wanted: [UInt8], _ message: String = "", line: UInt = #line) {
        XCTAssertTrue(zip(got, wanted).allSatisfy { abs(Int($0) - Int($1)) <= 2 }, "\(got) is not \(wanted). \(message)", line: line)
    }

    /// A drawing of `size` points at twice as many pixels, y going down.
    private func drawn(_ size: CGSize, _ draw: (CGContext) -> Void) throws -> CGImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        return try XCTUnwrap(UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }.cgImage)
    }

    private func labels(in view: UIView) -> [PageItemView] {
        view.subviews.flatMap { ($0 as? PageItemView).map { [$0] } ?? labels(in: $0) }.filter { $0.item.voice != nil }
    }

    /// The pages on screen, as the editor has them.
    private func stack(for session: EditorSession) throws -> PageStackController {
        let controller = PageStackController(session: session)
        session.canvas = controller
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in
            session.recorder.shutdown()
            window.isHidden = true
        }
        controller.view.layoutIfNeeded()
        return controller
    }

    // MARK: Kept on the page

    func testANoteIsKeptInTheManifestWithWhatItDoesNotKnow() throws {
        var page = paper.newPage()
        let note = VoiceNote(file: "said.m4a", duration: 12.5, levels: [0, 3, 15, 9], title: "Prof's hint")
        var item = label(note)
        item.rotation = 0.2
        page.items = [item]
        var entry = try XCTUnwrap(page.extra["items"]?.arrayValue?.first?.objectValue)
        XCTAssertEqual(entry["kind"], .string("voice"))
        XCTAssertEqual(entry["file"], .string("said.m4a"))
        XCTAssertEqual(entry["levels"], .string("03f9"))
        entry["speed"] = .number(2)
        page.extra["items"] = .array([.object(entry)])

        let decoded = try XCTUnwrap(ManifestCodec.decodePage(ManifestCodec.encodePage(page)))
        XCTAssertEqual(decoded.items.map(\.content), [.voice(note)])
        XCTAssertEqual(decoded.items[0].rotation, 0.2, accuracy: 0.0001)
        XCTAssertEqual(decoded.items[0].json["speed"], .number(2), "a newer build's keys are written back")
        var plain = decoded.items[0]
        plain.content = .voice(VoiceNote(file: "said.m4a", duration: 3))
        XCTAssertNil(plain.json["levels"], "what it no longer has is not left behind")
        XCTAssertNil(plain.json["title"])
        XCTAssertEqual(plain.json["speed"], .number(2))

        XCTAssertTrue(item.isOverInk, "a tap has to reach it, so it lies over the ink")
        XCTAssertNil(item.assetFile, "that is a picture's file, which is cropped and read for words")
        XCTAssertEqual(item.files, ["said.m4a"])
        XCTAssertEqual(PageItem(content: .image(file: "a.png"), center: .zero, size: .zero).files, ["a.png"])
        XCTAssertEqual(PageItem(content: .tape(.mustard), center: .zero, size: .zero).files, [])

        func read(_ change: (inout [String: JSONValue]) -> Void) -> PageItem.Content? {
            var object = entry
            change(&object)
            return PageItem(json: .object(object))?.content
        }
        XCTAssertEqual(read { $0["levels"] = .string("0g") }, .voice(VoiceNote(file: "said.m4a", duration: 12.5, title: "Prof's hint")),
                       "a wave that can't be read is left out, and the note still plays")
        XCTAssertEqual(read { $0["duration"] = .number(-4) }, .voice(VoiceNote(file: "said.m4a", duration: 0, levels: [0, 3, 15, 9], title: "Prof's hint")))
        XCTAssertEqual(read { $0["duration"] = .number(1e300) },
                       .voice(VoiceNote(file: "said.m4a", duration: VoiceNote.longest, levels: [0, 3, 15, 9], title: "Prof's hint")),
                       "a length no note has is kept to one that can be shown")
        XCTAssertEqual(read { $0["file"] = nil }, .unknown, "without its audio it is kept as it is and not shown")
    }

    func testTheWaveIsSpreadOverTheRoomThereIsAndReadFromDecibels() {
        XCTAssertEqual(VoiceNote.spread([1, 5, 2, 9, 3, 3], over: 3), [5, 9, 3], "each line is the loudest of what it covers")
        XCTAssertEqual(VoiceNote.spread([4, 8], over: 4), [4, 4, 8, 8])
        XCTAssertEqual(VoiceNote.spread([], over: 3), [0, 0, 0])
        XCTAssertEqual(VoiceNote.spread([7], over: 0), [])
        XCTAssertEqual(VoiceNote.level(decibels: -160), 0)
        XCTAssertEqual(VoiceNote.level(decibels: -25), 8)
        XCTAssertEqual(VoiceNote.level(decibels: 0), VoiceNote.loudest)
        XCTAssertEqual(VoiceNote.level(decibels: 6), VoiceNote.loudest)
        XCTAssertEqual(VoiceNote.level(decibels: .nan), 0)
        XCTAssertEqual(VoiceNote(file: "", duration: 75).spokenLength, "1 minute, 15 seconds")
    }

    /// The name 1.0.0 kept a page's thumbnail under, which it drew without voice notes.
    private func nameBefore(_ page: NotebookPage) throws -> String {
        guard case .template(let raw) = page.background else { throw XCTSkip("a ruled page is meant") }
        let items = try page.extra["items"].map { "|i:" + String(decoding: try $0.serialized(pretty: false), as: UTF8.self) } ?? ""
        return String(fnv1a("t:\(raw)|\(page.paperColorRaw)|\(Int(page.size.width))x\(Int(page.size.height))\(items)"), radix: 16).prefix(8).description
    }

    func testAThumbnailIsMadeAgainWhenANoteIsAddedOrNamed() throws {
        var page = paper.newPage()
        let plain = page.appearanceKey
        var item = label(VoiceNote(file: "a.m4a", duration: 4))
        page.items = [item]
        let added = page.appearanceKey
        XCTAssertNotEqual(added, plain)
        XCTAssertNotEqual(added, try nameBefore(page), "1.0.0 drew the page without the note, and that thumbnail isn't shown for it")
        item.content = .voice(VoiceNote(file: "a.m4a", duration: 4, title: "Hint"))
        page.items = [item]
        XCTAssertNotEqual(page.appearanceKey, added)
        var pictured = paper.newPage()
        pictured.items = [PageItem(content: .image(file: "a.png"), center: CGPoint(x: 100, y: 100), size: CGSize(width: 40, height: 40))]
        XCTAssertEqual(pictured.appearanceKey, try nameBefore(pictured), "a page without a note keeps the thumbnail it has")
    }

    func testANotesAudioIsKeptWhenFilesAreTidied() async throws {
        let document = try await notebook(files: ["kept.wav": 2, "dropped.wav": 2])
        document.updateItems(onPage: document.pages[0].id, actionName: "Add Voice Note") {
            $0.append(self.label(VoiceNote(file: "kept.wav", duration: 2)))
        }
        let saved = await document.flush()
        XCTAssertTrue(saved)
        await document.collectGarbage()
        XCTAssertTrue(exists("kept.wav", in: document))
        XCTAssertFalse(exists("dropped.wav", in: document))
    }

    // MARK: Recorded onto the page

    func testAStoppedNoteGoesOntoItsPageAsOneUndoStep() async throws {
        let document = try await notebook(files: ["take.wav": 3])
        let page = document.pages[0].id
        let pending = PendingVoiceNote(item: label(VoiceNote(file: "", duration: 0, levels: [1, 9, 4])), pageID: page)
        var entry = RecordingEntry(id: UUID(), file: "take.wav", createdAt: .now, duration: 0)
        entry.notePlace = pending
        document.beginRecording(entry)
        let named = try XCTUnwrap(document.manifest.unfinishedRecordings.first)
        XCTAssertEqual(named.notePlace?.item.id, pending.item.id, "a quit before Stop still knows whose audio it is")
        XCTAssertEqual(named.notePlace?.pageID, page)
        XCTAssertFalse(document.pages[0].hasItems)

        var told = false
        document.finishVoiceNote(entry, as: pending) { told = true }
        await document.finishPendingWork()
        XCTAssertTrue(told)
        let placed = try XCTUnwrap(document.pages[0].items.first)
        XCTAssertEqual(placed.id, pending.item.id)
        XCTAssertEqual(placed.center, pending.item.center)
        XCTAssertEqual(placed.voice?.file, "take.wav")
        XCTAssertEqual(try XCTUnwrap(placed.voice?.duration), 3, accuracy: 0.05)
        XCTAssertEqual(placed.voice?.levels, [1, 9, 4])
        XCTAssertTrue(document.manifest.unfinishedRecordings.isEmpty)
        XCTAssertTrue(document.manifest.recordings.isEmpty, "it is the page's, not one of the notebook's recordings")

        document.undoManager.undo()
        XCTAssertFalse(document.pages[0].hasItems)
        XCTAssertEqual(document.undoManager.redoActionName, "Add Voice Note")
        document.undoManager.redo()
        XCTAssertEqual(document.pages[0].items.map(\.id), [pending.item.id])
    }

    func testANoteWhosePageHasGoneJoinsTheRecordings() async throws {
        let document = try await notebook(files: ["take.wav": 2])
        let pending = PendingVoiceNote(item: label(), pageID: UUID())
        var entry = RecordingEntry(id: UUID(), file: "take.wav", createdAt: .now, duration: 0)
        entry.notePlace = pending
        document.beginRecording(entry)
        document.finishVoiceNote(entry, as: pending)
        await document.finishPendingWork()
        XCTAssertEqual(document.manifest.recordings.map(\.file), ["take.wav"], "what was said is kept")
        XCTAssertNil(document.manifest.recordings.first?.notePlace)
        XCTAssertFalse(document.pages.contains(where: \.hasItems))
        XCTAssertTrue(document.manifest.unfinishedRecordings.isEmpty)
    }

    func testANoteCutOffByAQuitIsPutOnItsPageWhenTheNotebookOpens() async throws {
        let onPage = label(), pageGone = label()
        let document = try await notebook(files: ["cut.wav": 4, "lost.wav": 2]) { manifest, root in
            var first = RecordingEntry(id: UUID(), file: "cut.wav", createdAt: .now, duration: 0)
            first.device = root.deviceID
            first.notePlace = PendingVoiceNote(item: onPage, pageID: manifest.pages[1].id)
            var second = RecordingEntry(id: UUID(), file: "lost.wav", createdAt: .now, duration: 0)
            second.device = root.deviceID
            second.notePlace = PendingVoiceNote(item: pageGone, pageID: UUID())
            manifest.unfinishedRecordings = [first, second]
        }
        let placed = try XCTUnwrap(document.pages[1].items.first)
        XCTAssertEqual(placed.id, onPage.id)
        XCTAssertEqual(placed.voice?.file, "cut.wav")
        XCTAssertEqual(try XCTUnwrap(placed.voice?.duration), 4, accuracy: 0.05)
        XCTAssertEqual(document.manifest.recordings.map(\.file), ["lost.wav"], "with its page gone it is kept among the recordings")
        XCTAssertNil(document.manifest.recordings.first?.notePlace)
        XCTAssertTrue(document.manifest.unfinishedRecordings.isEmpty)
        XCTAssertEqual(document.notices.filter { $0.kind == .recordingStopped }.count, 2)
    }

    func testANoteIsRecordedBesideThePageAndPutOnItWhenItStops() async throws {
        let document = try await notebook()
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        recorder.recordsSilence = true
        addTeardownBlock { @MainActor in recorder.shutdown() }
        var changes = 0
        recorder.onNotesChange = { changes += 1 }
        let page = document.pages[0].id, item = label()
        recorder.startVoiceNote(item, onPage: page)
        await waitUntil { recorder.isRecording }
        XCTAssertTrue(recorder.isRecording)
        XCTAssertEqual(recorder.pendingNote?.item.id, item.id)
        XCTAssertEqual(recorder.noteLive.state, .recording)
        XCTAssertFalse(document.pages[0].hasItems, "undo restores whole pages, so the page gets the note only once it is whole")
        XCTAssertEqual(document.manifest.unfinishedRecordings.first?.notePlace?.pageID, page)
        await waitUntil { recorder.noteLive.levels.count >= 4 }
        XCTAssertGreaterThanOrEqual(recorder.noteLive.levels.count, 4, "how loud it is is read as it goes")

        recorder.stopRecording()
        XCTAssertFalse(recorder.isRecording)
        XCTAssertEqual(recorder.pendingNote?.item.id, item.id, "its label stays until the page has the note")
        XCTAssertEqual(recorder.noteLive.state, .idle)
        await document.finishPendingWork()
        XCTAssertNil(recorder.pendingNote)
        let placed = try XCTUnwrap(document.pages[0].items.first?.voice)
        XCTAssertGreaterThan(placed.duration, 0.3)
        XCTAssertEqual(placed.levels.count, VoiceNote.levelCount)
        XCTAssertTrue(placed.levels.contains { $0 > 0 })
        XCTAssertTrue(exists(placed.file, in: document))
        XCTAssertTrue(document.manifest.recordings.isEmpty)
        XCTAssertGreaterThanOrEqual(changes, 3, "the page is told as it starts, stops and lands")
    }

    func testANoteStoppedByACallIsKeptAndTheReasonIsSaid() async throws {
        let document = try await notebook()
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        recorder.recordsSilence = true
        addTeardownBlock { @MainActor in recorder.shutdown() }
        recorder.startVoiceNote(label(), onPage: document.pages[0].id)
        await waitUntil { recorder.isRecording }
        try await Task.sleep(for: .milliseconds(300))
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
                                        userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        await waitUntil { !recorder.isRecording }
        XCTAssertFalse(recorder.isRecording)
        await document.finishPendingWork()
        XCTAssertEqual(document.pages[0].items.compactMap(\.voice).count, 1, "what was said until then is on the page")
        XCTAssertEqual(document.notices.map(\.kind), [.recordingStopped])
    }

    func testANoteAskedForWhileTheLastIsLandingIsRecordedOnceItHasLanded() async throws {
        let document = try await notebook()
        let session = EditorSession(document: document)
        session.recorder.recordsSilence = true
        addTeardownBlock { @MainActor in session.recorder.shutdown() }
        session.toggleVoiceNote()
        await waitUntil { session.isRecordingNote }
        let first = try XCTUnwrap(session.recorder.pendingNote)
        try await Task.sleep(for: .milliseconds(200))
        session.toggleVoiceNote()
        XCTAssertEqual(session.recorder.pendingNote?.item.id, first.item.id, "the first is on its way onto the page")
        XCTAssertFalse(document.pages[0].hasItems)

        session.toggleVoiceNote()
        await waitUntil { session.isRecordingNote }
        let second = try XCTUnwrap(session.recorder.pendingNote)
        XCTAssertTrue(session.isRecordingNote, "the tap isn't lost: the next is recorded as soon as the first has landed")
        XCTAssertNotEqual(second.item.id, first.item.id)
        XCTAssertEqual(document.pages[0].items.map(\.id), [first.item.id])
        XCTAssertNotEqual(second.item.center, first.item.center, "and it isn't put on top of the first")
        try await Task.sleep(for: .milliseconds(200))

        session.toggleVoiceNote()
        session.recorder.startRecording()
        await waitUntil { session.recorder.isRecording }
        XCTAssertTrue(session.recorder.isRecording, "a recording asked for then waits the same way")
        XCTAssertFalse(session.isRecordingNote)
        XCTAssertEqual(document.pages[0].items.map(\.id), [first.item.id, second.item.id])
        session.recorder.stopRecording()
        await document.finishPendingWork()
        XCTAssertEqual(document.manifest.recordings.count, 1)
        XCTAssertEqual(document.pages[0].items.count, 2)
    }

    func testANotebookThatCannotBeWrittenTakesNoNote() async throws {
        let root = temporaryRoot(self)
        var manifest = NotebookManifest(title: "Newer", defaults: paper, pages: [paper.newPage()])
        manifest.schemaVersion = 99
        let package = NotebookPackage(root: root, id: manifest.id)
        try FileManager.default.createDirectory(at: package.url, withIntermediateDirectories: true)
        try ManifestCodec.encode(manifest).write(to: package.manifestURL)
        let document = try await NotebookDocument.open(manifest.id, root: root)
        XCTAssertTrue(document.isReadOnly)
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        recorder.recordsSilence = true
        addTeardownBlock { @MainActor in recorder.shutdown() }
        recorder.startVoiceNote(label(), onPage: document.pages[0].id)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertFalse(recorder.isRecording)
        XCTAssertNil(recorder.pendingNote)

        var told = false
        let entry = RecordingEntry(id: UUID(), file: "said.wav", createdAt: .now, duration: 2)
        document.finishVoiceNote(entry, as: PendingVoiceNote(item: label(), pageID: document.pages[0].id)) { told = true }
        XCTAssertTrue(told, "whoever waits for the note is told at once")
        await document.finishPendingWork()
        XCTAssertFalse(document.pages[0].hasItems)
        XCTAssertTrue(document.manifest.recordings.isEmpty)
    }

    func testTheWaveKeepsToTheSoundWhenTheAppIsHeldUp() async throws {
        let document = try await notebook()
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        recorder.recordsSilence = true
        addTeardownBlock { @MainActor in recorder.shutdown() }
        recorder.startVoiceNote(label(), onPage: document.pages[0].id)
        await waitUntil { !recorder.noteLive.levels.isEmpty }
        // Nothing ticks meanwhile; the next tick makes up the steps of time that went by.
        holdUp(0.7)
        var kept = false
        await waitUntil(2) {
            let live = recorder.noteLive
            kept = live.levels.count >= Int(live.time * 10) - 1
            return kept
        }
        XCTAssertTrue(kept, "a step of the wave stands for the same length of time wherever it is")
        XCTAssertGreaterThanOrEqual(recorder.noteLive.levels.count, 7)
        recorder.stopRecording()
        await document.finishPendingWork()
    }

    func testARecordingStillJoinsTheRecordings() async throws {
        let document = try await notebook()
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        recorder.recordsSilence = true
        addTeardownBlock { @MainActor in recorder.shutdown() }
        recorder.startRecording()
        await waitUntil { recorder.isRecording }
        XCTAssertNil(recorder.pendingNote)
        XCTAssertEqual(recorder.noteLive.state, .idle)
        try await Task.sleep(for: .milliseconds(300))
        recorder.stopRecording()
        await document.finishPendingWork()
        XCTAssertEqual(document.manifest.recordings.count, 1)
        XCTAssertNil(document.manifest.recordings.first?.notePlace)
        XCTAssertFalse(document.pages.contains(where: \.hasItems))
    }

    // MARK: Played from the page

    func testATapPlaysANoteAnotherHoldsItAndTakingItOffThePageStopsIt() async throws {
        let document = try await notebook(files: ["said.wav": 6])
        let page = document.pages[0].id, item = label(VoiceNote(file: "said.wav", duration: 6))
        document.updateItems(onPage: page, actionName: "Add Voice Note") { $0.append(item) }
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        addTeardownBlock { @MainActor in recorder.shutdown() }
        recorder.setSpeed(2)
        recorder.toggleNote(item)
        await waitUntil { recorder.playingID == item.id }
        XCTAssertTrue(recorder.playsNote)
        XCTAssertEqual(recorder.noteLive.state, .playing)
        XCTAssertEqual(recorder.playerRate, 1, "a note plays as it was said, whatever speed recordings are set to")
        recorder.setSpeed(1.5)
        XCTAssertEqual(recorder.playerRate, 1)

        recorder.toggleNote(item)
        XCTAssertTrue(recorder.isPaused)
        XCTAssertEqual(recorder.noteLive.state, .paused)
        XCTAssertEqual(recorder.playingID, item.id)
        recorder.toggleNote(item)
        XCTAssertFalse(recorder.isPaused)
        XCTAssertEqual(recorder.noteLive.state, .playing)

        document.updateItems(onPage: page, actionName: "Delete") { $0.removeAll() }
        XCTAssertNil(recorder.playingID, "a note taken off its page stops")
        XCTAssertFalse(recorder.playsNote)
        XCTAssertEqual(recorder.noteLive.state, .idle)
    }

    func testANoteStoppedByACallWaitsWhereItIsAndATapCarriesOn() async throws {
        let document = try await notebook(files: ["said.wav": 6])
        let item = label(VoiceNote(file: "said.wav", duration: 6))
        document.updateItems(onPage: document.pages[0].id, actionName: "Add Voice Note") { $0.append(item) }
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        addTeardownBlock { @MainActor in recorder.shutdown() }
        recorder.toggleNote(item)
        await waitUntil { recorder.playingID == item.id }
        XCTAssertEqual(recorder.noteLive.state, .playing)

        // iPadOS stops the sound itself and says so.
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
                                        userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        await waitUntil { recorder.isPaused }
        XCTAssertEqual(recorder.noteLive.state, .paused, "its label doesn't go on saying it plays")
        XCTAssertEqual(recorder.playingID, item.id)
        recorder.toggleNote(item)
        await waitUntil { !recorder.isPaused }
        XCTAssertEqual(recorder.noteLive.state, .playing, "one tap carries on")
    }

    func testANoteDoesNotPlayWhileSomethingIsRecorded() async throws {
        let document = try await notebook(files: ["said.wav": 3])
        let item = label(VoiceNote(file: "said.wav", duration: 3))
        document.updateItems(onPage: document.pages[0].id, actionName: "Add Voice Note") { $0.append(item) }
        let recorder = NotebookRecorder(document: document, defaults: defaults())
        recorder.recordsSilence = true
        addTeardownBlock { @MainActor in recorder.shutdown() }
        recorder.startRecording()
        await waitUntil { recorder.isRecording }
        recorder.toggleNote(item)
        XCTAssertNotNil(recorder.errorMessage)
        XCTAssertNil(recorder.playingID)
        recorder.stopRecording()
        await document.finishPendingWork()
    }

    // MARK: In the editor

    func testTheSessionStartsANoteOnThePageShownAndATapStopsIt() async throws {
        let document = try await notebook()
        let session = EditorSession(document: document)
        session.recorder.recordsSilence = true
        addTeardownBlock { @MainActor in session.recorder.shutdown() }
        let toolbox = Toolbox(defaults: defaults())
        XCTAssertFalse(toolbox.isOn(.voice, recordingNote: session.isRecordingNote))
        session.toggleVoiceNote()
        await waitUntil { session.isRecordingNote }
        XCTAssertTrue(toolbox.isOn(.voice, recordingNote: session.isRecordingNote), "its shortcut is lit, and stops it")
        let pending = try XCTUnwrap(session.recorder.pendingNote)
        XCTAssertEqual(pending.pageID, document.pages[0].id)
        XCTAssertEqual(pending.item.center, CGPoint(x: 306, y: 396))
        XCTAssertEqual(pending.item.size, CGSize(width: 190, height: 46))
        try await Task.sleep(for: .milliseconds(300))

        session.tapVoiceNote(pending.item.id)
        XCTAssertFalse(session.isRecordingNote)
        await document.finishPendingWork()
        XCTAssertEqual(document.pages[0].items.map(\.id), [pending.item.id])
        XCTAssertNil(session.selection, "it lands put down, ready to be played")

        session.recorder.startRecording()
        await waitUntil { session.recorder.isRecording }
        session.toggleVoiceNote()
        XCTAssertNotNil(session.recorder.errorMessage, "one recording at a time")
        XCTAssertTrue(session.recorder.isRecording)
        XCTAssertFalse(session.isRecordingNote)
        session.recorder.stopRecording()
        await document.finishPendingWork()
    }

    func testNamingANoteWidensItsLabelFromWhereItBegins() async throws {
        let document = try await notebook(files: ["said.wav": 2])
        let session = EditorSession(document: document)
        let page = document.pages[0].id
        var item = label(VoiceNote(file: "said.wav", duration: 2), at: CGPoint(x: 300, y: 300))
        item.size = CGSize(width: item.size.width * 2, height: item.size.height * 2)
        item.rotation = .pi / 2
        document.updateItems(onPage: page, actionName: "Add Voice Note") { $0.append(item) }
        session.selection = ItemSelection(pageID: page, itemID: item.id)

        session.setVoiceNoteTitle("  The whole of what the professor hinted at  ")
        let named = try XCTUnwrap(document.pages[0].items.first)
        XCTAssertEqual(named.voice?.title, "The whole of what the professor hinted at")
        XCTAssertEqual(named.size.width, VoiceNoteArt.widths.upperBound * 2, "as wide as a label gets, at the size it was made")
        XCTAssertEqual(named.size.height, item.size.height)
        // Turned a quarter, it begins at its top, which stays where it was.
        XCTAssertEqual(named.center.y - named.size.width / 2, item.center.y - item.size.width / 2, accuracy: 0.01)
        XCTAssertEqual(named.center.x, item.center.x, accuracy: 0.01)

        session.setVoiceNoteTitle("")
        let bare = try XCTUnwrap(document.pages[0].items.first)
        XCTAssertEqual(bare.voice?.title, "")
        XCTAssertEqual(bare.voice?.displayTitle, "Voice Note")
        XCTAssertEqual(bare.size.width, item.size.width, accuracy: 0.01)
        XCTAssertEqual(bare.center.y, item.center.y, accuracy: 0.01)
    }

    func testThePageShowsANoteAsItIsRecordedAndKeepsItsLabelWhenItLands() async throws {
        let document = try await notebook()
        let session = EditorSession(document: document)
        session.recorder.recordsSilence = true
        let controller = try stack(for: session)
        let page = document.pages[0].id

        session.toggleVoiceNote()
        await waitUntil { !self.labels(in: controller.view).isEmpty }
        let label = try XCTUnwrap(labels(in: controller.view).first)
        XCTAssertEqual(label.live.state, .recording)
        XCTAssertEqual(label.accessibilityValue, "Recording")
        XCTAssertEqual(label.accessibilityLabel, "Voice Note")
        XCTAssertTrue(label.accessibilityTraits.contains(.button))
        XCTAssertTrue(label.isUserInteractionEnabled, "it takes the touches on it, so nothing is written over it")
        controller.select(ItemSelection(pageID: page, itemID: label.item.id))
        XCTAssertNil(session.selection, "there is nothing to arrange until the page has it")
        await waitUntil { label.live.levels.count >= 4 }
        XCTAssertGreaterThanOrEqual(label.live.levels.count, 4, "the label keeps time while it runs")

        XCTAssertTrue(label.accessibilityActivate(), "VoiceOver's double tap stops it")
        XCTAssertFalse(session.isRecordingNote)
        await document.finishPendingWork()
        await waitUntil { label.item.voice?.file.isEmpty == false }
        XCTAssertTrue(labels(in: controller.view).first === label, "the same label carries on as the page takes the note")
        XCTAssertEqual(labels(in: controller.view).count, 1)
        XCTAssertEqual(label.live.state, .idle)
        XCTAssertEqual(label.accessibilityValue, label.item.voice?.spokenLength)

        XCTAssertTrue(label.accessibilityActivate())
        await waitUntil { label.live.state == .playing }
        XCTAssertEqual(label.live.state, .playing)
        XCTAssertEqual(label.accessibilityValue, "Playing")
        XCTAssertTrue(label.accessibilityActivate())
        XCTAssertEqual(label.live.state, .paused)
        XCTAssertEqual(label.accessibilityValue, "Paused")

        controller.select(ItemSelection(pageID: page, itemID: label.item.id))
        XCTAssertEqual(session.selection?.itemID, label.item.id, "once it is on the page it is picked up like anything else")
        controller.select(nil)
        document.undoManager.undo()
        XCTAssertTrue(labels(in: controller.view).isEmpty, "undo takes the note off the page")
        XCTAssertNil(session.recorder.playingID, "and stops it")
    }

    // MARK: Drawn

    func testTheLabelIsDrawnAsItIsRecordedPlayedAndLeftAlone() throws {
        let note = VoiceNote(file: "a.m4a", duration: 10, levels: Array(repeating: VoiceNote.loudest, count: VoiceNote.levelCount))
        let size = VoiceNoteArt.size(for: note), cobalt: [UInt8] = [0x27, 0x47, 0xB8], tomato: [UInt8] = [0xC9, 0x45, 0x2F]
        XCTAssertEqual(size, CGSize(width: 190, height: 46))
        let named = VoiceNoteArt.size(for: VoiceNote(file: "", duration: 0, title: "Prof's hint on the mitochondria"))
        XCTAssertGreaterThan(named.width, size.width, "a label is as wide as its name needs")
        XCTAssertLessThan(named.width, VoiceNoteArt.widths.upperBound)
        XCTAssertEqual(VoiceNoteArt.size(for: VoiceNote(file: "", duration: 0, title: String(repeating: "Long name ", count: 12))).width, 320)
        let bars = VoiceNoteArt.bars(in: size, showing: note.duration)
        XCTAssertGreaterThan(bars, 12)
        XCTAssertLessThan(VoiceNoteArt.bars(in: size, showing: 3600), bars, "a longer time leaves the wave less room")
        XCTAssertGreaterThan(VoiceNoteArt.bars(in: named, showing: note.duration), bars)

        func picture(_ live: VoiceNoteArt.Live) throws -> CGImage {
            try drawn(size) { VoiceNoteArt.draw(note, live: live, in: $0, rect: CGRect(origin: .zero, size: size)) }
        }
        func at(_ image: CGImage, _ x: CGFloat, _ y: CGFloat) -> [UInt8] { pixel(of: image, x: x * 2, y: y * 2) }
        let last = 50 + CGFloat(bars - 1) * 5

        let idle = try picture(VoiceNoteArt.Live())
        assertColour(at(idle, 10, 10), cobalt, "a cobalt square to tap")
        assertColour(at(idle, 180, 42), board, "on a paper label")
        assertColour(at(idle, 50, 32), ink, "the wave runs from under the name")
        assertColour(at(idle, last, 32), ink, "to the time")

        let half = try picture(VoiceNoteArt.Live(state: .playing, time: 5))
        assertColour(at(half, 50, 32), ink)
        XCTAssertGreaterThan(at(half, last, 32)[0], 150, "what hasn't played yet is faint")

        let recording = try picture(VoiceNoteArt.Live(state: .recording, time: 2, levels: Array(repeating: VoiceNote.loudest, count: 20)))
        assertColour(at(recording, 10, 10), tomato, "tomato while it records")
        assertColour(at(recording, 23, 23), [255, 255, 255], "with a square that stops it")
        assertColour(at(recording, 50 + 4 * 5, 32), ink, "a line for every 0.4 s so far")
        assertColour(at(recording, 50 + 6 * 5, 32), board, "and none ahead of it")
    }

    func testALabelIsDrawnWhateverAFileSaysOfItsSizeAndLength() throws {
        let sliver = CGSize(width: 190, height: 1e-300)
        XCTAssertEqual(VoiceNoteArt.bars(in: sliver, showing: 5), 256, "no more lines than a note has steps")
        XCTAssertEqual(VoiceNoteArt.bars(in: CGSize(width: 20, height: 46), showing: 5), 0)
        let brief = VoiceNote(file: "a.m4a", duration: .leastNonzeroMagnitude, levels: [3, 9, 15])
        let size = VoiceNoteArt.size(for: brief)
        let playing = try drawn(size) { VoiceNoteArt.draw(brief, live: VoiceNoteArt.Live(state: .playing, time: 0.5), in: $0, rect: CGRect(origin: .zero, size: size)) }
        assertColour(pixel(of: playing, x: 50 * 2, y: 32 * 2), ink, "all of it has played")
        _ = try drawn(CGSize(width: 190, height: 4)) { VoiceNoteArt.draw(brief, in: $0, rect: CGRect(origin: .zero, size: sliver)) }
        // Narrower than its corners are round, and of no size at all.
        for narrow in [CGSize(width: 5, height: 46), CGSize(width: 0.5, height: 46), CGSize(width: 0, height: 46), CGSize(width: -8, height: 46)] {
            for state in [VoiceNoteArt.State.idle, .recording, .playing] {
                _ = try drawn(CGSize(width: 20, height: 46)) {
                    VoiceNoteArt.draw(brief, live: VoiceNoteArt.Live(state: state, time: 1, levels: [4, 8]), in: $0, rect: CGRect(origin: .zero, size: narrow))
                }
            }
        }
    }

    func testANoteIsDrawnOverTheInkInThumbnailsAndExports() throws {
        let item = label(VoiceNote(file: "a.m4a", duration: 10), at: CGPoint(x: 150, y: 100))
        var page = paper.newPage()
        page.items = [item]
        let assets = FileManager.default.temporaryDirectory
        let square = CGPoint(x: 150 - item.size.width / 2 + 10, y: 100 - item.size.height / 2 + 10)
        // As thumbnails, PDFs, pictures and the film of a page put on what lies over the ink.
        let over = try drawn(page.size) { PageRenderer.drawOverInk(page, assets: assets, in: $0, size: page.size) }
        assertColour(pixel(of: over, x: square.x * 2, y: square.y * 2), [0x27, 0x47, 0xB8])
        let under = try drawn(page.size) { PageItemRenderer.draw(page.items, pageSize: page.size, assets: assets, in: $0, size: page.size, overInk: false) }
        XCTAssertEqual(pixel(of: under, x: square.x * 2, y: square.y * 2), [0, 0, 0], "under the ink there is nothing of it")

        let svg = String(decoding: PageSVG.data(for: page, ink: PKDrawing(), assets: assets, title: "Seminar"), as: UTF8.self)
        let ink = try XCTUnwrap(svg.range(of: "id=\"ink\"")), tape = try XCTUnwrap(svg.range(of: "<g id=\"tape\">"), "an SVG has the label too")
        XCTAssertLessThan(ink.lowerBound, tape.lowerBound, "after the ink")
        XCTAssertTrue(svg[tape.upperBound...].contains("<image"))
    }
}
