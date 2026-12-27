import CoreGraphics
import Foundation
import SpriteKit

/// Night lights are drawn over the night shade, and so over every building too. Each is clipped to what
/// stands clear of whatever draws after its building: a nearer house, a tree, a rock. The clip is a warp
/// of the light's own sprite, so no texture is read back or made. Spec: `rendering-2_5d` / What stands
/// in front covers the night lights.
enum LightClip {
    /// Something drawn in front: its frame in scene points and its outline (`SpriteData.skylines`).
    struct Cover {
        let frame: CGRect
        let outline: Data

        /// The height it reaches at `x`, nil where it does not stand.
        func top(at x: CGFloat) -> CGFloat? {
            let column = Int((x - frame.minX).rounded(.down))
            guard column >= 0, column < outline.count else { return nil }
            let height = outline[outline.startIndex + column]
            return height > 0 ? frame.minY + CGFloat(height) : nil
        }
    }

    enum Result {
        /// Nothing reaches the lit pixels.
        case clear
        case hidden
        /// The warp that keeps what is above the covers.
        case clipped(SKWarpGeometry)
    }

    /// How a light whose sprite fills `rect`, its lit pixels within `lit`, shows past `covers`, all in
    /// scene points.
    static func clip(rect: CGRect, lit: CGRect, covers: [Cover]) -> Result {
        // Per 1 pt column of the lit box, the height below which the light is covered.
        let columns = max(1, Int(lit.width.rounded()))
        let width = lit.width / CGFloat(columns)
        let cuts = (0 ..< columns).map { column in
            let x = lit.minX + (CGFloat(column) + 0.5) * width
            return covers.reduce(rect.minY) { max($0, $1.top(at: x) ?? $0) }
        }
        guard let highest = cuts.max(), let lowest = cuts.min(), highest > lit.minY else { return .clear }
        guard lowest < lit.maxY else { return .hidden }
        // Beside the lit box the sprite is clear, so the line just runs level to its edges.
        let line = cuts.enumerated().map { column, cut in
            SIMD2(
                Float((lit.minX + (CGFloat(column) + 0.5) * width - rect.minX) / rect.width),
                Float((min(cut, rect.maxY) - rect.minY) / rect.height)
            )
        }
        return .clipped(warp(above: [SIMD2(0, line[0].y)] + line + [SIMD2(1, line[line.count - 1].y)]))
    }

    /// A warp that keeps a sprite above `line`, in unit points from its left edge to its right.
    private static func warp(above line: [SIMD2<Float>]) -> SKWarpGeometry {
        // A vertex on a straight run adds nothing.
        var kept = [line[0]]
        for index in 1 ..< line.count - 1 {
            let back = line[index] - kept[kept.count - 1], ahead = line[index + 1] - line[index]
            if abs(back.x * ahead.y - back.y * ahead.x) > 1e-7 { kept.append(line[index]) }
        }
        kept.append(line[line.count - 1])
        let points = kept + kept.map { SIMD2($0.x, 1) }
        return SKWarpGeometryGrid(columns: kept.count - 1, rows: 1, sourcePositions: points, destinationPositions: points)
    }
}

/// What can stand in front of the lights inside `boxes`, filed by screen cell.
private struct LightCovers {
    /// A cover with its place in the draw order: by `zPosition`, then, among the buildings, by `index`.
    struct Entry {
        let zPosition: CGFloat
        let index: Int
        let cover: LightClip.Cover

        func isInFront(ofZ other: CGFloat, index otherIndex: Int) -> Bool {
            zPosition > other || (zPosition == other && index > otherIndex)
        }
    }

    private struct Cell: Hashable {
        let column: Int
        let row: Int
    }

    private static let side: CGFloat = 128
    private var entries: [Entry] = []
    private var cells: [Cell: [Int]] = [:]
    /// The cells under the boxes: a sprite that meets none of them covers none of the lights.
    private var wanted: Set<Cell> = []

    init(boxes: [CGRect]) {
        wanted = Set(boxes.flatMap(cellsUnder))
    }

    /// Asked of every sprite on screen, so it makes no array.
    func wants(_ frame: CGRect) -> Bool {
        let (columns, rows) = spans(of: frame)
        return columns.contains { column in rows.contains { wanted.contains(Cell(column: column, row: $0)) } }
    }

    mutating func add(_ entry: Entry) {
        for cell in cellsUnder(entry.cover.frame) {
            cells[cell, default: []].append(entries.count)
        }
        entries.append(entry)
    }

    /// The covers whose frame reaches into `rect`, each once.
    func reaching(_ rect: CGRect) -> [Entry] {
        var found = Set<Int>()
        for cell in cellsUnder(rect) {
            found.formUnion(cells[cell] ?? [])
        }
        return found.map { entries[$0] }.filter { $0.cover.frame.intersects(rect) }
    }

    private func cellsUnder(_ rect: CGRect) -> [Cell] {
        let (columns, rows) = spans(of: rect)
        return columns.flatMap { column in rows.map { Cell(column: column, row: $0) } }
    }

    private func spans(of rect: CGRect) -> (columns: ClosedRange<Int>, rows: ClosedRange<Int>) {
        let span = { (low: CGFloat, high: CGFloat) in Int((low / Self.side).rounded(.down)) ... Int((high / Self.side).rounded(.down)) }
        return (span(rect.minX, rect.maxX), span(rect.minY, rect.maxY))
    }
}

