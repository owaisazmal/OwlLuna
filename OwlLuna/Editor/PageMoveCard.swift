import SwiftUI

/// Move in the selection's foot bar: a card that sends the selected pages to the start, to the end, or after a page whose number is typed.
struct PageMoveMenu: View {
    let count: Int
    let pageCount: Int
    let words: Bool
    /// Sets the selected pages down in the gap at a slot, and says where they went.
    let move: (_ slot: Int, _ announcement: String) -> Void
    @State private var askingAfter = false
    @State private var typed = ""

    var body: some View {
        OwlLunaMenu(count == 1 ? Text("Move Page") : Text("Move \(count) Pages")) {
            Button { move(0, String(localized: "Moved \(count) pages to the start")) } label: {
                Label("To the Start", systemImage: "arrow.up.to.line")
            }
            .accessibilityIdentifier("navigator.move.start")
            Button { move(pageCount, String(localized: "Moved \(count) pages to the end")) } label: {
                Label("To the End", systemImage: "arrow.down.to.line")
            }
            .accessibilityIdentifier("navigator.move.end")
            Button {
                typed = ""
                askingAfter = true
            } label: {
                Label("After Page…", systemImage: "arrow.turn.down.right")
            }
            .accessibilityIdentifier("navigator.move.after")
        } label: {
            PageActionLabel("Move", systemImage: PageAction.move, words: words)
        }
        .accessibilityHint(Text("Moves the selected pages"))
        .accessibilityIdentifier("navigator.selection.move")
        .notice(count == 1 ? Text("Move Page After") : Text("Move \(count) Pages After"), isPresented: $askingAfter,
                message: Text("Type a page number up to \(pageCount).")) {
            TextField("Page number", text: $typed)
                .keyboardType(.numbersAndPunctuation)
                .noticeFieldWrong(!typed.isEmpty && page == nil)
                .accessibilityIdentifier("navigator.move.page")
        } actions: {
            Button("Cancel", role: .cancel) {}
            Button("Move", action: moveAfter)
                .disabled(page == nil)
                .accessibilityIdentifier("navigator.move.confirm")
        }
    }

    /// The page typed, checked as Go to page checks it. One of the selected pages will do.
    private var page: Int? {
        guard let number = Int(typed.trimmingCharacters(in: .whitespaces)), (1...max(pageCount, 1)).contains(number) else { return nil }
        return number
    }

    private func moveAfter() {
        guard let page else { return }
        move(page, String(localized: "Moved \(count) pages after page \(page)"))
    }
}
