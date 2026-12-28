import CityCore
import SwiftUI

/// Draws the minimap in four layers: the cached terrain image, the building
/// footprints, the ship dots and the camera's visible area. Each layer reads
/// only its own part of `MinimapModel` in its body, so a change to one draws
/// no other. The two that move, ships and camera, are plain views rather
/// than a `Canvas`: drawing a canvas in a large town stalls the frame
/// (#542). Spec: `platform-shells` / Minimap redraws by layer. Design D3.
struct MinimapCanvas: View {
    let session: GameSession
    /// The world view's size, for the camera rectangle.
    let worldViewSize: CGSize

    var body: some View {
        let model = session.minimap
        ZStack {
            MinimapTerrainLayer(model: model)
            MinimapBuildingsLayer(model: model)
            MinimapShipsLayer(model: model)
            MinimapCameraLayer(model: model, worldViewSize: worldViewSize)
        }
    }
}

/// An image view, because foresters change the terrain every few ticks.
struct MinimapTerrainLayer: View {
    let model: MinimapModel

    var body: some View {
        if let image = model.terrainImage {
            Image(decorative: image, scale: 1).resizable().interpolation(.medium)
        }
    }
}

struct MinimapBuildingsLayer: View {
    let model: MinimapModel

    var body: some View {
        let buildings = model.buildings
        let mapWidth = model.mapWidth
        let mapHeight = model.mapHeight
        Canvas { context, size in
            let projection = MinimapProjection(mapWidth: mapWidth, mapHeight: mapHeight, size: size)
            for marker in buildings {
                // The outline keeps azure and emerald markers apart from
                // water and forest.
                let footprint = Self.footprint(marker, projection: projection)
                context.fill(footprint, with: .color(Color(marker.colour)))
                context.stroke(footprint, with: .color(.white.opacity(0.85)), lineWidth: 0.75)
            }
        }
    }

    /// A footprint's diamond, from the outer corners of its tiles, at
    /// least `minimumHalfWidth` points wide each way so a house stays
    /// visible on a large map.
    private static func footprint(_ marker: MinimapBuildingMarker, projection: MinimapProjection) -> Path {
        let minX = Double(marker.anchor.x) - 0.5
        let minY = Double(marker.anchor.y) - 0.5
        let maxX = minX + Double(marker.width)
        let maxY = minY + Double(marker.height)
        let top = projection.point(tileX: minX, tileY: minY)
        let right = projection.point(tileX: maxX, tileY: minY)
        let bottom = projection.point(tileX: maxX, tileY: maxY)
        let left = projection.point(tileX: minX, tileY: maxY)
        let center = CGPoint(x: (left.x + right.x) / 2, y: (top.y + bottom.y) / 2)
        let grow = max(1, minimumHalfWidth / max((right.x - left.x) / 2, 0.001))
        func scaled(_ point: CGPoint) -> CGPoint {
            CGPoint(x: center.x + (point.x - center.x) * grow, y: center.y + (point.y - center.y) * grow)
        }
        return Path { path in
            path.addLines([top, right, bottom, left].map(scaled))
            path.closeSubpath()
        }
    }

    private static let minimumHalfWidth: CGFloat = 2
}

struct MinimapShipsLayer: View {
    let model: MinimapModel

    var body: some View {
        let ships = model.ships
        let mapWidth = model.mapWidth
        let mapHeight = model.mapHeight
        GeometryReader { proxy in
            let projection = MinimapProjection(mapWidth: mapWidth, mapHeight: mapHeight, size: proxy.size)
            ForEach(ships.indices, id: \.self) { index in
                let dot = Self.dot(ships[index], projection: projection)
                // Two discs look like a dot with a white outline.
                ZStack {
                    Self.disc(.white, diameter: dot.radius * 2 + Self.outline)
                    Self.disc(Color(ships[index].colour), diameter: dot.radius * 2 - Self.outline)
                }
                .position(dot.center)
            }
        }
        .clipped()
    }

