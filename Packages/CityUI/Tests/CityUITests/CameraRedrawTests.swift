import Observation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI
#if os(macOS)
import AppKit
#endif

// What a drag over the map redraws of the HUD (#883).

private final class Heard: @unchecked Sendable {
    var isSet = false
}

/// Whether a view that read `read` would be redrawn after `change`.
@MainActor
private func redraws(_ session: GameSession, _ read: (GameSession) -> some Any, after change: (GameSession) -> Void) -> Bool {
    let heard = Heard()
    withObservationTracking {
        _ = read(session)
    } onChange: {
        heard.isSet = true
    }
    change(session)
    return heard.isSet
}

@MainActor
private func newGame() -> GameSession {
    GameSession(world: World.newGame(layout: .singleIsland, seed: 0))
}

@MainActor
@Test("A pan tells what follows the camera, not what reads the world")
func panTellsTheCameraOnly() {
    let pan: (GameSession) -> Void = { $0.handlePanDelta(deltaX: -40, deltaY: 20) }
    #expect(!redraws(newGame(), \.world, after: pan))
    #expect(redraws(newGame(), \.camera, after: pan))
    // The iPhone's arrows stand by where the camera will rest.
    #expect(redraws(newGame(), \.settledCamera, after: pan))
}

@MainActor
@Test("What reads the tile in the middle of the view hears of the next tile, not of each move")
func viewedTileTellsPerTile() {
    let session = newGame()
    session.world.camera = Camera(centerX: 20.25, centerY: 20.25, zoom: 1)
    let tile = session.viewedTile
    #expect(!redraws(session, \.viewedTile) { $0.handlePanDelta(deltaX: -0.5, deltaY: 0) })
    #expect(redraws(session, \.viewedTile) { $0.handlePanDelta(deltaX: -128, deltaY: 0) })
    #expect(session.viewedTile != tile)
}

@MainActor
@Test("A camera written with the world tells what follows the camera")
func worldWritesTellTheCamera() {
    #expect(redraws(newGame(), \.camera) { $0.world.camera.multiplyZoom(by: 1.5) })
    #expect(redraws(newGame(), \.viewedTile) { $0.world.camera = Camera(centerX: 1, centerY: 1, zoom: 1) })
    // A tick leaves the camera where it is.
    let session = newGame()
    session.world.camera.multiplyZoom(by: 1.5)
    #expect(!redraws(session, \.camera) { $0.step() })
}

#if os(macOS)

/// SwiftUI updates a hosted view as the run loop turns.
@MainActor
private func turnRunLoop() {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
}

/// The root view in a window nobody sees, counting its bodies' evaluations.
@MainActor
private final class HostedHUD {
    private(set) var counts: [HUDBody: Int] = [:]
    /// Where the callout's card is drawn.
    private(set) var card: CGRect?
    let session: GameSession
    private var window: NSWindow?

    init(_ session: GameSession) async throws {
        self.session = session
        // Ticks change the world and would redraw on their own.
        session.tickTimer?.invalidate()
        session.bodyProbe = { [weak self] body in self?.counts[body, default: 0] += 1 }
        let view = CityRootView(session: session, pauseMenu: nil) { EmptyView() }
            .frame(width: 900, height: 700)
            .overlayPreferenceValue(CalloutCardFrame.self) { [weak self] anchor in
                GeometryReader { proxy in
                    let frame = anchor.map { proxy[$0] }
                    Color.clear.onChange(of: frame, initial: true) { self?.card = frame }
                }
            }
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 900, height: 700)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        self.window = window
        try await settle()
    }

    func close() {
        window?.close()
        window = nil
    }

    /// Waits until the HUD has stopped redrawing.
    func settle() async throws {
        var quiet = 0
        var last = counts
        let deadline = ContinuousClock.now + .seconds(30)
        while quiet < 10, ContinuousClock.now < deadline {
            window?.contentView?.layoutSubtreeIfNeeded()
            turnRunLoop()
            try await Task.sleep(for: .milliseconds(10))
            quiet = counts == last ? quiet + 1 : 0
            last = counts
        }
    }

    /// The evaluations `action` causes.
    func evaluations(of action: (GameSession) -> Void) async throws -> [HUDBody: Int] {
        let before = counts
        action(session)
        try await settle()
        return counts.merging(before) { $0 - $1 }.filter { $0.value != 0 }
    }

    func drag() async throws -> [HUDBody: Int] {
        var total: [HUDBody: Int] = [:]
        for _ in 0 ..< 8 {
            let step = try await evaluations { $0.handlePanDelta(deltaX: -12, deltaY: 6) }
            total.merge(step, uniquingKeysWith: +)
        }
        return total
    }
}

private let stillBodies: [HUDBody] = [.root, .hud, .toolStrip]

@MainActor
@Suite("A drag over the map", .serialized)
struct CameraRedrawTests {
    @Test("redraws no part of a HUD with nothing on the map")
    func redrawsNothing() async throws {
        let hud = try await HostedHUD(newGame())
        defer { hud.close() }
        // The probe hears a change of the world, or the zeros below would say nothing.
        let change = try await hud.evaluations { $0.world.economy.balance += 1 }
        #expect(change[.hud, default: 0] > 0, "\(change)")

        let drag = try await hud.drag()
        #expect(drag.isEmpty, "\(drag)")
    }

    @Test("moves the inspector callout with its building and redraws nothing else")
    func calloutFollows() async throws {
        let session = newGame()
        let home = try #require(session.world.buildings.values.first { $0.owner == .player })
        session.selectedTile = home.anchor
        let hud = try await HostedHUD(session)
        defer { hud.close() }
        let before = try #require(hud.card)

        let drag = try await hud.drag()

        #expect(stillBodies.allSatisfy { drag[$0] == nil }, "\(drag)")
        #expect(drag[.callout, default: 0] >= 8, "\(drag)")
        let after = try #require(hud.card)
        #expect(after != before, "the card stayed at \(before)")
    }

    @Test("moves the count capsule with the ghost and redraws nothing else")
    func capsuleFollows() async throws {
        let session = newGame()
        session.selectTool(.place(.lumberjackHut))
        let world = session.world
        let tiles = (0 ..< world.mapHeight).lazy.flatMap { y in (0 ..< world.mapWidth).lazy.map { TileCoordinate(x: $0, y: y) } }
        session.handleHover(at: tiles.first { session.isValidPlacement(.lumberjackHut, at: $0) })
        #expect(session.areaCountCapsule != nil)
        let hud = try await HostedHUD(session)
        defer { hud.close() }

        let drag = try await hud.drag()

        #expect(stillBodies.allSatisfy { drag[$0] == nil }, "\(drag)")
        #expect(drag[.areaCapsule, default: 0] >= 8, "\(drag)")
    }
}
#endif
