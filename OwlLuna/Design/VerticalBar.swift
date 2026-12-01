import SwiftUI

/// The column iOS 27.1 keeps down one side of an iPhone Duo, folded or opened sideways, for the status bar and bar buttons.
/// Where there is one, the library and the editor put their own controls in it as a rail.
struct VerticalBar: Equatable {
    var edge: HorizontalEdge
    /// The column's width: the window's safe area on that side.
    var width: CGFloat
    /// What the rail keeps clear of: the screen's edge beside it, the status bar above and the home indicator below.
    var margin: CGFloat
    var top: CGFloat
    var bottom: CGFloat

    /// The rail's own width, inside the column.
    var railWidth: CGFloat { width - margin }
}

/// The band an iPhone Duo opened out and held upright keeps across its top for the status bar and bar buttons, where
/// sideways it has the column. The editor puts its controls in it as a row.
struct TopBand: Equatable {
    /// The band's depth: the window's safe area at the top.
    var height: CGFloat
    /// Where the system's region for a bar starts under the screen's top edge.
    var top: CGFloat
    /// What the row keeps clear of: the screen's edge at its start and the status bar at its end.
    var leading: CGFloat
    var trailing: CGFloat
}

extension EnvironmentValues {
    @Entry var verticalBar: VerticalBar?
}

extension View {
    /// Stands `rail` in the vertical bar's column, clear of the status bar, or `row` along the top band, over this view.
    func systemBar<Rail: View, Row: View>(rail bar: VerticalBar?, band: TopBand?, @ViewBuilder rail: () -> Rail,
                                         @ViewBuilder row: () -> Row) -> some View {
        overlay {
            if let bar {
                rail()
                    .frame(width: bar.railWidth)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, bar.top)
                    .padding(.bottom, bar.bottom)
                    .padding(bar.edge == .leading ? .leading : .trailing, bar.margin)
                    .frame(maxWidth: .infinity, alignment: bar.edge == .leading ? .leading : .trailing)
                    .ignoresSafeArea()
            } else if let band {
                row()
                    .frame(height: ToolTray.button)
                    .padding(.top, band.top + max(band.height - band.top - ToolTray.button, 0) / 2)
                    .padding(.leading, band.leading)
                    .padding(.trailing, band.trailing)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .ignoresSafeArea()
            }
        }
    }
}

/// Reads the window's vertical bar for whatever it sits behind.
struct VerticalBarReader: View {
    let onChange: (VerticalBar?) -> Void

    var body: some View { WindowReader(read: Self.bar(in:), onChange: onChange) }

    static func bar(in window: UIWindow) -> VerticalBar? {
        #if targetEnvironment(macCatalyst)
        return nil
        #else
        guard #available(iOS 27.1, *) else { return nil }
        let edge: HorizontalEdge
        switch window.traitCollection.verticalBarEdge {
        case .leading: edge = .leading
        case .trailing: edge = .trailing
        default: return nil
        }
        let onRight = (edge == .trailing) != (window.effectiveUserInterfaceLayoutDirection == .rightToLeft)
        let width = onRight ? window.safeAreaInsets.right : window.safeAreaInsets.left
        guard width > 0 else { return nil }
        // The system's own region for a bar as wide as the column: its insets keep clear of the camera and the corners.
        let region = window.edgeInsets(for: .bar(onEdge: onRight ? .right : .left, extent: width))
        let margin = onRight ? region.right : region.left
        guard width - margin >= ToolTray.button else { return nil }
        return VerticalBar(edge: edge, width: width, margin: margin, top: region.top, bottom: region.bottom)
        #endif
    }
}

/// Reads the window's top band for whatever it sits behind.
struct TopBandReader: View {
    let onChange: (TopBand?) -> Void

    var body: some View { WindowReader(read: Self.band(in:), onChange: onChange) }

    static func band(in window: UIWindow) -> TopBand? {
        #if targetEnvironment(macCatalyst)
        return nil
        #else
        let traits = window.traitCollection
        // Only an iPhone Duo opened out is a phone that is regular both ways; sideways it keeps the column instead.
        guard #available(iOS 27.1, *), Device.isPhone, traits.horizontalSizeClass == .regular, traits.verticalSizeClass == .regular,
              traits.verticalBarEdge != .leading, traits.verticalBarEdge != .trailing else { return nil }
        let height = window.safeAreaInsets.top
        guard height >= ToolTray.button else { return nil }
        let region = window.edgeInsets(for: .bar(onEdge: UIRectEdge.top, extent: height))
        let rightToLeft = window.effectiveUserInterfaceLayoutDirection == .rightToLeft
        return TopBand(height: height, top: region.top, leading: rightToLeft ? region.right : region.left,
                       trailing: rightToLeft ? region.left : region.right)
        #endif
    }
}

/// Reads something of the window's whenever the view behind it moves to a window or is laid out again.
private struct WindowReader<Value: Equatable>: UIViewRepresentable {
    let read: (UIWindow) -> Value?
    let onChange: (Value?) -> Void

    func makeUIView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.isUserInteractionEnabled = false
        view.read = read
        view.onChange = onChange
        return view
    }

    func updateUIView(_ view: ReaderView, context: Context) { view.onChange = onChange }

    final class ReaderView: UIView {
        var read: ((UIWindow) -> Value?)?
        var onChange: ((Value?) -> Void)?
        private var last: Value??

        override init(frame: CGRect) {
            super.init(frame: frame)
            var traits: [UITrait] = [UITraitHorizontalSizeClass.self, UITraitVerticalSizeClass.self]
            #if !targetEnvironment(macCatalyst)
            if #available(iOS 27.1, *) { traits += UITraitCollection.systemTraitsAffectingVerticalBarEdge }
            #endif
            // A turn can move the safe area before the vertical bar's edge changes, so read again when it does.
            registerForTraitChanges(traits) { (view: ReaderView, _: UITraitCollection) in view.report() }
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            report()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            report()
        }

        private func report() {
            let value = window.flatMap { read?($0) }
            guard last != .some(value) else { return }
            last = .some(value)
            let onChange = onChange
            Task { @MainActor in onChange?(value) }
        }
    }
}
