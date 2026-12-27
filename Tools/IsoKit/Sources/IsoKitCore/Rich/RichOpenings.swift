// Windows and doors with frames, leading, shutters, hinges and steps.
import AppKit
import SceneKit

/// The meshes a window or door is built from, one per skin.
private struct Joinery {
    var rng: Rng
    var wood = Mesh()
    var paint = Mesh()
    var iron = Mesh()
    var stone = Mesh()
    /// The window bars, apart from their skins' other parts in winter only.
    var woodBars = Mesh()
    var ironBars = Mesh()

    mutating func woodBar(_ frame: Frame, _ slab: Slab, _ colour: RGB) {
        if Snow.isFalling { woodBars.slab(frame, slab, colour) } else { wood.slab(frame, slab, colour) }
    }

    mutating func ironBar(_ frame: Frame, _ slab: Slab, _ colour: RGB) {
        if Snow.isFalling { ironBars.slab(frame, slab, colour) } else { iron.slab(frame, slab, colour) }
    }
}

extension Builder {
    private func put(_ joinery: Joinery) {
        put(joinery.wood, .wood)
        put(joinery.paint, .wood)
        put(joinery.iron, .metal)
        put(joinery.stone, .stone)
        put(joinery.woodBars, .wood, snow: .dusted)
        put(joinery.ironBars, .metal, snow: .dusted)
    }

    func richWindow(_ face: Face, along: CGFloat, y: CGFloat, shutters: NSColor?) {
        var parts = Joinery(rng: rng(along, y, 3))
        let frame = Frame.wall(face), mid = Float(along), level = Float(y)
        casing(frame, mid: mid, level: level, &parts)
        pane(face, along: along, y: y, &parts.rng)
        leading(frame, mid: mid, level: level, &parts)
        if let shutters {
            for side in [Float(-1), 1] {
                shutter(frame, at: [mid + side * 0.47, level], side: side, RGB(shutters), &parts)
            }
        }
        put(parts)
    }

    /// Frame, mullion, transom and sill stand proud; the pane sits back between them.
    private func casing(_ frame: Frame, mid: Float, level: Float, _ parts: inout Joinery) {
        for offset in [Float(-0.37), 0.37] {
            let jamb = Slab(
                across: span(mid + offset - 0.065, mid + offset + 0.065), rise: span(level - 0.5, level + 0.5),
                depth: 0 ... 0.11, bevel: 0.015
            )
            parts.wood.slab(frame, jamb, Tone.beam.varied(&parts.rng, 0.2))
        }
        for (height, half) in [(level + 0.45, Float(0.075)), (level - 0.45, 0.06)] {
            let rail = Slab(
                across: span(mid - 0.46, mid + 0.46), rise: span(height - half, height + half),
                depth: 0 ... 0.13, bevel: 0.015, grainAcross: true
            )
            parts.wood.slab(frame, rail, Tone.beam.varied(&parts.rng, 0.2))
        }
        let mullion = Slab(across: span(mid - 0.03, mid + 0.03), rise: span(level - 0.4, level + 0.4), depth: 0 ... 0.09, bevel: 0.01)
        parts.woodBar(frame, mullion, Tone.beam)
        let transom = Slab(
            across: span(mid - 0.32, mid + 0.32), rise: span(level + 0.09, level + 0.14),
            depth: 0 ... 0.09, bevel: 0.01, grainAcross: true
        )
        parts.woodBar(frame, transom, Tone.beam)
        let sill = Slab(
            across: span(mid - 0.56, mid + 0.56), rise: span(level - 0.62, level - 0.53),
            depth: 0 ... 0.22, bevel: 0.02, grainAcross: true
        )
        parts.wood.slab(frame, sill, Tone.board.varied(&parts.rng, 0.2))
    }

    /// Each pane is its own node with the glass finish, so the night lights still find it.
    private func pane(_ face: Face, along: CGFloat, y: CGFloat, _ rng: inout Rng) {
        let glass = Finish.glass.material()
        glass.diffuse.contents = NSColor(
            red: 0.13 + rng.next() * 0.05, green: 0.17 + rng.next() * 0.05, blue: 0.22 + rng.next() * 0.06, alpha: 1
        )
        glass.roughness.contents = 0.15
        let box = if case .south = face {
            SCNBox(width: 0.64, height: 0.8, length: 0.03, chamferRadius: 0)
        } else {
            SCNBox(width: 0.03, height: 0.8, length: 0.64, chamferRadius: 0)
        }
        add(box, glass, at: face.point(along: along, y: y, out: 0.02))
    }

    private func leading(_ frame: Frame, mid: Float, level: Float, _ parts: inout Joinery) {
        for index in [1, 3] {
            let at = mid - 0.32 + Float(index) * 0.16
            let bar = Slab(across: span(at - 0.007, at + 0.007), rise: span(level - 0.4, level + 0.4), depth: 0 ... 0.045, bevel: 0.002)
            parts.ironBar(frame, bar, Tone.iron)
        }
        for index in 0 ..< 3 {
            let at = level - 0.28 + Float(index) * 0.17
            let bar = Slab(across: span(mid - 0.32, mid + 0.32), rise: span(at - 0.007, at + 0.007), depth: 0 ... 0.045, bevel: 0.002)
            parts.ironBar(frame, bar, Tone.iron)
        }
    }

