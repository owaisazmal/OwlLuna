import Foundation
import XCTest

/// Benchmarks print one `BENCH {json}` line per result; `Scripts/benchmarks` reads them from the xcodebuild log.
/// Kept the same as `OwlLunaUITests/Bench/BenchReport.swift`.
enum BenchReport {
    enum Area: String, CaseIterable {
        case pencilLatency = "pencil-latency"
        case startWriting = "start-writing"
        case battery
        case handwritingSearch = "handwriting-search"
        case memoryCanvas = "memory-canvas"
        case whiteboard
        case pdf
        case persistence
        case icloudSync = "icloud-sync"
        case backupRestore = "backup-restore"
        case writeTogether = "write-together"
    }

    static var isOn: Bool { ProcessInfo.processInfo.environment["OWLLUNA_BENCH"] == "1" }

    static func skipUnlessOn() throws {
        try XCTSkipUnless(isOn, "Set TEST_RUNNER_OWLLUNA_BENCH=1 to run")
    }

    static func timing(_ area: Area, _ id: String, _ name: String, unit: String = "ms",
                       samples: [Double], conditions: [String: String] = [:]) {
        var line = base(area, id, name, kind: "timing", conditions: conditions)
        line["unit"] = unit
        line.merge(stats(samples)) { _, new in new }
        emit(line)
    }

    static func value(_ area: Area, _ id: String, _ name: String, unit: String,
                      samples: [Double], conditions: [String: String] = [:]) {
        var line = base(area, id, name, kind: "value", conditions: conditions)
        line["unit"] = unit
        line.merge(stats(samples)) { _, new in new }
        emit(line)
    }

    static func check(_ area: Area, _ id: String, _ name: String, successes: Int, attempts: Int,
                      failures: [String] = [], conditions: [String: String] = [:]) {
        var line = base(area, id, name, kind: "check", conditions: conditions)
        line["successes"] = successes
        line["attempts"] = attempts
        line["failures"] = failures
        emit(line)
    }

    static func stats(_ samples: [Double]) -> [String: Any] {
        let sorted = samples.sorted()
        guard !sorted.isEmpty else { return ["n": 0, "samples": [Double]()] }
        let mid = sorted.count / 2
        let median = sorted.count.isMultiple(of: 2) ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
        var out: [String: Any] = [
            "n": sorted.count, "samples": samples.map(rounded),
            "median": rounded(median), "min": rounded(sorted[0]), "max": rounded(sorted[sorted.count - 1]),
        ]
        if sorted.count >= 20 {
            let rank = Int((0.95 * Double(sorted.count)).rounded(.up)) - 1
            out["p95"] = rounded(sorted[rank])
        }
        return out
    }

    private static func base(_ area: Area, _ id: String, _ name: String, kind: String,
                             conditions: [String: String]) -> [String: Any] {
        ["area": area.rawValue, "id": id, "name": name, "kind": kind, "conditions": conditions]
    }

    private static func rounded(_ value: Double) -> Double { (value * 1000).rounded() / 1000 }

    private static func emit(_ line: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys, .withoutEscapingSlashes]),
              let json = String(data: data, encoding: .utf8) else { return }
        print("BENCH \(json)")
    }
}
