import CoreGraphics
import Testing
@testable import CityRender2D

// #865: the bake is arithmetic on shipped pixels, so these hold on every platform and scale. Scenarios from
// openspec/changes/clip-night-lights.

/// A light of one colour, `alpha` per pixel from the top row down.
private func light(_ width: Int, _ height: Int, alpha: (_ column: Int, _ row: Int) -> UInt8 = { _, _ in 200 }) -> LightBitmap {
    var pixels: [UInt8] = []
    for row in 0 ..< height {
        for column in 0 ..< width {
            pixels += [alpha(column, row), 100, 40, alpha(column, row)]
        }
    }
    return LightBitmap(width: width, height: height, rgba: pixels)
}

/// A mask drawn as text, one string per row from the top: `#` solid, `+` half, `.` clear.
private func mask(_ rows: [String]) -> AlphaMask {
    AlphaMask(width: rows[0].count, height: rows.count, alpha: rows.joined().map { $0 == "#" ? 255 : $0 == "+" ? 128 : 0 })
}

private func frame(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
    CGRect(x: x, y: y, width: width, height: height)
}

private let square = frame(0, 0, 4, 4)

/// What `light` shows behind one cover of the light's own frame, as the alpha of each pixel by row.
private func shown(_ light: LightBitmap, behind rows: [String], at cover: CGRect? = nil) throws -> [[UInt8]] {
    let lit = frame(0, 0, CGFloat(light.width), CGFloat(light.height))
    let result = LightBake.bake(light, at: lit, behind: [.init(frame: cover ?? lit, mask: mask(rows))])
    let left = switch result {
    case .clear: light
    case .hidden: LightBitmap(width: light.width, height: light.height, rgba: light.rgba.map { _ in 0 })
    case let .baked(bitmap): bitmap
    }
    return (0 ..< left.height).map { row in (0 ..< left.width).map { left.rgba[(row * left.width + $0) * 4 + 3] } }
}

@Test("scenario: a window half behind a cover keeps the other half as it was")
func halfACoveredWindow() throws {
    let rows = ["##..", "##..", "##..", "##.."]
    #expect(try shown(light(4, 4), behind: rows) == Array(repeating: [0, 0, 200, 200], count: 4))
    guard case let .baked(left) = LightBake.bake(light(4, 4), at: square, behind: [.init(frame: square, mask: mask(rows))])
    else {
        Issue.record("not baked")
        return
    }
    #expect(Array(left.rgba[8 ..< 12]) == [200, 100, 40, 200], "every channel of a clear pixel is untouched")
}

@Test("scenario: a light shows between the legs of a see-through tower")
func aTowerWithSeeThroughLegs() throws {
    let tower = ["......", "######", "######", "#....#", "#....#", "#....#"]
    let top: [UInt8] = [200, 200, 200, 200, 200, 200]
    let behindTop: [UInt8] = [0, 0, 0, 0, 0, 0]
    let betweenLegs: [UInt8] = [0, 200, 200, 200, 200, 0]
    #expect(try shown(light(6, 6), behind: tower) == [top, behindTop, behindTop, betweenLegs, betweenLegs, betweenLegs])
}

@Test("scenario: a soft edge dims a soft glow by its alpha")
func aSoftGlowBehindSoftPixels() throws {
    let glow = light(4, 1) { column, _ in [40, 120, 120, 40][column] }
    // 120 behind alpha 128 keeps 127/255 of itself, rounded.
    #expect(try shown(glow, behind: [".+#."]) == [[40, 60, 0, 40]])
    let twice = LightBake.bake(glow, at: frame(0, 0, 4, 1), behind: Array(
        repeating: .init(frame: frame(0, 0, 4, 1), mask: mask(["++++"])), count: 2
    ))
    // Two such covers, one after the other: 120 → 60 → 30, and 100 → 50 → 25.
    let expected: [UInt8] = [10, 25, 10, 10, 30, 25, 10, 30, 30, 25, 10, 30, 10, 25, 10, 10]
    #expect(twice == .baked(LightBitmap(width: 4, height: 1, rgba: expected)))
}

@Test("scenario: a light shows through the gap in a tree's crown")
func aGapInATreeCrown() throws {
    let crown = ["####", "#..#", "#..#", "####"]
    #expect(try shown(light(4, 4), behind: crown) == [[0, 0, 0, 0], [0, 200, 200, 0], [0, 200, 200, 0], [0, 0, 0, 0]])
}

@Test("a cover away from the light leaves it, one over all of it hides it")
func clearAndHidden() {
    let away = LightBake.Cover(frame: frame(10, 0, 4, 4), mask: mask(["####", "####", "####", "####"]))
    #expect(LightBake.bake(light(4, 4), at: square, behind: [away]) == .clear)
    let over = LightBake.Cover(frame: frame(-1, -1, 6, 6), mask: mask(["##", "##"]))
    #expect(LightBake.bake(light(4, 4), at: square, behind: [over]) == .hidden)
}

@Test("a cover is read where each pixel's centre lies, whatever its own scale and place")
func aCoverAtAnotherScaleAndPlace() throws {
    // Two mask pixels a point, standing one point right of and above the light's bottom left.
    let rows = ["####", "####", "....", "...."]
    let result = try shown(light(4, 4), behind: rows, at: frame(1, 1, 2, 2))
    #expect(result == [[200, 200, 200, 200], [200, 0, 0, 200], [200, 200, 200, 200], [200, 200, 200, 200]])
}

@Test("only the lit part of a light is kept, with the box it fills")
func aLightIsCroppedToWhatShows() {
    let speck = light(8, 4) { column, row in (2 ... 3).contains(column) && row == 0 ? 90 : 0 }
    // The colour channels of a clear pixel are clear too, as premultiplied art has them.
    var pixels = speck.rgba
    for start in stride(from: 0, to: pixels.count, by: 4) where pixels[start + 3] == 0 {
        pixels[start ..< start + 4] = [0, 0, 0, 0]
    }
    let (kept, box) = LightBitmap(width: 8, height: 4, rgba: pixels).cropped()
    #expect(kept == light(2, 1) { _, _ in 90 })
    // Columns 2 and 3 of 8, the top row of 4.
    #expect(box == CGRect(x: 0.25, y: 0.75, width: 0.25, height: 0.25))
    #expect(light(4, 4).cropped().box == CGRect(x: 0, y: 0, width: 1, height: 1))
}

@Test("the shipped mask of the fire watch is clear between its legs")
func theFireWatchMaskIsSeeThrough() throws {
    let image = try #require(SpriteData.coverMask("building-fire-watch", scale: 2))
    let tower = try #require(AlphaMask(image))
    // Rows where the mask is solid, then clear, then solid again: something shows between two solid parts.
    let seeThrough = (0 ..< tower.height).filter { row in
        let solid = (0 ..< tower.width).filter { tower.alpha[row * tower.width + $0] >= 200 }
        guard let left = solid.first, let right = solid.last else { return false }
        return (left ... right).contains { tower.alpha[row * tower.width + $0] == 0 }
    }
    #expect(seeThrough.count > 10, "\(seeThrough.count) rows")
}
