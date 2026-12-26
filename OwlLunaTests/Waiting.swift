import Foundation

/// Waits `pause`, then until `condition` holds. Looks are counted, not seconds, so a test doesn't fail for a machine that stood still.
nonisolated(nonsending) func waitUntil(_ limit: TimeInterval = 60, after pause: TimeInterval = 0, every gap: TimeInterval = 0.02,
                                       _ condition: () async throws -> Bool) async rethrows {
    if pause > 0 { try? await Task.sleep(for: .seconds(pause)) }
    for _ in 0..<Int(limit / gap) {
        if try await condition() { return }
        try? await Task.sleep(for: .seconds(gap))
    }
}
