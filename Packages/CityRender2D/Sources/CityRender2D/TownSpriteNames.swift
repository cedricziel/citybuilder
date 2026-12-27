import CityCore

extension IsoWorldScene {
    /// Every sprite the town's buildings are drawn with, by day and with their windows lit, each once.
    func townSpriteNames(in snapshot: WorldSnapshot) -> [String] {
        let specs = SnapshotReconciler.buildingSprites(
            in: snapshot,
            xRange: 0 ... max(0, snapshot.mapWidth - 1),
            yRange: 0 ... max(0, snapshot.mapHeight - 1),
            roadLinks: roadLinks(for: snapshot)
        )
        var names = Set<String>()
        for spec in specs {
            let building = spriteNames(for: spec)
            names.formUnion(building.all)
            guard let kind = Self.windowedKind(of: spec) else { continue }
            let id = snapshot.occupiedTiles[spec.coord]
            if let lights = lightsTextureName(kept: building.kept, kind: kind, id: id) {
                names.insert(lights)
            }
        }
        return names.sorted()
    }
}
