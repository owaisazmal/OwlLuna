import PencilKit

enum DrawingInput: String, CaseIterable, Identifiable {
    case system, pencilOnly, anyInput
    var id: String { rawValue }

    /// What draws until the setting is changed.
    @MainActor static var initial: DrawingInput {
        initial(isMac: Device.isMac, isPhone: Device.isPhone,
                pencilSeen: UserDefaults.standard.bool(forKey: SettingsKey.pencilSeen))
    }

    /// Whether the Pencil's choices apply: always on an iPad, on an iPhone once a Pencil has touched it, and never on a Mac.
    @MainActor static var hasPencil: Bool { !Device.isMac && (!Device.isPhone || UserDefaults.standard.bool(forKey: SettingsKey.pencilSeen)) }

    /// A Mac has no Pencil to draw with, so there the pointer and fingers draw from the start. So do they on an iPhone,
    /// until a Pencil has touched its pages; from then on it is as on an iPad.
    static func initial(isMac: Bool, isPhone: Bool = false, pencilSeen: Bool = false) -> DrawingInput {
        isMac || (isPhone && !pencilSeen) ? .anyInput : .pencilOnly
    }

    var displayName: String {
        switch self {
        case .system: String(localized: "System Setting")
        case .pencilOnly: String(localized: "Apple Pencil Only")
        case .anyInput: String(localized: "Pencil and Finger")
        }
    }

    var policy: PKCanvasViewDrawingPolicy {
        switch self {
        case .system: .default
        case .pencilOnly: .pencilOnly
        case .anyInput: .anyInput
        }
    }
}

/// How the pages are shown while writing: stacked and scrolled through, or one at a time, turned with a swipe.
enum PageFlow: String, CaseIterable, Identifiable {
    case continuous, single
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .continuous: String(localized: "Continuous")
        case .single: String(localized: "One Page at a Time")
        }
    }
}

/// What a second screen shows while a notebook is open. Presenting puts the page there whichever is chosen.
enum SecondScreen: String, CaseIterable, Identifiable {
    case mirror, seen, whole
    var id: String { rawValue }

    @MainActor var displayName: String {
        switch self {
        case .mirror: Device.isPhone ? String(localized: "Mirror iPhone") : String(localized: "Mirror iPad")
        case .seen: String(localized: "Page as I See It")
        case .whole: String(localized: "Whole Page")
        }
    }
}

/// The notice for a finger that dragged on a page and drew nothing because only the Pencil draws: once per install.
enum FingerDrawHint {
    /// UI tests drag fingers on Pencil-only pages all the time, so there it is off unless one asks for it fresh with `-freshFingerDrawHint`.
    static let isAllowed: Bool = {
        #if DEBUG
        guard LaunchOptions.usesTestStorage else { return true }
        guard LaunchOptions.arguments.contains("-freshFingerDrawHint") else { return false }
        UserDefaults.standard.removeObject(forKey: SettingsKey.fingerDrawHintSeen)
        UserDefaults.standard.removeObject(forKey: SettingsKey.twoFingerScrollHintSeen)
        #endif
        return true
    }()

    /// Whether it is due now. After a yes it isn't again.
    static func take(input: DrawingInput, penInHand: Bool, defaults: UserDefaults = .standard) -> Bool {
        guard input == .pencilOnly, penInHand, !defaults.bool(forKey: SettingsKey.fingerDrawHintSeen) else { return false }
        defaults.set(true, forKey: SettingsKey.fingerDrawHintSeen)
        return true
    }

    /// On an iPhone, where a finger draws, the first stroke it makes says that two fingers scroll. Once per install.
    static func takeScroll(fingersDraw: Bool, isPhone: Bool, penInHand: Bool, defaults: UserDefaults = .standard) -> Bool {
        guard isPhone, fingersDraw, penInHand, !defaults.bool(forKey: SettingsKey.twoFingerScrollHintSeen) else { return false }
        defaults.set(true, forKey: SettingsKey.twoFingerScrollHintSeen)
        return true
    }

    /// Whoever has a Pencil on the pages knows it draws, and scrolls with one finger, so neither notice is needed. The
    /// first touch is told, for an iPhone that has drawn with fingers until now.
    static func pencilTouched(defaults: UserDefaults = .standard) {
        if !defaults.bool(forKey: SettingsKey.fingerDrawHintSeen) { defaults.set(true, forKey: SettingsKey.fingerDrawHintSeen) }
        if !defaults.bool(forKey: SettingsKey.twoFingerScrollHintSeen) { defaults.set(true, forKey: SettingsKey.twoFingerScrollHintSeen) }
        if !defaults.bool(forKey: SettingsKey.pencilSeen) {
            defaults.set(true, forKey: SettingsKey.pencilSeen)
            NotificationCenter.default.post(name: .owlLunaPencilSeen, object: nil)
        }
    }
}

