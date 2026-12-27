import UIKit

/// One editor per notebook across all windows. The registry knows which scene has a notebook open,
/// so a second open brings that window forward instead of creating a competing editor.
@MainActor
final class DocumentRegistry {
    static let shared = DocumentRegistry()

    private struct Entry {
        weak var document: NotebookDocument?
        var sceneIdentifier: String?
        var turn: Int
    }

    private var entries: [UUID: Entry] = [:]
    private var opening: [UUID: (task: Task<NotebookDocument, Error>, scene: String?)] = [:]
    /// Notebooks no editor holds any more that are still being saved.
    private var closing: [UUID: (document: NotebookDocument, turn: Int)] = [:]
    /// Numbers each opening and closing, so a close that waited can tell whether the notebook was opened since.
    private var turns = 0
    /// Notebooks a sync is copying over right now. Opening one waits until it is let go.
    private var inHand: Set<UUID> = []
    /// How many changes the library has yet to write into each closed notebook's manifest.
    private var changing: [UUID: Int] = [:]
    /// How many of those are being written right now. Opening the notebook waits for them.
    private var writing: [UUID: Int] = [:]
    /// Closed notebooks whose old files are being cleared out. Opening one, a sync taking it and a library write to it wait until that's done.
    private var tidying: [UUID: Int] = [:]
    /// Why a recording stopped as its notebook was put away with nobody looking, told when the notebook next opens.
    private var recordingStops: [UUID: String] = [:]
    /// Where Keep Both put the other version, told to the editor that opens the newer one.
    private var keptCopies: [UUID: String] = [:]

    /// The live document for a notebook: open in an editor, or closed with changes still waiting to be saved.
    func document(for id: UUID) -> NotebookDocument? {
        if let document = entries[id]?.document { return document }
        entries[id] = nil
        return closing[id]?.document
    }

    func isOpening(_ id: UUID) -> Bool { opening[id] != nil }

    /// A sync asks before it touches a notebook's files. False while the notebook is open, opening or still saving,
    /// or while the library has a change to its manifest waiting to be written.
    func take(_ id: UUID) -> Bool {
        guard document(for: id) == nil, opening[id] == nil, changing[id] == nil, tidying[id] == nil else { return false }
        inHand.insert(id)
        return true
    }

    func release(_ id: UUID) { inHand.remove(id) }

    /// Takes an open notebook with nothing unsaved in hand, so a sync can swap in a newer version: its document is set
    /// aside and its editor opens the notebook again once it is let go. False while there is anything to save.
    func takeOpen(_ id: UUID) -> Bool {
        guard let document = entries[id]?.document else { return take(id) }
        guard document.canBeSetAside, opening[id] == nil, changing[id] == nil, closing[id] == nil else { return false }
        document.setAside()
        entries[id] = nil
        inHand.insert(id)
        NotificationCenter.default.post(name: .owlLunaReopenNotebook, object: id)
        return true
    }

    /// Takes an open notebook in hand so a sync can send what it has saved, and returns the package to copy it from,
    /// whose writes wait while it is copied. Nil while it is opening, closing, recording or read-only, or has a change
    /// from the library waiting.
    func takeToSend(_ id: UUID) -> NotebookPackage? {
        guard let document = entries[id]?.document, !document.isReadOnly, !document.isSetAside, document.recorder?.isRecording != true,
              opening[id] == nil, changing[id] == nil, closing[id] == nil, !inHand.contains(id) else { return nil }
        inHand.insert(id)
        return document.package
    }

    /// The notebooks open in an editor, or in a tab behind the bar.
    var openNotebooks: [UUID] { entries.compactMap { $0.value.document == nil ? nil : $0.key } }

    /// The library says so before it rewrites a closed notebook's manifest, and again once that is done.
    func willChange(_ id: UUID) { changing[id, default: 0] += 1 }

    func didChange(_ id: UUID) {
        let left = (changing[id] ?? 1) - 1
        changing[id] = left > 0 ? left : nil
    }

    /// Waits for a sync that has the notebook in hand to let it go, so a change isn't lost under the notebook it swaps in,
    /// and for a closed notebook's old files to be cleared out, so a file the change brings isn't taken for one of them.
    func whenReleased(_ id: UUID) async {
        while inHand.contains(id) || tidying[id] != nil { try? await Task.sleep(for: .milliseconds(20)) }
    }

    /// The library is about to write a closed notebook's manifest. False while it is open or opening, when the change is
    /// for its document instead; otherwise opening waits until `doneWriting`, so it never reads the file from before it.
    func startWriting(_ id: UUID) -> Bool {
        guard document(for: id) == nil, opening[id] == nil else { return false }
        writing[id, default: 0] += 1
        return true
    }

    func doneWriting(_ id: UUID) {
        let left = (writing[id] ?? 1) - 1
        writing[id] = left > 0 ? left : nil
    }

    /// The notebook's live document, once an open under way has finished.
    func opened(_ id: UUID) async -> NotebookDocument? {
        if let pending = opening[id] { _ = try? await pending.task.value }
        return document(for: id)
    }

