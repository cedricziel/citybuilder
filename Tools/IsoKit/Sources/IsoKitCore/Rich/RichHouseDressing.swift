// What each house sets out. Every piece is tried at several spots and kept at the first where it covers no
// window pane, no door and nothing already standing; where none does, the house goes without it.
import AppKit
import SceneKit

private enum Blossom {
    static let rose = RGB(0.78, 0.20, 0.24), pink = RGB(0.90, 0.62, 0.68), bougainvillea = RGB(0.72, 0.24, 0.52)
    static let lemon = RGB(0.92, 0.80, 0.24), white = RGB(0.90, 0.85, 0.80)
}

/// Places dressing on one house.
struct HouseDresser {
    static let name = "dressing"

    let kit: Builder
    var site: HouseSite
    var rng: Rng

    init?(_ kit: Builder, look: HouseLook) {
        guard let site = HouseSite(kit) else { return nil }
        self.kit = kit
        self.site = site
        rng = Rng(state: UInt64(look.tier * 100 + look.variant * 10 + 7))
        _ = rng.next()
    }

    /// Builds the piece aside and keeps it if `fits` allows.
    @discardableResult
    private mutating func attempt(fits: (SCNNode) -> Bool = { _ in true }, _ piece: (Builder) -> Void) -> Bool {
        let aside = Builder(look: .rich)
        piece(aside)
        let group = SCNNode()
        group.name = Self.name
        aside.root.childNodes.forEach(group.addChildNode)
        guard fits(group), !site.hidesAPane(group) else { return false }
        kit.root.addChildNode(group)
        return true
    }

    /// Spots on the ground before the two seen faces, the ones by a wall first.
    private mutating func spots() -> [SCNVector3] {
        var spots: [(SCNVector3, Double)] = []
        for across in stride(from: CGFloat(0.6), through: 7.4, by: 0.4) {
            for deep in stride(from: site.southZ + 0.4, through: 7.5, by: 0.35) {
                spots.append((SCNVector3(across, 0, deep), Double(deep - site.southZ) + rng.next() * 1.5))
            }
        }
        for deep in stride(from: CGFloat(1.2), through: 7.4, by: 0.4) {
            for across in stride(from: site.eastX + 0.4, through: 7.5, by: 0.35) {
                spots.append((SCNVector3(across, 0, deep), Double(across - site.eastX) + rng.next() * 1.5))
            }
        }
        return spots.sorted { $0.1 < $1.1 }.map(\.0)
    }

    /// Stands a piece on the first free spot.
    mutating func stand(_ piece: (Builder, SCNVector3) -> Void) {
        for spot in spots() {
            let ground = site
            if attempt(fits: ground.isClear, { piece($0, spot) }) {
                if let placed = kit.root.childNodes.last { site.take(placed) }
                return
            }
        }
    }

    /// Flower boxes under the lower windows.
    mutating func flowerBoxes(_ colour: RGB, below limit: CGFloat = 3.6) {
        for pane in site.panes where pane.height.lowerBound < limit && pane.height.lowerBound > 0.7 {
            let face: Face = pane.south ? .south(wallZ: pane.plane) : .east(wallX: pane.plane)
            let middle = (pane.along.lowerBound + pane.along.upperBound) / 2
            attempt { $0.flowerBox(face, along: middle, y: pane.height.lowerBound + 0.24, colour) }
        }
    }

    /// Places something flat on a wall of the ground storey, at the first stretch clear of doors and panes.
    private mutating func onAWall(width: CGFloat, south first: Bool, _ piece: (Builder, Face, CGFloat) -> Void) {
        for south in [first, !first] {
            let span = south ? site.acrossX : site.deepZ
            let face: Face = south ? .south(wallZ: site.southZ) : .east(wallX: site.eastX)
            var alongs = Array(stride(from: span.lowerBound + width / 2, through: span.upperBound - width / 2, by: 0.2))
            // From the front corner back.
            alongs.reverse()
            for along in alongs where !site.meetsADoor(south: south, along: along, width: width) {
                if attempt({ piece($0, face, along) }) { return }
            }
        }
    }

    mutating func climber(_ blossom: RGB?, south: Bool = false) {
        let height = min(3.0, site.wallTop - 0.1)
        onAWall(width: 0.5, south: south) { $0.climber($1, along: $2, width: 0.5, height: height, blossom: blossom) }
    }

    mutating func hanging(_ colour: RGB, south: Bool = true) {
        let top = min(3.8, site.wallTop - 0.1)
        onAWall(width: 0.8, south: south) {
            $0.banner($1, along: $2, top: top, size: CGSize(width: 0.7, height: min(1.6, top - 0.6)), colour)
        }
    }

    /// A lantern beside the front door.
    mutating func lantern(_ colour: RGB) {
        for door in site.doors.sorted(by: { $0.south && !$1.south }) {
            let face = door.south ? site.southZ : site.eastX
            for side in [CGFloat(1), -1] {
                let along = door.along + side * (door.width / 2 + 0.3), height = max(2.2, min(door.top, site.wallTop - 0.1))
                func point(_ out: CGFloat) -> SCNVector3 {
                    door.south ? SCNVector3(along, height, face + out) : SCNVector3(face + out, height, along)
                }
                if attempt({ $0.lantern(at: point(0.3), colour, from: point(0)) }) { return }
            }
        }
    }

