import CityCore
import SpriteKit

/// The scene's side of the weather: when it runs, the rings on water, the wet roads and the fog.
/// Spec: `weather`, and `rendering-2_5d` / Rain and snow fall over the map.
@MainActor
struct SceneWeather {
    static let ringMinZoom = 0.5
    static let ringsPerPhone: CGFloat = 60
    static let ringDepth: CGFloat = 1.5
    /// How dark the wettest road is.
    static let wetBlend: CGFloat = 0.24
    /// The least change in wetness worth another pass over the road tiles.
    static let wetStep = 0.05

    var director = WeatherDirector()
    let layer = WeatherLayerNode()
    let ringLayer = SKNode()
    let fogLayer = FogLayerNode()
    var lastFrame: TimeInterval?
    /// How much of what moves is drawn, 0 with Reduce Motion to 1 without.
    var motion: CGFloat = 1
    var rings: [(node: SKSpriteNode, age: CGFloat)] = []
    /// How often a ring was placed or tried; for tests.
    var ringTries = 0
    /// How wet the roads were last drawn, and after how many building passes.
    var wet = 0.0
    var wetPass = 0
    /// How often the road tiles were tinted; for tests.
    var wetRedraws = 0
    var rng = DeterministicRNG(seed: 0x21A6_5EED)
}

extension IsoWorldScene {
    /// Forces one kind of weather, for testers. Spec: `weather` / A debug launch can force a spell.
    public var forcedWeather: WeatherKind? {
        get { weather.director.forced }
        set { weather.director.forced = newValue }
    }

    func reconcileWeather(with snapshot: WorldSnapshot, now: TimeInterval) {
        let running = !simulationIsStill(now: now)
        let elapsed = weather.lastFrame.map { min(max(now - $0, 0), 0.1) } ?? 0
        fadeMotion(by: weather.lastFrame == nil ? 1 : elapsed / BirdLayerNode.fade)
        weather.lastFrame = now
        let hazard = snapshot.markedArea != nil || snapshot.buildings.values.contains { $0.state == .burning }
        weather.director.advance(tick: snapshot.tickCount, seed: snapshot.seed, hazard: hazard, elapsed: elapsed, running: running)
        let levels = weather.director.levels
        wetRoads(levels.wet, in: snapshot)
        guard let kind = weather.director.spell?.kind else {
            weather.layer.removeFromParent()
            weather.ringLayer.removeFromParent()
            weather.fogLayer.removeFromParent()
            return
        }
        if weather.layer.parent == nil { camera?.addChild(weather.layer) }
        // With Reduce Motion what still shows stands where it is and fades, as the birds do.
        let step = CGFloat(running && !reduceMotion ? elapsed : 0)
        weather.layer.show(WeatherLayerNode.Frame(
            kind: kind, levels: levels, viewSize: size, zoom: snapshot.camera.zoom, elapsed: step,
            motion: weather.motion, ghost: ghostProvider?() != nil
        ))
        let drops = kind == .rain && weather.motion > 0 && snapshot.camera.zoom >= SceneWeather.ringMinZoom
        let share = levels.fall * (ghostProvider?() != nil ? WeatherLayerNode.ghostShare : 1)
        ripple(drops ? share : 0, step: step, in: snapshot)
        mist(kind == .coastFog && weather.motion > 0 ? share : 0, step: step, in: snapshot)
        weather.ringLayer.alpha = weather.motion
        weather.fogLayer.alpha = weather.motion
    }

    /// Takes the weather's motion toward what Reduce Motion asks for. It runs on the scene's time,
    /// so a paused game finishes the fade too.
    private func fadeMotion(by step: TimeInterval) {
        let target: CGFloat = reduceMotion ? 0 : 1
        weather.motion = target > weather.motion
            ? min(target, weather.motion + CGFloat(step))
            : max(target, weather.motion - CGFloat(step))
    }

