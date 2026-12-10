import Foundation
import UniformTypeIdentifiers

/// Chosen notebooks as one file, each whole: a backup that holds only them. It comes in the way a backup is
/// restored, so nothing in the library is replaced, and a version that only knows backups can restore it.
enum NotebookFile {
    static let fileExtension = "owllunanotebook"
    /// Files providers can report one as generic data, as they do a backup; what is chosen is checked before anything comes in.
    static let importContentTypes: [UTType] = [.owlLunaNotebooks, .appleArchive, .data]
    private static let backupExtensions: Set<String> = [LibraryBackup.fileExtension, "scribebackup"]

    /// Whether a URL the app was opened with is a file of notebooks to bring in.
    static func isOne(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }
        if url.pathExtension.lowercased() == fileExtension { return true }
        return (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType?.conforms(to: .owlLunaNotebooks)) == true
    }

    static func isBackup(_ url: URL) -> Bool { backupExtensions.contains(url.pathExtension.lowercased()) }

    /// Named after the notebook, or after how many there are.
    static func fileName(titles: [String]) -> String {
        let name = titles.count == 1 ? titles[0].orUntitled : String(localized: "\(titles.count) Notebooks")
        return NotebookExporter.fileName(name, extension: fileExtension)
    }

    /// What stopped a file being written or brought in, said of the file rather than of a backup.
    enum Failure: LocalizedError, Equatable {
        case notOne, isBackup, newer, notWritten, unreadable, unverified
        case unsaved([String])

        var errorDescription: String? {
            switch self {
            case .notOne: String(localized: "This file isn't an OwlLuna notebook file.")
            case .isBackup: LibraryBackup.Failure.wholeLibrary.errorDescription
            case .newer: String(localized: "This file was made by a newer version of OwlLuna. Update the app, then import it.")
            case .notWritten: String(localized: "The file couldn't be written.")
            case .unreadable: String(localized: "This file couldn't be read. It may be damaged or not fully downloaded yet.")
            case .unverified: String(localized: "The finished file didn't match your notebooks when it was checked, so it wasn't kept. Try again.")
            case .unsaved(let titles):
                String(localized: "Your latest changes to \(titles.map { String(localized: "“\($0)”") }.formatted(.list(type: .and))) couldn't be saved, so the file would be missing them. Try again once they're saved.")
            }
        }

        /// In a list of files that didn't come in, beside the file's name.
        var reason: String {
            switch self {
            case .notOne: String(localized: "Isn't a notebook file")
            case .isBackup: String(localized: "Is a backup")
            case .newer: String(localized: "Needs a newer OwlLuna")
            case .notWritten, .unreadable, .unverified, .unsaved: String(localized: "Can't be read")
            }
        }

        /// A backup's failure in these words, or the error as it is: a full disk and a missing passcode read the same for both.
        static func explaining(_ error: Error) -> Error {
            switch error as? LibraryBackup.Failure {
            case .notABackup: notOne
            case .wholeLibrary: isBackup
            case .newer: newer
            case .archive: notWritten
            case .unreadable: unreadable
            case .unverified: unverified
            case .unsaved(let titles): unsaved(titles)
            case .needsPasscode, .noRoom, nil: error
            }
        }
    }
}

extension LibraryBackup.Summary {
    mutating func add(_ other: LibraryBackup.Summary) {
        added += other.added
        copies += other.copies
        unchanged += other.unchanged
        cardsMerged += other.cardsMerged
        unreadable += other.unreadable
        arrived += other.arrived
    }

    /// "Added 3 notebooks. 1 notebook was already here." `title` names the notebook when one came in and nothing else is to be said.
    func importMessage(title: String? = nil) -> String {
        if let title, added == 1, notebooks == 1 { return String(localized: "Added “\(title)”") }
        var parts: [String] = []
        if added > 0 { parts.append(String(localized: "Added \(added) notebooks.")) }
        if copies > 0 { parts.append(String(localized: "\(copies) notebooks differ from the ones in your library, so they came in as copies.")) }
        if unchanged > 0 { parts.append(String(localized: "\(unchanged) notebooks were already here.")) }
        if cardsMerged > 0 { parts.append(String(localized: "\(cardsMerged) notebooks were already here, and took in flashcards and reviews from the file.")) }
        if unreadable > 0 { parts.append(String(localized: "\(unreadable) notebooks in the file couldn't be read and were left out.")) }
        return parts.isEmpty ? String(localized: "The file had no notebooks in it.") : parts.joined(separator: " ")
    }
}
