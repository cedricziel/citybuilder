import CityCore
import CoreGraphics
import Foundation
import SpriteKit

/// A sprite that is light on a building: its windows or panes, its hearth or its fire's glow. It shows
/// its own art, or what a bake left of it behind the sprites in front.
final class NightLightSprite: SKSpriteNode {
    /// What it was made with, which a bake replaces.
    private struct Art {
        let texture: SKTexture?
        let size: CGSize
        let anchor: CGPoint
    }

    /// The covers it was last worked out against, nil before that.
    var behind: [LightCoverRef]?
    /// Its art while it shows a baked texture.
    private var art: Art?

    var isBaked: Bool {
        art != nil
    }

    private var original: Art {
        art ?? Art(texture: texture, size: size, anchor: anchorPoint)
    }

    var artTexture: SKTexture? {
        original.texture
    }

    var artSize: CGSize {
        original.size
    }

    var artAnchor: CGPoint {
        original.anchor
    }

    var bakedTexture: SKTexture? {
        isBaked ? texture : nil
    }

    /// Shows `baked`, which fills `box` of the art, in fractions from its bottom left.
    func show(baked: SKTexture, filling box: CGRect) {
        let kept = original
        art = kept
        texture = baked
        size = CGSize(width: kept.size.width * box.width, height: kept.size.height * box.height)
        // The same point of the art stays on the node's position.
        anchorPoint = CGPoint(x: (kept.anchor.x - box.minX) / box.width, y: (kept.anchor.y - box.minY) / box.height)
    }

    /// Back to its own art; the baked texture is let go.
    func showArt() {
        guard let art else { return }
        texture = art.texture
        size = art.size
        anchorPoint = art.anchor
        self.art = nil
    }

    /// Its own art, in full view, worked out against `covers`.
    func reveal(behind covers: [LightCoverRef]?) {
        showArt()
        behind = covers
        isHidden = false
    }

    /// Hidden until it has had its turn, so nothing flashes on a roof.
    func hideUntilWorkedOut() {
        isHidden = true
        behind = nil
    }
}

/// A sprite drawn after a light's building: its name and its frame in scene points.
struct LightCoverRef: Equatable {
    let name: String
    let frame: CGRect
}

/// The night lights' bookkeeping on the scene.
struct NightLightState {
    /// The frames of what came or went since the lights were last checked; nil by day, when every light
    /// shows its own art and nothing is kept.
    var changes: [CGRect]?
    /// Lights hidden until they have had their turn to be checked, and how many get one a frame. Only a
    /// dusk has more than that to check.
    var unchecked: Set<ObjectIdentifier> = []
    var checksPerFrame = 64
    /// Lights hidden until their bake has had its turn.
    var pending: [LightBakeJob] = []
    /// How long bakes may take in one frame; one light is baked whatever it takes.
    var budget = Duration.milliseconds(2)
    /// Pixels per point to bake at, in place of the screen's: tests that draw 1x art set it.
    var scale: Int?
    /// Decoded art and masks, kept for the town.
    let lightArt = DecodedShelf<LightArt>()
    let masks = DecodedShelf<AlphaMask>()
    /// Where they are decoded: off the main thread; tests decode in place.
    var decode: LightDecoder = { NightLightState.decoding.async(execute: $0) }
    /// The town's buildings whose art and masks are still to be asked for ahead of dusk.
    var unprepared: ArraySlice<SpriteSpec> = []
    /// The warm-up, true once all of it ran.
    var warmUp: Task<Bool, Never>?

    private static let decoding = DispatchQueue(label: "city.lights.decode", qos: .userInitiated)

    /// The first check of a launch reads the lit boxes' table: long enough to drop a frame at dusk. This
    /// reads it early, off the main thread.
    nonisolated static func warmUp() -> Bool {
        !SpriteData.litBoxes.isEmpty
    }

    /// Lets everything it holds go, its settings aside.
    mutating func clear() {
        changes = nil
        unchecked = []
        pending = []
    }
}

/// A light's lit pixels and the box they fill.
typealias LightArt = (bitmap: LightBitmap, box: CGRect)

