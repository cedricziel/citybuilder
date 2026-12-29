public extension World {
    /// Whether something stands on `tile`. Every rule that asks for a free tile asks here.
    /// Spec: `add-decorations` D2.
    func isTaken(_ tile: TileCoordinate) -> Bool {
        occupiedTiles[tile] != nil
    }
}