enum SettingsKey {
    static let drawingInput = "drawingInput"
    static let pageFlow = "pageFlow"
    /// The pages reach both sides of the view, with no margin there.
    static let edgeToEdge = "edgeToEdge"
    static let secondScreen = "secondScreen"
    static let defaultTemplate = "defaultTemplate"
    static let defaultPaperColor = "defaultPaperColor"
    static let defaultPageSize = "defaultPageSize"
    /// The user's own paper for Quick Note, by its ID; the template stands in when it is gone.
    static let defaultPaper = "defaultPaper"
    static let darkPaper = "darkPaper"
    static let librarySort = "librarySort"
    static let librarySortReversed = "librarySortReversed"
    static let libraryLayout = "libraryLayout"
    static let foldedFolders = "sidebar.collapsedFolders"
    static let dailyJournalID = "dailyJournalID"
    static let whiteboardTipSeen = "whiteboardTipSeen"
    static let fingerDrawHintSeen = "fingerDrawHintSeen"
    static let twoFingerScrollHintSeen = "twoFingerScrollHintSeen"
    /// A Pencil has touched the pages on this device.
    static let pencilSeen = "pencilSeen"
    static let dailyJournalPromptHidden = "dailyJournalPromptHidden"
    static let showsOnThisDay = "showsOnThisDay"
    static let onThisDayHiddenDay = "onThisDayHiddenDay"
    static let keepsWritingHistory = "keepsWritingHistory"
    static let snapsShapes = "snapsShapes"
    static let lineSmoothness = "lineSmoothness"
    static let scribbleErases = "scribbleErases"
    static let scribbleSensitivity = "scribbleSensitivity"
    static let circleSelects = "circleSelects"
    static let pencilDoubleTap = "pencilDoubleTap"
    static let pencilSqueeze = "pencilSqueeze"
    static let fingerDoubleTap = "fingerDoubleTap"
    static let twoFingerTap = "twoFingerTap"
    static let threeFingerTap = "threeFingerTap"
    static let topTapScrolls = "topTapScrolls"
    static let syncsWithICloud = "syncsWithICloud"
    static let lastSynced = "lastSynced"
    static let syncConflictCopies = "syncConflictCopies"
    static let syncSetAsideJournals = "syncSetAsideJournals"
    static let tapeColor = "tapeColor"
    static let transcriptLanguage = "transcriptLanguage"
    static let indexSchema = "libraryIndexSchema"
    static let journalAgenda = "journalAgenda"
    static let spotlight = "showsInSpotlight"
    static let toolPresets = "toolPresets"
    static let toolPresetsChangedAt = "toolPresetsChangedAt"
    static let snapsHighlighter = "snapsHighlighter"
    /// Highlights keep one strength where they cross.
    static let evenHighlights = "evenHighlights"
    static let highlightColor = "highlightColor"
    static let toolbox = "toolbox"
    /// The notebooks whose zoom is locked, each with the zoom its pages are kept at.
    static let lockedZooms = "lockedZooms"
    static let appearance = "appearance"
    static let leftHanded = "leftHanded"
    static let trashLength = "trashLength"
    static let playbackSpeed = "playbackSpeed"
    /// What `RatingAsk` keeps: days a notebook was closed on, and the last time the App Store rating was asked for.
    static let ratingDaysUsed = "ratingDaysUsed"
    static let ratingLastDayUsed = "ratingLastDayUsed"
    static let ratingAskedVersion = "ratingAskedVersion"
    static let ratingAskedAt = "ratingAskedAt"
}

extension UserDefaults {
    /// A setting's switch, `value` until it is first changed.
    func bool(forKey key: String, default value: Bool) -> Bool { object(forKey: key) as? Bool ?? value }

    var pageFlow: PageFlow { string(forKey: SettingsKey.pageFlow).flatMap(PageFlow.init(rawValue:)) ?? .continuous }
    /// The margin kept beside the pages: none with Edge to Edge on.
    var pageSide: CGFloat { bool(forKey: SettingsKey.edgeToEdge) ? 0 : PageStackLayout.margin }
    var secondScreen: SecondScreen { string(forKey: SettingsKey.secondScreen).flatMap(SecondScreen.init(rawValue:)) ?? .mirror }

    /// The paper Settings chose for new notebooks.
    var defaultTemplate: PaperTemplate { string(forKey: SettingsKey.defaultTemplate).flatMap(PaperTemplate.init(rawValue:)) ?? .narrowRuled }
    var defaultPaperColor: PaperColor { string(forKey: SettingsKey.defaultPaperColor).flatMap(PaperColor.init(rawValue:)) ?? .white }
    var defaultPageSize: PageSize { string(forKey: SettingsKey.defaultPageSize).flatMap(PageSize.init(rawValue:)) ?? .letter }
}

extension Notification.Name {
    static let owlLunaPencilSeen = Notification.Name("OwlLunaPencilSeen")
}