    static func dot(_ ship: MinimapShipDot, projection: MinimapProjection) -> (center: CGPoint, radius: Double) {
        (projection.point(tileX: ship.x, tileY: ship.y), max(Double(projection.size.width) / 120, 1.5))
    }

    private static func disc(_ colour: Color, diameter: Double) -> some View {
        Circle().fill(colour).frame(width: diameter, height: diameter)
    }

    private static let outline = 0.75
}

struct MinimapCameraLayer: View {
    let model: MinimapModel
    let worldViewSize: CGSize

    var body: some View {
        let camera = model.camera
        let mapWidth = model.mapWidth
        let mapHeight = model.mapHeight
        GeometryReader { proxy in
            let projection = MinimapProjection(mapWidth: mapWidth, mapHeight: mapHeight, size: proxy.size)
            let edges = Self.edges(camera: camera, viewSize: worldViewSize, projection: projection)
            // All the dark bars first, so none cuts across a white one at a corner.
            ForEach(edges.indices, id: \.self) { index in
                Self.bar(Color(MinimapPalette.frameOutline), edges[index].insetBy(dx: -Self.outline, dy: -Self.outline))
            }
            ForEach(edges.indices, id: \.self) { index in
                Self.bar(.white, edges[index])
            }
        }
    }

    private static func bar(_ colour: Color, _ rect: CGRect) -> some View {
        colour.frame(width: rect.width, height: rect.height).position(x: rect.midX, y: rect.midY)
    }

    private static let outline: CGFloat = 1

    /// The camera rectangle's outline as four bars: top, bottom, left and
    /// right. Empty when the camera is off the map.
    static func edges(camera: Camera, viewSize: CGSize, projection: MinimapProjection) -> [CGRect] {
        let line = 1.5
        let frame = projection.cameraRect(camera: camera, viewSize: viewSize)
            .intersection(CGRect(origin: .zero, size: projection.size).insetBy(dx: line / 2, dy: line / 2))
        guard !frame.isNull else { return [] }
        let outer = frame.insetBy(dx: -line / 2, dy: -line / 2)
        let side = max(outer.height - line * 2, 0)
        return [
            CGRect(x: outer.minX, y: outer.minY, width: outer.width, height: line),
            CGRect(x: outer.minX, y: outer.maxY - line, width: outer.width, height: line),
            CGRect(x: outer.minX, y: outer.minY + line, width: line, height: side),
            CGRect(x: outer.maxX - line, y: outer.minY + line, width: line, height: side)
        ]
    }
}

extension Color {
    init(_ rgba: MinimapRGBA) {
        self.init(red: Double(rgba.red) / 255, green: Double(rgba.green) / 255, blue: Double(rgba.blue) / 255)
    }
}

#if !os(tvOS)
/// The corner minimap: the canvas in a card. A tap or click glides the
/// camera there, or jumps it under Reduce Motion; a drag moves it at once.
/// The card takes the touches, so the map's own gestures never see them.
/// Spec: `platform-shells` / Minimap moves the camera.
struct MinimapCard: View {
    let session: GameSession
    let layout: HUDLayout
    let worldViewSize: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDragging = false

    var body: some View {
        let size = MinimapLayout.mapSize(for: layout)
        MinimapCanvas(session: session, worldViewSize: worldViewSize)
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .gesture(drag(size: size))
            .padding(MinimapLayout.padding)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: HUDMetrics.cornerRadius, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(GameText.string("minimap.title"))
            .accessibilityIdentifier("hud.minimap")
    }

    private func drag(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let travel = hypot(value.translation.width, value.translation.height)
                if isDragging || travel > 3 {
                    isDragging = true
                    move(to: value.location, size: size, animated: false)
                }
            }
            .onEnded { value in
                if !isDragging {
                    move(to: value.location, size: size, animated: !reduceMotion)
                }
                isDragging = false
            }
    }

    private func move(to point: CGPoint, size: CGSize, animated: Bool) {
        session.centerCamera(onMinimapPoint: point, projection: session.minimap.projection(size: size), animated: animated)
    }
}
#endif