    /// The coast's fog, at `share` of its thickness.
    private func mist(_ share: Double, step: CGFloat, in snapshot: WorldSnapshot) {
        guard share > 0, let tiles = shownTiles else {
            weather.fogLayer.removeFromParent()
            return
        }
        if weather.fogLayer.parent == nil { addChild(weather.fogLayer) }
        weather.fogLayer.show(snapshot, tiles: tiles, level: CGFloat(share), elapsed: step)
    }

    /// Darkens the road tiles on screen; they are dry again at 0. The tiles are gone over only when
    /// the wetness has moved by a visible step, when it reaches dry or soaked, or when a building pass
    /// may have brought new road tiles.
    private func wetRoads(_ wet: Double, in snapshot: WorldSnapshot) {
        let wet = wet * Double(weather.motion)
        guard wet > 0 || weather.wet > 0 else { return }
        let pass = spriteReconcileCounts.buildingPasses
        let moved = abs(wet - weather.wet) >= SceneWeather.wetStep || ((wet == 0 || wet == 1) && wet != weather.wet)
        guard moved || pass != weather.wetPass else { return }
        weather.wet = wet
        weather.wetPass = pass
        weather.wetRedraws += 1
        for (anchor, node) in buildingNodes {
            guard let id = snapshot.occupiedTiles[anchor], snapshot.buildings[id]?.kind == .road else { continue }
            node.color = SKColor(red: 0.07, green: 0.09, blue: 0.13, alpha: 1)
            node.colorBlendFactor = SceneWeather.wetBlend * CGFloat(wet)
        }
    }

    /// Rings on the water in view, as many of the pool as `share` allows.
    private func ripple(_ share: Double, step: CGFloat, in snapshot: WorldSnapshot) {
        guard share > 0, let tiles = shownTiles else {
            weather.ringLayer.removeFromParent()
            return
        }
        if weather.ringLayer.parent == nil {
            weather.ringLayer.zPosition = SceneWeather.ringDepth
            addChild(weather.ringLayer)
        }
        let area = size.width * size.height / WeatherLayerNode.phoneArea
        let count = Int(SceneWeather.ringsPerPhone * min(max(area, 0.5), 2))
        while weather.rings.count < count {
            let node = SKSpriteNode(texture: WeatherArt.ring)
            node.isHidden = true
            weather.ringLayer.addChild(node)
            weather.rings.append((node, CGFloat(weather.rings.count) / CGFloat(count)))
        }
        for index in weather.rings.indices {
            var age = weather.rings[index].age + step / 0.8
            let node = weather.rings[index].node
            // A ring is placed once a lifetime, found water or not.
            if age >= 1 {
                age = age.truncatingRemainder(dividingBy: 1)
                node.isHidden = !placeRing(node, on: tiles, in: snapshot)
                weather.ringTries += 1
            }
            weather.rings[index].age = age
            node.size = CGSize(width: 4 + 14 * age, height: 2 + 7 * age)
            node.alpha = CGFloat(index) < CGFloat(count) * CGFloat(share) ? max(0, 0.45 * (1 - age)) : 0
        }
    }

    /// Puts the ring on a random water tile in view; false when the tries found only land.
    private func placeRing(_ node: SKSpriteNode, on tiles: VisibleTiles, in snapshot: WorldSnapshot) -> Bool {
        for _ in 0 ..< 8 {
            let tile = TileCoordinate(
                x: tiles.xRange.lowerBound + Int(weather.rng.next() % UInt64(tiles.xRange.count)),
                y: tiles.yRange.lowerBound + Int(weather.rng.next() % UInt64(tiles.yRange.count))
            )
            guard tiles.contains(tile), snapshot.terrain(at: tile) == .water else { continue }
            let centre = IsoMath.screenPoint(forTile: tile)
            node.position = CGPoint(
                x: centre.x + CGFloat(Int(weather.rng.next() % 33)) - 16,
                y: centre.y + CGFloat(Int(weather.rng.next() % 17)) - 8
            )
            return true
        }
        return false
    }
}