struct LightBakeJob {
    weak var sprite: NightLightSprite?
    let frame: CGRect
    let behind: [LightCoverRef]
}

extension IsoWorldScene {
    /// Notes that `sprite`, which can cover a light, or a building that gained one, came or went.
    func noteLightChange(_ sprite: SKNode?) {
        guard nightLights.changes != nil, let sprite, let parent = sprite.parent else { return }
        nightLights.changes?.append(sprite.frame.offsetBy(dx: parent.position.x, dy: parent.position.y))
    }

    /// Keeps the night lights behind what stands in front of them: checks those that what came or went can
    /// cover, the new ones among them, and bakes within the frame's budget. By day, lets it all go.
    func coverNightLights(darkness: Double) {
        guard darkness > 0 else {
            if nightLights.changes != nil { uncoverAllLights() }
            return
        }
        let changes = nightLights.changes
        nightLights.changes = []
        if changes?.isEmpty != true || !nightLights.unchecked.isEmpty { checkLights(after: changes) }
        bakePendingLights()
    }

    /// The sprites that are light on `building`.
    func lightSprites(on building: SKSpriteNode) -> [NightLightSprite] {
        // Some hang on the building, some in a holder on it.
        building.children.flatMap { [$0] + $0.children }.compactMap { $0 as? NightLightSprite }
    }

    private var buildingSprites: [SKSpriteNode] {
        buildingLayer.children.compactMap { $0 as? SKSpriteNode }
    }

    private func uncoverAllLights() {
        for light in buildingSprites.flatMap(lightSprites) {
            light.reveal(behind: nil)
        }
        nightLights.clear()
    }

    /// Finds what is in front of each light one of `changes` can reach, all of them when `changes` is nil.
    private func checkLights(after changes: [CGRect]?) {
        let buildings = buildingSprites
        var stale = staleLights(on: buildings, after: changes)
        // Those left for a later frame stay hidden, so nothing flashes on a roof.
        let later = stale.dropFirst(nightLights.checksPerFrame)
        for light in later {
            light.sprite.hideUntilWorkedOut()
        }
        nightLights.unchecked = Set(later.map { ObjectIdentifier($0.sprite) })
        stale.removeLast(later.count)
        guard !stale.isEmpty else { return }
        spriteReconcileCounts.lightsChecked += stale.count
        var covers = LightCovers(boxes: stale.map(\.lit))
        addTreesAndRocks(to: &covers)
        addDecorations(to: &covers)
        for (index, building) in buildings.enumerated() {
            if let cover = cover(of: building, texture: StatusIcons.restingTexture(of: building), at: .zero, in: covers) {
                covers.add(.init(zPosition: building.zPosition, index: index, cover: cover))
            }
        }
        var jobs: [ObjectIdentifier: LightBakeJob] = [:]
        for light in stale {
            let behind = covers.reaching(light.lit)
                .filter { $0.isInFront(ofZ: light.zPosition, index: light.index) }
                .map(\.cover)
                .sorted { ($0.frame.minX, $0.frame.minY, $0.name) < ($1.frame.minX, $1.frame.minY, $1.name) }
            if behind.isEmpty {
                light.sprite.reveal(behind: behind)
            } else if behind != light.sprite.behind {
                light.sprite.hideUntilWorkedOut()
                jobs[ObjectIdentifier(light.sprite)] = LightBakeJob(sprite: light.sprite, frame: light.frame, behind: behind)
            }
        }
        // A light already waiting keeps its place, so none waits for ever while the view keeps moving.
        let checked = Set(stale.map { ObjectIdentifier($0.sprite) }).union(nightLights.unchecked)
        nightLights.pending = nightLights.pending.compactMap { job in
            guard let sprite = job.sprite else { return nil }
            let id = ObjectIdentifier(sprite)
            return checked.contains(id) ? jobs.removeValue(forKey: id) : job
        }
        nightLights.pending += stale.compactMap { jobs.removeValue(forKey: ObjectIdentifier($0.sprite)) }
    }

