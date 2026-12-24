import CityCore
import Foundation
import SpriteKit

/// One finger from touch-down: a tap until it leaves the slop, then a drag.
struct TouchStroke {
    let touch: ObjectIdentifier
    let sceneStart: CGPoint
    let viewStart: CGPoint
    var isDrag = false
}

/// Turning pointer locations into tile intents: taps, long presses,
/// drags and hover. Kept out of `IsoWorldScene.swift` so that file stays
/// under SwiftLint's length limit.
extension IsoWorldScene {
    /// Screen points a finger may move and still tap. CityUI starts its pan at the same distance.
    static let touchSlop: CGFloat = 10

    /// A finger landed. A second one voids the first: two fingers never tap or paint.
    func touchBegan(_ touch: ObjectIdentifier, at sceneLocation: CGPoint, inView viewLocation: CGPoint, isOnlyTouch: Bool) {
        endStroke(completed: false)
        intentSink?(.touchDown)
        touchStroke = isOnlyTouch ? TouchStroke(touch: touch, sceneStart: sceneLocation, viewStart: viewLocation) : nil
    }

    /// Past the slop the stroke drags, starting with the tile the finger landed on. The slop is
    /// measured in the view, so it is the same distance at every zoom.
    func touchMoved(_ touch: ObjectIdentifier, at sceneLocation: CGPoint, inView viewLocation: CGPoint) {
        guard var stroke = touchStroke, stroke.touch == touch else { return }
        if !stroke.isDrag {
            let dx = viewLocation.x - stroke.viewStart.x
            let dy = viewLocation.y - stroke.viewStart.y
            guard hypot(dx, dy) >= Self.touchSlop else { return }
            stroke.isDrag = true
            touchStroke = stroke
            handlePointerMoved(to: stroke.sceneStart)
        }
        handlePointerMoved(to: sceneLocation)
    }

    /// A stroke that never dragged taps where it landed, not where it lifted.
    func touchEnded(_ touch: ObjectIdentifier, at sceneLocation: CGPoint, inView viewLocation: CGPoint) {
        touchMoved(touch, at: sceneLocation, inView: viewLocation)
        guard let stroke = touchStroke, stroke.touch == touch else { return }
        if !stroke.isDrag {
            handlePointerReleased(at: stroke.sceneStart)
        }
        endStroke(completed: true)
    }

    /// Ends the stroke without a tap.
    func touchCancelled(_ touch: ObjectIdentifier) {
        guard touchStroke?.touch == touch else { return }
        endStroke(completed: false)
    }

    private func endStroke(completed: Bool) {
        let wasDrag = touchStroke?.isDrag == true
        touchStroke = nil
        lastDragPoint = nil
        if wasDrag { intentSink?(.dragEnded(completed: completed)) }
    }

    /// Finger / mouse moved while down: paint the tile under it.
    func handlePointerMoved(to sceneLocation: CGPoint) {
        dispatchDrag(at: sceneLocation)
    }

    /// Finger / mouse released. A release that ends a mouse drag reports
    /// the end and sends no tap: the drag already painted the last tile,
    /// and a tap there would be rejected as occupied. A finger's drag
    /// ends in `endStroke`.
    func handlePointerReleased(at sceneLocation: CGPoint) {
        guard lastDragPoint != nil else { return dispatchTap(at: sceneLocation) }
        lastDragPoint = nil
        intentSink?(.dragEnded(completed: true))
    }

    private func tile(forScene location: CGPoint, mapWidth: Int, mapHeight: Int) -> TileCoordinate? {
        InputTranslator.tile(atScreenPoint: location, mapWidth: mapWidth, mapHeight: mapHeight)
    }

    private func dispatchTap(at sceneLocation: CGPoint) {
        // With the Inspect tool a tap on a status icon or a building's sprite selects the building.
        if inspectingProvider?() == true, let anchor = statusIconTile(at: sceneLocation) ?? buildingTile(at: sceneLocation) {
            intentSink?(.tapTile(anchor))
            return
        }
        guard let snapshot = dataSource?.currentSnapshot() else { return }
        var target = tile(forScene: sceneLocation, mapWidth: snapshot.mapWidth, mapHeight: snapshot.mapHeight)
        // With Demolish armed, a roof over empty ground stands for its building. A road or building
        // under the finger keeps the tap, so roads behind houses stay reachable.
        if demolishingProvider?() == true, target.flatMap({ snapshot.occupiedTiles[$0] }) == nil {
            target = buildingTile(at: sceneLocation) ?? target
        }
        if let target {
            intentSink?(.tapTile(target))
        }
    }