    /// Cloth on a line along a free stretch before the house.
    mutating func line(_ cloth: [RGB]) {
        for spot in spots() {
            for run in [SCNVector3(0, 0, 2.4), SCNVector3(2.2, 0, 0)] {
                let ground = site
                if attempt(fits: ground.isClear, { $0.washing(from: spot, to: spot + run, cloth) }) {
                    if let placed = kit.root.childNodes.last { site.take(placed) }
                    return
                }
            }
        }
    }

    mutating func tub(_ blossom: RGB?, _ pot: RGB = Tone.brick, size: Float = 0.75) {
        stand { $0.bush(at: $1, size: size, blossom, pot: pot) }
    }

    mutating func bush(_ blossom: RGB? = nil) {
        stand { $0.bush(at: $1, size: 0.65, blossom) }
    }

    mutating func sacks(_ heaped: [RGB] = []) {
        stand { $0.sacks(at: $1, count: 3, heaped: heaped) }
    }

    mutating func bench() {
        stand { $0.bench(at: $1, length: 1.2) }
    }

    mutating func jars() {
        stand { $0.amphorae(at: $1) }
    }

    mutating func hens() {
        stand { $0.hen(at: $1, facing: 0.6, RGB(0.70, 0.42, 0.22)) }
        stand { $0.hen(at: $1, facing: 2.6, RGB(0.90, 0.86, 0.78)) }
    }
}

extension Builder {
    func dressHouse(_ look: HouseLook) {
        guard self.look == .rich, var dresser = HouseDresser(self, look: look) else { return }
        switch look.culture {
        case .northern: dresser.northern(look)
        case .eastAsian: dresser.eastAsian(look)
        case .mediterranean: dresser.mediterranean(look)
        case .middleEastern: dresser.middleEastern(look)
        }
    }
}

private extension HouseDresser {
    mutating func northern(_ look: HouseLook) {
        switch look.variant {
        case 0:
            climber(Blossom.rose)
            flowerBoxes(Blossom.rose)
            bush(Blossom.rose)
            if look.tier == 1 { hens() }
        case 1:
            line([RGB(0.90, 0.88, 0.82), RGB(0.55, 0.62, 0.72), RGB(0.66, 0.36, 0.28)])
            sacks()
            tub(nil)
            if look.tier > 1 { flowerBoxes(Dressing.butter) }
        default:
            climber(nil, south: true)
            bench()
            bush()
            bush(Blossom.white)
            if look.tier == 1 { hens() }
        }
        if look.tier == 3 { hanging(Dressing.red) }
    }

    mutating func eastAsian(_ look: HouseLook) {
        switch look.variant {
        case 0:
            lantern(Dressing.red)
            tub(Blossom.pink, Tone.slate)
            tub(Blossom.pink, Tone.slate, size: 0.6)
        case 1:
            line([Dressing.indigo, RGB(0.90, 0.86, 0.74), Dressing.indigo])
            sacks()
            tub(nil, Tone.slate)
        default:
            climber(nil)
            bench()
            tub(nil, Tone.slate, size: 0.9)
            tub(Blossom.white, Tone.slate, size: 0.55)
        }
        if look.tier > 1 { hanging(Dressing.indigo) }
        if look.tier == 3 { lantern(Dressing.saffron) }
    }

    mutating func mediterranean(_ look: HouseLook) {
        switch look.variant {
        case 0:
            climber(Blossom.bougainvillea)
            flowerBoxes(Dressing.coral)
            tub(Dressing.coral)
        case 1:
            line([RGB(0.92, 0.90, 0.84), RGB(0.30, 0.48, 0.66), RGB(0.86, 0.66, 0.30)])
            jars()
            flowerBoxes(Dressing.butter)
        default:
            climber(nil, south: true)
            bench()
            tub(Blossom.lemon, size: 0.95)
            jars()
        }
        if look.tier > 1 { tub(Blossom.white, size: 0.6) }
        if look.tier == 3 { hanging(Dressing.saffron) }
    }

    mutating func middleEastern(_ look: HouseLook) {
        switch look.variant {
        case 0:
            hanging(Dressing.red)
            lantern(Dressing.saffron)
            tub(nil, Tone.tile)
        case 1:
            line([Dressing.red, Dressing.saffron, Dressing.teal])
            sacks([Tone.brick, Dressing.saffron, Dressing.leaf])
            jars()
        default:
            hanging(Dressing.indigo, south: false)
            bench()
            jars()
            tub(nil, Tone.tile, size: 0.9)
        }
        if look.tier > 1 { sacks([Dressing.saffron, Tone.brick]) }
        if look.tier == 3 { tub(Blossom.white, Tone.tile, size: 0.6) }
    }
}
