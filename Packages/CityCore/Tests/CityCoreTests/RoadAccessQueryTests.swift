import Testing
@testable import CityCore

// Spec: `platform-shells` / The placement bar names a missing road. The
// query and the built building's issue must agree.

/// A town center and its road on row 5, a dead road on row 10, and a port
/// with a road of its own on row 18.
private func island() -> World {
    var world = joinedWorld(width: 30, height: 24)
    put(.townCenter, 2, 2, in: &world)
    put(.port, 20, 19, in: &world)
    layRoads(row(5, 2 ... 12) + row(10, 2 ... 25) + row(18, 14 ... 22), in: &world)
    return world
}

/// What the world reports for a `kind` once it stands at `anchor`.
private func reported(_ kind: BuildingKind, at anchor: TileCoordinate, in world: World) -> RoadAccess? {
    var built = world
    // A lumberjack without trees reports that before anything about roads.
    built.terrainGrid[anchor.y * built.mapWidth + anchor.x - 1] = .forest
    let id = SignatureFixture.inject(kind, at: anchor, in: &built)
    switch built.buildingIssues()[id] {
    case .noRoad: return RoadAccess.none
    case .noRouteToStorage, .noRoadToMarket: return .cutOff
    default:
        let footprint = BuildingCatalog.spec(for: kind).footprint
        return built.roadGraph.isAnchorRoadConnected(anchor, footprint: footprint) ? .joined : RoadAccess.none
    }
}

/// An anchor beside the road on `row`, from below.
private func below(_ row: Int, x: Int = 8) -> TileCoordinate {
    at(x, row + 1)
}

@Test("no road, a dead road and a joined road agree with the built building", arguments: BuildingKind.allCases)
func theQueryAgreesWithTheBuiltBuilding(kind: BuildingKind) {
    let world = island()
    for anchor in [at(8, 14), below(10), below(5), below(18, x: 16)] {
        let access = world.roadAccess(for: kind, at: anchor)
        if World.needsRoad(kind) {
            #expect(access == reported(kind, at: anchor, in: world), "\(kind) at \(anchor)")
        } else {
            #expect(access == nil)
        }
    }
}

@Test("scenario: a farm away from the road")
func aFarmAwayFromTheRoad() {
    #expect(island().roadAccess(for: .farm, at: at(8, 14)) == RoadAccess.none)
}

@Test("scenario: the line goes beside a joined road")
func theLineGoesBesideAJoinedRoad() {
    #expect(island().roadAccess(for: .farm, at: below(5)) == .joined)
}

@Test("scenario: a road that leads nowhere")
func aRoadThatLeadsNowhere() {
    #expect(island().roadAccess(for: .sawmill, at: below(10)) == .cutOff)
}

@Test("scenario: a road to the port is enough for a garden")
func aRoadToThePortIsEnoughForAGarden() {
    let world = island()

    #expect(world.roadAccess(for: .hopGarden, at: below(18, x: 16)) == .joined)
    // The port is no market hub.
    #expect(world.roadAccess(for: .house, at: below(18, x: 16)) == .cutOff)
}

@Test("scenario: a forester needs no road")
func aForesterNeedsNoRoad() {
    #expect(island().roadAccess(for: .forester, at: at(8, 14)) == nil)
}

@Test(arguments: [BuildingKind.fireWatch, .warehouse, .granary, .marketplace, .townCenter, .library])
func aKindThatReportsNoRouteIsJoinedByAnyRoad(kind: BuildingKind) {
    #expect(island().roadAccess(for: kind, at: below(10)) == .joined)
}

@Test func aPortReportsOnlyWhatItCanBeCutOffFrom() {
    let world = island()
    #expect(world.roadAccess(for: .port, at: below(10)) == .cutOff)
    #expect(world.roadAccess(for: .port, at: below(5)) == .joined)

    var colony = joinedWorld()
    layRoads(row(10, 2 ... 8), in: &colony)
    #expect(colony.roadAccess(for: .port, at: below(10, x: 3)) == .joined)
    #expect(colony.roadAccess(for: .farm, at: below(10, x: 3)) == .cutOff)
}

@Test func aPendingBuildingAtTheEdgeOfTheMapAnswers() {
    #expect(island().roadAccess(for: .farm, at: at(-1, 23)) == RoadAccess.none)
}

@Test func askingAtAHundredPlacesKeepsNoneOfThem() {
    let world = island()
    // The stores' own roads are kept from the first answer on.
    _ = world.roadAccess(for: .farm, at: below(10))
    let kept = world.roadGraph.searches.keptFootprints

    for index in 0 ..< 100 {
        _ = world.roadAccess(for: .farm, at: at(index % 25, 6 + index / 25 * 2))
    }

    #expect(world.roadGraph.searches.keptFootprints == kept)
}
