import SwiftUI

extension View {
    /// The top bar's focus section, with Down sent back to the control that Up left. A section
    /// alone takes whatever lies below, such as the First steps card under the far end of the bar.
    func tvTopBarFocusSection() -> some View {
        #if os(tvOS)
        tvFocusSection().background(alignment: .bottom) {
            TVTopBarReturn().frame(height: 2).offset(y: 2)
        }
        #else
        self
        #endif
    }
}

#if os(tvOS)
/// A focus guide along the bar's lower edge.
private struct TVTopBarReturn: UIViewRepresentable {
    func makeUIView(context _: Context) -> TVTopBarReturnView {
        TVTopBarReturnView()
    }

    func updateUIView(_: TVTopBarReturnView, context _: Context) {}
}

/// Remembers where Up into the bar came from. The guide is on only while the bar has focus, so it
/// never catches a press on the way up.
private final class TVTopBarReturnView: UIView {
    private let guide = UIFocusGuide()
    private weak var origin: (any UIFocusItem)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addLayoutGuide(guide)
        NSLayoutConstraint.activate([
            guide.leadingAnchor.constraint(equalTo: leadingAnchor),
            guide.trailingAnchor.constraint(equalTo: trailingAnchor),
            guide.topAnchor.constraint(equalTo: topAnchor),
            guide.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        guide.preferredFocusEnvironments = []
        NotificationCenter.default.addObserver(
            self, selector: #selector(focusDidUpdate), name: UIFocusSystem.didUpdateNotification, object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func focusDidUpdate(_ notification: Notification) {
        guard let update = notification.userInfo?[UIFocusSystem.focusUpdateContextUserInfoKey] as? UIFocusUpdateContext
        else { return }
        let isInBar = update.nextFocusedItem.flatMap(frame(of:)).map { $0.midY < bounds.minY } ?? false
        let previous = update.previouslyFocusedItem
        let wasBelow = previous.flatMap(frame(of:)).map { $0.midY > bounds.maxY } ?? false
        if isInBar, wasBelow, update.focusHeading.contains(.up) {
            origin = previous
        }
        guide.preferredFocusEnvironments = isInBar ? origin.map { [$0] } ?? [] : []
    }

    /// The item's frame in this view's coordinates, or nil for an item of a sheet over the HUD.
    private func frame(of item: any UIFocusItem) -> CGRect? {
        guard let host = hostView, host.contains(item),
              let space = item.parentFocusEnvironment?.focusItemContainer?.coordinateSpace
        else { return nil }
        return space.convert(item.frame, to: self)
    }

    /// The view of the controller that shows the HUD.
    private var hostView: UIView? {
        sequence(first: self as UIResponder, next: \.next).lazy.compactMap { $0 as? UIViewController }.first?.view
    }
}
#endif
