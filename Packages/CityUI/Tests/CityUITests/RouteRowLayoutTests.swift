#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells` / Routes button and route list: a route's buttons keep their words whole.

private final class Recorder {
    var frames: [RouteRowPart: CGRect] = [:]
}

/// macOS does not grow fonts with Dynamic Type, so a narrow row stands in for the largest text size.
@MainActor
private func parts(width: CGFloat) -> [RouteRowPart: CGRect] {
    var world = World.fixtureWithTerrain(width: 4, height: 4, fill: .water, seed: 1)
    let id = EntityID(raw: 9)
    world.routes[id] = Route(id: id, waypoints: [], manifest: [:], speed: .one, state: .active)
    let list = RouteListViewModel()
    list.snapshot = world.snapshot()
    let record = Recorder()
    let view = RouteRowView(row: list.rows[0], list: list, isSelected: false, canAssignShip: true)
        .overlayPreferenceValue(RouteRowParts.self) { anchors in
            GeometryReader { proxy in
                let frames = anchors.mapValues { proxy[$0] }
                Color.clear.onChange(of: frames, initial: true) { record.frames = frames }
            }
        }
    let host = NSHostingView(rootView: view.frame(width: width, height: 400))
    host.frame = CGRect(x: 0, y: 0, width: width, height: 400)
    host.layoutSubtreeIfNeeded()
    return record.frames
}

@MainActor
@Suite("A route's buttons")
struct RouteRowLayoutTests {
    @Test("they share a line while the words fit", arguments: Language.shipped)
    func oneLine(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let frames = parts(width: 420)
            let pause = try #require(frames[.pause])
            let assign = try #require(frames[.assign])
            let delete = try #require(frames[.delete])
            #expect(abs(pause.midY - assign.midY) < 2)
            #expect(abs(pause.midY - delete.midY) < 2)
            #expect(delete.maxX > 400, "delete stands at the trailing edge")
        }
    }

    @Test("they stand under one another when the words do not fit", arguments: Language.shipped)
    func stacked(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let wide = parts(width: 420)
            let frames = parts(width: 150)
            let pause = try #require(frames[.pause])
            let assign = try #require(frames[.assign])
            let delete = try #require(frames[.delete])
            #expect(assign.minY >= pause.maxY)
            #expect(delete.minY >= assign.maxY)
            // Each keeps the one line it had in the wide row.
            #expect(pause.height == wide[.pause]?.height)
        }
    }
}
#endif
