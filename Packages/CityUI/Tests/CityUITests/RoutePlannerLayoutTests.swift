#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

/// The route planner keeps Commit and the newest port in reach however many
/// ports the route has. Spec: `platform-shells` / A row for each port of the
/// route.
@MainActor
@Suite(.closesWindows)
struct RoutePlannerLayoutTests {
    private static let stops = 6

    /// The panel at the bottom of a screen of `size`, planned stop by stop.
    private func frames(size: CGSize, refused: Bool = false, plannedFirst: Bool = false) throws -> [RouteTarget: CGRect] {
        let fixture = try RouteFixture()
        fixture.session.beginRouteAuthoring(from: fixture.playerPort)
        let planner = try #require(fixture.authoring)
        var hosted: TargetHost?
        func settle() {
            _ = hosted?.frames()
        }
        func addStops() {
            for index in 1 ..< Self.stops {
                fixture.session.handleTap(at: TileCoordinate(x: index.isMultiple(of: 2) ? 3 : 12, y: 4))
                settle()
            }
        }
        if plannedFirst { addStops() }
        let view = VStack {
            Spacer(minLength: 0)
            RouteAuthoringOverlay(session: fixture.session, authoring: planner, isCompactHeight: size.height < 500)
        }
        let host = TargetHost(view, size: size)
        hosted = host
        settle()
        if !plannedFirst { addStops() }
        if refused {
            fixture.session.commitRouteAuthoring()
            settle()
        }
        return host.record.route
    }

    /// The newest row is above the buttons, not behind them.
    private func expectNewestRow(in frames: [RouteTarget: CGRect], size: CGSize) throws {
        try expect(.goods(Self.stops), in: frames, size: size)
        let goods = try #require(frames[.goods(Self.stops)])
        let commit = try #require(frames[.commit])
        #expect(goods.maxY <= commit.minY, "the row at \(goods) is behind the buttons at \(commit)")
    }

    private func expect(_ target: RouteTarget, in frames: [RouteTarget: CGRect], size: CGSize) throws {
        let frame = try #require(frames[target], "\(target) is missing")
        let screen = CGRect(origin: .zero, size: size).insetBy(dx: -0.5, dy: -0.5)
        #expect(screen.contains(frame), "\(target) at \(frame) leaves \(size)")
    }

    @Test(
        "Commit and the newest port stay on screen",
        arguments: [
            CGSize(width: 359, height: 647), CGSize(width: 651, height: 359), CGSize(width: 359, height: 300)
        ]
    )
    func commitStaysInReach(size: CGSize) throws {
        try Language.$scoped.withValue(.de) {
            let frames = try frames(size: size)
            try expect(.commit, in: frames, size: size)
            try expectNewestRow(in: frames, size: size)
        }
    }

    @Test(
        "The reason Commit refused is on screen",
        arguments: [CGSize(width: 359, height: 647), CGSize(width: 651, height: 359)]
    )
    func refusalIsOnScreen(size: CGSize) throws {
        let frames = try frames(size: size, refused: true)
        try expect(.message, in: frames, size: size)
        try expect(.commit, in: frames, size: size)
    }

    /// A rotated phone builds the panel anew.
    @Test("A panel shown with a long route starts at its newest port")
    func shownWithALongRoute() throws {
        let size = CGSize(width: 651, height: 359)
        try expectNewestRow(in: frames(size: size, plannedFirst: true), size: size)
    }

    /// The panel stands at the trailing edge of a short, wide screen.
    @Test("In landscape the panel leaves the map beside it")
    func landscapeLeavesTheMapBeside() throws {
        let size = CGSize(width: 651, height: 359)
        let message = try #require(try frames(size: size)[.message])
        #expect(message.minX > 320, "the panel starts at \(message.minX)")
    }

    /// Rows give way first: the message leaves the screen only where not even one row fits.
    @Test("The message stays while the rows scroll")
    func messageStaysWhileTheRowsScroll() throws {
        // Room for the message and one row, not for the two and a third of a short screen.
        let size = CGSize(width: 651, height: 240)
        let frames = try frames(size: size)
        try expect(.message, in: frames, size: size)
        try expectNewestRow(in: frames, size: size)
    }

    /// Cut off between two rows, the list would look complete.
    @Test(
        "A scrolling list shows part of the next row",
        arguments: [
            (available: CGFloat.infinity, shown: CGFloat(235)),
            (available: 200, shown: 135),
            (available: 130, shown: 130),
            (available: 90, shown: 90)
        ]
    )
    func partOfTheNextRowShows(available: CGFloat, shown: CGFloat) {
        let layout = RowsHeightLayout(row: 100, most: 2)
        #expect(layout.height(of: 600, in: available) == shown)
    }

    /// Row heights are measured, so they are seldom round numbers.
    @Test("The cap holds its rows at any row height", arguments: stride(from: 44.0, to: 130.0, by: 1.0 / 3).map { CGFloat($0) })
    func capHoldsItsRows(row: CGFloat) {
        let height = RowsHeightLayout(row: row, most: 2).height(of: 600, in: .infinity)
        #expect(abs(height - row * 2.35) < 0.01, "\(height) for rows of \(row)")
    }

    @Test("A list that fits keeps its own height")
    func shortListKeepsItsHeight() {
        #expect(RowsHeightLayout(row: 100, most: 3).height(of: 200, in: 500) == 200)
    }

    /// "No goods yet" and the event chip, on the lightest of the glass they stand on that still
    /// is dark: the grey measured behind the panel on a phone in light mode.
    @Test("The amber words stand out on the panel")
    func amberStandsOut() throws {
        let amber = try #require(NSColor(Color.amberText(.light)).usingColorSpace(.sRGB))
        let panel = luminance(156, 164, 156)
        let ink = luminance(amber.redComponent * 255, amber.greenComponent * 255, amber.blueComponent * 255)
        #expect((panel + 0.05) / (ink + 0.05) >= 4.5)
    }

    private func luminance(_ red: Double, _ green: Double, _ blue: Double) -> Double {
        func linear(_ part: Double) -> Double {
            part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red / 255) + 0.7152 * linear(green / 255) + 0.0722 * linear(blue / 255)
    }

    /// System red on the panel's glass is near 1.5 to 1, so only the sign is red.
    @Test("A warning's words are not red")
    func warningWordsAreNotRed() throws {
        let message = RouteMessage(text: "No goods yet: the ship would sail empty.", isWarning: true)
        let host = NSHostingView(rootView: message.frame(width: 360, height: 40, alignment: .leading))
        host.frame = CGRect(x: 0, y: 0, width: 360, height: 40)
        host.appearance = NSAppearance(named: .aqua)
        host.layoutSubtreeIfNeeded()
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        var red = (sign: 0, words: 0)
        for y in 0 ..< bitmap.pixelsHigh {
            for x in 0 ..< bitmap.pixelsWide {
                guard let colour = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                      colour.alphaComponent > 0.5, colour.redComponent > 0.6, colour.greenComponent < 0.45
                else { continue }
                // The sign takes the first tenth of the line.
                if x < bitmap.pixelsWide / 10 { red.sign += 1 } else { red.words += 1 }
            }
        }
        #expect(red.sign > 10, "the sign is not red")
        #expect(red.words == 0, "\(red.words) red pixels in the words")
    }

    @Test("The rows stop growing and leave the map free")
    func rowsAreCapped() throws {
        let size = CGSize(width: 359, height: 647)
        let message = try #require(try frames(size: size)[.message])
        #expect(message.minY > 250, "the panel starts at \(message.minY)")
    }
}
#endif
