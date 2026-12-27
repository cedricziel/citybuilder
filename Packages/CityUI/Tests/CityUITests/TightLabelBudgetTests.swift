import CityCore
import CoreText
import Foundation
import Testing
@testable import CityUI
#if canImport(AppKit)
import AppKit

private typealias PlatformFont = NSFont
#else
import UIKit

private typealias PlatformFont = UIFont
#endif

/// Spec: `localization` / A pseudo-locale exposes long and bypassed strings
/// ("Tight labels fit in German", "Tight labels fit in the pseudo-locale");
/// design D11 of `add-localization`. Each label is measured with CoreText at
/// the font the HUD draws it in. Text styles use their iOS sizes at the
/// default type size (the HUD clamps Dynamic Type). Widths are the narrowest
/// device the label shows on: a 375-point phone in portrait unless the entry
/// says otherwise. Apple TV's orders entry has no label (#305).
struct TightLabelBudgetTests {
    struct Font: Sendable {
        /// Made once and held: AppKit hands back no font from `monospacedSystemFont` while
        /// another thread lets go of the last one of that size and weight.
        fileprivate nonisolated(unsafe) let platformFont: PlatformFont

        fileprivate init(size: CGFloat, weight: PlatformFont.Weight = .regular, isMonospaced: Bool = false) {
            platformFont = isMonospaced
                ? .monospacedSystemFont(ofSize: size, weight: weight)
                : .systemFont(ofSize: size, weight: weight)
        }

        static let caption = Font(size: 12, weight: .semibold)
        static let caption2 = Font(size: 11)
        static let subheadline = Font(size: 15, weight: .semibold)
        static let body = Font(size: 17)
        /// The tool strip's price and its chips' counts, both monospaced.
        static let price = Font(size: 15, weight: .medium, isMonospaced: true)
        static let chipCount = Font(size: 12, weight: .semibold, isMonospaced: true)
        static let title2 = Font(size: 22, weight: .semibold)
    }

    struct TightLabel: Sendable, CustomTestStringConvertible {
        let name: String
        let font: Font
        /// The points the text has: the view's width less its padding,
        /// glyphs and neighbours.
        let width: CGFloat
        /// The view's `minimumScaleFactor`; 1 where the text never shrinks.
        var minimumScale: CGFloat = 1
        /// The issue tracking the label's pseudo overflow. German has no such escape.
        var pseudoIssue: Int?
        let texts: @Sendable (Language) -> [String]

        var testDescription: String {
            name
        }
    }

    /// The phone the HUD is narrowest on, less the HUD's margins of 8.
    static let phoneHUDWidth: CGFloat = 375 - 2 * 8

    /// The strip's room for its content on a 375-point phone: less the HUD's margins and its own padding.
    static let toolStripContent = phoneHUDWidth - ToolStripArrangement.leading - ToolStripArrangement.trailing

    /// The name's room without chips: less the sprite, the cancel button and two gaps.
    static let toolStripWidth = toolStripContent
        - ToolStripArrangement.artWidth - ToolStripArrangement.cancelWidth - 2 * ToolStripArrangement.spacing

    /// The tool strip title's " · $cost", drawn monospaced after the name.
    static let costSuffixWidth = width(
        of: " · $\(BuildPalette.kinds.map { BuildingCatalog.spec(for: $0).cost }.max() ?? 0)",
        in: Font.price.platformFont
    )

    static func strings(_ keys: String..., in language: Language) -> [String] {
        keys.map { GameText.string($0, in: language) }
    }

