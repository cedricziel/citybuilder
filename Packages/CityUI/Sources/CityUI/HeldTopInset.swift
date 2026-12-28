import SwiftUI

/// The title's top inset, held while the status bar is away, so the title stands still when a
/// town opens or is quit. Spec: `platform-shells` / A town hides the system status bar.
struct HeldTopInset: Equatable {
    /// The largest inset seen at each width: turning the device changes the width.
    private var largest: [CGFloat: CGFloat] = [:]

    mutating func note(_ top: CGFloat, width: CGFloat) {
        largest[width] = max(largest[width] ?? 0, top)
    }

    /// What `top` lacks of the inset held for this width.
    func missing(from top: CGFloat, width: CGFloat) -> CGFloat {
        max(0, (largest[width] ?? 0) - top)
    }
}

extension View {
    /// Pads the top by whatever the safe area has lost since `held` saw it whole. Views that
    /// ignore the safe area still reach the edge.
    func holdingTopInset(_ held: Binding<HeldTopInset>) -> some View {
        GeometryReader { proxy in
            let top = proxy.safeAreaInsets.top
            let width = proxy.size.width
            safeAreaPadding(.top, held.wrappedValue.missing(from: top, width: width))
                .onChange(of: [top, width], initial: true) { held.wrappedValue.note(top, width: width) }
        }
    }
}
