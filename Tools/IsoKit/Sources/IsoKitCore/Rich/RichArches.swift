// Arched doors and windows, framed glass and carved plaques: the openings that are flat cut-outs today.
import AppKit
import SceneKit

/// The meshes an opening is built from, one per skin.
private struct Surround {
    var rng: Rng
    var stone = Mesh()
    var wood = Mesh()
    var iron = Mesh()
    /// The glazing bars, apart from their skins' other parts in winter only.
    var woodBars = Mesh()
    var ironBars = Mesh()

    mutating func woodBar(_ frame: Frame, _ slab: Slab, _ colour: RGB) {
        if Snow.isFalling { woodBars.slab(frame, slab, colour) } else { wood.slab(frame, slab, colour) }
    }

    mutating func ironBar(_ frame: Frame, _ slab: Slab, _ colour: RGB) {
        if Snow.isFalling { ironBars.slab(frame, slab, colour) } else { iron.slab(frame, slab, colour) }
    }
}

/// An arched opening in the face's own coordinates.
private struct Arch {
    let frame: Frame
    let mid: Float
    let floor: Float
    /// Where the round head starts.
    let spring: Float
    let radius: Float

    /// The height of the opening `offset` from its middle.
    func soffit(_ offset: Float) -> Float {
        spring + max(0, radius * radius - offset * offset).squareRoot()
    }
}

extension Builder {
    private func put(_ surround: Surround) {
        put(surround.stone, .stone)
        put(surround.wood, .wood)
        put(surround.iron, .metal)
        put(surround.woodBars, .wood, snow: .dusted)
        put(surround.ironBars, .metal, snow: .dusted)
    }

    /// `archDoor` in the richer look: voussoirs, a keystone and jambs round a leaf, a window or a dim
    /// room, as `finish` says. `rect` is the whole opening, its round head included.
    func richArch(_ face: Face, _ rect: FaceRect, finish: Finish) {
        let base = rect.y - rect.height / 2
        var parts = Surround(rng: rng(rect.along, base, rect.width + rect.height))
        let radius = Float(rect.width) / 2
        let arch = Arch(
            frame: .wall(face), mid: Float(rect.along), floor: Float(base), spring: Float(base + rect.height) - radius,
            radius: radius
        )
        let thickness = min(0.17, max(0.09, radius * 0.45))
        voussoirs(arch, thickness, &parts)
        jambs(arch, thickness, &parts)
        switch finish {
        case .glass, .glazing: archedWindow(face, arch, finish, &parts)
        case .planks, .wood: leaf(arch, depth: 0.05, top: nil, Tone.board.scaled(0.85), &parts)
        default: dimRoom(arch, &parts)
        }
        put(parts)
    }

    private func voussoirs(_ arch: Arch, _ thickness: Float, _ parts: inout Surround) {
        let count = max(5, Int(arch.radius * .pi / 0.2)) | 1
        let step = Float.pi / Float(count)
        for index in 0 ..< count {
            let angle = (Float(index) + 0.5) * step, key = index == count / 2
            var turned = arch.frame
            turned.origin = arch.frame.at(arch.mid, arch.spring, 0)
            turned.along = arch.frame.along * sin(angle) - arch.frame.up * cos(angle)
            turned.up = arch.frame.along * cos(angle) + arch.frame.up * sin(angle)
            let half = (arch.radius + thickness / 2) * step / 2 - 0.006
            let stone = Slab(
                across: span(-half, half), rise: span(arch.radius - 0.01, arch.radius + thickness + (key ? 0.05 : 0)),
                depth: 0 ... (key ? 0.17 : 0.13), bevel: 0.016
            )
            parts.stone.slab(turned, stone, key ? Tone.ashlar.scaled(1.1) : Tone.ashlar.varied(&parts.rng, 0.3))
        }
    }

