import UIKit

/// The test bundle's principal class, made once before the first test. When the simulator's own keyboard stops, as it can on a slow machine, iOS ends the typing.
/// In the unit tests a text box or field goes on being typed in then. Anything else still ends it.
@objc(KeepsTyping)
final class KeepsTyping: NSObject {
    override init() {
        super.init()
        let asked = #selector(getter: UIResponder.canResignFirstResponder)
        for kind in [UITextView.self, UITextField.self] as [AnyClass] {
            guard let method = class_getInstanceMethod(kind, asked) else { continue }
            let usual = unsafeBitCast(method_getImplementation(method), to: (@convention(c) (AnyObject, Selector) -> Bool).self)
            let keeps: @convention(block) (AnyObject) -> Bool = { view in
                usual(view, asked) && !Thread.callStackSymbols.contains { $0.contains("_UIRemoteKeyboards queue_failedConnection") }
            }
            class_replaceMethod(kind, asked, imp_implementationWithBlock(keeps), method_getTypeEncoding(method))
        }
    }
}
