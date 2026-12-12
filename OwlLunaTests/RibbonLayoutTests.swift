import XCTest
import SwiftUI
@testable import OwlLuna

@MainActor
final class RibbonLayoutTests: XCTestCase {
    func testTheFootMakesRoomForTheNotchAtTheWidthTheRibbonIs() {
        let narrow = RibbonLayout.size(content: CGSize(width: 30, height: 36), minWidth: 44, inset: 8)
        XCTAssertEqual(narrow.width, 44)
        XCTAssertEqual(narrow.height, 36 + 16 + 44 * RibbonShape.notch, accuracy: 0.001)
        let wide = RibbonLayout.size(content: CGSize(width: 70, height: 90), minWidth: 44, inset: 8)
        XCTAssertEqual(wide.width, 70)
        XCTAssertEqual(wide.height, 90 + 16 + 70 * RibbonShape.notch, accuracy: 0.001)
    }

    func testTheCentreOfTheBodyIsHalfWayBetweenTheTopAndTheNotch() {
        for width: CGFloat in [44, 61.5, 120] {
            let bounds = CGRect(x: 10, y: 20, width: width, height: 90)
            let apex = bounds.maxY - width * RibbonShape.notch
            XCTAssertEqual(RibbonLayout.bodyCentre(in: bounds).y - bounds.minY, apex - RibbonLayout.bodyCentre(in: bounds).y, accuracy: 0.001)
            XCTAssertEqual(RibbonLayout.bodyCentre(in: bounds).x, bounds.midX)
        }
    }

    /// Rendered, the content sits as far below the top as above the notch's apex, whatever its size.
    func testContentIsCentredAboveTheNotchWhenDrawn() throws {
        for content in [CGSize(width: 20, height: 34), CGSize(width: 44, height: 34), CGSize(width: 76, height: 110)] {
            let view = RibbonLayout { Color(red: 1, green: 0, blue: 0).frame(width: content.width, height: content.height) }
                .background(Color(red: 0, green: 0, blue: 1))
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let image = try XCTUnwrap(renderer.cgImage)
            let expected = RibbonLayout.size(content: content, minWidth: 44, inset: Space.x2)
            XCTAssertEqual(CGFloat(image.width), expected.width.rounded(.up), accuracy: 1)
            XCTAssertEqual(CGFloat(image.height), expected.height.rounded(.up), accuracy: 1)
            let rows = redRows(image, column: image.width / 2)
            let top = try XCTUnwrap(rows.first), bottom = try XCTUnwrap(rows.last) + 1
            let apex = expected.height - expected.width * RibbonShape.notch
            XCTAssertEqual(CGFloat(top), Space.x2, accuracy: 1, "content \(content)")
            XCTAssertEqual(apex - CGFloat(bottom), CGFloat(top), accuracy: 1, "content \(content)")
        }
    }

    private func redRows(_ image: CGImage, column: Int) -> [Int] {
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (0..<height).filter { row in
            let i = (row * width + column) * 4
            return pixels[i] > 200 && pixels[i + 2] < 60
        }
    }
}
