import SwiftUI

/// A voice note's controls in the arrange bar: play it, name it, share what was said.
struct VoiceNoteControls: View {
    let session: EditorSession
    let item: PageItem
    let note: VoiceNote
    /// Whether its name is being asked for or its audio shared, when the page leaves the keys alone.
    @Binding var isBusy: Bool
    @State private var renaming = false
    @State private var title = ""
    @State private var shared: SharedAudio?

    private struct SharedAudio: Identifiable {
        let id = UUID()
        let urls: [URL]
    }

    var body: some View {
        let recorder = session.recorder
        let playing = recorder.playsNote && recorder.playingID == item.id && !recorder.isPaused
        HStack(spacing: 0) {
            Button { recorder.toggleNote(item) } label: { Label(playing ? "Pause" : "Play", systemImage: playing ? "pause.fill" : "play.fill") }
                .accessibilityIdentifier("editor.arrange.play")
            Button {
                title = note.title
                renaming = true
            } label: {
                Label("Rename Voice Note", systemImage: "pencil")
            }
            .accessibilityIdentifier("editor.arrange.rename")
            Button(action: share) { Label("Share Audio…", systemImage: "square.and.arrow.up") }
                .accessibilityIdentifier("editor.arrange.share")
        }
        .notice("Rename Voice Note", isPresented: $renaming, message: Text("Leave it empty to take its name off.")) {
            TextField("Name", text: $title)
                .accessibilityIdentifier("voice.rename.field")
        } actions: {
            Button("Cancel", role: .cancel) {}
            Button("Save") { session.setVoiceNoteTitle(title) }
        }
        .sheet(item: $shared) { files in
            ShareSheet(items: files.urls)
                .presentationCornerRadius(Radius.sheet)
                .appModels()
                .onDisappear { ExportFolder.discard(files.urls) }
        }
        .onChange(of: renaming || shared != nil) { _, busy in isBusy = busy }
        .onDisappear { isBusy = false }
    }

    private func share() {
        Task {
            do {
                if let urls = try await session.recorder.files(sharing: item) { shared = SharedAudio(urls: urls) }
            } catch {
                session.recorder.errorMessage = error.localizedDescription
            }
        }
    }
}
