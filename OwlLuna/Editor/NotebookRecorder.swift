import AVFoundation
import Observation
import UIKit

/// How fast recordings play. One speed for every notebook, kept from one playback to the next.
enum PlaybackSpeed {
    static let choices: [Double] = [0.75, 1, 1.25, 1.5, 2]

    static func saved(in defaults: UserDefaults) -> Double {
        let speed = defaults.double(forKey: SettingsKey.playbackSpeed)
        return choices.contains(speed) ? speed : 1
    }

    static func label(_ speed: Double) -> String {
        speed.formatted(.number.precision(.fractionLength(0...2))) + "×"
    }
}

/// Why a recording ended without Stop, told in the editor when the iPad is back in hand.
enum RecordingStop: Sendable {
    case locked, windowClosed, coverClosed, interrupted, failed, quit

    func message(at seconds: TimeInterval) -> String {
        let time = Self.clock(seconds)
        return switch self {
        case .locked: String(localized: "Recording stopped at \(time) when the notebook locked.")
        case .windowClosed: String(localized: "Recording stopped at \(time) when its window was closed.")
        case .coverClosed: (Device.isMac
            ? String(localized: "Recording stopped at \(time) when the Mac's lid was closed.")
            : String(localized: "Recording stopped at \(time) when the iPad's cover was closed."))
        case .interrupted: String(localized: "Recording stopped at \(time) when another app needed the microphone.")
        case .failed: String(localized: "Recording stopped at \(time) because the audio couldn't be written. What came before is kept.")
        case .quit: String(localized: "Recording stopped at \(time) when OwlLuna quit. What came before is kept.")
        }
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let whole = seconds.isFinite ? Int(max(seconds, 0)) : 0
        return Duration.seconds(whole).formatted(.time(pattern: whole >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}

/// A recording carries on with the iPad locked or another app in front, but nothing is recorded behind a notebook's lock.
enum BackgroundRecording {
    /// The stop due as the notebook's window moves or its lock changes; nil while the recording carries on.
    static func stop(locked: Bool, inBackground: Bool) -> RecordingStop? {
        locked && inBackground ? .locked : nil
    }

    /// Only a recording the iPad locking would stop keeps it awake; any other would just drain the battery.
    static func keepsAwake(locked: Bool) -> Bool { locked }
}

/// What a recording is taken with: the microphone, or a stand-in where there is none.
protocol AudioTake: AnyObject {
    var isRecording: Bool { get }
    var currentTime: TimeInterval { get }
    func updateMeters()
    func averagePower(forChannel channelNumber: Int) -> Float
    func stop()
}

extension AVAudioRecorder: AudioTake {}

#if DEBUG
/// `-fakeMicrophone` stands this in for the microphone, which a test runner doesn't have: silence for as long as it ran.
final class SilentTake: AudioTake {
    private let url: URL
    private let began = Date.now
    private var length: TimeInterval?

    init(url: URL) { self.url = url }

    var isRecording: Bool { length == nil }
    var currentTime: TimeInterval { length ?? Date.now.timeIntervalSince(began) }
    func updateMeters() {}
    /// Rises and falls, so the wave has a shape.
    func averagePower(forChannel channelNumber: Int) -> Float { Float(-28 + 18 * sin(currentTime * 4)) }

    func stop() {
        guard length == nil else { return }
        let length = Date.now.timeIntervalSince(began)
        self.length = length
        try? ReplaySeed.silence(seconds: max(length, 0.1)).write(to: url)
    }
}
#endif

/// Records and plays audio attached to a notebook. Files go into the package's `assets/`; entries into the manifest.
@MainActor
@Observable
final class NotebookRecorder: NSObject {
    private(set) var isRecording = false
    /// The voice note being recorded, or just recorded and on its way onto its page.
    private(set) var pendingNote: PendingVoiceNote?
    /// The voice note being played is the one `playingID` names.
    private(set) var playsNote = false
    /// Called when a voice note starts or stops recording or playing, or waits where it is, so its label can show it.
    @ObservationIgnored var onNotesChange: (() -> Void)?
    /// How loud the voice note being recorded has been, about ten readings a second.
    @ObservationIgnored private var noteLevels: [UInt8] = []
    /// How often a note's loudness is read while it records.
    private static let noteStep: TimeInterval = 0.1
    /// Whole seconds recorded, all the record button shows, so it is redrawn once a second.
    private(set) var elapsed: TimeInterval = 0
    private(set) var playingID: UUID?
    /// How far into the recording playback is, and whether it is waiting there.
    private(set) var currentTime: TimeInterval = 0
    private(set) var isPaused = false
    private(set) var speed: Double
    var errorMessage: String?
    /// Called as playback moves, about ten times a second, and when it is moved by hand.
    @ObservationIgnored var onPlaybackTime: ((TimeInterval) -> Void)?
    @ObservationIgnored private var holdsAtEnd = false
    @ObservationIgnored private var inkedPages: Set<UUID> = []

    @ObservationIgnored private let document: NotebookDocument
    @ObservationIgnored var defaults: UserDefaults
    @ObservationIgnored private var recorder: (any AudioTake)?
    #if DEBUG
    /// Records silence without asking for the microphone, for tests.
    @ObservationIgnored var recordsSilence = LaunchOptions.arguments.contains("-fakeMicrophone")
    #endif
    @ObservationIgnored private var player: AVAudioPlayer?
    /// The entry for the recording being made, already in the manifest as unfinished.
    @ObservationIgnored private var unfinished: RecordingEntry?
    /// The recording being started, until it is. Stopping clears it, so a start overtaken by a close gives up.
    @ObservationIgnored private var startingRecording: UUID?
    @ObservationIgnored private var isInBackground = false
    @ObservationIgnored private var timer: Timer?
    /// The playback being started, until its player exists. Stopping playback clears it, so a start that was
    /// overtaken while the audio session switched gives up.
    @ObservationIgnored private var startingPlayback: UUID?
    /// How far each transcription under way has got, by recording.
    private(set) var transcribing: [UUID: Double] = [:]
    @ObservationIgnored var transcriber: any SpeechTranscribing = Transcription.transcriber
    /// Called once a transcript has been written or removed, so search can pick it up.
    @ObservationIgnored var onTranscriptChange: (() -> Void)?
    @ObservationIgnored private var transcriptTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var transcripts: [String: Transcript] = [:]
    @ObservationIgnored private var transcriptTextChange: Task<Void, Never>?

    init(document: NotebookDocument, defaults: UserDefaults = .standard) {
        self.document = document
        self.defaults = defaults
        speed = PlaybackSpeed.saved(in: defaults)
        super.init()
        document.recorder = self
        NotificationCenter.default.addObserver(self, selector: #selector(sessionInterrupted), name: AVAudioSession.interruptionNotification, object: nil)
    }

    deinit {
        Task { @MainActor in
            IdleTimer.shared.refresh()
            AudioSessionOwner.shared.refresh()
        }
    }

    /// iPadOS took the microphone away (a call, another app's sound, a cover closing): what was recorded is saved there.
    /// What was playing has been stopped by it too, and waits where it is.
    @objc private nonisolated func sessionInterrupted(_ notification: Notification) {
        let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        guard raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began else { return }
        let reason = (notification.userInfo?[AVAudioSessionInterruptionReasonKey] as? UInt).flatMap(AVAudioSession.InterruptionReason.init(rawValue:))
        let stop: RecordingStop = reason == .builtInMicMuted ? .coverClosed : .interrupted
        Task { @MainActor in
            self.stopRecording(because: stop)
            self.pauseAndLetGo()
        }
    }

    var recordings: [RecordingEntry] { document.manifest.recordings }
    var isReadOnly: Bool { document.isReadOnly }

    /// A page was written on. While recording, the entry remembers which, so a replay knows where to look.
    func noteInk(onPage pageID: UUID) {
        if isRecording { inkedPages.insert(pageID) }
    }

    /// The editor's window went to the background, the iPad locking or another app coming to the front, or came back.
    func noteWindow(inBackground: Bool) {
        isInBackground = inBackground
        keepToTheLock()
    }

    func noteLockChanged() {
        keepToTheLock()
    }

    private var lockStop: RecordingStop? {
        BackgroundRecording.stop(locked: document.manifest.library.isLocked, inBackground: isInBackground)
    }

    /// Behind a notebook's lock a recording stops and playback waits; until then the recording keeps the iPad awake.
    private func keepToTheLock() {
        if let stop = lockStop {
            stopRecording(because: stop)
            pauseAndLetGo()
        }
        IdleTimer.shared.hold(isRecording && BackgroundRecording.keepsAwake(locked: document.manifest.library.isLocked), by: self)
    }

    /// Playback, or a playback being started, waits where it is, and the session is let go so other apps' sound can come back.
    private func pauseAndLetGo() {
        startingPlayback = nil
        pause()
        AudioSessionOwner.shared.releasePlayback(by: self)
    }

    func startRecording() { startRecording(as: nil) }

    /// Records a voice note: `item` is shown on its page while it records, and is put there when it stops.
    func startVoiceNote(_ item: PageItem, onPage pageID: UUID) {
        guard !isRecording else { return }
        startRecording(as: PendingVoiceNote(item: item, pageID: pageID))
    }

    private var microphoneAllowed: Bool {
        get async {
            #if DEBUG
            if recordsSilence { return true }
            #endif
            return await AVAudioApplication.requestRecordPermission()
        }
    }

    private func claimMicrophone() async throws -> Bool {
        #if DEBUG
        if recordsSilence { return true }
        #endif
        return try await AudioSessionOwner.shared.claimRecording(for: self)
    }

    private func startRecording(as note: PendingVoiceNote?) {
        guard !document.isReadOnly, pendingNote == nil || !isRecording else { return }
        let request = UUID()
        startingRecording = request
        Task {
            // A voice note just stopped is put on its page first.
            if pendingNote != nil { await document.finishPendingWork() }
            guard pendingNote == nil else {
                if startingRecording == request { startingRecording = nil }
                return
            }
            guard await microphoneAllowed else {
                errorMessage = (Device.isMac
                    ? String(localized: "Microphone access is off. Turn it on in System Settings › Privacy & Security › Microphone.")
                    : String(localized: "Microphone access is off. Turn it on in Settings › Privacy & Security › Microphone."))
                return
            }
            do {
                guard startingRecording == request else { return }
                endPlayer()
                let claimed = try await claimMicrophone()
                stopPlayback()
                guard claimed else {
                    if startingRecording == request { startingRecording = nil }
                    errorMessage = String(localized: "Only one notebook can record at a time. Stop the other recording first.")
                    return
                }
                if document.isSetAside { startingRecording = nil }
                guard startingRecording == request, recorder == nil else {
                    if startingRecording == nil, recorder == nil { AudioSessionOwner.shared.releaseRecording(by: self) }
                    return
                }
                startingRecording = nil
                stopPlayback()
                try FileManager.default.createDirectory(at: document.package.assetsDirectory, withIntermediateDirectories: true)
                let (recorder, file) = try makeRecorder(metered: note != nil)
                self.recorder = recorder
                var entry = RecordingEntry(id: UUID(), file: file, createdAt: .now, duration: 0)
                entry.startedAt = entry.createdAt
                entry.notePlace = note
                unfinished = entry
                document.beginRecording(entry)
                inkedPages = []
                noteLevels = []
                pendingNote = note
                isRecording = true
                elapsed = 0
                startTimer()
                keepToTheLock()
                if note != nil { onNotesChange?() }
            } catch {
                if startingRecording == request { startingRecording = nil }
                if recorder == nil { AudioSessionOwner.shared.releaseRecording(by: self) }
                if player == nil { AudioSessionOwner.shared.releasePlayback(by: self) }
                errorMessage = String(localized: "Recording couldn't start: \(error.localizedDescription)")
            }
        }
    }

    /// Records to a file a cut-off recording can be read back from, or to an `.m4a` as before if that can't be made.
    /// `metered` has it measure how loud the sound is, for a voice note's wave.
    private func makeRecorder(metered: Bool) throws -> (any AudioTake, String) {
        #if DEBUG
        if recordsSilence {
            let file = "\(UUID().uuidString).wav"
            return (SilentTake(url: document.package.assetURL(file)), file)
        }
        #endif
        func begins(_ recorder: AVAudioRecorder) -> Bool {
            recorder.isMeteringEnabled = metered
            recorder.delegate = self
            return recorder.record()
        }
        let file = "\(UUID().uuidString).\(RecordingFile.recordingExtension)"
        if let recorder = try? AVAudioRecorder(url: document.package.assetURL(file), settings: RecordingFile.settings), begins(recorder) {
            return (recorder, file)
        }
        let fallback = "\(UUID().uuidString).m4a"
        let recorder = try AVAudioRecorder(url: document.package.assetURL(fallback), settings: RecordingFile.settings)
        guard begins(recorder) else { throw ImportError.unreadable }
        return (recorder, fallback)
    }

    /// Stops and keeps what was recorded. A `reason` is for a stop the user didn't ask for, which the editor then tells them about.
    func stopRecording(because reason: RecordingStop? = nil) {
        startingRecording = nil
        guard let recorder, var entry = unfinished else { return }
        let duration = recorder.isRecording ? recorder.currentTime : elapsed
        (recorder as? AVAudioRecorder)?.delegate = nil
        recorder.stop()
        self.recorder = nil
        unfinished = nil
        isRecording = false
        stopTimer()
        IdleTimer.shared.hold(false, by: self)
        entry.createdAt = .now
        entry.duration = duration
        if let reason { document.noteRecordingStopped(reason.message(at: duration)) }
        if var note = pendingNote {
            // Its label stays as it will be, until the document has the note.
            let levels = VoiceNote.spread(noteLevels, over: VoiceNote.levelCount)
            note.item.content = .voice(VoiceNote(file: "", duration: duration, levels: levels))
            pendingNote = note
            document.finishVoiceNote(entry, as: note) { [weak self] in
                guard let self, self.pendingNote?.item.id == note.item.id else { return }
                self.pendingNote = nil
                self.onNotesChange?()
            }
            onNotesChange?()
        } else {
            entry.inkedPages = Array(inkedPages)
            document.finishRecording(entry)
        }
        saveStoppedRecording()
        AudioSessionOwner.shared.releaseRecording(by: self)
    }

    /// The voice note being recorded or played, as its label shows it at this moment.
    var noteLive: VoiceNoteArt.Live {
        if pendingNote != nil, let recorder, recorder.isRecording {
            return VoiceNoteArt.Live(state: .recording, time: recorder.currentTime, levels: noteLevels)
        }
        if playsNote, let player { return VoiceNoteArt.Live(state: isPaused ? .paused : .playing, time: isPaused ? currentTime : player.currentTime) }
        return VoiceNoteArt.Live()
    }

    /// Letting go of the audio session lets iPadOS suspend an app in the background, so the recording is saved under a background task.
    private func saveStoppedRecording() {
        let document = document
        UIApplication.shared.withBackgroundTime("Save recording") {
            await document.finishPendingWork()
            await document.flush()
        }
    }

    fileprivate func recorderStopped(_ id: ObjectIdentifier, because reason: RecordingStop) {
        guard let recorder, ObjectIdentifier(recorder) == id else { return }
        stopRecording(because: reason)
    }

    /// A player wakes the audio session itself as it gets ready to play, so that is done off the main thread too.
    @concurrent
    private nonisolated static func readyPlayer(for url: URL) async throws -> AVAudioPlayer {
        let player = try AVAudioPlayer(contentsOf: url)
        // A player only takes a rate if it was asked to before getting ready.
        player.enableRate = true
        player.prepareToPlay()
        return player
    }

    /// Playback would switch the shared audio session away from recording, so it waits until recording stops.
    func togglePlayback(_ recording: RecordingEntry) {
        if playingID == recording.id { return stopPlayback() }
        Task { await start(recording.id, file: recording.file) }
    }

    /// A tap on a voice note plays it from its start; another holds it where it is, and the next carries on from there.
    func toggleNote(_ item: PageItem) {
        guard let note = item.voice else { return }
        if playsNote, playingID == item.id { return isPaused ? resume() : pause() }
        guard !isRecording else { return errorMessage = String(localized: "Voice notes can't play while a recording is being made.") }
        Task { await start(item.id, file: note.file, asNote: true) }
    }

    /// The pages changed: a voice note taken off its page stops playing.
    func pagesChanged() {
        if playsNote, let playingID, !document.holdsItem(playingID) { stopPlayback() }
    }

    private static var playbackRefused: String { String(localized: "Recordings can't play while another notebook is recording.") }
    private static var playbackFailed: String { String(localized: "This recording couldn't be played.") }

    @discardableResult
    private func start(_ id: UUID, file: String, asNote: Bool = false) async -> Bool {
        guard !isRecording else { return false }
        endPlayer()
        let request = UUID()
        startingPlayback = request
        do {
            guard try await AudioSessionOwner.shared.claimPlayback(for: self) else {
                if startingPlayback == request { startingPlayback = nil }
                errorMessage = Self.playbackRefused
                return false
            }
            let player = try await Self.readyPlayer(for: document.package.assetURL(file))
            let deleted = asNote ? !document.holdsItem(id) : !recordings.contains { $0.id == id }
            if lockStop != nil || deleted, startingPlayback == request { startingPlayback = nil }
            guard startingPlayback == request, !isRecording else {
                if startingPlayback == nil, self.player == nil { AudioSessionOwner.shared.releasePlayback(by: self) }
                return false
            }
            startingPlayback = nil
            player.delegate = self
            speed = PlaybackSpeed.saved(in: defaults)
            // A voice note has no speed of its own to set, so it plays as it was said.
            player.rate = asNote ? 1 : Float(speed)
            player.play()
            self.player = player
            playingID = id
            playsNote = asNote
            startTimer()
            if asNote { onNotesChange?() }
            return true
        } catch {
            if startingPlayback == request { startingPlayback = nil }
            if startingPlayback == nil, player == nil { AudioSessionOwner.shared.releasePlayback(by: self) }
            errorMessage = Self.playbackFailed
            return false
        }
    }

    /// Plays a recording from its start and stays on it when it ends, for replaying it with its ink.
    func beginReplay(_ recording: RecordingEntry) async -> Bool {
        guard await start(recording.id, file: recording.file) else { return false }
        holdsAtEnd = true
        return true
    }

    func pause() {
        guard let player, !isPaused else { return }
        player.pause()
        isPaused = true
        report(player.currentTime)
        if playsNote { onNotesChange?() }
    }

    /// Playback paused behind a lock, or for another notebook's recording, has let go of the session and takes it back first.
    func resume() {
        guard let player, isPaused else { return }
        if currentTime >= player.duration - 0.05 { player.currentTime = 0 }
        guard AudioSessionOwner.shared.isPlaying(self) else {
            Task {
                do {
                    guard try await AudioSessionOwner.shared.claimPlayback(for: self) else { return errorMessage = Self.playbackRefused }
                } catch {
                    return errorMessage = Self.playbackFailed
                }
                guard self.player === player, isPaused else { return }
                guard lockStop == nil else { return AudioSessionOwner.shared.releasePlayback(by: self) }
                player.play()
                isPaused = false
                if playsNote { onNotesChange?() }
            }
            return
        }
        player.play()
        isPaused = false
        if playsNote { onNotesChange?() }
    }

    /// Playback goes on at `speed` from where it is; the position stays in the recording's own time.
    func setSpeed(_ speed: Double) {
        guard PlaybackSpeed.choices.contains(speed) else { return }
        self.speed = speed
        if !playsNote { player?.rate = Float(speed) }
        defaults.set(speed, forKey: SettingsKey.playbackSpeed)
    }

    /// The rate the sound is playing at, nil when nothing is.
    var playerRate: Float? { player?.rate }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        let target = min(max(time, 0), player.duration)
        player.currentTime = min(target, max(player.duration - 0.01, 0))
        report(target)
    }

    private func report(_ time: TimeInterval) {
        currentTime = time
        onPlaybackTime?(time)
    }

    func stopPlayback() {
        endPlayer()
        AudioSessionOwner.shared.releasePlayback(by: self)
    }

    private func endPlayer() {
        let playedNote = playsNote
        player?.stop()
        player = nil
        startingPlayback = nil
        playingID = nil
        playsNote = false
        currentTime = 0
        isPaused = false
        holdsAtEnd = false
        if !isRecording { stopTimer() }
        if playedNote { onNotesChange?() }
    }

    fileprivate func playbackFinished() {
        guard holdsAtEnd, let player else { return stopPlayback() }
        isPaused = true
        report(player.duration)
    }

    /// Removes the entry as one undo step; the audio file is cleaned up with the package's other unreferenced assets.
    func delete(_ recording: RecordingEntry) {
        document.removeRecording(recording.id)
    }

    /// The document took a recording out of the list, by Delete or Redo: it stops playing and its words leave search.
    func recordingRemoved(_ recording: RecordingEntry) {
        if playingID == recording.id { stopPlayback() }
        cancelTranscription(recording.id)
        guard recording.transcriptFile != nil else { return }
        removeTranscriptText(of: recording.id)
    }

    /// Undo brought a recording back: its words go back into search. One deleted while transcribing comes back untranscribed.
    func recordingRestored(_ recording: RecordingEntry) {
        guard let file = recording.transcriptFile else { return }
        let id = recording.id
        changeTranscriptText { try? await $0.restoreTranscriptText(id, from: file) }
    }

    /// Nothing, or only spaces, takes it back to being named after when it began.
    func rename(_ recording: RecordingEntry, to title: String) {
        document.renameRecording(recording.id, to: title)
    }

    enum Part: Sendable { case audio, transcript }

    /// Writes the recording, or what was said in it, into an export folder of its own for sharing. A locked notebook
    /// has to be unlocked first; nil when it stays locked or there is no transcript.
    func files(sharing part: Part, of recording: RecordingEntry) async throws -> [URL]? {
        if document.manifest.library.isLocked, !(await NotebookLock.shared.unlock(document.id, title: document.title)) { return nil }
        let transcript = part == .transcript ? transcript(for: recording) : nil
        guard part == .audio || transcript?.isEmpty == false else { return nil }
        let package = document.package, name = RecordingExport.fileStem(of: recording)
        return try await Task.detached(priority: .userInitiated) {
            try ExportFolder.make(.export) { folder in
                if let transcript { return [try RecordingExport.write(transcript, named: name, into: folder)] }
                return [try RecordingExport.copyAudio(of: recording, from: package, named: name, into: folder)]
            }
        }.value
    }

    /// A voice note's audio under its name, in an export folder of its own for sharing. A locked notebook has to be
    /// unlocked first; nil when it stays locked.
    func files(sharing item: PageItem) async throws -> [URL]? {
        guard let note = item.voice else { return nil }
        if document.manifest.library.isLocked, !(await NotebookLock.shared.unlock(document.id, title: document.title)) { return nil }
        let package = document.package, name = note.displayTitle
        let audio = RecordingEntry(id: item.id, file: note.file, createdAt: .now, duration: note.duration)
        return try await Task.detached(priority: .userInitiated) {
            try ExportFolder.make(.export) { folder in [try RecordingExport.copyAudio(of: audio, from: package, named: name, into: folder)] }
        }.value
    }

    func shutdown(because reason: RecordingStop? = nil) {
        stopRecording(because: reason)
        stopPlayback()
        for id in Array(transcriptTasks.keys) { cancelTranscription(id) }
    }

    // MARK: Transcripts

    func transcript(for recording: RecordingEntry) -> Transcript? {
        guard let file = recording.transcriptFile else { return nil }
        if let held = transcripts[file] { return held }
        let read = document.package.readTranscript(file)
        transcripts[file] = read
        return read
    }

    /// Writes down what was said, on the device. The result replaces any transcript the recording already has.
    func transcribe(_ recording: RecordingEntry, locale: Locale) {
        guard !document.isReadOnly, transcriptTasks[recording.id] == nil else { return }
        let id = recording.id, url = document.package.assetURL(recording.file), transcriber = transcriber
        transcribing[id] = 0
        transcriptTasks[id] = Task { [weak self] in
            do {
                let transcript = try await transcriber.transcribe(url, locale: locale) { fraction in
                    Task { @MainActor in
                        guard let self, let current = self.transcribing[id] else { return }
                        self.transcribing[id] = max(current, fraction)
                    }
                }
                try Task.checkCancellation()
                guard let self else { return }
                let file = try await self.document.package.writeTranscript(transcript, recordingID: id)
                self.transcripts[file] = transcript
                self.document.setTranscript(file, forRecording: id)
                self.onTranscriptChange?()
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled { self?.errorMessage = error.localizedDescription }
            }
            // A cancelled one was let go of already, and a transcription started since is not this one's to clear.
            guard !Task.isCancelled else { return }
            self?.transcribing[id] = nil
            self?.transcriptTasks[id] = nil
        }
    }

    func cancelTranscription(_ id: UUID) {
        transcriptTasks[id]?.cancel()
        transcriptTasks[id] = nil
        transcribing[id] = nil
    }

    func removeTranscript(_ recording: RecordingEntry) {
        guard !document.isReadOnly, recording.transcriptFile != nil else { return }
        document.setTranscript(nil, forRecording: recording.id)
        removeTranscriptText(of: recording.id)
    }

    /// Takes a recording's words out of search, then says so.
    private func removeTranscriptText(of id: UUID) {
        changeTranscriptText { await $0.removeTranscriptText(id) }
    }

    /// Changes a recording's words in search after any change before it, so an undo straight after a delete can't be overtaken.
    private func changeTranscriptText(_ change: @escaping @Sendable (NotebookPackage) async -> Void) {
        let package = document.package, before = transcriptTextChange
        transcriptTextChange = Task { [weak self] in
            await before?.value
            await change(package)
            self?.onTranscriptChange?()
        }
    }

    private func startTimer() {
        stopTimer()
        let timer = Timer(timeInterval: player == nil && pendingNote == nil ? 0.25 : Self.noteStep, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // A note's wave is read on these ticks, so they go on while the page is scrolled.
        RunLoop.main.add(timer, forMode: pendingNote == nil ? .default : .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        if let recorder, recorder.isRecording {
            let whole = recorder.currentTime.rounded(.down)
            if whole != elapsed { elapsed = whole }
            if pendingNote != nil {
                recorder.updateMeters()
                // One for each step of time, also after a tick that came late, so the wave keeps to the sound.
                let steps = recorder.currentTime / Self.noteStep
                let due = steps >= 0 && steps < 1e6 ? Int(steps.rounded()) - noteLevels.count : 0
                if due > 0 { noteLevels.append(contentsOf: repeatElement(VoiceNote.level(decibels: recorder.averagePower(forChannel: 0)), count: due)) }
            }
        }
        if let player, player.isPlaying { report(player.currentTime) }
    }
}

extension NotebookRecorder: AudioSessionUser {
    func giveWayToRecording() { pauseAndLetGo() }
}

extension NotebookRecorder: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.playbackFinished() }
    }
}

extension NotebookRecorder: AVAudioRecorderDelegate {
    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        let id = ObjectIdentifier(recorder)
        Task { @MainActor in self.recorderStopped(id, because: .failed) }
    }

    /// Only a stop the recorder came to by itself reaches here: `stopRecording` lets go of the delegate first.
    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        let id = ObjectIdentifier(recorder)
        Task { @MainActor in self.recorderStopped(id, because: flag ? .interrupted : .failed) }
    }
}