    private func jambs(_ arch: Arch, _ thickness: Float, _ parts: inout Surround) {
        let courses = max(1, Int(((arch.spring - arch.floor) / 0.28).rounded()))
        let height = (arch.spring - arch.floor) / Float(courses)
        for side in [Float(-1), 1] {
            for course in 0 ..< courses {
                let low = arch.floor + Float(course) * height
                let reach = thickness + (course % 2 == 0 ? 0.04 : 0)
                let stone = Slab(
                    across: span(arch.mid + side * (arch.radius - 0.01), arch.mid + side * (arch.radius + reach)),
                    rise: span(low + 0.006, low + height - 0.006), depth: 0 ... 0.12, bevel: 0.018
                )
                parts.stone.slab(arch.frame, stone, Tone.ashlar.varied(&parts.rng, 0.3))
            }
        }
    }

    /// Upright boards across the opening, each cut to the arch, or all to `top`.
    private func leaf(_ arch: Arch, depth: Float, top: Float?, _ tone: RGB, _ parts: inout Surround) {
        let count = max(3, Int(arch.radius * 2 / 0.19))
        let width = arch.radius * 2 / Float(count)
        for board in 0 ..< count {
            let start = -arch.radius + Float(board) * width
            let shape = Slab(
                across: span(arch.mid + start + 0.006, arch.mid + start + width - 0.006),
                rise: span(arch.floor + 0.02, top ?? arch.soffit(start + width / 2)),
                depth: 0 ... depth, bevel: 0.01, seed: Float(parts.rng.next()) * 30
            )
            parts.wood.slab(arch.frame, shape, tone.varied(&parts.rng, 0.25))
        }
        for level in [Float(0.22), 0.72] {
            let at = arch.floor + ((top ?? arch.spring) - arch.floor) * level
            let strap = Slab(
                across: span(arch.mid - arch.radius + 0.03, arch.mid + arch.radius - 0.03), rise: span(at - 0.025, at + 0.025),
                depth: depth ... depth + 0.022, bevel: 0.006
            )
            parts.iron.slab(arch.frame, strap, Tone.iron)
        }
    }

    /// A way into the dark: a shadowed back, a half door set in it, and the lit edge of the reveal.
    private func dimRoom(_ arch: Arch, _ parts: inout Surround) {
        let slats = 8
        for slat in 0 ..< slats {
            let width = arch.radius * 2 / Float(slats), start = -arch.radius + Float(slat) * width
            let back = Slab(
                across: span(arch.mid + start, arch.mid + start + width),
                rise: span(arch.floor, arch.soffit(start + width / 2)), depth: 0 ... 0.012, bevel: 0.001
            )
            parts.wood.slab(arch.frame, back, Tone.beam.scaled(0.32))
        }
        // Only a way in at street level has a door; a tower or gallery arch stands open.
        if arch.floor < 0.5 {
            leaf(arch, depth: 0.028, top: arch.floor + (arch.spring - arch.floor) * 0.62, Tone.board.scaled(0.6), &parts)
        }
        let reveal = Slab(
            across: span(arch.mid - arch.radius, arch.mid - arch.radius + 0.07), rise: span(arch.floor, arch.spring),
            depth: 0 ... 0.06, bevel: 0.008
        )
        parts.stone.slab(arch.frame, reveal, Tone.ashlar.scaled(0.7))
    }

    /// A bell hung from a yoke in an arched opening of the given whole size.
    func richBell(_ face: Face, _ rect: FaceRect) {
        richArch(face, rect, finish: .paint(Crops.opening))
        var mesh = Mesh()
        let frame = Frame.wall(face)
        let mid = Float(rect.along), top = Float(rect.y + rect.height / 2), radius = Float(rect.width) / 2
        let bronze = RGB(0.72, 0.53, 0.22), crown = top - radius * 0.55, lip = crown - radius * 1.1
        mesh.rod(
            frame.at(mid - radius, crown + 0.05, 0.1), frame.at(mid + radius, crown + 0.05, 0.1),
            Rod(radius: 0.045, sides: 6), Tone.board
        )
        let mouth = Rod(radius: radius * 0.72, tip: radius * 0.34, sides: 14)
        mesh.rod(frame.at(mid, lip, 0.13), frame.at(mid, crown - 0.04, 0.13), mouth, bronze)
        mesh.blob(frame.at(mid, crown - 0.04, 0.13), SIMD3(repeating: radius * 0.34), bronze, lumps: 0, seed: 1)
        mesh.rod(
            frame.at(mid, lip - 0.01, 0.13), frame.at(mid, lip + 0.05, 0.13),
            Rod(radius: radius * 0.8, sides: 14), bronze.scaled(1.2)
        )
        mesh.blob(frame.at(mid, lip - 0.05, 0.13), [0.05, 0.06, 0.05], Tone.iron, lumps: 0, seed: 2)
        put(mesh, .metal)
    }

