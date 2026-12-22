import UIKit
import SwiftData
import CoreSpotlight
import UniformTypeIdentifiers
import os

/// What Spotlight is told about a notebook: its title, how long it is, and the words written, typed or printed in it.
struct SpotlightEntry: Equatable, Sendable {
    let id: UUID
    let title: String
    let pageCount: Int
    let modifiedAt: Date
    var coverKey = ""

    /// Changes when the title, the pages or the cover do. The words are stamped separately, by how many there are.
    var stamp: String { "\(title)|\(pageCount)|\(Int(modifiedAt.timeIntervalSince1970))|\(coverKey)" }

    func signature(textBytes: Int) -> String { "\(stamp)|\(textBytes)" }
}

/// Keeps the system's search index in step with the library, so a notebook can be found from the Home Screen by its
/// title or by what is in it. The index stays on the iPad. Locked and deleted notebooks are never in it.
@MainActor
final class SpotlightIndexer: NSObject, CSSearchableIndexDelegate {
    nonisolated static let domain = "notebooks"
    nonisolated static let textLimit = 30_000

    private let container: ModelContainer
    private let isLive: Bool
    private let file = URL.cachesDirectory.appending(path: "spotlight.json")
    private var known: [String: String] = [:]
    private var isLoaded = false
    private var startsOver = false
    private var checksEverything = true
    private var changed: Set<UUID> = []
    private var pending: Task<Void, Never>?
    private let log = Logger(category: "spotlight")

