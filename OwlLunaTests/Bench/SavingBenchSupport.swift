import XCTest
import PencilKit
import AVFoundation
import os
@testable import OwlLuna

/// Fixtures and comparisons shared by the saving and backup benchmarks.
enum SavingBench {
    static let paper = PageDefaults(template: .narrowRuled, paperColor: .white, pageSize: .letter)

    static func milliseconds(since start: ContinuousClock.Instant) -> Double {
        let took = (ContinuousClock.now - start).components
        return Double(took.seconds) * 1000 + Double(took.attoseconds) / 1e15
    }

    /// Every stroke's ink and control points, to a hundredth of a point, as one short hash.
    static func signature(_ drawing: PKDrawing) -> String {
        let strokes = drawing.strokes.map { stroke in
            let points = stroke.path.map { "\(Int(($0.location.x * 100).rounded())),\(Int(($0.location.y * 100).rounded()))" }
            return "\(stroke.ink.inkType.rawValue)|\(stroke.path.count)|" + points.joined(separator: " ")
        }
        return NotebookPackage.hash(Data(strokes.joined(separator: ";").utf8))
    }

    static func handwriting(_ count: Int, rng: inout SplitMix64) -> [PKStroke] {
        V2StressFixture.handwriting(count: count, pageSize: PageSize.letter.points, rng: &rng)
    }

