import Foundation
import Observation

/// How far undo has been turned back or forward while Undo or Redo is held, and the steps taken as it turns.
@MainActor
@Observable
final class UndoTurn {
    /// How many steps could be undone when it began: where the wheel's mark stands.
    private(set) var start: Int
    /// How many can be undone where the pages are now.
    private(set) var at: Int
    /// Every step there is, undone or not.
    private(set) var total: Int
    /// Where it has been turned to. The pages follow as fast as they are drawn.
    private(set) var wanted: Int
    /// Where the wheel stands, between two steps while it is dragged.
    private(set) var place: Double
    private(set) var isHeld = false
    /// What the last step before it began is called.
    let name: String
    /// The button that brought the wheel out, in the window's points, and whether the wheel goes to its side.
    let button: CGRect?
    let isBeside: Bool
    /// Another change was made meanwhile, so the steps it stood for are no longer these.
    private(set) var isOver = false

    @ObservationIgnored private let session: EditorSession
    @ObservationIgnored private var registrations: Int
    @ObservationIgnored private var isDrawing = false
    /// Where the wheel stood when it was taken hold of.
    @ObservationIgnored private var grip = 0.0
    @ObservationIgnored private lazy var ticks = WheelTicks()

    init(session: EditorSession, button: CGRect? = nil, isBeside: Bool = false) {
        self.session = session
        self.button = button
        self.isBeside = isBeside
        let undo = session.document.undoManager
        start = undo.undoCount
        at = undo.undoCount
        total = undo.undoCount + undo.redoCount
        wanted = undo.undoCount
        place = Double(undo.undoCount)
        name = undo.undoActionName
        registrations = undo.registrations
    }

    /// How far from where it began: below zero undone, above it redone.
    var offset: Int { wanted - start }

    func turn(to place: Int) {
        refresh()
        guard !isOver else { return }
        wanted = min(max(place, 0), total)
        self.place = Double(wanted)
        takeSteps()
    }

    /// Turns the wheel with a touch on it, or on the button that brought it out, until it lifts.
    func follow(_ touch: HeldTouch) {
        if touch.stage == .began {
            grip = place
            isHeld = true
        }
        guard isHeld else { return }
        let before = wanted
        pull(by: touch.forward / Double(UndoWheel.rib))
        if wanted != before { ticks.tick(under: touch) }
        if touch.stage == .ended {
            isHeld = false
            place = Double(wanted)
        }
    }

    /// Turns the wheel so many steps from where it was taken hold of, which can leave it between two.
    private func pull(by steps: Double) {
        let pulled = min(max(grip + steps, 0), Double(total))
        turn(to: Int(pulled.rounded()))
        place = min(pulled, Double(total))
    }

    /// PencilKit draws every drawing it is given, so the next steps wait until the last have been drawn, and are then
    /// taken together, however many the wheel has passed. Once the wheel is put away none are: a Pencil may be writing.
    private func takeSteps() {
        guard session.undoTurn === self, !isDrawing, !isOver, wanted != at else { return }
        let before = at, page = session.document.takeSteps(wanted - at)
        note()
        // Steps that can't be taken are not asked for again.
        if at == before { wanted = at; place = Double(at) }
        if let page { session.stepsChanged(page) }
        guard let canvas = session.canvas else { return takeSteps() }
        isDrawing = true
        canvas.whenStepsAreDrawn { [weak self] in
            self?.isDrawing = false
            self?.takeSteps()
        }
    }

    private func note() {
        let undo = session.document.undoManager
        at = undo.undoCount
        total = undo.undoCount + undo.redoCount
        registrations = undo.registrations
        wanted = min(wanted, total)
    }

    /// Takes in what happened to the steps from outside: one undone with the keyboard or a tap of fingers, the oldest let go
    /// of as pages grew heavy, or a change that makes them other steps.
    func refresh() {
        let document = session.document, undo = document.undoManager
        guard !document.isTakingSteps, !isOver else { return }
        if undo.registrations == registrations {
            let gone = at - undo.undoCount
            guard gone > 0 else { return }
            start = max(start - gone, 0)
            wanted = max(wanted - gone, 0)
            shift(by: -gone)
            note()
        } else if undo.undoCount != at, undo.undoCount + undo.redoCount == total {
            shift(by: undo.undoCount - wanted)
            note()
            wanted = at
        } else {
            isOver = true
        }
    }

    private func shift(by steps: Int) {
        place = max(place + Double(steps), 0)
        grip += Double(steps)
    }
}
