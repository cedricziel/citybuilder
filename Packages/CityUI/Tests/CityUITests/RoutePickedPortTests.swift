#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The port picked in the route planner shows clear of the panel (#746). Spec: `platform-shells` / Route mode.

private struct Held: CustomTestStringConvertible, Sendable {
    let size: CGSize
    var idiom = HUDIdiom.pad

    var testDescription: String {
        "\(Int(size.width)) x \(Int(size.height))"
    }

    var screen: HUDScreen {
        HUDScreen(size: size, insets: EdgeInsets(), layout: HUDLayout.make(size: size, idiom: idiom))
    }
}

private let screens = [
    Held(size: CGSize(width: 834, height: 1210)), Held(size: CGSize(width: 1210, height: 834)),
    Held(size: CGSize(width: 507, height: 1210)), Held(size: CGSize(width: 320, height: 1210)),
    Held(size: CGSize(width: 375, height: 667), idiom: .phone), Held(size: CGSize(width: 667, height: 375), idiom: .phone)
]

@MainActor
@Test("scenario: a picked port shows in the part of the map the panel leaves free", .closesWindows, arguments: screens, Language.shipped)
private func aPickedPortShowsClearOfThePanel(held: Held, language: Language) throws {
    try Language.$scoped.withValue(language) {
        let town = PortTown()
        town.session.tickTimer?.invalidate()
        town.session.beginRouteAuthoring(from: town.colonyPort)
        let planner = try #require(town.session.routeAuthoring)
        let screen = held.screen
        let view = VStack {
            Spacer(minLength: 0)
            RouteAuthoringOverlay(
                session: town.session, authoring: planner, isCompactHeight: screen.layout.isCompactHeight, screen: screen
            )
        }
        .padding(screen.layout.margin)
        let host = TargetHost(view, size: held.size)
        defer { host.window.close() }
        _ = host.frames()

        town.session.addRouteStop(at: town.id(at: PortTown.homePortSpot), animated: false)
        _ = host.frames()
        _ = host.frames()

        let panel = try #require(host.record.route[.panel])
        // No renderer steps the glide here: where the camera comes to rest.
        let port = PlacementHUDLayout.viewPoint(
            forTile: PortTown.homePortSpot, camera: town.session.settledCamera, viewSize: held.size
        )
        let top = InspectorCalloutLayout.topBarBottom(topInset: 0, layout: screen.layout)
        let isBeside = panel.width < held.size.width / 2
        let free = CGRect(
            x: 0, y: top, width: isBeside ? panel.minX : held.size.width,
            height: (isBeside ? held.size.height : panel.minY) - top
        )
        #expect(free.contains(port), "port \(port), panel \(panel)")
        #expect(hypot(port.x - free.midX, port.y - free.midY) <= 40, "port \(port) in \(free)")
    }
}

@MainActor
@Test("a map moved by hand stays when the panel changes")
func aMapMovedByHandStays() {
    let town = PortTown()
    town.session.tickTimer?.invalidate()
    town.session.beginRouteAuthoring(from: town.colonyPort)
    town.session.addRouteStop(at: town.id(at: PortTown.homePortSpot), animated: false)
    town.session.handlePanDelta(deltaX: 80, deltaY: 40)
    let moved = town.session.camera
    town.session.showPickedPort(clearOf: CGRect(x: 0, y: 700, width: 834, height: 400), on: screens[0].screen, animated: false)
    #expect(town.session.camera == moved)
}
#endif