    /// UI-test libraries never reach Spotlight.
    init(container: ModelContainer, isLive: Bool = !LaunchOptions.usesTestStorage) {
        self.container = container
        self.isLive = isLive && CSSearchableIndex.isIndexingAvailable()
        super.init()
        if self.isLive { CSSearchableIndex.default().indexDelegate = self }
    }

    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: SettingsKey.spotlight, default: true) }

    /// The words in a notebook were read again.
    func noteTextChanged(_ id: UUID) {
        changed.insert(id)
    }

    func schedule(_ library: LibraryStore, after delay: Duration = .seconds(3)) {
        guard isLive else { return }
        pending?.cancel()
        pending = Task { [weak self, weak library] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, let library else { return }
            await self.update(library)
        }
    }

    // MARK: What to index

    static func entries(_ records: [NotebookRecord]) -> [SpotlightEntry] {
        records.filter { !$0.isTrashed && !$0.isLocked }.map {
            // A cover that shows the page is handed over again when covers are drawn anew: 1.0.0 could give a blank page.
            let drawn = $0.coverStyleRaw == CoverStyle.firstPage.rawValue ? "-r\(CoverRenderer.version)" : ""
            return SpotlightEntry(id: $0.id, title: $0.title.orUntitled, pageCount: $0.pageCount, modifiedAt: $0.modifiedAt,
                                  coverKey: "\($0.coverStyleRaw)-\($0.clothRaw)-\($0.inksRaw)-\($0.coverSeed)-\($0.firstPageThumbKey ?? "")\(drawn)")
        }
    }

    /// The notebooks whose words are worth reading again: new ones, ones whose stamp moved, and ones just re-read.
    static func candidates(_ entries: [SpotlightEntry], known: [String: String], changed: Set<UUID>, everything: Bool) -> [SpotlightEntry] {
        entries.filter { entry in
            everything || changed.contains(entry.id) || known[entry.id.uuidString].map { !$0.hasPrefix(entry.stamp + "|") } ?? true
        }
    }

    /// What Spotlight still holds that the library no longer offers it.
    static func removals(_ entries: [SpotlightEntry], known: [String: String]) -> [String] {
        let offered = Set(entries.map(\.id.uuidString))
        return known.keys.filter { !offered.contains($0) }.sorted()
    }

    /// A notebook's cover for Spotlight. None when the cover's page couldn't be read: no picture is better than a blank page.
    static func picture(of record: NotebookRecord, root: StorageRoot) async -> Data? {
        let request = record.coverRequest(width: 120, scale: 2, colorScheme: .light, contrast: .standard, root: root)
        await PageThumbnailer.ensureFirstPage(for: request, root: root)
        guard let cover = await CoverCache.shared.cover(for: request), cover.isWhole else { return nil }
        return cover.image.jpegData(compressionQuality: 0.8)
    }

    /// What to hand Spotlight of the candidates, and the signature each is remembered by. An update cancelled for a
    /// later one stops there, since a cover can come back empty then, and names the notebooks it leaves to that one.
    static func items(for candidates: [SpotlightEntry], texts: [UUID: String], known: [String: String], records: [NotebookRecord],
                      root: StorageRoot) async -> (items: [CSSearchableItem], signatures: [String: String], left: [UUID]) {
        var items: [CSSearchableItem] = []
        var signatures: [String: String] = [:]
        for (place, entry) in candidates.enumerated() {
            let text = texts[entry.id] ?? ""
            let signature = entry.signature(textBytes: text.utf8.count)
            guard known[entry.id.uuidString] != signature else { continue }
            var thumbnail: Data?
            if let record = records.first(where: { $0.id == entry.id }) { thumbnail = await picture(of: record, root: root) }
            if Task.isCancelled { return (items, signatures, candidates[place...].map(\.id)) }
            let item = CSSearchableItem(uniqueIdentifier: entry.id.uuidString, domainIdentifier: domain,
                                        attributeSet: attributes(for: entry, text: text, thumbnail: thumbnail))
            item.expirationDate = .distantFuture
            items.append(item)
            signatures[entry.id.uuidString] = signature
        }
        return (items, signatures, [])
    }

    static func attributes(for entry: SpotlightEntry, text: String, thumbnail: Data?) -> CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = entry.title
        attributes.contentDescription = String(localized: "Notebook, \(entry.pageCount) pages")
        attributes.textContent = String(text.prefix(textLimit))
        attributes.contentModificationDate = entry.modifiedAt
        attributes.thumbnailData = thumbnail
        return attributes
    }

    // MARK: Keeping in step

    func update(_ library: LibraryStore) async {
        guard isLive else { return }
        load()
        guard Self.isEnabled else { return await removeAll() }
        if startsOver {
            // Without the list of what was indexed, nothing says which items are stale: all of them go, and what the
            // library offers now is indexed afresh.
            do {
                try await CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [Self.domain])
                startsOver = false
                save()
            } catch {
                log.error("clearing Spotlight failed: \(error.localizedDescription)")
                return
            }
        }
        let records = library.notebooks()
        let entries = Self.entries(records)
        let index = CSSearchableIndex.default()

        let gone = Self.removals(entries, known: known)
        if !gone.isEmpty {
            do {
                try await index.deleteSearchableItems(withIdentifiers: gone)
                for id in gone { known[id] = nil }
            } catch {
                log.error("removing from Spotlight failed: \(error.localizedDescription)")
            }
        }

        let candidates = Self.candidates(entries, known: known, changed: changed, everything: checksEverything)
        checksEverything = false
        changed = []
        let texts = await Self.texts(for: candidates.map(\.id), in: container)
        let made = await Self.items(for: candidates, texts: texts, known: known, records: records, root: library.root)
        // What an update cancelled for a later one didn't get to is looked at again by that one.
        changed.formUnion(made.left)
        let items = made.items, signatures = made.signatures
        if !items.isEmpty {
            do {
                try await index.indexSearchableItems(items)
                known.merge(signatures) { _, new in new }
            } catch {
                log.error("indexing for Spotlight failed: \(error.localizedDescription)")
            }
        }
        if !gone.isEmpty || !items.isEmpty { save() }
    }

    func removeAll() async {
        guard isLive else { return }
        load()
        try? await CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [Self.domain])
        known = [:]
        checksEverything = true
        startsOver = false
        save()
    }

    /// Read on a background context, so a library full of PDF text stays off the main thread.
    private nonisolated static func texts(for ids: [UUID], in container: ModelContainer) async -> [UUID: String] {
        guard !ids.isEmpty else { return [:] }
        return await Task.detached(priority: .utility) {
            let context = ModelContext(container)
            var result: [UUID: String] = [:]
            for id in ids {
                if let text = LibraryIndex.searchRow(for: id, in: context)?.text { result[id] = String(text.prefix(textLimit)) }
            }
            return result
        }.value
    }

    /// What the file says was indexed, or nil when it is missing or unreadable (iPadOS may clear Caches).
    static func known(in data: Data?) -> [String: String]? {
        data.flatMap { try? JSONDecoder().decode([String: String].self, from: $0) }
    }

    private func load() {
        guard !isLoaded else { return }
        isLoaded = true
        let read = Self.known(in: try? Data(contentsOf: file))
        known = read ?? [:]
        startsOver = read == nil
        if startsOver { checksEverything = true }
    }

    private func save() {
        try? JSONEncoder().encode(known).write(to: file, options: .atomic)
    }

    // MARK: CSSearchableIndexDelegate

    /// The system lost its index and asks for everything again.
    nonisolated func searchableIndex(_ searchableIndex: CSSearchableIndex, reindexAllSearchableItemsWithAcknowledgementHandler acknowledgementHandler: @escaping () -> Void) {
        Task { @MainActor in
            self.forget()
            self.schedule(AppModel.shared.library, after: .zero)
        }
        acknowledgementHandler()
    }

    nonisolated func searchableIndex(_ searchableIndex: CSSearchableIndex, reindexSearchableItemsWithIdentifiers identifiers: [String],
                                     acknowledgementHandler: @escaping () -> Void) {
        Task { @MainActor in
            self.forget(identifiers)
            self.schedule(AppModel.shared.library, after: .zero)
        }
        acknowledgementHandler()
    }

    private func forget(_ identifiers: [String]? = nil) {
        load()
        if let identifiers { for id in identifiers { known[id] = nil } } else { known = [:] }
        checksEverything = true
    }
}

extension AppAction {
    /// A notebook picked from Spotlight's results.
    init?(spotlight activity: NSUserActivity) {
        guard activity.activityType == CSSearchableItemActionType,
              let id = (activity.userInfo?[CSSearchableItemActivityIdentifier] as? String).flatMap(UUID.init(uuidString:)) else { return nil }
        self = .open(id)
    }
}
