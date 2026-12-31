import SwiftUI
import XCTest
@testable import OwlLuna

/// Sheets and covers take no style from the view under them, and their progress was once the system's spinner.
@MainActor
final class ThreadProgressTests: XCTestCase {
    private struct Screen: View {
        let covers: Bool
        @State private var isOut = false

        var body: some View {
            Color.clear
                .sheet(isPresented: covers ? .constant(false) : $isOut) { waiting }
                .fullScreenCover(isPresented: covers ? $isOut : .constant(false)) { waiting }
                .onAppear { isOut = true }
        }

        private var waiting: some View { NavigationStack { ProgressView() }.appModels() }
    }

    private func spinner(in view: UIView) -> UIActivityIndicatorView? {
        (view as? UIActivityIndicatorView) ?? view.subviews.lazy.compactMap(spinner).first
    }

    func testProgressIsAThreadInEverySheetAndCover() async throws {
        let plain = try PagesOnScreen.window(self, UIHostingController(rootView: ProgressView()), size: PagesOnScreen.portrait)
        await waitUntil(10) { self.spinner(in: plain) != nil }
        XCTAssertNotNil(spinner(in: plain), "the system's own is a spinner")
        for covers in [false, true] {
            let screen = UIHostingController(rootView: Screen(covers: covers))
            let window = try PagesOnScreen.window(self, screen, size: PagesOnScreen.portrait)
            await waitUntil(10) { screen.presentedViewController?.isBeingPresented == false }
            XCTAssertNotNil(screen.presentedViewController)
            XCTAssertNil(spinner(in: window), covers ? "in a cover" : "in a sheet")
            screen.dismiss(animated: false)
        }
    }

    /// Find's bar measures its parts at their ideal size.
    func testAShortThreadKeepsItsLengthWhereABarMeasuresIt() {
        let thread = UIHostingController(rootView: ProgressView().controlSize(.small).progressViewStyle(.thread).fixedSize())
        XCTAssertEqual(thread.sizeThatFits(in: CGSize(width: 300, height: 100)).width, 28, accuracy: 0.5)
    }
}
