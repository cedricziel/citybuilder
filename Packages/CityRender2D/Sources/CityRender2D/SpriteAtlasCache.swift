import Dispatch
import SpriteKit

/// What a lookup needs of an `SKTextureAtlas`; a test's atlas records the names it is asked for.
protocol NamedTextures: AnyObject {
    var textureNames: [String] { get }
    func textureNamed(_ name: String) -> SKTexture
}

extension SKTextureAtlas: NamedTextures {}

/// The category atlases and the textures looked up in them so far. An atlas is built on the first
/// lookup against it. `SpriteAtlas` draws from `shared`; a test that observes the building makes its own.
final class SpriteAtlasCache: @unchecked Sendable {
    static let shared = SpriteAtlasCache()

    private var atlases: [String: any NamedTextures] = [:]
    private var nameSets: [String: Set<String>] = [:]
    /// The suffix of the entries SpriteKit answers plain names with, by atlas.
    private var entrySuffixes: [String: String] = [:]
    private var textures: [String: SKTexture] = [:]
    /// The name each cached texture was looked up under.
    private var namesByTexture: [ObjectIdentifier: String] = [:]
    /// Textures that stand in for atlas art, by name: the test bundle has no atlases.
    private var stubs: [String: SKTexture] = [:]
    private let queue = DispatchQueue(label: "city.spriteatlas.cache")
    private let makeAtlas: (String) -> any NamedTextures

    init(makeAtlas: @escaping (String) -> any NamedTextures = { SKTextureAtlas(named: $0) }) {
        self.makeAtlas = makeAtlas
    }

    /// Makes `texture(named:)` answer `textures` before the atlases, until `stub([:])`.
    func stub(_ textures: [String: SKTexture]) {
        queue.sync { stubs = textures }
    }

    /// The names `texture(named:)` is asked for within one task, for a test to read.
    @TaskLocal static var askedNames: AskedNames?

    final class AskedNames: @unchecked Sendable {
        var names: Set<String> = []
    }

    /// Routes a sprite name to its category `SKTextureAtlas` and returns
    /// the texture, or nil if the prefix is unknown or the name is not
    /// packed into that atlas (the asset is missing).
    func texture(named name: String) -> SKTexture? {
        Self.askedNames?.names.insert(name)
        if let hit = loaded(name) { return hit }
        guard let texture = packedTexture(named: name) else { return nil }
        keep(texture, named: name)
        return texture
    }

    /// Whether `texture(named:)` would answer, without loading anything.
    func holds(_ name: String) -> Bool {
        loaded(name) != nil || packing(of: name) != nil
    }

    private func loaded(_ name: String) -> SKTexture? {
        queue.sync { stubs[name] ?? textures[name] }
    }

    /// Where a sprite is packed: its atlas, by name, and the entries that atlas lists.
    private struct Packing {
        let atlasName: String
        let atlas: any NamedTextures
        let entries: Set<String>
    }

    /// The atlas `name` is packed into, nil if it is in none.
    private func packing(of name: String) -> Packing? {
        guard let atlasName = SpriteAtlasRouting.atlasName(for: name) else { return nil }
        let atlas = atlas(forName: atlasName)
        let names = atlasNames(for: atlasName, atlas: atlas)
        // `SKTextureAtlas.textureNames` stores entries with their `.png`
        // extension (the format the compiled `.atlasc` plist uses). The
        // public-facing sprite names in this codebase are extension-less.
        // Accept either form so a future SpriteKit version that strips
        // the extension also resolves cleanly.
        guard names.contains(name) || names.contains(name + ".png") else { return nil }
        return Packing(atlasName: atlasName, atlas: atlas, entries: names)
    }

    /// The atlas's texture for `name`, not yet decoded.
    private func packedTexture(named name: String) -> SKTexture? {
        packing(of: name).map { packedTexture(name, in: $0) }
    }

    /// Setting the filtering mode decodes the texture's page on the calling thread unless it has been
    /// preloaded.
    private func keep(_ texture: SKTexture, named name: String) {
        texture.filteringMode = TextureFiltering.mode(for: name)
        queue.sync {
            textures[name] = texture
            namesByTexture[ObjectIdentifier(texture)] = name
        }
    }

    /// The sprite name of a texture from `texture(named:)`, nil for any other.
    func name(of texture: SKTexture) -> String? {
        queue.sync { namesByTexture[ObjectIdentifier(texture)] ?? stubs.first { $0.value === texture }?.key }
    }

    /// True once a lookup against the named category atlas has built it.
    func isAtlasConstructed(named name: String) -> Bool {
        queue.sync { atlases[name] != nil }
    }

    /// A plain name makes SpriteKit walk the whole list, stripping each entry, so a sprite is asked
    /// for by the entry SpriteKit would pick: the first one with both scales shows which that is.
    private func packedTexture(_ name: String, in packing: Packing) -> SKTexture {
        let (atlasName, atlas, entries) = (packing.atlasName, packing.atlas, packing.entries)
        if let suffix = queue.sync(execute: { entrySuffixes[atlasName] }) {
            return atlas.textureNamed(entries.contains(name + suffix) ? name + suffix : name)
        }
        let texture = atlas.textureNamed(name)
        let suffixes = ["@2x.png", ".png"]
        guard suffixes.allSatisfy({ entries.contains(name + $0) }) else { return texture }
        let picked = suffixes.filter {
            let entry = atlas.textureNamed(name + $0)
            return entry.textureRect() == texture.textureRect() && entry.size() == texture.size()
        }
        if picked.count == 1 {
            queue.sync { entrySuffixes[atlasName] = picked[0] }
        }
        return texture
    }

    private func atlas(forName name: String) -> any NamedTextures {
        if let hit = queue.sync(execute: { atlases[name] }) { return hit }
        let atlas = makeAtlas(name)
        queue.sync { atlases[name] = atlas }
        return atlas
    }

    private func atlasNames(for atlasName: String, atlas: any NamedTextures) -> Set<String> {
        if let hit = queue.sync(execute: { nameSets[atlasName] }) { return hit }
        let names = Set(atlas.textureNames)
        queue.sync { nameSets[atlasName] = names }
        return names
    }
}

extension SpriteAtlasCache: SpriteLoading {
    func startLoading(_ name: String, ready: @escaping @Sendable () -> Void) -> SKTexture? {
        guard loaded(name) == nil, let texture = packedTexture(named: name) else { return nil }
        texture.preload(completionHandler: ready)
        return texture
    }

    /// Forgets the snow atlases and their textures; a later lookup builds them again. A node still
    /// drawing one keeps its texture until it goes.
    func releaseSnow() {
        queue.sync {
            for name in textures.keys.filter({ Self.isWinterArt($0) }) {
                if let texture = textures.removeValue(forKey: name) { namesByTexture[ObjectIdentifier(texture)] = nil }
            }
            for atlas in atlases.keys.filter({ $0.hasPrefix("Snow") }) {
                atlases[atlas] = nil
                nameSets[atlas] = nil
                entrySuffixes[atlas] = nil
            }
        }
    }

    private static func isWinterArt(_ name: String) -> Bool {
        SnowArt.isOverlay(name) || WinterRoad.isWinter(name) || WinterShore.isWinter(name) || DecorArt.isWinter(name)
    }

    /// Keeps the map's texture where it asked for one while this one was loading.
    func adopt(_ texture: SKTexture, named name: String) {
        guard loaded(name) == nil else { return }
        keep(texture, named: name)
    }
}
