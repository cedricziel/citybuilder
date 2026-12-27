import CityCore
import CityRender2D
import QuartzCore
import SwiftUI

public extension GameSession {
    @MainActor
    var worldView: some View {
        // The renderer asks every frame: the minimap's glide and camera follow on the same clock.
        let provider: @MainActor @Sendable () -> WorldSnapshot? = { [weak self] in
            self?.frameSnapshot(at: CACurrentMediaTime())
        }
        let tapSink: @MainActor @Sendable (TileCoordinate) -> Void = { [weak self] tile in
            self?.handleTap(at: tile)
        }
        let dragSink: @MainActor @Sendable (DragStep) -> Void = { [weak self] step in
            switch step {
            case .touchDown: self?.handleTouchDown()
            case let .tile(tile): self?.handleDrag(at: tile)
            case let .ended(completed): self?.handleDragEnd(completed: completed)
            }
        }
        let hoverSink: @MainActor @Sendable (TileCoordinate?) -> Void = { [weak self] tile in
            self?.handleHover(at: tile)
        }
        let longPressSink: @MainActor @Sendable (TileCoordinate) -> Void = { [weak self] tile in
            self?.handleLongPress(at: tile)
        }
        let ghostProvider: @MainActor @Sendable () -> GameSession.GhostPreview? = { [weak self] in
            self?.ghostState()
        }
        return SnapshotHostView(
            snapshotProvider: provider,
            tapSink: tapSink,
            dragSink: dragSink,
            hoverSink: hoverSink,
            longPressSink: longPressSink,
            ghostProvider: ghostProvider,
            selectionProvider: { [weak self] in self?.inspectedTile },
            // The tool `handleTap` uses (Inspect once the game is over), and not while authoring a route.
            inspectingProvider: { [weak self] in self?.activeTool == .inspect && self?.routeAuthoring == nil },
            areaOfEffectProvider: { [weak self] in self?.areaOfEffect() },
            routeOverlayProvider: { [weak self] in self?.routeOverlay() },
            roadGapProvider: { [weak self] in self?.pendingRoadGap?.gap }
        )
    }
}
