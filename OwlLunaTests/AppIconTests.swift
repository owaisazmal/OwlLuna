import XCTest
import SwiftUI
@testable import OwlLuna

@MainActor
final class AppIconTests: XCTestCase {
    /// Each alternate is declared in the generated Info.plist, or the system refuses to switch to it.
    func testEveryAlternateIconIsDeclared() throws {
        let icons = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: Device.isPhone ? "CFBundleIcons" : "CFBundleIcons~ipad") as? [String: Any])
        let alternates = try XCTUnwrap(icons["CFBundleAlternateIcons"] as? [String: Any])
        let names = AppIconChoice.allCases.compactMap(\.iconName)
        XCTAssertEqual(names.count, AppIconChoice.allCases.count - 1)
        for name in names {
            XCTAssertNotNil(alternates[name], "\(name) isn't in CFBundleAlternateIcons")
        }
        let primary = try XCTUnwrap(icons["CFBundlePrimaryIcon"] as? [String: Any])
        XCTAssertEqual(primary["CFBundleIconName"] as? String, "AppIcon")
    }

    /// Settings shows a preview of each icon, drawn for light and dark.
    func testEveryPreviewLoads() {
        for choice in AppIconChoice.allCases {
            for style in [UIUserInterfaceStyle.light, .dark] {
                let traits = UITraitCollection(userInterfaceStyle: style)
                XCTAssertNotNil(UIImage(named: choice.previewName, in: .main, compatibleWith: traits), "\(choice.previewName) \(style.rawValue)")
            }
        }
    }

    /// The icons are files made from the drawing, so a change to the drawing has to be followed by Scripts/AppIcon.
    func testEveryPreviewIsTheDrawingAsItIsNow() throws {
        let light = UITraitCollection(userInterfaceStyle: .light)
        for choice in AppIconChoice.allCases {
            let preview = try XCTUnwrap(UIImage(named: choice.previewName, in: .main, compatibleWith: light)?.cgImage)
            let theme = try XCTUnwrap(OwlLunaTheme(rawValue: choice.rawValue))
            XCTAssertLessThan(try furthestPixel(of: preview, from: .icon(theme, .light)), 40, "\(choice.previewName) is not today's drawing")
        }
    }

    func testTheAboutMarkIsTheLogoByDayAndAtNight() throws {
        for (scheme, palette) in [(ColorScheme.light, OwlLunaPalette.icon(.cobalt, .light)), (.dark, .night)] {
            let mark = ImageRenderer(content: OwlLunaMark().frame(width: 1024, height: 1024).environment(\.colorScheme, scheme))
            XCTAssertLessThan(try furthestPixel(of: XCTUnwrap(mark.cgImage), from: palette, inset: 20), 40, "\(scheme)")
        }
    }

    /// The largest difference, out of 255, between a picture and the logo in `palette`, both 180 px wide. `inset` leaves out rounded corners.
    private func furthestPixel(of picture: CGImage, from palette: OwlLunaPalette, inset: Int = 0) throws -> Int {
        func bitmap(_ side: Int) throws -> CGContext {
            let context = try XCTUnwrap(CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            context.interpolationQuality = .high
            return context
        }
        func pixels(_ image: CGImage) throws -> [UInt8] {
            let side = 180 - 2 * inset, context = try bitmap(side)
            context.draw(image, in: CGRect(x: -inset, y: -inset, width: 180, height: 180))
            return Array(UnsafeRawBufferPointer(start: context.data, count: side * side * 4))
        }
        let logo = try bitmap(1024)
        OwlLunaArt.draw(in: logo, size: 1024, palette: palette)
        return try XCTUnwrap(zip(pixels(picture), pixels(XCTUnwrap(logo.makeImage()))).map { abs(Int($0) - Int($1)) }.max())
    }

    func testChoiceFollowsTheAlternateIconName() {
        XCTAssertEqual(AppIconChoice(iconName: nil), .cobalt)
        XCTAssertEqual(AppIconChoice(iconName: "AppIcon-Moss"), .moss)
        XCTAssertEqual(AppIconChoice(iconName: "AppIcon-Unknown"), .cobalt)
        for choice in AppIconChoice.allCases {
            XCTAssertEqual(AppIconChoice(iconName: choice.iconName), choice)
        }
    }
}
