import CityCore
import Foundation
import SpriteKit

#if canImport(SwiftUI)
import SwiftUI

public extension EnvironmentValues {
    /// Runs once the map's first frame is drawn (`IsoWorldScene.onFirstFrameDrawn`).
    @Entry var onMapDrawn: (@MainActor () -> Void)?
    /// Stops a map that is covered; its last frame stays on screen.
    @Entry var isMapPaused: Bool = false
}

public extension EnvironmentValues {
    /// False for a map that is only a picture (`IsoWorldScene.reportsCamera`).
    @Entry var reportsMapCamera: Bool = true
}

/// SwiftUI host for the snapshot-driven iso scene. App shells construct
/// this with a closure that yields the current snapshot.
@MainActor
public struct IsoWorldView: View {
    @State private var scene: IsoWorldScene

    public init(
        snapshotProvider: @escaping @MainActor @Sendable () -> WorldSnapshot?,
        intentSink: (@MainActor @Sendable (Intent) -> Void)? = nil,
        ghostProvider: (@MainActor @Sendable () -> IsoWorldScene.GhostState?)? = nil,
        selectionProvider: (@MainActor @Sendable () -> TileCoordinate?)? = nil,
        inspectingProvider: (@MainActor @Sendable () -> Bool)? = nil,
        demolishingProvider: (@MainActor @Sendable () -> Bool)? = nil,
        areaOfEffectProvider: (@MainActor @Sendable () -> AreaOfEffect?)? = nil,
        routeOverlayProvider: (@MainActor @Sendable () -> IsoWorldScene.RouteOverlay?)? = nil,
        roadGapProvider: (@MainActor @Sendable () -> RoadGap?)? = nil,
        armedKindProvider: (@MainActor @Sendable () -> BuildingKind?)? = nil,
        cameraListener: (@MainActor @Sendable (CameraView) -> Void)? = nil,
        showsStats: Bool = false,
        forcedWeather: WeatherKind? = nil
    ) {
        debugOptions = showsStats ? [.showsFPS, .showsNodeCount, .showsDrawCount] : []
        let prepared = IsoWorldScene()
        prepared.size = CGSize(width: 1024, height: 768)
        prepared.scaleMode = .resizeFill
        let bridge = SnapshotProviderBridge(provider: snapshotProvider)
        prepared.dataSource = bridge
        prepared.forcedWeather = forcedWeather
        if let intentSink {
            prepared.intentSink = { intent in
                Task { @MainActor in intentSink(intent) }
            }
        }
        if let ghostProvider {
            prepared.ghostProvider = { ghostProvider() }
        }
        if let selectionProvider {
            prepared.selectionProvider = { selectionProvider() }
        }
        if let inspectingProvider {
            prepared.inspectingProvider = { inspectingProvider() }
        }
        if let demolishingProvider {
            prepared.demolishingProvider = { demolishingProvider() }
        }
        if let areaOfEffectProvider {
            prepared.areaOfEffectProvider = { areaOfEffectProvider() }
        }
        if let routeOverlayProvider {
            prepared.routeOverlayProvider = { routeOverlayProvider() }
        }
        if let roadGapProvider {
            prepared.roadGapProvider = { roadGapProvider() }
        }
        if let armedKindProvider {
            prepared.armedKindProvider = { armedKindProvider() }
        }
        if let cameraListener {
            prepared.cameraListener = { view in cameraListener(view) }
        }
        // Retain the bridge by parking it on the scene.
        prepared.userData = ["__snapshotBridge": bridge]
        _scene = State(initialValue: prepared)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.onMapDrawn) private var onMapDrawn
    @Environment(\.isMapPaused) private var isMapPaused

    private let debugOptions: SpriteView.DebugOptions
    @Environment(\.reportsMapCamera) private var reportsMapCamera

    public var body: some View {
        SpriteView(scene: scene, debugOptions: debugOptions)
            .ignoresSafeArea()
            .onChange(of: reportsMapCamera, initial: true) { _, reports in
                scene.reportsCamera = reports
            }
            .onAppear {
                if let onMapDrawn { scene.onFirstFrameDrawn = { onMapDrawn() } }
            }
            .onChange(of: reduceMotion, initial: true) { _, isOn in
                scene.reduceMotion = isOn
            }
            .onChange(of: isMapPaused, initial: true) { _, isCovered in
                scene.isCovered = isCovered
            }
    }
}

@MainActor
private final class SnapshotProviderBridge: NSObject, IsoWorldDataSource {
    let provider: @MainActor @Sendable () -> WorldSnapshot?
    init(provider: @escaping @MainActor @Sendable () -> WorldSnapshot?) {
        self.provider = provider
    }

    func currentSnapshot() -> WorldSnapshot? {
        provider()
    }
}
#endif
