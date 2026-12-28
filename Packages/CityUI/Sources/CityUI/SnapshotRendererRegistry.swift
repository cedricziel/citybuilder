import CityCore
import SwiftUI

/// Tiny indirection so CityUI does not need to know about CityRender2D's
/// view type at the public API boundary. Apps that want the SpriteKit
/// renderer wire it here.
@MainActor
struct SnapshotHostView: View {
    let snapshotProvider: @MainActor @Sendable () -> WorldSnapshot?
    let tapSink: @MainActor @Sendable (TileCoordinate) -> Void
    let dragSink: @MainActor @Sendable (DragStep) -> Void
    let hoverSink: @MainActor @Sendable (TileCoordinate?) -> Void
    let longPressSink: @MainActor @Sendable (TileCoordinate) -> Void
    let ghostProvider: @MainActor @Sendable () -> GameSession.GhostPreview?
    let selectionProvider: @MainActor @Sendable () -> TileCoordinate?
    let inspectingProvider: @MainActor @Sendable () -> Bool
    let areaOfEffectProvider: @MainActor @Sendable () -> AreaOfEffect?
    let routeOverlayProvider: @MainActor @Sendable () -> RouteOverlay?
    let roadGapProvider: @MainActor @Sendable () -> RoadGap?
    /// From the environment, set where the map takes its gestures.
    @Environment(\.demolishingProvider) private var demolishingProvider
    @Environment(\.armedKindProvider) private var armedKindProvider
    var body: some View {
        if let factory = SnapshotRendererRegistry.shared.factory {
            factory(
                snapshotProvider, tapSink, dragSink, hoverSink, longPressSink, ghostProvider, selectionProvider,
                inspectingProvider, areaOfEffectProvider, routeOverlayProvider, demolishingProvider,
                roadGapProvider, armedKindProvider
            )
        } else {
            Color.black.overlay(
                Text(verbatim: "World renderer not registered")
                    .foregroundStyle(.white)
            )
        }
    }
}

/// Plug-in point so the renderer package can register itself without
/// CityUI directly depending on it. App shells call
/// `SnapshotRendererRegistry.shared.factory = …` at launch.
///
/// MainActor-isolated because the factory produces SwiftUI views and is
/// only meant to be touched from the main thread.
@MainActor
public final class SnapshotRendererRegistry {
    public static let shared = SnapshotRendererRegistry()

    /// Returns a SwiftUI view that draws the world from the given snapshot
    /// provider. CityRender2D registers a real implementation on app launch.
    public typealias SnapshotProvider = @MainActor @Sendable () -> WorldSnapshot?
    public typealias TapSink = @MainActor @Sendable (TileCoordinate) -> Void
    public typealias DragSink = @MainActor @Sendable (DragStep) -> Void
    public typealias HoverSink = @MainActor @Sendable (TileCoordinate?) -> Void
    public typealias LongPressSink = @MainActor @Sendable (TileCoordinate) -> Void
    public typealias GhostProvider = @MainActor @Sendable () -> GameSession.GhostPreview?
    /// The inspected tile, so the scene can ring a selected signature
    /// building.
    public typealias SelectionProvider = @MainActor @Sendable () -> TileCoordinate?
    /// Whether the Inspect tool is armed, so a tap on a building's status icon may select it.
    public typealias InspectingProvider = @MainActor @Sendable () -> Bool
    /// Whether the Demolish tool is armed, so a tap on a roof may take its building.
    public typealias DemolishingProvider = @MainActor @Sendable () -> Bool
    /// What the ghost or the selected building reaches. Spec:
    /// `rendering-2_5d` / Areas of effect while placing and selecting.
    public typealias AreaOfEffectProvider = @MainActor @Sendable () -> AreaOfEffect?
    /// The route the scene draws. Spec: `rendering-2_5d` / Route overlay
    /// from the session.
    public typealias RouteOverlayProvider = @MainActor @Sendable () -> RouteOverlay?
    /// The road a building lacks, while its gap view is open. Spec:
    /// `rendering-2_5d` / The missing road is drawn.
    public typealias RoadGapProvider = @MainActor @Sendable () -> RoadGap?

    /// The building armed to be placed, so its art can be loaded ahead. Spec: `rendering-2_5d` /
    /// The armed building's art is loaded ahead.
    public typealias ArmedKindProvider = @MainActor @Sendable () -> BuildingKind?

    public typealias Factory = (
        @escaping SnapshotProvider,
        @escaping TapSink,
        @escaping DragSink,
        @escaping HoverSink,
        @escaping LongPressSink,
        @escaping GhostProvider,
        @escaping SelectionProvider,
        @escaping InspectingProvider,
        @escaping AreaOfEffectProvider,
        @escaping RouteOverlayProvider,
        @escaping DemolishingProvider,
        @escaping RoadGapProvider,
        @escaping ArmedKindProvider
    ) -> AnyView

    /// The registered renderer; nil until an app registers one, so tests
    /// and previews can draw a stand-in.
    public var factory: Factory?
}

extension EnvironmentValues {
    @Entry var demolishingProvider: SnapshotRendererRegistry.DemolishingProvider = { false }
    @Entry var armedKindProvider: SnapshotRendererRegistry.ArmedKindProvider = { nil }
}

extension View {
    /// Tells the renderer inside this view what `session` has armed: Demolish, or a building.
    func reportingTools(of session: GameSession) -> some View {
        environment(\.demolishingProvider) { [weak session] in session?.activeTool == .demolish }
            .environment(\.armedKindProvider) { [weak session] in session?.kindToPrepare }
    }
}