extension IsoWorldScene {
    /// The nodes on a building that are light: its windows or panes, its hearth and its fire's glow.
    private static let nightLightNames: Set<String> = [windowGlowNodeName, FireGlow.nodeName, FireEffect.glowName]

    /// Notes that `sprite`, which can cover a light, or a building that gained one, came or went.
    func noteLightChange(_ sprite: SKNode?) {
        guard lightChanges != nil, let sprite, let parent = sprite.parent else { return }
        lightChanges?.append(sprite.frame.offsetBy(dx: parent.position.x, dy: parent.position.y))
    }

    /// Clips again the night lights that what came or went can cover, the new ones among them, and only
    /// while it is dark.
    func clipLightsIfStale(darkness: Double) {
        guard darkness > 0 else {
            // By day every light is left for dusk, and no change is kept.
            if lightChanges?.isEmpty == false { lightChanges = nil }
            return
        }
        guard lightChanges?.isEmpty != true else { return }
        let changes = lightChanges
        lightChanges = []
        let buildings = buildingLayer.children.compactMap { $0 as? SKSpriteNode }
        let stale = staleLights(on: buildings, after: changes)
        guard !stale.isEmpty else { return }
        var covers = LightCovers(boxes: stale.map(\.lit))
        addTreesAndRocks(to: &covers)
        for (index, building) in buildings.enumerated() {
            if let cover = cover(of: building, texture: StatusIcons.restingTexture(of: building), at: .zero, in: covers) {
                covers.add(.init(zPosition: building.zPosition, index: index, cover: cover))
            }
        }
        for light in stale {
            let inFront = covers.reaching(light.lit).filter { $0.isInFront(ofZ: light.zPosition, index: light.index) }
            clip(light, behind: inFront.map(\.cover))
        }
        spriteReconcileCounts.lightsClipped += stale.count
    }

    /// The sprites that are light on `building`.
    func lightSprites(on building: SKSpriteNode) -> [SKSpriteNode] {
        building.children
            .filter { $0.name.map(Self.nightLightNames.contains) ?? false }
            .flatMap { node in (node as? SKSpriteNode).map { [$0] } ?? node.children.compactMap { $0 as? SKSpriteNode } }
    }

    /// The lights whose lit box one of `changes` meets, all of them when `changes` is nil.
    private func staleLights(on buildings: [SKSpriteNode], after changes: [CGRect]?) -> [NightLight] {
        buildings.enumerated().flatMap { index, building in
            lightSprites(on: building).compactMap { sprite -> NightLight? in
                guard let parent = sprite.parent else { return nil }
                // From position and size: a warp already on the sprite must not count.
                let origin = parent.convert(sprite.position, to: self)
                let rect = CGRect(
                    x: origin.x - sprite.anchorPoint.x * sprite.size.width,
                    y: origin.y - sprite.anchorPoint.y * sprite.size.height,
                    width: sprite.size.width, height: sprite.size.height
                )
                // The lit box lies within the sprite, so most lights are ruled out before their texture is looked up.
                guard changes?.contains(where: rect.intersects) ?? true else { return nil }
                let box = sprite.texture.flatMap(SpriteAtlasCache.shared.name(of:)).flatMap { SpriteData.litBoxes[$0] }
                let lit = box.map { CGRect(x: rect.minX + $0[0], y: rect.minY + $0[1], width: $0[2], height: $0[3]) } ?? rect
                guard changes?.contains(where: lit.intersects) ?? true else { return nil }
                return NightLight(sprite: sprite, rect: rect, lit: lit, zPosition: building.zPosition, index: index)
            }
        }
    }

    private func clip(_ light: NightLight, behind covers: [LightClip.Cover]) {
        light.sprite.warpGeometry = nil
        light.sprite.isHidden = false
        guard !covers.isEmpty else { return }
        switch LightClip.clip(rect: light.rect, lit: light.lit, covers: covers) {
        case .clear:
            break
        case .hidden:
            light.sprite.isHidden = true
        case let .clipped(geometry):
            // Straight between the vertices, not smoothed.
            light.sprite.subdivisionLevels = 0
            light.sprite.warpGeometry = geometry
        }
    }

    private func addTreesAndRocks(to covers: inout LightCovers) {
        for coord in terrainSpecs.keys {
            guard let clump = objectNode(at: coord) else { continue }
            // The clump is the tile's own node where the backdrop draws the ground, else its child.
            let tile = clump.parent === self ? nil : clump.parent
            guard let cover = cover(of: clump, texture: clump.texture, at: tile?.position ?? .zero, in: covers) else { continue }
            covers.add(.init(zPosition: (tile?.zPosition ?? 0) + clump.zPosition, index: -1, cover: cover))
        }
    }

    /// The cover a sprite makes, its parent standing at `origin` in the scene, nil where no light wants it.
    private func cover(of sprite: SKSpriteNode, texture: SKTexture?, at origin: CGPoint, in covers: LightCovers) -> LightClip.Cover? {
        let frame = sprite.frame.offsetBy(dx: origin.x, dy: origin.y)
        guard covers.wants(frame), let name = texture.flatMap(SpriteAtlasCache.shared.name(of:)), let outline = SpriteData.skylines[name]
        else { return nil }
        return LightClip.Cover(frame: frame, outline: outline)
    }
}

/// A light to clip: its sprite, its frame and lit box in scene points, and its building's place in the
/// draw order.
private struct NightLight {
    let sprite: SKSpriteNode
    let rect: CGRect
    let lit: CGRect
    let zPosition: CGFloat
    let index: Int
}
