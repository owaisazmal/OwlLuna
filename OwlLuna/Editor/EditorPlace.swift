import CoreGraphics
import Foundation

/// Where a notebook's pages were left in a tab, for the tab to come back to: the zoom, and a point of a page with
/// where in the view it stood.
struct EditorPlace: Equatable {
    /// The page the point is on.
    var pageID: UUID
    /// The point, in the page's own points.
    var point: CGPoint
    /// Where the point stood in the view, as a share of the view's size.
    var share: CGPoint
    var zoom: CGFloat
    /// A zoom picked for the pages, which comes back though a pinch couldn't reach it.
    var pickedZoom: CGFloat?
    /// The page's top stood just under the bar, where it comes back whatever the view's height.
    var isAtPageTop = false
    /// How much further up than that the pages were, in the page's own points.
    var abovePageTop: CGFloat = 0
    /// The page is a whiteboard that was open on its own; the point is its middle.
    var isBoardOpen = false
    /// The zoom the stack of pages comes back at when an open whiteboard is closed.
    var stackZoom: CGFloat = 1
    /// Where each whiteboard was left.
    var boards: [UUID: Board] = [:]

    /// A whiteboard's middle, in its own points, and its zoom.
    struct Board: Equatable {
        var middle: CGPoint
        var zoom: CGFloat
    }
}