    /// A PNG photo stand-in of `size` pixels: bands of colour with a few shapes on them.
    static func picture(width: Int = 1600, height: Int = 1200, seed: Int) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).pngData { context in
            for band in 0..<12 {
                UIColor(hue: CGFloat((band * 7 + seed) % 12) / 12, saturation: 0.5, brightness: 0.9, alpha: 1).setFill()
                context.fill(CGRect(x: 0, y: band * height / 12, width: width, height: height / 12 + 1))
            }
            UIColor.black.setStroke()
            for index in 0..<40 {
                let path = UIBezierPath(ovalIn: CGRect(x: (index * 97 + seed) % width, y: (index * 53) % height, width: 120, height: 80))
                path.lineWidth = 6
                path.stroke()
            }
        }
    }

    /// A text-heavy PDF of `pages` Letter pages.
    static func pdf(pages: Int, at url: URL) throws {
        try UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: PageSize.letter.points)).writePDF(to: url) { context in
            for page in 0..<pages {
                context.beginPage()
                ("Chapter \(page + 1)" as NSString).draw(at: CGPoint(x: 72, y: 60), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 24)])
                for line in 0..<48 {
                    ("\(line + 1). Cells divide by mitosis; the membrane decides what goes in and out." as NSString)
                        .draw(at: CGPoint(x: 72, y: 100 + CGFloat(line) * 13.5), withAttributes: [.font: UIFont.systemFont(ofSize: 10)])
                }
            }
        }
    }

    /// `seconds` of a tone written as a recording's sound. `closed` false leaves a copy taken while the file was still open, as a kill leaves it.
    static func tone(seconds: Int, at url: URL, closed: Bool = true) throws -> URL {
        let writing = closed ? url : url.deletingLastPathComponent().appending(path: "open-" + url.lastPathComponent)
        var file: AVAudioFile? = try AVAudioFile(forWriting: writing, settings: RecordingFile.settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        guard let format = file?.processingFormat, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100),
              let samples = buffer.floatChannelData?[0] else { throw CocoaError(.fileWriteUnknown) }
        buffer.frameLength = 44_100
        for index in 0..<44_100 { samples[index] = sin(Float(index) * 0.05) * 0.3 }
        for _ in 0..<seconds { try file?.write(from: buffer) }
        if closed {
            file = nil
            return url
        }
        try FileManager.default.copyItem(at: writing, to: url)
        file = nil
        try? FileManager.default.removeItem(at: writing)
        return url
    }

    static func size(of folder: URL, skipping skipped: Set<String> = []) -> Int {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey])?.compactMap { $0 as? URL } ?? []
        return files.reduce(0) { total, file in
            guard !file.pathComponents.contains(where: skipped.contains),
                  let values = try? file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]), values.isRegularFile == true else { return total }
            return total + (values.fileSize ?? 0)
        }
    }

    static func tally(_ count: Int, of total: Int) -> String { "\(count)/\(total)" }

    /// A photo stand-in: bands of colour under random noise in `block`-pixel squares, so it compresses like a photo does.
    static func photo(width: Int = 1600, height: Int = 1200, block: Int = 4, seed: Int) -> UIImage {
        let columns = width / block, rows = height / block
        var noise = [UInt8](repeating: 0, count: columns * rows * 4)
        noise.withUnsafeMutableBytes { arc4random_buf($0.baseAddress, $0.count) }
        let grain: CGImage? = noise.withUnsafeMutableBytes {
            CGContext(data: $0.baseAddress, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: columns * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage()
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            for band in 0..<12 {
                UIColor(hue: CGFloat((band * 7 + seed) % 12) / 12, saturation: 0.5, brightness: 0.9, alpha: 1).setFill()
                context.fill(CGRect(x: 0, y: band * height / 12, width: width, height: height / 12 + 1))
            }
            guard let grain else { return }
            context.cgContext.interpolationQuality = .none
            context.cgContext.setAlpha(0.45)
            context.cgContext.translateBy(x: 0, y: CGFloat(height))
            context.cgContext.scaleBy(x: 1, y: -1)
            context.cgContext.draw(grain, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// A textbook of `pages` Letter pages of text, each with its own figure (JPEG data from `figure`) under it.
    static func textbook(pages: Int, at url: URL, figure: (Int) -> Data) throws {
        try UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: PageSize.letter.points)).writePDF(to: url) { context in
            for page in 0..<pages {
                context.beginPage()
                ("Chapter \(page + 1)" as NSString).draw(at: CGPoint(x: 72, y: 60), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 24)])
                for line in 0..<28 {
                    ("\(line + 1). Cells divide by mitosis; the membrane decides what goes in and out." as NSString)
                        .draw(at: CGPoint(x: 72, y: 100 + CGFloat(line) * 13.5), withAttributes: [.font: UIFont.systemFont(ofSize: 10)])
                }
                UIImage(data: figure(page))?.draw(in: CGRect(x: 72, y: 490, width: 468, height: 234))
            }
        }
    }

    /// `seconds` of a tone under random noise, written as an `.aac` file. Unlike a bare tone, AAC can't squeeze it, as with speech.
    static func voice(seconds: Int, at url: URL) throws -> URL {
        var file: AVAudioFile? = try AVAudioFile(forWriting: url, settings: RecordingFile.settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        guard let format = file?.processingFormat, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100),
              let samples = buffer.floatChannelData?[0] else { throw CocoaError(.fileWriteUnknown) }
        buffer.frameLength = 44_100
        var bits = [UInt32](repeating: 0, count: 44_100)
        for _ in 0..<seconds {
            bits.withUnsafeMutableBytes { arc4random_buf($0.baseAddress, $0.count) }
            for index in 0..<44_100 { samples[index] = sin(Float(index) * 0.05) * 0.3 + (Float(bits[index] >> 8) / 8_388_608 - 1) * 0.05 }
            try file?.write(from: buffer)
        }
        file = nil
        return url
    }

    /// A recording of `minutes` made as the app makes one: AAC packets joined end to end, then put in an m4a without encoding again.
    /// `master` is a minute of `voice`.
    static func recording(minutes: Int, master: URL, at url: URL) throws {
        let minute = try Data(contentsOf: master)
        let raw = url.deletingPathExtension().appendingPathExtension(RecordingFile.recordingExtension)
        FileManager.default.createFile(atPath: raw.path(percentEncoded: false), contents: nil)
        let handle = try FileHandle(forWritingTo: raw)
        for _ in 0..<minutes { try handle.write(contentsOf: minute) }
        try handle.close()
        defer { try? FileManager.default.removeItem(at: raw) }
        try RecordingFile.remux(raw, to: url)
    }

    /// The test process's `phys_footprint`, sampled every 20 ms, for the highest it reached between `reset()` and `peak`.
    final class MemoryMeter: @unchecked Sendable {
        private let peakValue = OSAllocatedUnfairLock(initialState: 0.0)
        private let timer: DispatchSourceTimer

        init() {
            timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "bench.memory", qos: .userInteractive))
            let peak = peakValue
            timer.schedule(deadline: .now(), repeating: .milliseconds(20))
            timer.setEventHandler { let now = V2StressFixture.footprintMB(); peak.withLock { $0 = max($0, now) } }
            timer.resume()
        }

        /// Starts a new reading from where the footprint is now, and returns that.
        @discardableResult func reset() -> Double {
            let now = V2StressFixture.footprintMB()
            peakValue.withLock { $0 = now }
            return now
        }

        var peak: Double { peakValue.withLock { max($0, V2StressFixture.footprintMB()) } }
        func stop() { timer.cancel() }
    }
}
