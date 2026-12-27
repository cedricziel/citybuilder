import CityCore
import Testing
@testable import CityRender2D

@MainActor
private final class Source: IsoWorldDataSource {
    var snapshot: WorldSnapshot?

    func currentSnapshot() -> WorldSnapshot? {
        snapshot
    }
}

@MainActor
@Test("scenario: the scene reports its first drawn frame once, not its first update")
func firstDrawnFrameIsReportedOnce() {
    let source = Source()
    let scene = IsoWorldScene()
    scene.dataSource = source
    var reports = 0
    scene.onFirstFrameDrawn = { reports += 1 }

    scene.update(1)
    scene.update(2)
    #expect(reports == 0, "nothing to draw yet")

    source.snapshot = World.newGame(layout: .singleIsland, seed: 0).snapshot()
    scene.update(3)
    #expect(reports == 0, "built, not yet drawn")
    scene.update(4)
    scene.update(5)
    #expect(reports == 1)
}
