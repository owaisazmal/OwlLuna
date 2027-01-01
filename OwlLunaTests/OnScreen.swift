import UIKit
import XCTest

/// What assistive technologies are told is on a screen, by identifier and by label.
@MainActor
enum OnScreen {
    /// SwiftUI makes it only while something asks for it, so a test that looks calls this first.
    static func read(_ test: XCTestCase) throws {
        typealias Read = @convention(c) () -> Int32
        typealias Switch = @convention(c) (Int32) -> Void
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        let read = unsafeBitCast(try XCTUnwrap(dlsym(library, "_AXSAutomationEnabled")), to: Read.self)
        let turn = unsafeBitCast(try XCTUnwrap(dlsym(library, "_AXSSetAutomationEnabled")), to: Switch.self), before = read()
        turn(1)
        test.addTeardownBlock { turn(before) }
    }

    static func things(in root: UIView) -> [String: [NSObject]] {
        var found: [String: [NSObject]] = [:], seen: Set<ObjectIdentifier> = []
        let identifier = #selector(getter: UIAccessibilityIdentification.accessibilityIdentifier)
        func look(at thing: NSObject) {
            guard seen.insert(ObjectIdentifier(thing)).inserted else { return }
            let marked = thing.responds(to: identifier) ? thing.perform(identifier)?.takeUnretainedValue() as? String : nil
            for name in Set([marked, thing.accessibilityLabel].compactMap(\.self)) where !name.isEmpty { found[name, default: []].append(thing) }
            var inside = (thing.accessibilityElements ?? []).compactMap { $0 as? NSObject }
            if inside.isEmpty {
                let count = thing.accessibilityElementCount()
                if count != NSNotFound, count > 0 { inside = (0..<count).compactMap { thing.accessibilityElement(at: $0) as? NSObject } }
            }
            (inside + ((thing as? UIView)?.subviews ?? [])).forEach(look)
        }
        look(at: root)
        return found
    }

    static func places(in root: UIView) -> [String: CGRect] {
        things(in: root).mapValues { $0.reduce(CGRect.null) { $0.union($1.accessibilityFrame) } }
    }

    /// Presses a button as VoiceOver does.
    static func press(_ name: String, in root: UIView) -> Bool {
        things(in: root)[name]?.contains { !($0 is UIView) && $0.accessibilityActivate() } == true
    }
}
