#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "A button that is off is faded in the callout". Each case draws the same
// view off screen with a button on and with it off; nothing else differs between the two.

private let canvas = CGSize(width: 800, height: 600)

/// The relative luminance of an sRGB colour, as contrast is measured.
private func luminance(_ red: Double, _ green: Double, _ blue: Double) -> Double {
    func linear(_ part: Double) -> Double {
        part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
}

private func light(_ bitmap: NSBitmapImageRep, _ x: Int, _ y: Int) -> Double {
    guard let colour = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return 0 }
    return luminance(colour.redComponent, colour.greenComponent, colour.blueComponent)
}

private func contrast(_ one: Double, _ other: Double) -> Double {
    (max(one, other) + 0.05) / (min(one, other) + 0.05)
}

private let paper = luminance(
    Double((Parchment.paperHex >> 16) & 0xFF) / 255,
    Double((Parchment.paperHex >> 8) & 0xFF) / 255,
    Double(Parchment.paperHex & 0xFF) / 255
)

@MainActor
private func draw(_ view: some View) throws -> NSBitmapImageRep {
    let host = NSHostingView(rootView: view.frame(width: canvas.width, height: canvas.height))
    host.frame = CGRect(origin: .zero, size: canvas)
    host.appearance = NSAppearance(named: .aqua)
    host.layoutSubtreeIfNeeded()
    // The callout places itself once it has measured its size.
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    host.layoutSubtreeIfNeeded()
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    return bitmap
}

/// The luminance, on and off, of every pixel that differs between the two drawings.
private func changes(_ on: NSBitmapImageRep, _ off: NSBitmapImageRep) -> [(on: Double, off: Double)] {
    guard let before = on.bitmapData, let after = off.bitmapData else { return [] }
    let bytes = on.bitsPerPixel / 8
    var changed: [(on: Double, off: Double)] = []
    for y in 0 ..< on.pixelsHigh {
        for x in 0 ..< on.pixelsWide {
            // Reading colours is slow, so only for pixels whose bytes differ.
            let start = y * on.bytesPerRow + x * bytes
            guard memcmp(before + start, after + start, bytes) != 0 else { continue }
            let pair = (on: light(on, x, y), off: light(off, x, y))
            if abs(pair.on - pair.off) > 0.01 { changed.append(pair) }
        }
    }
    return changed
}

/// The off drawing is clearly lighter where it differs, and its text still stands out on the paper.
private func expectFaded(_ on: NSBitmapImageRep, _ off: NSBitmapImageRep, _ what: String) {
    let changed = changes(on, off)
    #expect(changed.count > 50, "\(what): the off button looks like the on one")
    guard let darkestOn = changed.map(\.on).min(), let darkestOff = changed.map(\.off).min() else { return }
    let onPaper = { (ink: Double) in contrast(paper, ink) }
    #expect(onPaper(darkestOff) < 0.7 * onPaper(darkestOn), "\(what): \(onPaper(darkestOff)) against \(onPaper(darkestOn))")
    #expect(onPaper(darkestOff) >= 1.8, "\(what): unreadable at \(onPaper(darkestOff))")
}

/// The callout of the building at `tile`, as the game shows it before Details.
@MainActor
private func callout(_ world: World, at tile: TileCoordinate) throws -> NSBitmapImageRep {
    let session = GameSession(world: world)
    session.selectedTile = tile
    return try draw(InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: tile, layout: HUDMetrics.layout(for: canvas),
        showsMinimap: false, isExpanded: .constant(false)
    ) { EmptyView() })
}

private let plot = TileCoordinate(x: 6, y: 4)

private func town(with kind: BuildingKind, balance: Int64) -> World {
    var (world, _) = marketStrip()
    placeOperational(kind, at: plot, in: &world)
    world.economy.balance = balance
    return world
}

@MainActor
@Test("scenario: clear ruins fades when the town can't pay")
func clearRuinsFades() throws {
    try expectFaded(
        callout(town(with: .ruins, balance: 10000), at: plot),
        callout(town(with: .ruins, balance: 0), at: plot),
        "Clear ruins"
    )
}

/// On the Mac it is a push button, which fades itself; how far is the system's choice.
@MainActor
@Test("scenario: commission art fades when the town can't pay")
func commissionArtFades() throws {
    let on = try callout(town(with: .gallery, balance: 100_000), at: plot)
    let off = try callout(town(with: .gallery, balance: 0), at: plot)
    #expect(changes(on, off).count > 50)
}

/// The town center's market rows in the callout's colour; food can be sold only with `stock`.
@MainActor
private func market(stock: Int) throws -> NSBitmapImageRep {
    var (world, hub) = marketStrip()
    if stock > 0 { world.stockpiles[hub]?.deposit(.food, amount: stock) }
    let session = GameSession(world: world)
    session.selectedTile = TileCoordinate(x: 0, y: 0)
    let section = try #require(session.townMarket)
    return try draw(TownMarketView(market: section) { _, _, _ in }
        .foregroundStyle(.primary.opacity(0.75))
        .frame(width: 200)
        .parchmentPanel())
}

@MainActor
@Test("scenario: sell fades when the town holds none")
func sellFades() throws {
    try expectFaded(market(stock: 10), market(stock: 0), "Sell")
}

/// The Market button says why it is off, so that has to be read: 4.5:1 against its own tile.
@MainActor
@Test("A grey Market button's reason is readable")
func theGreyMarketButtonIsReadable() throws {
    let (session, _) = try marketSession { world, _ in world.economy.gameOver = true }
    let size = CGSize(width: 220, height: 52)
    let bitmap = try draw(MarketButton(session: session)
        .frame(width: size.width, height: size.height)
        .background(Parchment.paper))
    let scale = CGFloat(bitmap.pixelsWide) / canvas.width
    var seen: [Double] = []
    // Inside the button, clear of its rounded corners and its border.
    let inside = CGRect(x: (canvas.width - size.width) / 2, y: (canvas.height - size.height) / 2, width: size.width, height: size.height)
        .insetBy(dx: 12, dy: 8)
    for y in Int(inside.minY * scale) ..< Int(inside.maxY * scale) {
        for x in Int(inside.minX * scale) ..< Int(inside.maxX * scale) {
            seen.append(light(bitmap, x, y))
        }
    }
    let tile = seen.sorted()[seen.count / 2]
    let contrasts = [seen.min(), seen.max()].compactMap(\.self).map { contrast($0, tile) }
    #expect(try #require(contrasts.max()) >= 4.5, "\(contrasts)")
}
#endif