    static let labels: [TightLabel] = [
        // A dock item is 64 points on a phone; the iPad rail is 76 less its padding of 4.
        TightLabel(name: "build rail item", font: Font(size: 11, weight: .medium), width: 64, minimumScale: 0.7) { language in
            strings("build.category.town", "build.category.gather", "build.category.craft", "build.road", "tool.demolish", in: language)
        },
        // A phone's tile is 78 points less 4 a side; a locked tile also shows its lock (9-point glyph, 3 spacing).
        TightLabel(
            name: "build drawer tile", font: Font(size: 11, weight: .semibold), width: 78 - 8 - 12, minimumScale: 0.7, pseudoIssue: 365
        ) { language in
            BuildPalette.kinds.map { GameText.string($0.nameKey, in: language) }
        },
        TightLabel(name: "tool strip title", font: .subheadline, width: toolStripWidth - costSuffixWidth) { language in
            BuildPalette.kinds.map { GameText.string($0.nameKey, in: language) } + strings("tool.demolish", in: language)
        },
        TightLabel(name: "tool strip hint", font: .caption2, width: toolStripWidth, pseudoIssue: 365) { language in
            let road = GameText.inSentence(GameText.string(BuildingKind.road.nameKey, in: language), in: language)
            let short = GameText.string("tool.positionPlace.short", in: language)
            return strings("tool.demolishHint.tap", "tool.positionPlace", in: language)
                + [GameText.string("tool.dragPlace.tap", road, in: language)]
                + ["aoe.trees", "aoe.grass"].map { "\(short) · \(GameText.string($0, 18, in: language))" }
        },
        // The sheet is at least 320 wide; a row pads 24 outside and 12 inside, its icon takes 20 and a gap of 10.
        TightLabel(name: "pause menu action", font: .body, width: 320 - 48 - 24 - 30) { language in
            strings("pause.resume", "pause.saveGame", "common.settings", "pause.quitToTitle", "common.quit", in: language)
        },
        TightLabel(name: "pause menu title", font: .title2, width: 320) { language in
            strings("pause.title", in: language)
        },
        // Beside the first-steps card the chip drops to its glyph where the words don't fit (#364); once
        // the card is gone the words must fit the HUD, less the glyph (18), a gap of 6 and padding of 4 and 10.
        TightLabel(name: "event chip", font: .caption, width: phoneHUDWidth - 38) { language in
            Season.allCases.flatMap { season in
                let name = GameText.string(season.nameKey, in: language)
                return ["chip.fireRisk", "chip.fireSeason", "chip.blight", "chip.fever", "chip.festival"]
                    .map { GameText.string($0, name, in: language) }
            } + [GameText.string("chip.fireBurning", 12, in: language)]
        },
        // #308. Where the fee button can't share the row with Details, it has an iPad callout's
        // footer row of its own: the callout's width less its padding.
        TightLabel(
            name: "inspector fee button",
            font: .caption,
            width: InspectorCalloutLayout.width(for: .pad) - 2 * InspectorCalloutLayout.padding.width
        ) { language in
            let fee = BuildingKind.allCases.map { World.clearingFee(of: $0) }.max() ?? 0
            let money = HUDViewModel.formatMoney(fee, locale: language.locale)
            return ["inspector.clearRuins", "inspector.pullDown"].map { GameText.string($0, money, in: language) }
        }
    ]

    @Test("a monospaced font is there while other tests let go of theirs")
    func monospacedFontsAreThere() async {
        let missing = await withTaskGroup(of: Int.self) { group in
            for _ in 0 ..< 4 {
                group.addTask {
                    (0 ..< 10000).count { _ in
                        autoreleasepool { unsafeBitCast(Font.chipCount.platformFont, to: UInt.self) == 0 }
                    }
                }
            }
            return await group.reduce(0, +)
        }
        #expect(missing == 0)
    }

