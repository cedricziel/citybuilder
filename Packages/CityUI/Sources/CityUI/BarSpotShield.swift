import CoreGraphics
import Foundation

/// After the placement bar leaves, the places where its buttons were stay
/// dead a little longer than the rest, so that a second tap does not reach
/// Demolish or Road, which take their place. Spec: `platform-shells` /
/// Placement bar on iPhone.
struct BarSpotShield: Equatable {
    static let duration: TimeInterval = 1.0
    /// How far past a button's edge a tap still counts as meant for it.
    static let reach: CGFloat = 12

    private(set) var spots: [CGRect] = []
    private(set) var until = Date.distantPast

    mutating func cover(_ buttons: [CGRect], at now: Date) {
        spots = buttons.map { $0.insetBy(dx: -Self.reach, dy: -Self.reach) }
        until = now.addingTimeInterval(Self.duration)
    }

    func swallows(_ point: CGPoint, at now: Date) -> Bool {
        now < until && spots.contains { $0.contains(point) }
    }

    /// A swallowed tap starts the wait again, so a third tap is safe too.
    mutating func tap(at now: Date) {
        until = now.addingTimeInterval(Self.duration)
    }
}
