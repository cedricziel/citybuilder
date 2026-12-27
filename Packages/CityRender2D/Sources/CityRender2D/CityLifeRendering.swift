import CityCore
import SpriteKit

/// Night, lit windows and strollers. Spec: `rendering-2_5d` / Night
/// falls on the scene, Residents stroll the streets.
extension IsoWorldScene {
    static let windowGlowNodeName = "window-glow"

    /// Sets up the night overlay under the camera so it always covers
    /// the view. Called once from `didMove`/init.
    func installNightOverlay() {
        nightOverlay.color = SKColor(red: 0.05, green: 0.07, blue: 0.22, alpha: 1)
        nightOverlay.colorBlendFactor = 1
        nightOverlay.size = CGSize(width: 8192, height: 8192)
        nightOverlay.alpha = 0
        nightOverlay.zPosition = 95 // over buildings and walkers, under badges
        if nightOverlay.parent == nil {
            camera?.addChild(nightOverlay)
        }
    }

    func applyTimeOfDay(_ time: TimeOfDay) {
        nightOverlay.alpha = CGFloat(time.darkness)
    }

    /// Warm windows on inhabited houses and working buildings,
    /// brightening as night falls. Spec: `rendering-2_5d` / Lit windows
    /// follow the lights art. The lights name and whether the household
    /// goes to bed are resolved once, when the glow is made, and the glow
    /// is kept in `windowGlows`; by day a building without one costs nothing.
    func updateWindowGlow(with snapshot: WorldSnapshot) {
        let time = TimeOfDay(tick: snapshot.tickCount)
        let glow = CGFloat(time.darkness / TimeOfDay.nightDarkness) * WindowLights.strength
        let bedtime = WindowLights.bedtime(at: time)
        for spec in buildingSpecs {
            guard let kind = Self.windowedKind(of: spec), let node = presentSprites[spec] else { continue }
            let lit = glow > 0 && isLit(kind: kind, at: spec.coord, in: snapshot)
            if windowGlows[spec] == nil {
                guard lit else { continue }
                windowGlows[spec] = makeGlow(for: node, kind: kind, id: snapshot.occupiedTiles[spec.coord])
                noteLightChange(node)
            }
            guard let kept = windowGlows[spec], let glowNode = kept.glow else { continue }
            glowNode.alpha = lit ? glow * (kept.sleeps ? 1 - bedtime : 1) : 0
        }
    }

    /// The kind of a building whose windows can light up: a finished one, but no road.
    static func windowedKind(of spec: SpriteSpec) -> BuildingKind? {
        guard case let .building(kind, .operational, _, _, _, _, _, _, _) = spec.kind, kind != .road else { return nil }
        return kind
    }

    /// The building's window glow, added to it: its lights art, else two panes for a house. A
    /// workshop without lights art has none, which is kept too.
    func makeGlow(for node: SKNode, kind: BuildingKind, id: EntityID?) -> WindowGlow {
        let none = WindowGlow(glow: nil, sleeps: false)
        guard let sprite = node as? SKSpriteNode else { return none }
        let lights = lightsTextureName(kept: sprite.userData?[Self.textureNameKey] as? String, kind: kind, id: id)
        guard kind == .house || lights != nil else { return none }
        let made = lights.map(makeLightsGlow(named:)) ?? makeWindowGlow(spriteSize: sprite.size)
        node.addChild(made)
        // Late at night most houses go to bed; workshops keep working.
        return WindowGlow(glow: made, sleeps: kind == .house && !(id.map(WindowLights.staysUp) ?? true))
    }

    /// Inhabited for a house; otherwise working: a rival's operational
    /// building, or a player's with no issue.
    private func isLit(kind: BuildingKind, at coord: TileCoordinate, in snapshot: WorldSnapshot) -> Bool {
        guard let id = snapshot.occupiedTiles[coord] else { return false }
        if kind == .house { return (snapshot.housePopulations[id]?.population ?? 0) > 0 }
        guard let building = snapshot.buildings[id] else { return false }
        return building.owner != .player || snapshot.buildingIssues[id] == nil
    }

