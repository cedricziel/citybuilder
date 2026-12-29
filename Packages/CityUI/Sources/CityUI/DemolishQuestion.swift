import CityCore
import SwiftUI

/// The iPhone asks where its thumb bar is, on a map that is not dimmed, so
/// that the marked tiles stay in view. Spec: `platform-shells` / Demolish asks first.
extension GameSession {
    var asksDemolishInBar: Bool {
        showsPhonePanels && demolishRequest != nil
    }

    /// Records the card taking the thumb bar's place or giving it back, so that
    /// a second tap does not hit what took the first one's place.
    func noteDemolishQuestion(wasUp: Bool) {
        guard showsPhonePanels, wasUp != (demolishRequest != nil) else { return }
        hud.noteSwap(at: Date())
    }

    /// Pans so that the card, `cardHeight` tall, covers none of the marked
    /// tiles. Where the stretch is larger than the free screen, the tile marked
    /// last is the one kept in view.
    func keepMarkedTilesClear(on screen: HUDScreen, showsMinimap: Bool = false, cardHeight: CGFloat, animated: Bool) {
        guard let request = demolishRequest, cardHeight > 0 else { return }
        let camera = settledCamera
        let marked = request.tiles.compactMap { world.occupiedTiles[$0].flatMap { world.buildings[$0] } }
            .map { (anchor: $0.anchor, footprint: BuildingCatalog.spec(for: $0.kind).footprint) }
            + request.pieces.map { (anchor: $0, footprint: DecorationKind.tree.footprint) }
        let plots = marked.map {
            PlacementHUDLayout.plotFrame(anchor: $0.anchor, footprint: $0.footprint, camera: camera, viewSize: screen.size)
        }
        guard let last = plots.last else { return }
        let stretch = plots.reduce(last) { $0.union($1) }
        let card = PlacementBarLayout.frame(on: screen, height: cardHeight)
        let area = PlacementBarLayout.freeArea(on: screen, showsMinimap: showsMinimap)
        let kept = stretch.height <= PlacementBarLayout.room(in: area, above: card) ? stretch : last
        let shift = PlacementClearance.shift(
            ghost: CGPoint(x: kept.midX, y: kept.midY), reach: PlacementClearance.reach(around: kept.size),
            bar: card, topLimit: area.minY, leadingLimit: screen.insets.leading
        )
        if shift != .zero { glide(byScreen: shift, animated: animated) }
    }
}

/// The question in its place on the screen. It is answered before anything
/// else happens, as with the dialog it stands for.
struct DemolishQuestionHost: View {
    let session: GameSession
    let request: DemolishRequest
    let screen: HUDScreen
    let showsMinimap: Bool
    @State private var cardHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Placement: Equatable {
        let screen: HUDScreen
        let cardHeight: CGFloat
    }

    var body: some View {
        ZStack {
            // Swallows the map's taps and drags, and dims nothing.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {}
                .ignoresSafeArea()
                .accessibilityHidden(true)
            DemolishQuestionView(request: request, confirm: session.confirmDemolish, cancel: session.cancelDemolish)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { cardHeight = $0 }
                .inThumbBarPlace(of: screen.layout)
        }
        .onChange(of: Placement(screen: screen, cardHeight: cardHeight), initial: true) {
            session.keepMarkedTilesClear(
                on: screen, showsMinimap: showsMinimap, cardHeight: cardHeight, animated: !reduceMotion
            )
        }
    }
}

/// The demolish question as a card. Its text follows Dynamic Type all the way,
/// as the dialog's did: buttons that no longer fit side by side stack, and
/// words that no longer fit the screen scroll.
struct DemolishQuestionView: View {
    let request: DemolishRequest
    let confirm: () -> Void
    let cancel: () -> Void
    @AccessibilityFocusState private var isAsking: Bool

    var body: some View {
        VStack(spacing: 12) {
            ViewThatFits(in: .vertical) {
                words
                ScrollView { words }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    cancelButton
                    demolishButton
                }
                VStack(spacing: 8) {
                    demolishButton
                    cancelButton
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, cancel)
        .onAppear { isAsking = true }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(request.title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isAsking)
            Text(request.message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cancelButton: some View {
        button(request.cancelTitle, tint: .primary, action: cancel)
            .cancelActionHotkey()
    }

    private var demolishButton: some View {
        button(request.confirmTitle, tint: .red, action: confirm)
    }

    private func button(_ title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(HUDMetrics.fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
