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

    /// Routes a sprite name to its category `SKTextureAtlas` and returns
    /// the texture, or nil if the prefix is unknown or the name is not
    /// packed into that atlas (the asset is missing).
    func texture(named name: String) -> SKTexture? {
        if let hit = queue.sync(execute: { stubs[name] ?? textures[name] }) { return hit }

        guard let atlasName = SpriteAtlasRouting.atlasName(for: name) else { return nil }
        let atlas = atlas(forName: atlasName)
        let names = atlasNames(for: atlasName, atlas: atlas)
        // `SKTextureAtlas.textureNames` stores entries with their `.png`
        // extension (the format the compiled `.atlasc` plist uses). The
        // public-facing sprite names in this codebase are extension-less.
        // Accept either form so a future SpriteKit version that strips
        // the extension also resolves cleanly.
        guard names.contains(name) || names.contains(name + ".png") else { return nil }
        let texture = packedTexture(name, atlasName: atlasName, atlas: atlas, entries: names)
        texture.filteringMode = TextureFiltering.mode(for: name)
        queue.sync {
            textures[name] = texture
            namesByTexture[ObjectIdentifier(texture)] = name
        }
        return texture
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
    private func packedTexture(_ name: String, atlasName: String, atlas: any NamedTextures, entries: Set<String>) -> SKTexture {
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
