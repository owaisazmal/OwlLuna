import Foundation

/// The pages ticked in the Pages grid while selecting.
struct PageSelection: Equatable {
    private(set) var ids: Set<UUID> = []
    /// The page ticked last, where a Shift-click's run starts.
    private(set) var anchor: UUID?

    init(_ ids: some Sequence<UUID> = [UUID]()) {
        self.ids = Set(ids)
    }

    var isEmpty: Bool { ids.isEmpty }
    var count: Int { ids.count }

    func contains(_ id: UUID) -> Bool { ids.contains(id) }

    mutating func toggle(_ id: UUID) {
        if ids.remove(id) == nil {
            ids.insert(id)
            anchor = id
        } else if anchor == id {
            anchor = nil
        }
    }

    /// Ticks every page from the anchor to `id`. With no anchor in `pages` it ticks `id` alone.
    mutating func extend(to id: UUID, in pages: [UUID]) {
        guard let end = pages.firstIndex(of: id) else { return }
        let start = anchor.flatMap(pages.firstIndex(of:)) ?? end
        ids.formUnion(pages[min(start, end)...max(start, end)])
        anchor = id
    }

    mutating func selectAll(_ pages: [UUID]) {
        ids = Set(pages)
    }

    mutating func clear() {
        ids = []
        anchor = nil
    }

    /// Forgets pages the notebook no longer has, after a delete or an undo.
    mutating func keep(only pages: [UUID]) {
        ids.formIntersection(pages)
        if let anchor, !ids.contains(anchor) { self.anchor = nil }
    }

    /// The ticked pages in the notebook's order.
    func ordered(in pages: [UUID]) -> [UUID] { pages.filter(ids.contains) }
}

/// Where pages that move together end up.
enum PageOrder {
    /// `pages` once `moving` are lifted out and set down together, in their own order, in the gap at `slot`.
    /// Gaps are counted in the order before the move: 0 is before the first page, `pages.count` after the last.
    static func moving(_ moving: Set<UUID>, toSlot slot: Int, in pages: [UUID]) -> [UUID] {
        let slot = min(max(slot, 0), pages.count)
        let lifted = pages.filter(moving.contains)
        guard !lifted.isEmpty else { return pages }
        return pages[..<slot].filter { !moving.contains($0) } + lifted + pages[slot...].filter { !moving.contains($0) }
    }

    /// The gap a drop on the page at `target` stands for: after it when the first page lifted comes before it,
    /// otherwise before it. One page dropped this way takes the target's place, as it always has.
    static func slot(droppingOn target: Int, moving: Set<UUID>, in pages: [UUID]) -> Int {
        guard let first = pages.firstIndex(where: moving.contains) else { return target }
        return first < target ? target + 1 : target
    }
}
