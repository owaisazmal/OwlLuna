import PencilKit

/// The first notebook opened in a launch waits for the Swift runtime to make the editor's view types, for PencilKit's
/// first canvas and for the look for a camera. Done once while the library sits idle, or alongside the first notebook's
/// pages loading, less of it waits for a tap.
@MainActor
enum EditorWarmUp {
    private static var started = false
    private static var running = false
    /// Keeps what was made in use, so an optimised build doesn't leave the making out.
    private static var made = 0
    private(set) static var runs = 0

    static func start() {
        guard !started else { return }
        started = true
        running = true
        Task.detached(priority: .utility) {
            let types = EditorView.viewTypes.reduce(0) { $0 ^ ObjectIdentifier($1).hashValue }
            PhotoCamera.lookForCamera()
            await MainActor.run {
                made = types
                runs += 1
                running = false
                _ = PKCanvasView()
            }
        }
    }

    #if DEBUG
    /// Lets the next `start` warm up again, once any warm-up under way is done.
    static func forget() async {
        while running { try? await Task.sleep(for: .milliseconds(10)) }
        started = false
    }
    #endif
}
