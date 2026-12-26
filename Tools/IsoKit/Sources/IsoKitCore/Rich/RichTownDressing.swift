// What the town centers and the markets set out, culture by culture (design canvas, option C). Positions
// follow the recipes; every method does nothing in the classic look.
import AppKit
import SceneKit

extension Builder {
    func dressTownCenter() {
        guard look == .rich else { return }
        let hall = SCNVector3(8.4, 0, 6.4), tower = SCNVector3(10.8, 9.0, 3.6)
        cornice(SCNVector3(1.0, 0, 1.2), hall, y: 4.32)
        cornice(SCNVector3(8.4, 0, 1.2), tower, y: 5.45, height: 0.18)
        clock(.south(wallZ: tower.z), along: 9.6, y: 4.65, radius: 0.6)
        for along in [2.65, 6.75] as [CGFloat] {
            banner(.south(wallZ: hall.z), along: along, top: 4.1, size: CGSize(width: 0.55, height: 1.9), Dressing.red)
        }
        banner(.east(wallX: tower.x), along: 2.4, top: 5.0, size: CGSize(width: 0.8, height: 2.6), Dressing.red)
        for along in [2.0, 3.3, 6.1, 7.4] as [CGFloat] {
            flowerBox(.south(wallZ: hall.z), along: along, y: 2.6, along < 5 ? Dressing.coral : Dressing.butter)
        }
        climber(.east(wallX: hall.x), along: 5.9, width: 1.2, height: 3.9)
        climber(.south(wallZ: hall.z), along: 1.2, width: 0.9, height: 3.6)
        bush(at: SCNVector3(9.0, 0, 5.4), size: 0.7, Dressing.white)
        sacks(at: SCNVector3(9.9, 0, 9.4), count: 5)
        sacks(at: SCNVector3(4.9, 0, 10.4), count: 3)
        barrel(at: SCNVector3(10.5, 0, 6.3))
        bench(at: SCNVector3(3.0, 0, 7.5), length: 1.6)
        for along in [3.5, 5.9] as [CGFloat] {
            bush(at: SCNVector3(along, 0, 7.0), size: 0.42, Dressing.coral)
        }
        bunting(from: SCNVector3(9.6, 5.6, 3.7), to: SCNVector3(8.2, 3.3, 11.2), [Dressing.red, Dressing.cream, Dressing.teal])
    }

    /// Lanterns under the lowest eaves, and blossom in tubs round the platform.
    func dressTownCenterEastAsian() {
        guard look == .rich else { return }
        for along in [3.6, 6.0, 8.4] as [CGFloat] {
            lantern(at: SCNVector3(along, 2.95, 10.05), Dressing.red)
            lantern(at: SCNVector3(10.05, 2.95, along), Dressing.red)
        }
        for spot in [SCNVector3(2.6, 0.8, 9.6), SCNVector3(9.6, 0.8, 9.6), SCNVector3(9.6, 0.8, 2.6)] {
            bush(at: spot, size: 0.8, Dressing.white, pot: Tone.brick)
        }
        bush(at: SCNVector3(11.0, 0, 6.8), size: 1.0, RGB(0.90, 0.62, 0.68))
        bush(at: SCNVector3(6.8, 0, 11.0), size: 1.0, RGB(0.90, 0.62, 0.68))
        sacks(at: SCNVector3(3.6, 0, 10.9), count: 4)
    }

    func dressTownCenterMediterranean() {
        guard look == .rich else { return }
        let south = Face.south(wallZ: 9.6), east = Face.east(wallX: 8.4)
        for along in [2.6, 7.2] as [CGFloat] {
            flowerBox(south, along: along, y: 2.2, Dressing.coral)
        }
        for along in [5.0, 8.2] as [CGFloat] {
            flowerBox(east, along: along, y: 2.2, Dressing.butter)
        }
        climber(east, along: 6.6, width: 0.8, height: 3.6, blossom: RGB(0.72, 0.24, 0.52))
        clock(.south(wallZ: 3.5), along: 9.7, y: 5.6, radius: 0.6)
        banner(.east(wallX: 10.7), along: 2.5, top: 6.2, size: CGSize(width: 0.8, height: 2.8), Dressing.saffron)
        for spot in [SCNVector3(9.6, 0, 5.4), SCNVector3(2.2, 0, 10.8)] {
            bush(at: spot, size: 0.9, Dressing.coral, pot: Tone.brick)
        }
        bench(at: SCNVector3(3.8, 0, 10.6), length: 1.6)
        sacks(at: SCNVector3(9.6, 0, 8.4), count: 4)
        bunting(from: SCNVector3(9.7, 6.8, 3.6), to: SCNVector3(9.4, 3.0, 11.0), [Dressing.saffron, Dressing.cream, Dressing.teal])
    }

