import SwiftUI

extension Color {
    init(_ rgba: OwlLunaRGBA) { self.init(.sRGB, red: rgba.r, green: rgba.g, blue: rgba.b, opacity: rgba.a) }
}

/// The app icon as a square tile, as Settings › About shows it.
struct OwlLunaMark: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette: OwlLunaPalette = colorScheme == .dark ? .night : .icon(.cobalt, .light)
        Canvas { context, size in
            context.withCGContext { cg in
                cg.translateBy(x: 0, y: size.height)
                cg.scaleBy(x: 1, y: -1)
                OwlLunaArt.draw(in: cg, size: size.width, palette: palette)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(TileShape())
    }
}

/// The icon's corner: 22.5% of the side, continuous.
private struct TileShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: rect.width * 0.225, style: .continuous)
    }
}
