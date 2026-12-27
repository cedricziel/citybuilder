import CityCore
import SpriteKit

/// Culture-specific building looks. Spec: `rendering-2_5d` / Buildings
/// render in the world's culture.
extension IsoWorldScene {
    static let cultureVariantKinds: Set<BuildingKind> = [.house, .townCenter, .warehouse, .library, .marketplace]

    /// The culture variant's sprite name for a finished building, or nil
    /// when the culture has no variant for it. Northern European uses the
    /// shared names (design D3).
    static func cultureTextureName(kind: BuildingKind, houseTier: HouseTier, culture: Culture) -> String? {
        guard culture != .northernEuropean, cultureVariantKinds.contains(kind) else { return nil }
        if kind == .house, houseTier != .peasants {
            return "building-house-tier\(houseTier.rawValue)-\(culture.rawValue)"
        }
        return "building-\(kind.rawValue)-\(culture.rawValue)"
    }

    /// The classic art has one look per house. The richer set has three (`raise-building-detail` D7).
    static let shippedHouseLooks = 3

    /// The `-v<n>` sprite a finished house at `anchor` shows in place of `look` (nil is the plain
    /// peasant house), or nil for the first look or when the atlas has none. The anchor is saved with
    /// the building, so the look survives loading.
    func houseVariantName(kind: BuildingKind, state: BuildingState, look: String?, at anchor: TileCoordinate) -> String? {
        let variant = SpriteAtlas.variantIndex(coord: anchor, count: houseLooks)
        guard kind == .house, state != .constructing, variant > 0 else { return nil }
        let name = SpriteAtlas.variantAssetName(stem: look ?? "building-house", variant: variant)
        return hasSprite(name) ? name : nil
    }

    /// Candidate names for a finished house, most specific first:
    /// age+culture, age, culture (design D7 of `add-historical-ages`).
    /// The age part is omitted for Medieval, the culture part for
    /// Northern European; the shared name is the caller's fallback.
    static func houseLookNames(houseTier: HouseTier, culture: Culture, age: Age) -> [String] {
        let stem = houseTier == .peasants ? "building-house" : "building-house-tier\(houseTier.rawValue)"
        let agePart = age == .medieval ? nil : age.rawValue
        let culturePart = culture == .northernEuropean ? nil : culture.rawValue
        var names: [String] = []
        if let agePart, let culturePart { names.append("\(stem)-\(agePart)-\(culturePart)") }
        if let agePart { names.append("\(stem)-\(agePart)") }
        if let culturePart { names.append("\(stem)-\(culturePart)") }
        return names
    }

    /// The look variant's name and texture for a finished building, when
    /// the atlas has one. Houses follow age and culture; the other
    /// culture kinds follow culture only. A rival's building uses the
    /// rival's culture and age, the player's the scene's.
    func cultureTexture(
        kind: BuildingKind, state: BuildingState, houseTier: HouseTier, rival: RivalLook?
    ) -> (String, SKTexture)? {
        guard state != .constructing else { return nil }
        let culture = rival?.culture ?? culture
        let age = rival?.age ?? age
        let candidates: [String] = if kind == .house {
            Self.houseLookNames(houseTier: houseTier, culture: culture, age: age)
        } else {
            Self.cultureTextureName(kind: kind, houseTier: houseTier, culture: culture).map { [$0] } ?? []
        }
        guard let name = candidates.first(where: hasSprite) else { return nil }
        return (name, textureOrPlaceholder(named: name))
    }
}
