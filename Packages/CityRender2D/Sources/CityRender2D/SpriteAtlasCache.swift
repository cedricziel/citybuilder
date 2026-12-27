import Dispatch
import SpriteKit

/// The category atlases and the textures looked up in them so far. An atlas is built on the first
/// lookup against it. `SpriteAtlas` draws from `shared`; a test that observes the building makes its own.
final class SpriteAtlasCache: @unchecked Sendable {
    static let shared = SpriteAtlasCache()

    private var atlases: [String: SKTextureAtlas] = [:]
    private var nameSets: [String: Set<String>] = [:]
    private var textures: [String: SKTexture] = [:]
    /// The name each cached texture was looked up under.
    private var namesByTexture: [ObjectIdentifier: String] = [:]
    /// Textures that stand in for atlas art, by name: the test bundle has no atlases.
    private var stubs: [String: SKTexture] = [:]
    private let queue = DispatchQueue(label: "city.spriteatlas.cache")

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
        loaded(name) != nil || packingAtlas(for: name) != nil
    }

    private func loaded(_ name: String) -> SKTexture? {
        queue.sync { stubs[name] ?? textures[name] }
    }

    /// The atlas `name` is packed into, nil if it is in none.
    private func packingAtlas(for name: String) -> SKTextureAtlas? {
        guard let atlasName = SpriteAtlasRouting.atlasName(for: name) else { return nil }
        let atlas = atlas(forName: atlasName)
        let names = atlasNames(for: atlasName, atlas: atlas)
        // `SKTextureAtlas.textureNames` stores entries with their `.png`
        // extension (the format the compiled `.atlasc` plist uses). The
        // public-facing sprite names in this codebase are extension-less.
        // Accept either form so a future SpriteKit version that strips
        // the extension also resolves cleanly.
        return names.contains(name) || names.contains(name + ".png") ? atlas : nil
    }

    /// The atlas's texture for `name`, not yet decoded.
    private func packedTexture(named name: String) -> SKTexture? {
        packingAtlas(for: name)?.textureNamed(name)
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

    private func atlas(forName name: String) -> SKTextureAtlas {
        if let hit = queue.sync(execute: { atlases[name] }) { return hit }
        let atlas = SKTextureAtlas(named: name)
        queue.sync { atlases[name] = atlas }
        return atlas
    }

    private func atlasNames(for atlasName: String, atlas: SKTextureAtlas) -> Set<String> {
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

    /// Keeps the map's texture where it asked for one while this one was loading.
    func adopt(_ texture: SKTexture, named name: String) {
        guard loaded(name) == nil else { return }
        keep(texture, named: name)
    }
}