    /// The panes sit where the classic ones do, as two nodes, so the night lights light the same.
    private func archedWindow(_ face: Face, _ arch: Arch, _ finish: Finish, _ parts: inout Surround) {
        let width = CGFloat(arch.radius) * 2, tall = CGFloat(arch.spring - arch.floor)
        let along = CGFloat(arch.mid)
        pane(face, FaceRect(along: along, y: CGFloat(arch.floor) + tall / 2, width: width, height: tall), finish, &parts.rng)
        let head = SCNCylinder(radius: width / 2, height: 0.02)
        let facing = if case .south = face { SCNVector3(CGFloat.pi / 2, 0, 0) } else { SCNVector3(0, 0, CGFloat.pi / 2) }
        add(head, glass(finish, &parts.rng), at: face.point(along: along, y: CGFloat(arch.spring), out: 0.012), euler: facing)
        let bars = [
            (span(-0.018, 0.018), span(arch.floor, arch.spring + arch.radius)),
            (span(-arch.radius, arch.radius), span(arch.spring - 0.02, arch.spring + 0.02)),
            (span(-arch.radius, arch.radius), span(arch.floor + Float(tall) * 0.48, arch.floor + Float(tall) * 0.52))
        ]
        for (across, rise) in bars {
            let bar = Slab(
                across: span(arch.mid + across.lowerBound, arch.mid + across.upperBound), rise: rise,
                depth: 0 ... 0.055, bevel: 0.005
            )
            parts.woodBar(arch.frame, bar, Tone.beam)
        }
        let sill = Slab(
            across: span(arch.mid - arch.radius - 0.18, arch.mid + arch.radius + 0.18),
            rise: span(arch.floor - 0.09, arch.floor), depth: 0 ... 0.2, bevel: 0.02, grainAcross: true
        )
        parts.stone.slab(arch.frame, sill, Tone.ashlar)
    }

    private func glass(_ finish: Finish, _ rng: inout Rng) -> SCNMaterial {
        let material = finish.material()
        let lift = rng.next() * 0.05
        material.diffuse.contents = if case .glazing = finish {
            NSColor(red: 0.27 + lift, green: 0.42 + lift, blue: 0.55 + lift, alpha: 1)
        } else {
            NSColor(red: 0.13 + lift, green: 0.17 + lift, blue: 0.22 + lift, alpha: 1)
        }
        material.roughness.contents = 0.15
        return material
    }

    /// One pane node of glass, just off the wall and behind its bars.
    private func pane(_ face: Face, _ rect: FaceRect, _ finish: Finish, _ rng: inout Rng) {
        let box = if case .south = face {
            SCNBox(width: rect.width, height: rect.height, length: 0.02, chamferRadius: 0)
        } else {
            SCNBox(width: 0.02, height: rect.height, length: rect.width, chamferRadius: 0)
        }
        add(box, glass(finish, &rng), at: face.point(along: rect.along, y: rect.y, out: 0.012))
    }