    /// This building's `<sprite stem>-lights-<n>`, else `<sprite stem>-lights`, when the atlas has it,
    /// remembered per name tried.
    func lightsTextureName(kept: String?, kind: BuildingKind, id: EntityID?) -> String? {
        let stem = kept.map(TextureFiltering.stem(of:)) ?? "building-\(kind.rawValue)"
        let candidates = WindowLights.candidates(stem: stem, id: id)
        if let known = lightsNames[candidates[0]] { return known }
        let found = candidates.first(where: hasSprite)
        lightsNames[candidates[0]] = .some(found)
        return found
    }

    /// The building's lights art, over its sprite.
    private func makeLightsGlow(named name: String) -> SKNode {
        let glow = NightLightSprite(texture: textureOrPlaceholder(named: name))
        glow.name = Self.windowGlowNodeName
        glow.anchorPoint = CGPoint(x: 0.5, y: 0)
        glow.blendMode = WindowLights.blendMode(of: name)
        glow.zPosition = 96
        return glow
    }

    /// Two warm panes on the front walls, a third of the way up the
    /// sprite (whose anchor is its bottom centre).
    private func makeWindowGlow(spriteSize: CGSize) -> SKNode {
        let glow = SKNode()
        glow.name = Self.windowGlowNodeName
        for side in [-1.0, 1.0] {
            let pane = NightLightSprite(color: SKColor(red: 1, green: 0.78, blue: 0.35, alpha: 1), size: CGSize(width: 3, height: 4))
            pane.position = CGPoint(x: side * spriteSize.width * 0.18, y: spriteSize.height * 0.3)
            pane.blendMode = .add
            glow.addChild(pane)
        }
        glow.zPosition = 96
        return glow
    }

    func reconcileStrollers(with snapshot: WorldSnapshot, now: TimeInterval) {
        let wanted = strollerPlan.strollers(in: snapshot)
        let keys = Set(wanted.map { StrollerKey(house: $0.house, slot: $0.slot) })
        for (key, shown) in strollerNodes where !keys.contains(key) {
            shown.node.removeFromParent()
            strollerNodes.removeValue(forKey: key)
        }
        let walking = !simulationIsStill(now: now)
        for stroller in wanted {
            let key = StrollerKey(house: stroller.house, slot: stroller.slot)
            let facing = stroller.facing
            let node: SKSpriteNode
            if let shown = strollerNodes[key] {
                node = shown.node
            } else {
                node = SKSpriteNode.walker()
                addChild(node)
            }
            // Lit sprites are never mirrored: each facing plays its own frames. Paused, they stand.
            if strollerNodes[key]?.facing != facing || strollerNodes[key]?.walking != walking {
                node.playWalkCycle(.walker(facing), frames: SpriteAtlas.walkerAnimation(facing: facing), moving: walking)
                strollerNodes[key] = StrollerVisual(node: node, facing: facing, walking: walking)
            }
            // Feet on the tile centre, like carriers, sorted by where they stand right now.
            let along = stroller.progress
            node.position = IsoMath.screenPoint(
                forTileFractionalX: Double(stroller.from.x) + 0.5 + Double(stroller.to.x - stroller.from.x) * along,
                fractionalY: Double(stroller.from.y) + 0.5 + Double(stroller.to.y - stroller.from.y) * along
            )
            node.zPosition = Self.figureZ(at: node.position)
        }
    }
}

/// A building's window glow, a child of its sprite. `glow` is nil where the building has none; `sleeps`
/// marks a house whose household goes to bed.
struct WindowGlow {
    let glow: SKNode?
    let sleeps: Bool
}

/// A stroller's node and the facing and walk state it shows.
struct StrollerVisual {
    let node: SKSpriteNode
    let facing: SpriteAtlas.WalkerFacing
    let walking: Bool
}

struct StrollerKey: Hashable {
    let house: EntityID
    let slot: Int
}