    @Test("scenario: the strip shows name and price whole at 375 points", arguments: [Language.de, .en])
    func stripShowsNameAndPriceWhole(language: Language) {
        let name = Font.subheadline.platformFont
        let price = Font.price.platformFont
        let count = Font.chipCount.platformFont
        for kind in BuildPalette.kinds {
            let spec = BuildingCatalog.spec(for: kind)
            guard !spec.materialCost.isEmpty else { continue }
            let title = Self.width(of: GameText.string(kind.nameKey, in: language), in: name)
                + Self.width(of: " · $\(spec.cost)", in: price)
            // Icon, gap and count per material, spaced apart.
            let spacing = ToolStripArrangement.spacing
            let chips = spec.materialCost.values.reduce(-spacing) {
                $0 + spacing + GoodChipView.iconWidth + GoodChipView.iconGap + Self.width(of: "999999/\($1)", in: count)
            }
            let plan = ToolStripArrangement.plan(available: Self.toolStripContent, title: title, hint: 250, chips: chips)
            #expect(plan.textWidth >= title, "\(kind) in \(language): \(title) points in \(plan.textWidth)")
            if plan.isStacked { #expect(chips <= Self.toolStripContent, "\(kind): chips \(chips) points wide") }
        }
    }

    @Test("one short chip stays beside the name, two take their own row")
    func stripRows() {
        func plan(chips: CGFloat) -> ToolStripArrangement.Plan {
            ToolStripArrangement.plan(available: 343, title: 85, hint: 80, chips: chips)
        }
        #expect(!plan(chips: 78).isStacked)
        #expect(plan(chips: 166).isStacked)
    }

    #if canImport(AppKit)
    @Test("scenario: one material stays on one row on a small iPhone held sideways", arguments: [Language.de, .en])
    func oneMaterialKeepsOneRowSideways(language: Language) {
        // The minimap is off by default on iPhone.
        let row = LandscapePhone.se.rowWidth
        let content = row - ToolStripArrangement.leading - ToolStripArrangement.trailing
        for kind in BuildPalette.kinds {
            let spec = BuildingCatalog.spec(for: kind)
            guard spec.materialCost.count == 1, let count = spec.materialCost.values.first else { continue }
            let title = Self.width(of: GameText.string(kind.nameKey, in: language), in: Font.subheadline.platformFont)
                + Self.width(of: " · $\(spec.cost)", in: Font.price.platformFont)
            let chip = GoodChipView.iconWidth + GoodChipView.iconGap
                + Self.width(of: "999999/\(count)", in: Font.chipCount.platformFont)
            let plan = ToolStripArrangement.plan(available: content, title: title, hint: 250, chips: chip)
            #expect(!plan.isStacked, "\(kind) in \(language): \(title) points in \(content)")
        }
    }
    #endif

    #if canImport(AppKit)
    @Test("scenario: name and price fit the narrowest row of a small iPhone held sideways", arguments: [Language.de, .en])
    @MainActor
    func nameAndPriceFitTheNarrowestRow(language: Language) {
        let phone = LandscapePhone.se
        // The build tray beside the rail and the minimap on take their share.
        let row = phone.rowWidth - 8 - MinimapLayout.cardSize(for: phone.layout).width
            - BuildTrayLayout.columnInset(layout: phone.layout, isOpen: true, screenWidth: phone.size.width)
        let content = row - ToolStripArrangement.leading - ToolStripArrangement.trailing
        for kind in BuildPalette.kinds {
            let spec = BuildingCatalog.spec(for: kind)
            let title = Self.width(of: GameText.string(kind.nameKey, in: language), in: Font.subheadline.platformFont)
                + Self.width(of: " · $\(spec.cost)", in: Font.price.platformFont)
            let plan = ToolStripArrangement.plan(available: content, title: title, hint: 250, chips: 90)
            #expect(plan.textWidth >= title, "\(kind) in \(language): \(title) points in \(content)")
        }
    }
    #endif

    @Test("scenario: tight labels fit in German", arguments: labels)
    func germanFits(_ label: TightLabel) {
        Self.expectFits(label, in: .de)
    }

    @Test("scenario: tight labels fit in the pseudo-locale", arguments: labels)
    func pseudoFits(_ label: TightLabel) {
        Self.expectFits(label, in: .pseudo, knownIssue: label.pseudoIssue)
    }

    @Test("English fits every budget, so no budget starts out wrong", arguments: labels)
    func englishFits(_ label: TightLabel) {
        Self.expectFits(label, in: .en)
    }

    static func expectFits(_ label: TightLabel, in language: Language, knownIssue: Int? = nil) {
        let font = label.font.platformFont
        let check = {
            for text in label.texts(language) {
                let needed = width(of: text, in: font) * label.minimumScale
                #expect(needed <= label.width, "\(label.name): “\(text)” needs \(Int(needed.rounded(.up))) of \(Int(label.width)) points")
            }
        }
        if let knownIssue {
            withKnownIssue("#\(knownIssue)", check)
        } else {
            check()
        }
    }

    fileprivate static func width(of text: String, in font: PlatformFont) -> CGFloat {
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attributed), nil, nil, nil))
    }
}

/// #308: the iPad inspector's footer. It holds Details (or Less) and the demolish
/// button in one row of the callout's width less its padding, 8 points apart.
extension TightLabelBudgetTests {
    static let padFooterWidth = InspectorCalloutLayout.width(for: .pad) - 2 * InspectorCalloutLayout.padding.width

    static func footerRowWidth(demolish: String, in language: Language) -> CGFloat {
        let font = Font.caption.platformFont
        func measure(_ key: String) -> CGFloat {
            width(of: GameText.string(key, in: language), in: font)
        }
        let toggle = max(measure("inspector.details"), measure("inspector.less"))
        return toggle + width(of: demolish, in: font) + 2 * 8
    }

    static func feeTitles(in language: Language) -> [String] {
        let fee = BuildingKind.allCases.map { World.clearingFee(of: $0) }.max() ?? 0
        let money = HUDViewModel.formatMoney(fee, locale: language.locale)
        return ["inspector.clearRuins", "inspector.pullDown"].map { GameText.string($0, money, in: language) }
    }

    @Test("iPad: Details and a free Demolish share one footer row", arguments: [Language.en, .de])
    func padFooterPlainDemolishSharesTheRow(_ language: Language) {
        let needed = Self.footerRowWidth(demolish: GameText.string("tool.demolish", in: language), in: language)
        #expect(needed <= Self.padFooterWidth, "the row needs \(Int(needed.rounded(.up))) of \(Int(Self.padFooterWidth)) points")
    }

    /// Ruins have no Details, so only a burning building's fee stands beside it.
    @Test("iPad: Details and the Pull down fee share one footer row", arguments: [Language.en, .de])
    func padFooterPullDownSharesTheRow(_ language: Language) throws {
        let title = try #require(Self.feeTitles(in: language).last)
        let needed = Self.footerRowWidth(demolish: title, in: language)
        #expect(needed <= Self.padFooterWidth, "the row needs \(Int(needed.rounded(.up))) of \(Int(Self.padFooterWidth)) points")
    }
}