    /// A three-board shutter swung a little off the wall, with its battens and hinge straps.
    private func shutter(_ frame: Frame, at hinge: SIMD2<Float>, side: Float, _ tone: RGB, _ parts: inout Joinery) {
        var hinged = frame
        let swing = Float(0.12 + parts.rng.next() * 0.22)
        hinged.origin = frame.at(hinge.x, hinge.y, 0.05)
        hinged.along = simd_normalize(frame.along * cos(swing) + frame.out * sin(swing) * side)
        hinged.out = simd_normalize(frame.out * cos(swing) - frame.along * sin(swing) * side)
        for board in 0 ..< 3 {
            let near = side * Float(board) * 0.14, far = side * Float(board + 1) * 0.14
            let start = min(near, far)
            let shape = Slab(
                across: span(start + 0.005, start + 0.135), rise: -0.47 ... 0.47, depth: 0 ... 0.035,
                bevel: 0.008, seed: Float(parts.rng.next()) * 20
            )
            parts.paint.slab(hinged, shape, tone.varied(&parts.rng, 0.22))
        }
        for level in [Float(-0.3), 0.3] {
            let batten = Slab(
                across: span(side * 0.01, side * 0.41), rise: span(level - 0.045, level + 0.045),
                depth: 0.03 ... 0.065, bevel: 0.008, grainAcross: true
            )
            parts.paint.slab(hinged, batten, tone.scaled(0.85))
            let strap = Slab(
                across: span(0, side * 0.24), rise: span(level - 0.014, level + 0.014), depth: 0.06 ... 0.078, bevel: 0.003
            )
            parts.iron.slab(hinged, strap, Tone.iron)
        }
    }

    func richDoor(_ face: Face, along: CGFloat, base: CGFloat, width: CGFloat, height: CGFloat) {
        var parts = Joinery(rng: rng(along, base, width))
        let frame = Frame.wall(face), mid = Float(along), floor = Float(base), half = Float(width) / 2, tall = Float(height)
        let back = Slab(across: span(mid - half, mid + half), rise: span(floor, floor + tall), depth: 0 ... 0.012, bevel: 0.002)
        parts.wood.slab(frame, back, Tone.beam.scaled(0.4))
        let boards = max(4, Int(width / 0.2)), step = 2 * half / Float(boards)
        for board in 0 ..< boards {
            let start = mid - half + Float(board) * step
            let shape = Slab(
                across: span(start + 0.006, start + step - 0.006), rise: span(floor + 0.02, floor + tall), depth: 0 ... 0.05,
                bevel: 0.01, seed: Float(parts.rng.next()) * 30
            )
            parts.wood.slab(frame, shape, Tone.board.scaled(0.8).varied(&parts.rng, 0.25))
        }
        // The case tops out where the classic one does: huts have their eaves right above the door.
        for side in [Float(-1), 1] {
            let post = mid + side * (half + 0.07)
            let jamb = Slab(
                across: span(post - 0.09, post + 0.09), rise: span(floor, floor + tall + 0.04), depth: 0 ... 0.12,
                bevel: 0.02, seed: Float(parts.rng.next()) * 30
            )
            parts.wood.slab(frame, jamb, Tone.beam.varied(&parts.rng, 0.2))
        }
        let lintel = Slab(
            across: span(mid - half - 0.2, mid + half + 0.2), rise: span(floor + tall - 0.14, floor + tall + 0.05),
            depth: 0 ... 0.15, bevel: 0.025, grainAcross: true
        )
        parts.wood.slab(frame, lintel, Tone.beam.varied(&parts.rng, 0.2))
        for level in [tall * 0.2, tall * 0.76] {
            let strap = Slab(
                across: span(mid - half + 0.03, mid + half * 0.55), rise: span(floor + level - 0.03, floor + level + 0.03),
                depth: 0.045 ... 0.07, bevel: 0.008
            )
            parts.iron.slab(frame, strap, Tone.iron)
        }
        parts.iron.blob(frame.at(mid + half * 0.7, floor + tall * 0.47, 0.08), [0.045, 0.045, 0.045], Tone.iron, lumps: 0, seed: 4)
        steps(face, mid: mid, reach: half + 0.18, floor: floor, &parts)
        put(parts)
    }

    /// Stone steps up to a raised threshold.
    private func steps(_ face: Face, mid: Float, reach: Float, floor: Float, _ parts: inout Joinery) {
        let count = floor > 0.05 ? max(1, Int((floor / 0.2).rounded())) : 0
        let wall = Frame.wall(face)
        let inward = simd_dot(wall.origin, wall.out)
        for step in 0 ..< count {
            let top = floor * Float(count - step) / Float(count), out = 0.32 + Float(step) * 0.28
            let riser = Slab(across: span(mid - reach, mid + reach), rise: span(0, top), depth: 0 ... out, bevel: 0.035)
            parts.stone.slab(wall, riser, Tone.ashlar.varied(&parts.rng, 0.2))
            var tread = Frame.ground(CGFloat(top))
            if case .east = face { tread = Frame(origin: [0, top, 0], along: [0, 0, 1], up: [1, 0, 0], out: [0, 1, 0]) }
            let cap = Slab(
                across: span(mid - reach, mid + reach), rise: span(inward, inward + out), depth: -0.05 ... 0.012, bevel: 0.03
            )
            parts.stone.slab(tread, cap, Tone.ashlar.varied(&parts.rng, 0.15))
        }
    }
}
