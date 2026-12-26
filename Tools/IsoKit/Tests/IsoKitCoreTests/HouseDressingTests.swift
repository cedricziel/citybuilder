import SceneKit
import Testing
@testable import IsoKitCore

/// Where dressing fits, change `raise-building-detail` (design D7).
@Suite("House dressing")
struct HouseDressingTests {
    @Test("a triangle in front of a pane covers it; one below it does not")
    func coveringAPane() {
        let pane = Pane(south: true, plane: 5, along: 2 ... 3, height: 2 ... 3)
        let way = HouseSite.toViewer
        func sheet(_ low: CGFloat, _ high: CGFloat) -> [SCNVector3] {
            let shift = way * (1 / way.z)
            let corners = [(1.5, low), (3.5, low), (3.5, high), (1.5, low), (3.5, high), (1.5, high)]
            return corners.map { SCNVector3($0.0, $0.1, 5) + shift }
        }
        #expect(HouseSite.covers(sheet(1.5, 3.5), pane))
        #expect(!HouseSite.covers(sheet(0, 1), pane))
    }
}
