import XCTest
@testable import OwlLuna

final class EditorWarmUpTests: XCTestCase {
    func testTheEditorsViewTypesAreMadeOffTheMainThreadWithoutAView() async {
        let (count, distinct) = await Task.detached {
            let types = EditorView.viewTypes
            return (types.count, Set(types.map { ObjectIdentifier($0) }).count)
        }.value
        XCTAssertGreaterThan(count, 10)
        XCTAssertEqual(distinct, count, "each one a view of its own")
    }

    @MainActor
    func testItWarmsUpOnceHoweverOftenItIsAsked() async {
        // The app the tests run in may have warmed up already.
        await EditorWarmUp.forget()
        let before = EditorWarmUp.runs
        EditorWarmUp.start()
        EditorWarmUp.start()
        for _ in 0..<200 where EditorWarmUp.runs == before { try? await Task.sleep(for: .milliseconds(25)) }
        EditorWarmUp.start()
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(EditorWarmUp.runs, before + 1)
    }
}