    /// Hung carpets on the hall, lanterns by the portal, spice sacks and palms in tubs.
    func dressTownCenterMiddleEastern() {
        guard look == .rich else { return }
        let south = Face.south(wallZ: 9.6), east = Face.east(wallX: 8.8)
        for along in [2.4, 7.8] as [CGFloat] {
            banner(south, along: along, top: 4.2, size: CGSize(width: 1.0, height: 2.4), Dressing.red)
        }
        for along in [4.6, 7.6] as [CGFloat] {
            banner(east, along: along, top: 4.2, size: CGSize(width: 1.1, height: 2.6), along < 6 ? Dressing.saffron : Dressing.indigo)
        }
        for along in [3.1, 7.1] as [CGFloat] {
            lantern(at: SCNVector3(along, 3.6, 10.0), Dressing.saffron, from: SCNVector3(along, 3.6, 9.6))
        }
        sacks(at: SCNVector3(2.0, 0, 10.7), count: 5, heaped: [Tone.brick, Dressing.saffron, Dressing.leaf])
        sacks(at: SCNVector3(9.7, 0, 7.4), count: 3, heaped: [Dressing.saffron, Tone.brick])
        for spot in [SCNVector3(4.0, 0, 10.6), SCNVector3(6.4, 0, 10.6)] {
            bush(at: spot, size: 0.7, pot: Tone.tile)
        }
    }

    /// The northern market: flowers under the upper windows, a banner, sacks and a line of pennants.
    func dressMarket() {
        guard look == .rich else { return }
        let south = Face.south(wallZ: 6.2)
        for along in [2.6, 5.2] as [CGFloat] {
            flowerBox(south, along: along, y: 3.6, Dressing.coral)
        }
        banner(.east(wallX: 7.0), along: 3.5, top: 4.3, size: CGSize(width: 0.8, height: 1.6), Dressing.red)
        sacks(at: SCNVector3(3.8, 0, 7.0), count: 4)
        bush(at: SCNVector3(7.4, 0, 1.6), size: 0.7, Dressing.white, pot: Tone.brick)
        bunting(from: SCNVector3(0.9, 4.5, 6.3), to: SCNVector3(0.5, 2.6, 7.5), [Dressing.red, Dressing.cream, Dressing.teal])
    }

    func dressMarketEastAsian() {
        guard look == .rich else { return }
        for along in [1.9, 3.9, 5.9] as [CGFloat] {
            lantern(at: SCNVector3(along, 2.3, 7.05), Dressing.red)
        }
        for deep in [2.4, 4.6] as [CGFloat] {
            lantern(at: SCNVector3(7.85, 2.3, deep), Dressing.red)
        }
        sacks(at: SCNVector3(4.0, 0, 7.1), count: 4)
        bush(at: SCNVector3(0.8, 0, 7.2), size: 0.8, RGB(0.90, 0.62, 0.68), pot: Tone.slate)
        bush(at: SCNVector3(7.4, 0, 1.2), size: 0.8, pot: Tone.slate)
    }

    func dressMarketMediterranean() {
        guard look == .rich else { return }
        bunting(from: SCNVector3(0.8, 3.1, 6.3), to: SCNVector3(0.5, 2.4, 7.5), [Dressing.saffron, Dressing.cream, Dressing.teal])
        bunting(from: SCNVector3(7.1, 3.1, 6.3), to: SCNVector3(7.5, 2.4, 7.5), [Dressing.saffron, Dressing.cream, Dressing.teal])
        sacks(at: SCNVector3(3.8, 0, 7.0), count: 4)
        bush(at: SCNVector3(7.4, 0, 1.6), size: 0.8, Dressing.coral, pot: Tone.brick)
        bush(at: SCNVector3(0.8, 0, 5.4), size: 0.7, Dressing.butter, pot: Tone.brick)
    }

    func dressMarketMiddleEastern() {
        guard look == .rich else { return }
        for deep in [2.2, 4.6] as [CGFloat] {
            banner(
                .east(wallX: 7.0),
                along: deep,
                top: 3.1,
                size: CGSize(width: 0.9, height: 1.1),
                deep < 3 ? Dressing.red : Dressing.indigo
            )
        }
        banner(.south(wallZ: 6.2), along: 3.9, top: 3.1, size: CGSize(width: 0.9, height: 0.9), Dressing.saffron)
        for along in [1.2, 6.6] as [CGFloat] {
            lantern(at: SCNVector3(along, 2.7, 6.5), Dressing.saffron, from: SCNVector3(along, 2.7, 6.1))
        }
        sacks(at: SCNVector3(3.8, 0, 7.0), count: 5, heaped: [Tone.brick, Dressing.saffron, Dressing.leaf])
    }
}
