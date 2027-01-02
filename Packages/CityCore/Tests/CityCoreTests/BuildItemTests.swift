import Testing
@testable import CityCore

@Test("a build item costs and covers what its building or decoration does")
func aBuildItemCostsAndCoversWhatItsKindDoes() {
    let house = BuildItem.building(.house)
    #expect(house.price == BuildingCatalog.spec(for: .house).cost)
    #expect(house.footprint == BuildingCatalog.spec(for: .house).footprint)

    let fountain = BuildItem.decoration(.fountain)
    #expect(fountain.price == DecorationKind.fountain.price)
    #expect(fountain.footprint == DecorationKind.fountain.footprint)
}
