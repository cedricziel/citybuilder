import CityCore
import CoreGraphics
import SpriteKit

/// Morning fog at the coast: soft banks over the water near land and over the first tiles inland,
/// thinner the farther from the shore. They lie on the map, over the buildings and under the night
/// shade and the badges, and share one texture, so they cost one draw.
/// Spec: `rendering-2_5d` / Fog lies along the coast.
final class FogLayerNode: SKNode {
    static let depth: CGFloat = 91.5
    static let seaReach = 3
    static let inlandReach = 2
    /// The alpha of one bank at the shore; neighbours overlap to about half.
    static let thickness: CGFloat = 0.42
    /// A bank's size in scene points when banks stand two tiles apart.
    static let bankSize = CGSize(width: 192, height: 96)

    private struct Bank {
        let node: SKSpriteNode
        let home: CGPoint
        /// 1 at the shore, less with distance from it.
        let strength: CGFloat
        let phase: CGFloat
    }

    private var banks: [TileCoordinate: Bank] = [:]
    /// Each tile's strength, worked out once: it holds for as long as the terrain does.
    private var strengths: [TileCoordinate: Double] = [:]
    private var terrain: [TerrainType] = []
    private var built: (tiles: VisibleTiles, step: Int)?
    private var clock: CGFloat = 0

    override init() {
        super.init()
        zPosition = Self.depth
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The banks on the map; for tests.
    var sprites: [SKSpriteNode] {
        banks.values.map(\.node)
    }

    /// - Parameters:
    ///   - level: how thick the fog is, 0 to 1.
    ///   - elapsed: seconds since the last frame; 0 while the game is paused.
    func show(_ snapshot: WorldSnapshot, tiles: VisibleTiles, level: CGFloat, elapsed: CGFloat) {
        // Far out the banks stand farther apart and are as much larger.
        let step = snapshot.camera.zoom < 0.6 ? 3 : 2
        // Another world. An unchanged grid shares its storage, so this is not a walk over the map.
        if terrain != snapshot.terrainGrid {
            terrain = snapshot.terrainGrid
            strengths = [:]
            removeBanks()
        }
        if built?.step != step { removeBanks() }
        if built?.tiles != tiles || built?.step != step {
            build(snapshot, tiles: tiles, step: step)
        }
        clock += elapsed
        for bank in banks.values {
            bank.node.alpha = Self.thickness * bank.strength * level
            // Each bank sways slowly about its tile, neighbours against each other.
            bank.node.position = CGPoint(
                x: bank.home.x + 14 * sin(clock * 0.25 + bank.phase),
                y: bank.home.y + 4 * sin(clock * 0.17 + bank.phase)
            )
        }
    }

    /// How thick fog lies on `tile`: 1 beside the shore, 0 beyond its reach.
    static func strength(at tile: TileCoordinate, in snapshot: WorldSnapshot) -> Double {
        guard let terrain = snapshot.terrain(at: tile) else { return 0 }
        let sea = terrain == .water
        let reach = sea ? seaReach : inlandReach
        for distance in 1 ... reach {
            for dy in -distance ... distance {
                for dx in -distance ... distance where max(abs(dx), abs(dy)) == distance {
                    let other = snapshot.terrain(at: TileCoordinate(x: tile.x + dx, y: tile.y + dy))
                    if let other, (other == .water) != sea {
                        return 1 - Double(distance - 1) / Double(reach)
                    }
                }
            }
        }
        return 0
    }

    private func removeBanks() {
        removeAllChildren()
        banks = [:]
        built = nil
    }

    /// Takes the banks that left the view off the map and lays those that came into it.
    private func build(_ snapshot: WorldSnapshot, tiles: VisibleTiles, step: Int) {
        built = (tiles, step)
        for (tile, bank) in banks where !tiles.contains(tile) {
            bank.node.removeFromParent()
            banks[tile] = nil
        }
        let spread = CGFloat(step) / 2
        // Every `step`th tile of the map, so banks stay where they are while the camera moves.
        for tile in tiles.tiles where tile.x.isMultiple(of: step) && tile.y.isMultiple(of: step) && banks[tile] == nil {
            let strength = strengths[tile] ?? Self.strength(at: tile, in: snapshot)
            strengths[tile] = strength
            guard strength > 0 else { continue }
            let node = SKSpriteNode(texture: WeatherArt.bank)
            node.size = CGSize(width: Self.bankSize.width * spread, height: Self.bankSize.height * spread)
            let home = IsoMath.screenPoint(forTile: tile)
            node.position = home
            addChild(node)
            banks[tile] = Bank(node: node, home: home, strength: CGFloat(strength), phase: CGFloat(tile.x * 7 + tile.y * 13))
        }
    }
}