    func sceneIdentifier(for id: UUID) -> String? {
        if entries[id]?.document != nil { return entries[id]?.sceneIdentifier }
        return opening[id]?.scene
    }

    /// Returns the notebook's document, reusing one that's open, still opening or still saving,
    /// so two windows never write the same package through different documents.
    func open(_ id: UUID, root: StorageRoot, scene: String?,
              configure: @escaping @MainActor (NotebookDocument) -> Void) async throws -> NotebookDocument {
        if let document = entries[id]?.document ?? closing.removeValue(forKey: id)?.document {
            register(document, scene: scene)
            return told(document)
        }
        if let pending = opening[id] { return try await pending.task.value }
        let task = Task { () throws -> NotebookDocument in
            defer { self.opening[id] = nil }
            // A sync that has the notebook in hand finishes first, so the editor never reads files being swapped, and so
            // does a library change being written. One made from here on goes to the document.
            while self.inHand.contains(id) || self.writing[id] != nil || self.tidying[id] != nil { try await Task.sleep(for: .milliseconds(20)) }
            let document = try await NotebookDocument.open(id, root: root)
            configure(document)
            self.register(document, scene: scene)
            return self.told(document)
        }
        opening[id] = (task, scene)
        return try await task.value
    }

    func noteRecordingStopped(_ message: String, in id: UUID) {
        recordingStops[id] = message
    }

    /// Tells the notebook's editor where Keep Both put the other version, now or once it has opened the newer one.
    func noteKeptCopy(_ message: String, in id: UUID) {
        if let document = entries[id]?.document { document.noteKeptCopy(message) } else { keptCopies[id] = message }
    }

    private func told(_ document: NotebookDocument) -> NotebookDocument {
        if let message = recordingStops.removeValue(forKey: document.id) { document.noteRecordingStopped(message) }
        if let message = keptCopies.removeValue(forKey: document.id) { document.noteKeptCopy(message) }
        return document
    }

    func register(_ document: NotebookDocument, scene: String?) {
        turns += 1
        entries[document.id] = Entry(document: document, sceneIdentifier: scene, turn: turns)
    }

    /// Which opening an open notebook is on: another once it has been opened again, and nil once it is not open.
    func turn(of id: UUID) -> Int? { entries[id]?.document == nil ? nil : entries[id]?.turn }

    func unregister(_ id: UUID, document: NotebookDocument) {
        if entries[id]?.document === document { entries[id] = nil }
    }

    /// Clears out a closed notebook's old files after its editor has gone, holding back an open, a sync or a library write till then.
    @discardableResult
    func tidy(_ id: UUID, _ work: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        tidying[id, default: 0] += 1
        return Task {
            await work()
            let left = (tidying[id] ?? 1) - 1
            tidying[id] = left > 0 ? left : nil
        }
    }

    /// Its editor has gone and the document is about to be saved. It can still be found, and opening the notebook takes it back.
    func startClosing(_ document: NotebookDocument) -> Int {
        unregister(document.id, document: document)
        turns += 1
        closing[document.id] = (document, turns)
        return turns
    }

    /// False if the notebook has been opened since `startClosing`: then it is for its new editor to save and close.
    func endClosing(_ id: UUID, _ turn: Int) -> Bool {
        guard closing[id]?.turn == turn else { return false }
        closing[id] = nil
        return true
    }

    /// Keeps a closed document whose changes couldn't be saved alive and retrying, so nothing is dropped;
    /// opening the notebook again picks the same document back up.
    func keepUntilSaved(_ document: NotebookDocument, retryEvery interval: Duration = .seconds(15),
                        onSaved: @escaping @MainActor () -> Void) {
        let id = document.id, turn = startClosing(document)
        Task {
            while closing[id]?.turn == turn, !(await document.flush(attempts: 1)) {
                try? await Task.sleep(for: interval)
            }
            guard endClosing(id, turn) else { return }
            onSaved()
        }
    }

    /// The window that has `id` open, when it isn't this one and is still there.
    func otherWindow(with id: UUID, than scene: String?) -> UISceneSession? {
        guard let owner = sceneIdentifier(for: id), owner != scene else { return nil }
        return UIApplication.shared.openSessions.first { $0.persistentIdentifier == owner }
    }

    /// If `id` is open in another window, brings that window to the front with the notebook on show, at the page if one is given, and returns true.
    func activateExistingEditor(for id: UUID, page: UUID? = nil, from scene: String?) -> Bool {
        guard let session = otherWindow(with: id, than: scene) else { return false }
        UIApplication.shared.requestSceneSessionActivation(session, userActivity: nil, options: nil, errorHandler: nil)
        NotificationCenter.default.post(name: .owlLunaSelectTab, object: id)
        if let page { NotificationCenter.default.post(name: .owlLunaShowPage, object: id, userInfo: ["page": page]) }
        return true
    }

    var openDocuments: [NotebookDocument] { entries.values.compactMap(\.document) + closing.values.map(\.document) }
}
