import SwiftUI

/// Chosen PDFs brought in one at a time, so one that fails doesn't stop the rest: how far it has got, the locked one
/// waiting for its password, and those that didn't come in.
@MainActor
@Observable
final class PDFImportRun: Identifiable {
    typealias Bring = @MainActor (URL, @escaping PDFImport.Password, @escaping PDFImport.Progress) async throws -> Void

    struct Missed: Identifiable {
        let id = UUID()
        let name: String
        let error: any Error

        var wasSkipped: Bool { (error as? ImportError) == .locked }

        var reason: String {
            if error is AddPagesError || error as? PackageError == .readOnly { return String(localized: "The notebook can't take it") }
            if let failure = error as? NotebookFile.Failure { return failure.reason }
            return switch error as? ImportError {
            case .locked: String(localized: "Skipped, it's locked")
            case .unreadable, .invalidPDF: String(localized: "Can't be read")
            case .empty: String(localized: "Has no pages")
            case nil: String(localized: "Couldn't be copied")
            }
        }
    }

    typealias Asking = PDFPasswordRequest.Asking

    /// What is coming in, for the notice that counts what didn't.
    enum Noun { case pdfs, files }

    let noun: Noun
    private(set) var names: [String] = []
    /// How many have come in or been missed.
    private(set) var done = 0
    /// How far through the one coming in now, from 0 to 1.
    private(set) var current = 0.0
    let password = PDFPasswordRequest()
    private(set) var missed: [Missed] = []
    private(set) var isFinished = false
    @ObservationIgnored private var waiting: [(url: URL, bring: Bring)] = []
    @ObservationIgnored private var running: Task<Void, Never>?

    var asking: Asking? { password.asking }
    var fraction: Double { min((Double(done) + current) / Double(max(names.count, 1)), 1) }
    var name: String? { names.indices.contains(done) ? names[done] : nil }
    /// Once it's over, whether something didn't come in other than what was skipped.
    var hasNews: Bool { isFinished && missed.contains { !$0.wasSkipped } }
    /// Whether others can join it: while it goes on, or has yet to tell what didn't come in.
    var takesMore: Bool { !isFinished || hasNews }
    /// Whether one of its notices is out: for a password, or for what didn't come in.
    var isAsking: Bool { asking != nil || hasNews }

    init(noun: Noun = .pdfs) {
        self.noun = noun
    }

    /// Brings in each of `urls` with `bring`, after any still waiting.
    func add(_ urls: [URL], bring: @escaping Bring) {
        waiting += urls.map { ($0, bring) }
        names += urls.map { $0.deletingPathExtension().lastPathComponent }
        isFinished = false
        if running == nil { running = Task { await work() } }
    }

    /// Waits until everything added has come in or been missed.
    func finish() async {
        while let running { await running.value }
    }

    /// The password typed for the locked PDF, or nil to skip it.
    func answer(_ typed: String?) { password.answer(typed) }

    private func work() async {
        while done < waiting.count {
            let index = done, item = waiting[index], name = names[index]
            current = 0
            do {
                try await item.bring(item.url, { [weak self] wrong in await self?.password.ask(name, wrong: wrong) },
                                     { [weak self] value in Task { @MainActor in self?.advance(index, to: value) } })
            } catch {
                missed.append(Missed(name: name, error: error))
            }
            done = index + 1
        }
        current = 0
        isFinished = true
        running = nil
    }

    private func advance(_ index: Int, to value: Double) {
        guard index == done, value > current else { return }
        current = value
    }
}

/// A PDF import as it shows: a thread once it has taken a moment, a notice asking for a locked one's password, and
/// at the end a notice naming what didn't come in.
struct PDFImportStatus: View {
    let run: PDFImportRun
    /// The edge the thread stands at: the shelf's foot, or the top of the editor, clear of its tools.
    var edge: VerticalEdge = .bottom
    let onEnd: () -> Void

    var body: some View { PDFImportThread(run: run, edge: edge).pdfImportNotices(run, onEnd: onEnd) }
}

struct PDFImportThread: View {
    let run: PDFImportRun
    var edge: VerticalEdge = .bottom
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.clear.frame(width: 0, height: 0)
            if shown, !run.isFinished, let name = run.name {
                ProgressView(value: run.fraction) {
                    Text("Importing “\(name)”")
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } currentValueLabel: {
                    if run.names.count > 1 {
                        Text("\(run.done + 1) of \(run.names.count)")
                    } else {
                        Text(run.fraction, format: .percent.precision(.fractionLength(0)))
                    }
                }
                .padding(.horizontal, Space.x4)
                .padding(.vertical, Space.x3)
                .frame(maxWidth: 420)
                .board(in: RoundedRectangle.bar)
                .padding(.horizontal, Space.x4)
                .padding(edge == .bottom ? .bottom : .top, edge == .bottom ? Space.x4 : Space.x2)
                .accessibilityIdentifier("pdfImport.progress")
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            shown = true
        }
    }
}

