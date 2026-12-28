#if canImport(AppKit)
import CityCore
import SwiftUI
import Testing
@testable import CityUI

private func buttonSquare(at center: CGPoint) -> CGRect {
    let side = PlacementHUDLayout.buttonSize
    return CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
}

/// The count capsule with its building at an edge of an iPhone SE. Spec:
/// `platform-shells` / Count capsule over the ghost.
@MainActor
struct AreaCountCapsuleFitTests {
    private nonisolated static let screen = CGSize(width: 375, height: 667)

    enum Edge: CaseIterable {
        case left, right, top, bottom

        /// Where the building's tile stands, a few points inside the edge.
        func tile(on screen: CGSize) -> CGPoint {
            switch self {
            case .left: CGPoint(x: 6, y: screen.height / 2)
            case .right: CGPoint(x: screen.width - 6, y: screen.height / 2)
            case .top: CGPoint(x: screen.width / 2, y: 40)
            case .bottom: CGPoint(x: screen.width / 2, y: screen.height - 6)
            }
        }
    }

    /// A forester's ghost, the camera set so that its tile shows at `point`.
    private func session(ghostAt point: CGPoint, on screen: CGSize) throws -> GameSession {
        let session = GameSession()
        let world = session.world
        let tiles = (0 ..< world.mapHeight).lazy.flatMap { y in (0 ..< world.mapWidth).lazy.map { TileCoordinate(x: $0, y: y) } }
        let site = try #require(tiles.first { if case .allowed = world.canPlace(.forester, at: $0) { true } else { false } })
        session.selectTool(.place(.forester))
        session.handleHover(at: site)
        let delta = CGSize(width: point.x - screen.width / 2, height: point.y - screen.height / 2)
        let move = GameSession.cameraDelta(forScreenDelta: delta, zoom: 1)
        session.updateCamera { camera in
            camera.zoom = 1
            (camera.centerX, camera.centerY) = (Double(site.x) + move.x, Double(site.y) + move.y)
        }
        return session
    }

