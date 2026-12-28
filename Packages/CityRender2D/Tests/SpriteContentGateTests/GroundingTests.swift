#if canImport(ImageIO)
import Foundation
import Testing
@testable import SpriteContentGate

/// The grounding rule with soft plot edges, change `raise-building-detail` (design D5).
@Suite("Content gate: grounding")
struct GroundingTests {
    /// A 64×64 pt building: walls, then whatever `below` paints in the rows under them. `below` gets the
    /// row's height above the canvas bottom, in points.
    private func failures(scale: Int = 1, solidTo gap: Int, below: (Int) -> Pixel?) throws -> [SpriteContentGate.Failure] {
        let side = 64 * scale
        let sprite = image(width: side, height: side) { x, y in
            guard (20 * scale ..< 44 * scale).contains(x), y >= 4 * scale else { return nil }
            let above = (side - 1 - y) / scale
            return above >= gap ? wall : below(above)
        }
        let root = temporaryResources()
        let name = scale == 1 ? "building-house.png" : "building-house@2x.png"
        try writePNG(sprite, to: root.appendingPathComponent("Buildings.atlas/\(name)"))
        return try SpriteContentGate.inspect(resourcesRoot: root, coherenceMaxDistance: 0.3)
            .filter { $0.reason == .notGrounded }
    }

    @Test("scenario: A faded plot passes", arguments: [1, 2])
    func aFadedPlotPasses(scale: Int) throws {
        // Three points of soft edge under the last solid row, as the richer plots render.
        #expect(try failures(scale: scale, solidTo: 3) { wall.faded([12, 40, 90][$0]) }.isEmpty)
    }

    @Test("scenario: A floating building still fails", arguments: [1, 2])
    func aFloatingBuildingFails(scale: Int) throws {
        #expect(try failures(scale: scale, solidTo: 10) { _ in nil }.count == 1)
    }

    @Test("a shadow under a floating building does not ground it")
    func aShadowDoesNotGroundAFloatingBuilding() throws {
        #expect(try failures(solidTo: 10) { _ in outline.faded(90) }.count == 1)
    }

    @Test("a haze too faint to see does not ground a building")
    func aHazeDoesNotGroundABuilding() throws {
        #expect(try failures(solidTo: 3) { _ in wall.faded(4) }.count == 1)
    }

    @Test("a snow overlay lies where the snow is, on the ground or not")
    func aSnowOverlayNeedNotReachTheGround() {
        #expect(SpriteContentGate.isBuildingBase("building-house.png"))
        #expect(!SpriteContentGate.isBuildingBase("building-house-snow@2x.png"))
    }

    @Test("the visible pixels may stop one point short of the bottom, not two", arguments: [1, 2])
    func visiblePixelsReachTheBottom(scale: Int) throws {
        #expect(try failures(scale: scale, solidTo: 3) { $0 >= 1 ? wall.faded(40) : nil }.isEmpty)
        #expect(try failures(scale: scale, solidTo: 3) { $0 >= 2 ? wall.faded(40) : nil }.count == 1)
    }
}
#endif
