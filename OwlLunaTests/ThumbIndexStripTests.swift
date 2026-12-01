import XCTest
@testable import OwlLuna

@MainActor
final class ThumbIndexStripTests: XCTestCase {
    private let bar = VerticalBar(edge: .trailing, width: 84, margin: 12, top: 124, bottom: 34)
    private let band = TopBand(height: 82, top: 6, leading: 16, trailing: 144)

    func testAFoldedDuoKeepsThePlacesInItsColumn() {
        XCTAssertEqual(ThumbIndex.Strip.of(bar: bar, band: nil, compact: true, phone: true), .column(bar))
    }

    func testAnOpenedDuoHeldSidewaysKeepsThemInItsColumn() {
        XCTAssertEqual(ThumbIndex.Strip.of(bar: bar, band: nil, compact: false, phone: true), .column(bar))
    }

    func testAnOpenedDuoHeldUprightKeepsThemAlongItsBand() {
        XCTAssertEqual(ThumbIndex.Strip.of(bar: nil, band: band, compact: false, phone: true), .band(band))
    }

    func testOtherPhonesAndIPadsKeepTheSidebar() {
        XCTAssertNil(ThumbIndex.Strip.of(bar: nil, band: nil, compact: true, phone: true))
        XCTAssertNil(ThumbIndex.Strip.of(bar: nil, band: nil, compact: false, phone: true))
        XCTAssertNil(ThumbIndex.Strip.of(bar: nil, band: nil, compact: false, phone: false))
        XCTAssertNil(ThumbIndex.Strip.of(bar: bar, band: nil, compact: false, phone: false))
    }

    func testAnIPadInACompactWindowWithAColumnUsesIt() {
        XCTAssertEqual(ThumbIndex.Strip.of(bar: bar, band: nil, compact: true, phone: false), .column(bar))
    }
}