    /// The box around everything the capsule's layer paints, in points.
    private func painted(_ view: some View, size: CGSize) throws -> CGRect {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        let image = try #require(renderer.cgImage)
        let (width, height) = (image.width, image.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var (minX, minY, maxX, maxY) = (width, height, -1, -1)
        for y in 0 ..< height {
            // The shadow is faint; the capsule and its text are not.
            for x in 0 ..< width where pixels[(y * width + x) * 4 + 3] > 80 {
                (minX, minY, maxX, maxY) = (min(minX, x), min(minY, y), max(maxX, x), max(maxY, y))
            }
        }
        try #require(maxX >= 0, "nothing was painted")
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    @Test(
        "scenario: the capsule stays on screen with its building at an edge",
        arguments: Edge.allCases, [Language.en, .de]
    )
    func staysOnScreen(edge: Edge, language: Language) throws {
        try Language.$scoped.withValue(language) {
            let game = try session(ghostAt: edge.tile(on: Self.screen), on: Self.screen)
            for size in [DynamicTypeSize.large, .accessibility5] {
                let box = try painted(AreaCountCapsule(session: game, idiom: .phone).dynamicTypeSize(size), size: Self.screen)
                let layout = HUDLayout.make(size: Self.screen, idiom: .phone)
                let topBar = InspectorCalloutLayout.topBarBottom(topInset: 0, layout: layout)
                #expect(box.minX >= PlacementHUDLayout.edgeMargin - 1, "\(size): \(box)")
                #expect(box.maxX <= Self.screen.width - PlacementHUDLayout.edgeMargin + 1, "\(size): \(box)")
                #expect(box.minY >= topBar - 1, "\(size): \(box) is under the top bar")
                #expect(box.maxY <= Self.screen.height - PlacementHUDLayout.edgeMargin + 1, "\(size): \(box)")
                // A capsule cut at an edge would be narrower than its words.
                #expect(box.width > 100, "\(size): \(box)")
            }
        }
    }

    @Test(
        "scenario: the capsule keeps off the HUD wherever the building stands",
        arguments: [
            (CGSize(width: 375, height: 667), HUDIdiom.phone),
            (CGSize(width: 667, height: 375), .phone),
            (CGSize(width: 834, height: 1210), .pad)
        ]
    )
    func keepsOffTheHUD(size: CGSize, idiom: HUDIdiom) {
        let layout = HUDLayout.make(size: size, idiom: idiom)
        let screen = HUDScreen(size: size, insets: EdgeInsets(), layout: layout)
        let chrome = PlacementChrome(
            showsArrows: true, showsMinimap: true, barHeight: idiom == .phone ? PlacementBarLayout.rowHeight : 0
        )
        let capsule = CGSize(width: 230, height: 24)
        let camera = Camera(centerX: 30, centerY: 30, zoom: 1)
        let topBar = InspectorCalloutLayout.topBarBottom(topInset: 0, layout: layout)
        let minimap = MinimapLayout.frame(in: size, insets: EdgeInsets(), layout: layout)
        let showsMinimap = idiom != .phone || MinimapLayout.corner(for: layout) == .topTrailing
        // Every tile whose middle is on the screen, and a ring of tiles just past its edges.
        for x in 0 ..< 60 {
            for y in 0 ..< 60 {
                let anchor = TileCoordinate(x: x, y: y)
                let ghost = PlacementHUDLayout.viewPoint(forTile: anchor, camera: camera, viewSize: size)
                guard CGRect(origin: .zero, size: size).insetBy(dx: -32, dy: -16).contains(ghost) else { continue }
                // On the ghost, or held a few nudges back from it.
                for (dx, dy) in [(0, 0), (4, 0), (-4, 0), (0, 4), (0, -4)] {
                    let from = TileCoordinate(x: x + dx, y: y + dy)
                    let held = PlacementHUDLayout.viewPoint(forTile: from, camera: camera, viewSize: size)
                    let frame = AreaCountCapsuleLayout
                        .spot(for: .forester, at: anchor, camera: camera, on: screen, chrome: chrome, arrowsAt: held)
                        .frame(of: capsule)
                    #expect(
                        frame.minX >= PlacementHUDLayout.edgeMargin && frame.maxX <= size.width - PlacementHUDLayout.edgeMargin,
                        "ghost \(ghost): \(frame)"
                    )
                    #expect(frame.minY >= topBar, "ghost \(ghost): \(frame) is under the top bar")
                    #expect(frame.maxY <= size.height - PlacementHUDLayout.edgeMargin, "ghost \(ghost): \(frame)")
                    #expect(!showsMinimap || !frame.intersects(minimap), "ghost \(ghost): \(frame) is on the minimap")
                    if chrome.barHeight > 0 {
                        let bar = PlacementBarLayout.frame(on: screen, height: chrome.barHeight)
                        #expect(!frame.intersects(bar), "ghost \(ghost): \(frame) is on the placement bar")
                    }
                    let arrows = PlacementHUDLayout.controls(center: held, on: screen, chrome: chrome).arrows
                    for arrow in arrows.values {
                        let button = buttonSquare(at: arrow)
                        #expect(!frame.intersects(button), "ghost \(ghost): \(frame) is on an arrow at \(arrow)")
                    }
                }
            }
        }
    }

    @Test(
        "scenario: the capsule keeps off arrows held away from its building",
        arguments: NudgeDirection.allCases, [
            (CGSize(width: 375, height: 667), HUDIdiom.phone),
            (CGSize(width: 667, height: 375), .phone),
            (CGSize(width: 834, height: 1210), .pad)
        ]
    )
    func keepsOffHeldArrows(direction: NudgeDirection, screen: (CGSize, HUDIdiom)) throws {
        let (size, idiom) = screen
        let layout = HUDLayout.make(size: size, idiom: idiom)
        let shown = HUDScreen(size: size, insets: EdgeInsets(), layout: layout)
        let session = GameSession(world: World.fixtureWithTerrain(width: 60, height: 60, fill: .grass, seed: 1))
        session.world.camera = Camera(centerX: 30, centerY: 30, zoom: 1)
        session.beginPendingPlacement(kind: .forester, at: TileCoordinate(x: 30, y: 30))
        let view = AreaCountCapsule(session: session, idiom: idiom, hasNudgeArrows: true)
        let capsule = CGSize(width: 230, height: 24)
        let held = PlacementHUDLayout.viewPoint(forTile: TileCoordinate(x: 30, y: 30), camera: session.camera, viewSize: size)
        func frame() throws -> CGRect {
            let anchor = try #require(session.pendingPlacement?.anchor)
            let model = AreaCountCapsuleModel(text: "", tone: .neutral, kind: .forester, anchor: anchor)
            return view.spot(for: model, on: shown).frame(of: capsule)
        }

        var tops = try [frame().minY]
        for tap in 1 ... 4 {
            try session.hud.arrowHold.nudge(
                direction, on: #require(session.placementHUD), at: held, camera: session.settledCamera, viewSize: size
            )
            let placed = try frame()
            tops.append(placed.minY)
            let chrome = PlacementChrome(barHeight: session.hud.placementBarHeight, controlsHeight: session.hud.placementControlsHeight)
            for arrow in PlacementHUDLayout.controls(center: held, on: shown, chrome: chrome).arrows.values {
                let button = buttonSquare(at: arrow)
                #expect(!placed.intersects(button), "tap \(tap): \(placed) is on the arrow held at \(arrow)")
            }
        }
        session.hud.arrowHold.lapse(fingerDown: false)
        try tops.append(frame().minY)
        // While the arrows hold it goes one way only: it never dodges and comes back. Settling is one move.
        let nudging = Array(tops.dropLast())
        #expect(nudging == nudging.sorted() || nudging == nudging.sorted(by: >), "\(tops)")
    }
}
#endif
