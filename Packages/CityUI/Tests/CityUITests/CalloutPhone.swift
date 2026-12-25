#if canImport(AppKit)
import AppKit
import Testing

/// An iPhone, upright or on its side, with its safe area.
struct CalloutPhone: CustomTestStringConvertible, Sendable {
    let name: String
    let size: CGSize
    let top: CGFloat
    let side: CGFloat
    let bottom: CGFloat

    var testDescription: String {
        name
    }

    var insets: NSEdgeInsets {
        NSEdgeInsets(top: top, left: side, bottom: bottom, right: side)
    }

    static let all = [
        CalloutPhone(name: "SE", size: CGSize(width: 375, height: 667), top: 20, side: 0, bottom: 0),
        CalloutPhone(name: "iPhone 17", size: CGSize(width: 402, height: 874), top: 62, side: 0, bottom: 34),
        CalloutPhone(name: "iPhone 17 sideways", size: CGSize(width: 874, height: 402), top: 0, side: 62, bottom: 21),
        CalloutPhone(name: "SE sideways", size: CGSize(width: 667, height: 375), top: 0, side: 0, bottom: 0)
    ]
}
#endif
