import CityCore
import Dispatch

/// Holds the snow overlays only while a town needs them: decoded late in autumn, let go in spring
/// and when memory runs short. Spec: `rendering-2_5d` / Snow art is held only for winter.
@MainActor
final class SnowKeeper {
    /// How far into autumn loading starts: the last third of the season.
    nonisolated static let loadFrom = CalendarState.ticksPerSeason * 2 / 3

    /// True after a memory warning: buildings stay bare until the next load.
    private(set) var isDropped = false
    /// Whether textures may be held, so one release follows each winter. A scene starts true,
    /// as an earlier one may have left them in the shared cache.
    fileprivate var mayHold = true
    fileprivate var preparation: SpritePreparation?
    private var memoryPressure: (any DispatchSourceMemoryPressure)?

    static func isWanted(season: Season, tick: UInt64) -> Bool {
        season == .winter || (season == .autumn && tick % CalendarState.ticksPerSeason >= loadFrom)
    }

    fileprivate func watchMemory(onWarning: @escaping @MainActor () -> Void) {
        guard memoryPressure == nil else { return }
        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        source.setEventHandler { MainActor.assumeIsolated(onWarning) }
        source.activate()
        memoryPressure = source
    }

    fileprivate func drop() {
        isDropped = true
        preparation?.stop()
    }

    fileprivate func reset() {
        preparation?.stop()
        preparation = nil
        memoryPressure?.cancel()
        memoryPressure = nil
        isDropped = false
        mayHold = false
    }
}

extension IsoWorldScene {
    /// Takes one step towards the snow the season calls for.
    func keepSnow(with snapshot: WorldSnapshot) {
        guard SnowKeeper.isWanted(season: snapshot.date.season, tick: snapshot.tickCount) else {
            guard snowKeeper.mayHold else { return }
            snowKeeper.reset()
            spriteLoader.releaseSnow()
            return
        }
        snowKeeper.mayHold = true
        snowKeeper.watchMemory { [weak self] in self?.dropSnow() }
        // As for the town's art, from the update after the one that drew the map.
        guard !snowKeeper.isDropped, shownTiles != nil else { return }
        let preparation = snowKeeper.preparation
            ?? SpritePreparation(names: townSnowNames(in: snapshot), loader: spriteLoader)
        snowKeeper.preparation = preparation
        preparation.advance()
    }

    /// Takes every overlay off and lets the textures go, on a memory warning.
    func dropSnow() {
        snowKeeper.drop()
        refreshSnow()
        spriteLoader.releaseSnow()
    }

    /// The winter art of the town, each sprite once: its buildings' overlays and patches, its roads'
    /// tiles and the shore.
    func townSnowNames(in snapshot: WorldSnapshot) -> [String] {
        let names = townSpecs(in: snapshot).flatMap { spec in
            let building = spriteNames(for: spec)
            if let overlay = SnowArt.name(for: building.picture) {
                return [overlay] + snowPatches(for: building).map(\.patch)
            }
            return WinterRoad.name(for: building.picture).map { [$0] } ?? []
        }
        let pieces = townDecorNames(in: snapshot).compactMap(DecorArt.winterName)
        return Set(names + pieces + WinterShore.names).filter(hasSprite).sorted()
    }
}
