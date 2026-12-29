import CityCore
import Dispatch
import os
import SpriteKit

/// Where a `SpritePreparation` gets its textures: the atlas cache in the game.
@MainActor
protocol SpriteLoading {
    /// Starts decoding the named sprite off the main thread and returns its texture, or nil when there
    /// is nothing to decode. `ready` may be called on any thread.
    func startLoading(_ name: String, ready: @escaping @Sendable () -> Void) -> SKTexture?
    /// Takes a texture `startLoading` returned, once it is ready.
    func adopt(_ texture: SKTexture, named name: String)
    /// Lets go of every snow overlay and its atlases.
    func releaseSnow()
}

/// Decodes sprites off the main thread ahead of their first use, so seeing them does not stop the
/// picture (#883). The scene advances it each frame, so it ends with the scene, and a memory warning
/// stops it.
///
/// One sprite at a time: preloading a list decodes a copy of an atlas page for each of its sprites.
@MainActor
final class SpritePreparation {
    private let loader: any SpriteLoading
    private var remaining: ArraySlice<String>
    private var loading: Loading?
    private let memoryPressure: any DispatchSourceMemoryPressure

    private struct Loading {
        let name: String
        let texture: SKTexture
        let isReady: OSAllocatedUnfairLock<Bool>
    }

    init(names: [String], loader: any SpriteLoading) {
        self.loader = loader
        remaining = names[...]
        memoryPressure = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        memoryPressure.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.stop() }
        }
        memoryPressure.activate()
    }

    /// Takes one step; true on the one that finds every name had its turn.
    @discardableResult
    func advance() -> Bool {
        guard !memoryPressure.isCancelled else { return false }
        if let loading {
            guard loading.isReady.withLock({ $0 }) else { return false }
            loader.adopt(loading.texture, named: loading.name)
            self.loading = nil
        }
        while let name = remaining.popFirst() {
            let isReady = OSAllocatedUnfairLock(initialState: false)
            guard let texture = loader.startLoading(name, ready: { isReady.withLock { $0 = true } }) else { continue }
            loading = Loading(name: name, texture: texture, isReady: isReady)
            return false
        }
        stop()
        return true
    }

    func stop() {
        remaining = []
        loading = nil
        memoryPressure.cancel()
    }
}

extension IsoWorldScene {
    /// Decodes the town's building art ahead of the camera, from the update after the one that drew
    /// the map. A new town has a scene of its own. New buildings and a new age are not covered.
    func prepareTownArt(with snapshot: WorldSnapshot) {
        guard shownTiles != nil else { return }
        let preparation = townPreparation
            ?? SpritePreparation(names: townSpriteNames(in: snapshot), loader: spriteLoader)
        townPreparation = preparation
        // Its sprites are there, so their lights can be asked for without decoding a page.
        if preparation.advance() { nightLights.unprepared = ArraySlice(townSpecs(in: snapshot)) }
        prepareNightLights(with: snapshot)
    }

    /// Every building of the town, in view or not.
    func townSpecs(in snapshot: WorldSnapshot) -> Set<SpriteSpec> {
        SnapshotReconciler.buildingSprites(
            in: snapshot,
            xRange: 0 ... max(0, snapshot.mapWidth - 1),
            yRange: 0 ... max(0, snapshot.mapHeight - 1),
            roadLinks: roadLinks(for: snapshot)
        )
    }

    /// Every sprite the town's buildings are drawn with, by day and with their windows lit, each once.
    func townSpriteNames(in snapshot: WorldSnapshot) -> [String] {
        var names = Set<String>()
        for spec in townSpecs(in: snapshot) {
            let building = spriteNames(for: spec)
            names.formUnion(building.all)
            if let lights = windowLightsName(of: spec, names: building, in: snapshot) {
                names.insert(lights)
            }
        }
        names.formUnion(townDecorNames(in: snapshot))
        return names.sorted()
    }

    /// The sprite the windows of this building light up with, where it has windows.
    func windowLightsName(of spec: SpriteSpec, names: BuildingSpriteNames, in snapshot: WorldSnapshot) -> String? {
        guard let kind = Self.windowedKind(of: spec) else { return nil }
        return lightsTextureName(kept: names.kept, kind: kind, id: snapshot.occupiedTiles[spec.coord])
    }
}
