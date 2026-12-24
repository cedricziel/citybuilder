import Foundation
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The rename dialog's field. An alert's text field doesn't take back a value
/// that its binding cuts, so the field itself is cut, as it is typed or pasted.
@MainActor
enum NameFieldLimit {
    #if canImport(UIKit)
    static let changed = UITextField.textDidChangeNotification

    static func apply(to object: Any?) {
        // Text still being composed, as with an input method, is left alone.
        guard let field = object as? UITextField, field.markedTextRange == nil, let text = field.text else { return }
        let limited = TownName.limited(text)
        if limited != text { field.text = limited }
    }

    #else
    static let changed = NSControl.textDidChangeNotification

    static func apply(to object: Any?) {
        guard let field = object as? NSTextField else { return }
        let limited = TownName.limited(field.stringValue)
        guard limited != field.stringValue else { return }
        // Through the editor while it is open, which keeps the cursor at the end.
        if let editor = field.currentEditor() {
            editor.string = limited
        } else {
            field.stringValue = limited
        }
    }
    #endif
}
