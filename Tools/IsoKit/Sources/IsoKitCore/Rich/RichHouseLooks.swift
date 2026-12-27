// Three looks per house (design.md D7): the plain name is look 1, dressed in every age; the base age
// also has `-v1` and `-v2`. Each culture sets out its own things, and a higher tier a few more.
import AppKit
import SceneKit

/// Which house a recipe id names.
struct HouseLook {
    enum Culture: CaseIterable {
        case northern, eastAsian, mediterranean, middleEastern
    }

    let culture: Culture
    let tier: Int
    let variant: Int

    init(_ id: String) {
        culture = id.contains("east-asian") ? .eastAsian : id.contains("mediterranean") ? .mediterranean
            : id.contains("middle-eastern") ? .middleEastern : .northern
        tier = id.contains("-tier2") ? 2 : id.contains("-tier3") ? 3 : 1
        variant = id.hasSuffix("-v1") ? 1 : id.hasSuffix("-v2") ? 2 : 0
    }

    static let shutters = [
        NSColor(red: 0.26, green: 0.36, blue: 0.46, alpha: 1), NSColor(red: 0.50, green: 0.24, blue: 0.16, alpha: 1)
    ]

    /// The houses that get `-v1` and `-v2`: every culture and tier of the base age.
    static let baseIDs: [String] = ["", "-tier2", "-tier3"].flatMap { tier in
        ["", "-east-asian", "-mediterranean", "-middle-eastern"].map { "building-house\(tier)\($0)" }
    }
}

extension Recipes {
    static func houseVariants(of recipes: [Recipe]) -> [Recipe] {
        recipes.filter { HouseLook.baseIDs.contains($0.id) }.flatMap { base in
            (1 ... 2).map { variant in
                Recipe(
                    id: "\(base.id)-v\(variant)", entry: base.entry, cell: base.cell, constructionFrames: 0, plot: base.plot,
                    body: base.body
                )
            }
        }
    }
}
