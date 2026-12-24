import CityCore
import Foundation
import SpriteKit
import Testing
@testable import CityRender2D

// Tests for the sprite-asset-pipeline routing contract. Each
// `#### Scenario:` heading under `Requirement: SpriteAtlas resolves via
// category atlases` and `Requirement: Atlas routing by sprite-name prefix`
// in openspec/changes/add-sprite-atlas-layout/specs/sprite-asset-pipeline/spec.md
// maps to a `@Test("scenario: <lowercased title>")` here.

// MARK: - Atlas routing by sprite-name prefix

@Test("terrain names route to the kit atlas")
func terrainNamesRouteToTheKitAtlas() {
    #expect(SpriteAtlasRouting.atlasName(for: "terrain-grass") == "Kit")
    #expect(SpriteAtlasRouting.atlasName(for: "terrain-water-3") == "Kit")
    #expect(SpriteAtlasRouting.atlasName(for: "terrain-grass-beach-t3-winter") == "Kit")
    // The lookup MUST resolve a non-nil texture when the bundle has it;
    // in package-test mode (no bundle) nil is acceptable.
    if let texture = SpriteAtlas.texture(named: "terrain-grass") {
        #expect(texture.size().width > 0)
    }
}

/// SpriteKit filters a whole atlas page with one mode (the last one set wins), so the linearly
/// filtered art-kit renders cannot share a page with nearest-filtered pixel art (design D7).
@Test("scenario: Linear and nearest textures never share an atlas")
func kitRendersRouteToTheKitAtlas() {
    #expect(SpriteAtlasRouting.atlasName(for: "building-house") == "Kit")
    #expect(SpriteAtlasRouting.atlasName(for: "building-house-tier2") == "Kit")
    #expect(SpriteAtlasRouting.atlasName(for: "building-town-center-operational-1") == "Kit")
    #expect(SpriteAtlasRouting.allAtlasNames.contains("Kit"))
    for name in ["building-house", "building-sawmill", "good-wood", "terrain-grass", "walker-ne-0"] {
        let linear = TextureFiltering.mode(for: name) == .linear
        #expect(linear == (SpriteAtlasRouting.atlasName(for: name) == "Kit"), "\(name)")
    }
}

@Test("scenario: walker name routes to the kit atlas")
func scenarioWalkerNameRoutesToKitAtlas() {
    #expect(SpriteAtlasRouting.atlasName(for: "walker-ne-0") == "Kit")
    #expect(SpriteAtlasRouting.atlasName(for: "walker-sw-1") == "Kit")
    if let texture = SpriteAtlas.texture(named: "walker-ne-0") {
        #expect(texture.size().width > 0)
    }
}

@Test("scenario: SpriteAtlasRouting routes good- to the Kit atlas")
func scenarioSpriteAtlasRoutingRoutesGoodToKitAtlas() {
    #expect(SpriteAtlasRouting.atlasName(for: "good-wood") == "Kit")
    #expect(SpriteAtlasRouting.atlasName(for: "good-planks") == "Kit")
    #expect(SpriteAtlasRouting.atlasName(for: "good-food") == "Kit")
    #expect(SpriteAtlasRouting.iconsAtlasName == "Icons")
}

@Test("scenario: public api surface unchanged")
func scenarioPublicApiSurfaceUnchanged() {
    // Compile-time assertion: each public symbol the pre-migration
    // SpriteAtlas exposed MUST still resolve. If any signature changed
    // or any symbol disappeared, this file would no longer compile.
    let terrain: (TerrainType) -> SKTexture? = SpriteAtlas.terrainTexture(for:)
    let building: (BuildingKind) -> SKTexture? = SpriteAtlas.buildingTexture(for:)
    let walker: (SpriteAtlas.WalkerFacing) -> [SKTexture]? = SpriteAtlas.walkerAnimation(facing:)
    let frames: (SpriteAnimation.AnimationKey) -> [SKTexture]? = SpriteAtlas.frames(for:)
    _ = terrain
    _ = building
    _ = walker
    _ = frames
    // WalkerFacing.allCases must still be enumerable.
    #expect(SpriteAtlas.WalkerFacing.allCases.count == 4)
}

// MARK: - SpriteAtlas resolves via category atlases

#if canImport(AppKit)
@Test("scenario: no imagenamed lookups in spriteatlas")
func scenarioNoImageNamedLookupsInSpriteAtlas() throws {
    // Code-scan: the SpriteAtlas implementation files MUST NOT contain
    // any direct `SKTexture(imageNamed:` call for sprite assets covered
    // by the catalog. Routing happens through SKTextureAtlas instances.
    let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // CityRender2DTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // CityRender2D (package root)
        .appendingPathComponent("Sources/CityRender2D")
    for file in ["SpriteAtlas.swift", "SpriteAtlasCache.swift"] {
        let source = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
        // Strip comment-only lines so a doc comment mentioning the forbidden
        // call (in a "never use this" context) doesn't trip the scan.
        let codeLines = source.split(separator: "\n", omittingEmptySubsequences: false)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        #expect(
            !codeLines.contains("SKTexture(imageNamed:"),
            "\(file) must not call SKTexture(imageNamed:); use SKTextureAtlas"
        )
    }
}
#endif

/// Looks sprites up in a cache of its own: every other test in the process shares `SpriteAtlas`'s.
@Test("scenario: sktextureatlas instances are lazily constructed")
func scenarioSKTextureAtlasInstancesAreLazilyConstructed() {
    let kit = SpriteAtlasRouting.kitAtlasName
    let icons = SpriteAtlasRouting.iconsAtlasName
    for name in ["terrain-grass", "building-house", "walker-ne-0"] {
        let cache = SpriteAtlasCache()
        #expect(!cache.isAtlasConstructed(named: kit))
        #expect(!cache.isAtlasConstructed(named: icons))

        _ = cache.texture(named: name)
        #expect(cache.isAtlasConstructed(named: kit), "\(name)")
        #expect(!cache.isAtlasConstructed(named: icons), "\(name)")

        _ = cache.texture(named: "overlay-waiting-materials")
        #expect(cache.isAtlasConstructed(named: icons))
    }
}

@Test("scenario: Waiting badge routes to the Icons atlas")
func scenarioWaitingBadgeRoutesToTheIconsAtlas() {
    #expect(SpriteAtlasRouting.atlasName(for: "overlay-waiting-materials") == SpriteAtlasRouting.iconsAtlasName)
}