    /// The anchor of the frontmost standing building whose sprite covers `sceneLocation`, so a tap on a
    /// roof can reach the building rather than the tile behind it.
    func buildingTile(at sceneLocation: CGPoint) -> TileCoordinate? {
        guard let snapshot = dataSource?.currentSnapshot() else { return nil }
        let point = convert(sceneLocation, to: buildingLayer)
        return buildingNodes.lazy.filter { anchor, sprite in
            let frame = sprite.frame
            guard frame.contains(point),
                  let building = snapshot.occupiedTiles[anchor].flatMap({ snapshot.buildings[$0] }),
                  !Self.liesFlat(building.kind)
            else { return false }
            return IsoMath.isWithinBuilding(point, anchor: anchor, footprint: building.footprint, top: frame.maxY)
        }
        .max { ($0.value.zPosition, $0.value.position.x) < ($1.value.zPosition, $1.value.position.x) }?.key
    }

    /// Long-press recognizer callback (`.began`): open the tile menu for
    /// the tile under the finger.
    func dispatchLongPress(at sceneLocation: CGPoint) {
        guard let snapshot = dataSource?.currentSnapshot(),
              let coord = tile(forScene: sceneLocation, mapWidth: snapshot.mapWidth, mapHeight: snapshot.mapHeight)
        else { return }
        intentSink?(.longPressTile(coord))
    }

    /// A pointer reports only now and then, so a drag paints every tile
    /// between this report and the last one.
    private func dispatchDrag(at sceneLocation: CGPoint) {
        guard let snapshot = dataSource?.currentSnapshot() else { return }
        let tiles = lastDragPoint.map { Self.tilesCrossed(from: $0, to: sceneLocation) }
            ?? [IsoMath.nearestTile(toScreenPoint: sceneLocation)]
        lastDragPoint = sceneLocation
        for tile in tiles where (0 ..< snapshot.mapWidth).contains(tile.x) && (0 ..< snapshot.mapHeight).contains(tile.y) {
            intentSink?(.dragTile(tile))
        }
    }

    /// The tiles a straight line between two scene points enters, in order,
    /// without the one it starts on. Each shares an edge with the one before,
    /// so a road never joins only at a corner. Through a corner the step
    /// along x comes first.
    static func tilesCrossed(from start: CGPoint, to end: CGPoint) -> [TileCoordinate] {
        let from = IsoMath.tileCoordinate(forScreenPoint: start)
        let to = IsoMath.tileCoordinate(forScreenPoint: end)
        var tile = IsoMath.nearestTile(toScreenPoint: start)
        let last = IsoMath.nearestTile(toScreenPoint: end)
        let stepX = (last.x - tile.x).signum()
        let stepY = (last.y - tile.y).signum()
        var tiles: [TileCoordinate] = []
        while tile != last {
            // How far along the line, from 0 to 1, it leaves this tile on each axis.
            let exitX = tile.x == last.x ? .infinity : (Double(tile.x) + Double(stepX) / 2 - from.col) / (to.col - from.col)
            let exitY = tile.y == last.y ? .infinity : (Double(tile.y) + Double(stepY) / 2 - from.row) / (to.row - from.row)
            tile = exitX <= exitY + 1e-9
                ? TileCoordinate(x: tile.x + stepX, y: tile.y)
                : TileCoordinate(x: tile.x, y: tile.y + stepY)
            tiles.append(tile)
        }
        return tiles
    }

    func dispatchHover(at sceneLocation: CGPoint) {
        guard let snapshot = dataSource?.currentSnapshot() else { return }
        let coord = tile(forScene: sceneLocation, mapWidth: snapshot.mapWidth, mapHeight: snapshot.mapHeight)
        intentSink?(.hoverTile(coord))
    }
}