    /// The lights whose lit box one of `changes` meets or that still wait to be checked, all of them when
    /// `changes` is nil.
    private func staleLights(on buildings: [SKSpriteNode], after changes: [CGRect]?) -> [NightLight] {
        buildings.enumerated().flatMap { index, building in
            lightSprites(on: building).compactMap { sprite -> NightLight? in
                guard let parent = sprite.parent else { return nil }
                let frame = Self.frame(size: sprite.artSize, anchor: sprite.artAnchor, at: parent.convert(sprite.position, to: self))
                let waits = nightLights.unchecked.contains(ObjectIdentifier(sprite))
                // The lit box lies within the sprite, so most lights are ruled out before their texture is looked up.
                guard waits || changes?.contains(where: frame.intersects) ?? true else { return nil }
                let box = sprite.artTexture.flatMap(SpriteAtlasCache.shared.name(of:)).flatMap { SpriteData.litBoxes[$0] }
                let lit = box.map { CGRect(x: frame.minX + $0[0], y: frame.minY + $0[1], width: $0[2], height: $0[3]) } ?? frame
                guard waits || changes?.contains(where: lit.intersects) ?? true else { return nil }
                return NightLight(sprite: sprite, frame: frame, lit: lit, zPosition: building.zPosition, index: index)
            }
        }
    }

    /// A sprite's frame with its anchor at `origin`, upright: a swaying tree's frame changes every frame.
    private static func frame(size: CGSize, anchor: CGPoint, at origin: CGPoint) -> CGRect {
        CGRect(x: origin.x - anchor.x * size.width, y: origin.y - anchor.y * size.height, width: size.width, height: size.height)
    }

    private func bakePendingLights() {
        guard !nightLights.pending.isEmpty else { return }
        let clock = ContinuousClock()
        let start = clock.now
        let scale = nightLights.scale ?? Self.spriteScale
        var done = 0
        var waiting: [LightBakeJob] = []
        repeat {
            let job = nightLights.pending[done]
            if !bake(job, scale: scale) { waiting.append(job) }
            done += 1
        } while done < nightLights.pending.count && clock.now - start < nightLights.budget
        nightLights.pending.removeFirst(done)
        nightLights.pending += waiting
    }

    /// False where its art or a mask is still being decoded: it stays hidden for a later turn.
    private func bake(_ job: LightBakeJob, scale: Int) -> Bool {
        // Gone with its building since it was queued.
        guard let light = job.sprite, light.scene === self else { return true }
        // All of them are asked for before any is waited on.
        let masks = job.behind.map { (frame: $0.frame, mask: mask($0.name, scale: scale)) }
        let art = art(of: light, scale: scale)
        guard !art.isPending, !masks.contains(where: \.mask.isPending) else { return false }
        light.behind = job.behind
        light.isHidden = false
        let covers = masks.compactMap { cover in
            cover.mask.value.map { LightBake.Cover(frame: cover.frame, mask: $0) }
        }
        guard let (bitmap, box) = art.value else {
            light.showArt()
            return true
        }
        let frame = CGRect(
            x: job.frame.minX + box.minX * job.frame.width, y: job.frame.minY + box.minY * job.frame.height,
            width: box.width * job.frame.width, height: box.height * job.frame.height
        )
        switch LightBake.bake(bitmap, at: frame, behind: covers) {
        case .clear:
            light.showArt()
        case .hidden:
            light.showArt()
            light.isHidden = true
        case let .baked(left):
            guard let image = left.image else { return true }
            let texture = SKTexture(cgImage: image)
            texture.filteringMode = light.artTexture?.filteringMode ?? .linear
            light.show(baked: texture, filling: box)
            spriteReconcileCounts.lightsBaked += 1
        }
        return true
    }

    /// The light's lit pixels, at `scale` pixels per point of the size it is drawn, and the box they fill.
    private func art(of light: NightLightSprite, scale: Int) -> Decoded<LightArt> {
        guard let texture = light.artTexture else {
            // A pane of plain colour.
            let (width, height) = Self.pixels(light.artSize, scale: scale)
            let pane = LightBitmap(width: width, height: height, colour: light.color)
            return .done((pane, CGRect(x: 0, y: 0, width: 1, height: 1)))
        }
        let isGlow = texture === FireGlow.texture
        guard let name = isGlow ? FireGlow.nodeName : SpriteAtlasCache.shared.name(of: texture) else { return .done(nil) }
        return lightArt(named: name, size: light.artSize, scale: scale, image: isGlow ? FireGlow.image : nil)
    }

