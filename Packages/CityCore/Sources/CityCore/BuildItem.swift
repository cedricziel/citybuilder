/// What the player can pick and put on the map: a building, or a decoration.
public enum BuildItem: Hashable, Sendable {
    case building(BuildingKind)
    case decoration(DecorationKind)

    public var price: Int64 {
        switch self {
        case let .building(kind): BuildingCatalog.spec(for: kind).cost
        case let .decoration(kind): kind.price
        }
    }

    public var footprint: Footprint {
        switch self {
        case let .building(kind): BuildingCatalog.spec(for: kind).footprint
        case let .decoration(kind): kind.footprint
        }
    }
}