extension View {
    /// An import's notices: a locked PDF's password, then what didn't come in. Where several screens could show them, `isOut` picks this one.
    func pdfImportNotices(_ run: PDFImportRun, isOut: Bool? = nil, onEnd: @escaping () -> Void) -> some View {
        modifier(PDFImportNotices(run: run, isOut: isOut, onEnd: onEnd))
    }
}

private struct PDFImportNotices: ViewModifier {
    let run: PDFImportRun
    let isOut: Bool?
    let onEnd: () -> Void

    private static let most = 8

    func body(content: Content) -> some View {
        let told = run.missed.count
        content
            .pdfPasswordNotice(run.password, message: Text("Type its password to import it."), isOut: isOut)
            .notice(missedTitle, isPresented: Binding(get: { isOut != false && run.hasNews },
                                                      // More can have joined it as the notice closed.
                                                      set: { if !$0, run.isFinished, run.missed.count == told { onEnd() } }), message: missedMessage) {
                if run.names.count > 1 { missedRows }
            } actions: {
                Button("OK", role: .cancel) {}
            }
            .onChange(of: run.isFinished, initial: true) { _, finished in if finished, !run.hasNews { onEnd() } }
    }

    private var missedTitle: Text {
        if run.names.count == 1, let missed = run.missed.first { return Text("“\(missed.name)” wasn't imported") }
        let came = run.names.count - run.missed.count
        return run.noun == .files ? Text("\(came) of \(run.names.count) files imported") : Text("\(came) of \(run.names.count) PDFs imported")
    }

    private var missedMessage: Text {
        if run.names.count == 1, let missed = run.missed.first { return Text(missed.error.localizedDescription) }
        return Text("These didn't come in:")
    }

    private var missedRows: some View {
        VStack(spacing: 0) {
            ForEach(run.missed.prefix(Self.most)) { missed in
                HStack(alignment: .firstTextBaseline, spacing: Space.x3) {
                    Text(missed.name)
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    Spacer(minLength: Space.x2)
                    Text(missed.reason)
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
                .font(.subheadline)
                .padding(.vertical, Space.x2)
                .overlay(alignment: .top) { HairlineRule() }
                .accessibilityElement(children: .combine)
            }
            if run.missed.count > Self.most {
                (run.noun == .files ? Text("\(run.missed.count - Self.most) more files") : Text("\(run.missed.count - Self.most) more PDFs"))
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, Space.x2)
                    .overlay(alignment: .top) { HairlineRule() }
            }
        }
        .noticeBare()
        .accessibilityIdentifier("pdfImport.missed")
    }
}

/// A locked PDF waiting for its password. What is typed goes to that PDF and is kept nowhere.
@MainActor
@Observable
final class PDFPasswordRequest {
    /// The PDF's name, and whether the last password tried didn't open it.
    struct Asking: Equatable {
        let name: String
        let wrong: Bool
    }

    private(set) var asking: Asking?
    @ObservationIgnored private var answering: CheckedContinuation<String?, Never>?

    /// The password typed, or nil when it's skipped.
    func ask(_ name: String, wrong: Bool) async -> String? {
        answer(nil)
        return await withCheckedContinuation { continuation in
            answering = continuation
            asking = Asking(name: name, wrong: wrong)
        }
    }

    func answer(_ password: String?) {
        asking = nil
        let waiting = answering
        answering = nil
        waiting?.resume(returning: password)
    }
}

extension View {
    /// Asks for a locked PDF's password in a notice: Skip, or Unlock. After a wrong one the field is ruled tomato and says so.
    /// A screen that goes skips the PDF, unless `isOut` says that another can ask.
    func pdfPasswordNotice(_ request: PDFPasswordRequest, message: Text, isOut: Bool? = nil) -> some View {
        modifier(PDFPasswordNotice(request: request, message: message, isOut: isOut))
    }
}

private struct PDFPasswordNotice: ViewModifier {
    let request: PDFPasswordRequest
    let message: Text
    let isOut: Bool?
    @State private var password = ""

    func body(content: Content) -> some View {
        content
            .notice(Text("“\(request.asking?.name ?? "")” is locked"), isPresented: Binding(get: { isOut != false && request.asking != nil }, set: { _ in }),
                    message: request.asking?.wrong == true ? Text("That password didn't work. Try again.").foregroundStyle(Color.tomato) : message) {
                SecureField("Password", text: $password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .noticeFieldWrong(request.asking?.wrong == true)
                    .accessibilityIdentifier("pdfImport.password")
            } actions: {
                Button("Skip", role: .cancel) { answer(nil) }
                Button("Unlock") { answer(password) }
            }
            .onChange(of: isOut != false && request.asking?.wrong == true) { _, wrong in
                if wrong { AccessibilityNotification.Announcement(String(localized: "That password didn't work. Try again.")).post() }
            }
            .onDisappear { if isOut == nil, request.asking != nil { answer(nil) } }
    }

    private func answer(_ typed: String?) {
        request.answer(typed)
        password = ""
    }
}
