import CoreGraphics
import Foundation

/// Places that stay dead for a moment after what stood there left, so that a
/// tap meant for it does not reach what is under: Demolish or Road where the
/// placement bar's buttons were, or the map where a notice took the First steps
/// card off. Spec: `platform-shells` / Placement bar on iPhone, and A card
/// taken off by a banner leaves its place dead.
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