    private static func pixels(_ size: CGSize, scale: Int) -> (width: Int, height: Int) {
        (max(1, Int((size.width * CGFloat(scale)).rounded())), max(1, Int((size.height * CGFloat(scale)).rounded())))
    }

    /// The lit pixels of the lights sprite `name`, drawn at `size`; of `image` where it is given.
    private func lightArt(named name: String, size: CGSize, scale: Int, image: CGImage? = nil) -> Decoded<LightArt> {
        let (width, height) = Self.pixels(size, scale: scale)
        // The glow is drawn at more than one size.
        return nightLights.lightArt.value(for: "\(name)@\(width)x\(height)", decoder: nightLights.decode) {
            (image ?? SpriteData.lightArt(name, scale: scale))
                .flatMap { LightBitmap($0, width: width, height: height) }?.cropped()
        }
    }

    /// The alpha of the sprite `name`.
    private func mask(_ name: String, scale: Int) -> Decoded<AlphaMask> {
        nightLights.masks.value(for: "\(name)@\(scale)", decoder: nightLights.decode) {
            SpriteData.coverMask(name, scale: scale).flatMap(AlphaMask.init)
        }
    }

    /// By day, has what the town's lights are clipped with decoded ahead: the masks of its buildings
    /// and the lit pixels of their windows, a budget's worth of buildings a frame. Trees and rocks are
    /// decoded when a light first meets them.
    func prepareNightLights(with snapshot: WorldSnapshot) {
        guard !nightLights.unprepared.isEmpty else { return }
        let clock = ContinuousClock()
        let start = clock.now
        let scale = nightLights.scale ?? Self.spriteScale
        repeat {
            let spec = nightLights.unprepared.removeFirst()
            let names = spriteNames(for: spec)
            _ = mask(names.resting, scale: scale)
            if let lights = windowLightsName(of: spec, names: names, in: snapshot) {
                _ = lightArt(named: lights, size: textureOrPlaceholder(named: lights).size(), scale: scale)
            }
        } while !nightLights.unprepared.isEmpty && clock.now - start < nightLights.budget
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

    private func addDecorations(to covers: inout LightCovers) {
        for (spec, node) in decor.nodes where spec.standsUp {
            guard let cover = cover(of: node, texture: StatusIcons.restingTexture(of: node), at: .zero, in: covers) else { continue }
            covers.add(.init(zPosition: node.zPosition, index: -1, cover: cover))
        }
    }

    /// The cover a sprite makes, its parent standing at `origin` in the scene, nil where no light wants it.
    private func cover(of sprite: SKSpriteNode, texture: SKTexture?, at origin: CGPoint, in covers: LightCovers) -> LightCoverRef? {
        let place = CGPoint(x: origin.x + sprite.position.x, y: origin.y + sprite.position.y)
        let frame = Self.frame(size: sprite.size, anchor: sprite.anchorPoint, at: place)
        guard covers.wants(frame), let name = texture.flatMap(SpriteAtlasCache.shared.name(of:)) else { return nil }
        return LightCoverRef(name: name, frame: frame)
    }
}

private extension LightBitmap {
    init(width: Int, height: Int, colour: SKColor) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        colour.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let pixel = [red * alpha, green * alpha, blue * alpha, alpha].map { UInt8(($0 * 255).rounded()) }
        self.init(width: width, height: height, rgba: Array([[UInt8]](repeating: pixel, count: width * height).joined()))
    }
}

/// What can stand in front of the lights inside `boxes`, filed by screen cell.
private struct LightCovers {
    /// A cover with its place in the draw order: by `zPosition`, then, among the buildings, by `index`.
    struct Entry {
        let zPosition: CGFloat
        let index: Int
        let cover: LightCoverRef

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

/// A light to check: its sprite, its frame and lit box in scene points, and its building's place in the
/// draw order.
private struct NightLight {
    let sprite: NightLightSprite
    let frame: CGRect
    let lit: CGRect
    let zPosition: CGFloat
    let index: Int
}
