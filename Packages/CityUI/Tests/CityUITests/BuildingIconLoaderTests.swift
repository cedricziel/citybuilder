import CityCore
import CityRender2D
import CoreGraphics
import Foundation
import Testing
@testable import CityUI

@Test("building icons use the atlas texture names")
func buildingIconsUseTheAtlasTextureNames() {
    #expect(BuildingIconLoader.textureName(for: .house) == "building-house")
    #expect(BuildingIconLoader.textureName(for: .lumberjackHut) == "building-lumberjack-hut")
    #expect(BuildingIconLoader.textureName(for: .port) == "building-port-s")
    #expect(BuildingIconLoader.textureName(for: .shipyard) == "building-shipyard-s")
}

@Test("kit-rendered building icons scale smoothly, pixel art stays crisp")
func kitIconsScaleSmoothly() {
    #expect(BuildingIconLoader.interpolation(for: .house) == .high)
    #expect(BuildingIconLoader.interpolation(for: .townCenter) == .high)
}

/// Every building family is on the art kit, so every kind's icon is a linearly filtered kit render.
@Test("every building icon is a kit render")
func everyBuildingIconIsAKitRender() {
    let pixelArt = BuildingKind.allCases.filter { BuildingIconLoader.interpolation(for: $0) != .high }
    #expect(pixelArt.isEmpty, "\(pixelArt)")
}

/// The icons ship as images, so package tests see the same art as the app.
@Test("every building kind and the ship have an icon image")
func everyBuildingHasAnIconImage() {
    let missing = (BuildingKind.allCases.map { BuildingIconLoader.textureName(for: $0) } + ["ship-e-0"])
        .filter { SpriteData.icon($0) == nil }
    #expect(missing.isEmpty, "\(missing)")
    #expect(SpriteData.icon("building-nothing") == nil)
}

@Test("building icons fall back to a symbol")
func buildingIconsFallBackToASymbol() {
    #expect(BuildingIconLoader.fallbackSymbolName(for: .road) == "road.lanes")
    #expect(BuildingIconLoader.fallbackSymbolName(for: .house) == "building.2.fill")
}

@MainActor
@Test("building icons are cached per kind")
func buildingIconsAreCachedPerKind() {
    _ = BuildingIconLoader.image(for: .monument)
    #expect(BuildingIconLoader.cachedKinds.contains(.monument))
}

@MainActor
@Test("every building icon is ready before Build first opens")
func everyBuildingIconIsPrepared() async {
    await BuildingIconLoader.prepare()
    #expect(BuildingIconLoader.cachedKinds == Set(BuildingKind.allCases))
}

private func bitmap(width: Int, height: Int) -> CGContext? {
    CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
}

/// Sprites carry a margin for their shadow; the icon is cut to the building so it fills its slot.
@Test("building icons are cut to the building, leaving out its translucent shadow")
func iconsAreCutToTheBuilding() throws {
    let context = try #require(bitmap(width: 40, height: 20))
    context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
    context.fill(CGRect(x: 5, y: 3, width: 10, height: 6))
    // The baked shadow: 55% opaque, beside the building.
    context.setFillColor(red: 0.12, green: 0.08, blue: 0.05, alpha: 0.55)
    context.fill(CGRect(x: 15, y: 3, width: 20, height: 4))
    let cropped = try BuildingIconLoader.croppedToBuilding(#require(context.makeImage()))
    #expect(cropped.width == 10 && cropped.height == 6)
    // Every pixel left is the building's.
    let check = try #require(bitmap(width: cropped.width, height: cropped.height))
    check.draw(cropped, in: CGRect(x: 0, y: 0, width: cropped.width, height: cropped.height))
    let pixels = try #require(check.data).assumingMemoryBound(to: UInt8.self)
    #expect((0 ..< cropped.width * cropped.height).allSatisfy { pixels[$0 * 4 + 3] == 255 })
    let empty = try #require(bitmap(width: 4, height: 4)?.makeImage())
    #expect(BuildingIconLoader.croppedToBuilding(empty).width == 4)
}

@Test("held kinds and ruins stay out of the build palette")
func heldKindsAreNotInThePalette() {
    let offered = Set(BuildPalette.kinds)
    #expect(offered.isDisjoint(with: BuildPalette.held))
    #expect(!offered.contains(.ruins))
    #expect(offered.contains(.fireWatch))
}

@Test("the fire seed shows burning houses, ruins, a fire watch and a granary")
func fireSeedShowsTheEventArt() {
    let world = UITestSeed.fireWorld()
    let kinds = world.buildings.values.map(\.kind)
    #expect(world.buildings.values.count { $0.state == .burning } == 2)
    #expect(kinds.contains(.ruins) && kinds.contains(.fireWatch) && kinds.contains(.granary))
    // A road joins the watch to the town, so its watchman walks to a fire, and again to the third.
    #expect(!world.snapshot().watchmen.isEmpty)
    var later = world
    for _ in 0 ..< UITestSeed.fireSeedSecondCall + 2 {
        _ = later.tick()
    }
    #expect(later.buildings.values.count { $0.state == .burning } >= 2)
    #expect(later.snapshot().watchmen.contains { !$0.isDousing })
}

@Test("the build tray shows the town's own tree, lamp, statue and fountain", arguments: Culture.allCases)
func decorationIconsFollowTheCulture(culture: Culture) {
    let own = DecorationKind.allCases.filter {
        BuildingIconLoader.textureName(for: $0, in: culture) != BuildingIconLoader.textureName(for: $0, in: .northernEuropean)
    }
    #expect(Set(own) == (culture == .northernEuropean ? [] : [.tree, .lamp, .statue, .fountain]))
    for kind in DecorationKind.allCases {
        #expect(SpriteData.icon(BuildingIconLoader.textureName(for: kind, in: culture)) != nil, "\(kind)")
    }
}
