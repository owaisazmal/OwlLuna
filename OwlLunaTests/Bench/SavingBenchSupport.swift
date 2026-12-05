import XCTest
import PencilKit
import AVFoundation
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
}