    /// A `.glass` or `.glazing` rectangle in the richer look: one pane behind a frame, mullions and a sill.
    /// Old glass sits in wood under a stone head; a modern band in thin metal.
    func richGlazing(_ face: Face, _ rect: FaceRect, finish: Finish) {
        var parts = Surround(rng: rng(rect.along, rect.y, rect.width))
        pane(face, rect, finish, &parts.rng)
        let frame = Frame.wall(face)
        let mid = Float(rect.along), level = Float(rect.y), half = Float(rect.width) / 2, tall = Float(rect.height) / 2
        let modern = if case .glazing = finish { true } else { false }
        let tone = modern ? Tone.ashlar.scaled(0.55) : Tone.beam
        func bar(_ across: ClosedRange<Float>, _ rise: ClosedRange<Float>, depth: Float) {
            let slab = Slab(across: across, rise: rise, depth: 0 ... depth, bevel: 0.008)
            if modern { parts.ironBar(frame, slab, tone) } else { parts.woodBar(frame, slab, tone) }
        }
        let bays = max(2, Int((rect.width / (modern ? 0.8 : 0.3)).rounded()))
        for index in 0 ... bays {
            let at = mid - half + 2 * half * Float(index) / Float(bays), thick: Float = index % bays == 0 ? 0.045 : 0.016
            // A modern band stays nearly flush: a door often stands in front of its end.
            let proud: Float = modern ? 0.04 : index % bays == 0 ? 0.09 : 0.05
            bar(span(at - thick, at + thick), span(level - tall, level + tall), depth: proud)
        }
        let rows = max(1, Int((rect.height / (modern ? 1.2 : 0.55)).rounded()))
        for index in 1 ..< max(2, rows) {
            let at = level - tall + 2 * tall * (modern ? 0.68 : Float(index) / Float(max(2, rows)))
            bar(span(mid - half, mid + half), span(at - 0.016, at + 0.016), depth: modern ? 0.04 : 0.05)
        }
        // Head then sill: how thick, and how far proud.
        let head = modern ? SIMD2<Float>(0.04, 0.045) : SIMD2<Float>(0.07, 0.12)
        let sill = modern ? SIMD2<Float>(0.04, 0.045) : SIMD2<Float>(0.05, 0.19)
        let reach = half + (modern ? 0.02 : 0.09)
        for (at, size) in [(level + tall, head), (level - tall, sill)] {
            let stone = Slab(
                across: span(mid - reach, mid + reach), rise: span(at - size.x, at + size.x),
                depth: 0 ... size.y, bevel: 0.02, grainAcross: true
            )
            parts.stone.slab(frame, stone, Tone.ashlar.varied(&parts.rng, 0.15))
        }
        put(parts)
    }

    /// A carved stone tablet: a raised border round a rosette.
    func richPlaque(_ face: Face, _ rect: FaceRect) {
        var parts = Surround(rng: rng(rect.along, rect.y, rect.height))
        let frame = Frame.wall(face)
        let mid = Float(rect.along), level = Float(rect.y), half = Float(rect.width) / 2, tall = Float(rect.height) / 2
        func stone(_ across: ClosedRange<Float>, _ rise: ClosedRange<Float>, depth: Float, _ scale: CGFloat) {
            let slab = Slab(across: across, rise: rise, depth: 0 ... depth, bevel: 0.022)
            parts.stone.slab(frame, slab, Tone.ashlar.scaled(scale))
        }
        stone(span(mid - half, mid + half), span(level - tall, level + tall), depth: 0.03, 0.85)
        for side in [Float(-1), 1] {
            stone(span(mid + side * half, mid + side * (half - 0.1)), span(level - tall, level + tall), depth: 0.1, 1.1)
            stone(span(mid - half, mid + half), span(level + side * tall, level + side * (tall - 0.1)), depth: 0.1, 1.1)
        }
        let reach = half * 0.5
        for petal in 0 ..< 8 {
            let angle = Float(petal) * .pi / 4
            parts.stone.blob(
                frame.at(mid + cos(angle) * reach, level + sin(angle) * reach, 0.04), [0.07, 0.07, 0.04],
                Tone.ashlar.scaled(1.15), lumps: 0, seed: UInt64(petal)
            )
        }
        parts.stone.blob(frame.at(mid, level, 0.05), [0.09, 0.09, 0.06], Tone.ashlar.scaled(0.75), lumps: 0, seed: 9)
        put(parts)
    }
}
