import CityCore
import SwiftUI
import Testing
@testable import CityUI

#if canImport(AppKit)
import AppKit
#endif

// The iPhone's 44-point top row and the landscape menus beside it. Spec:
// `platform-shells` / Top row on iPhone, Menus that do not fit fold into More.

private func phone(_ width: CGFloat, _ height: CGFloat) -> HUDLayout {
    HUDLayout.make(size: CGSize(width: width, height: height), idiom: .phone)
}

/// The bar beside the rail on a landscape phone without side insets, such as an SE.
private func barWidth(_ screen: CGFloat, _ layout: HUDLayout) -> CGFloat {
    screen - 2 * layout.margin - layout.railInset
}

@MainActor
private func town(island: String = "Marrow") -> HUDViewModel {
    let summary = IslandSummary(
        id: 1, name: island, bounds: TileBoundingBox(minX: 0, minY: 0, maxX: 4, maxY: 4), stockpile: [:], capacity: [:]
    )
    let hud = HUDViewModel(money: 999_085, currentIsland: summary)
    hud.population = 248
    hud.dateText = "Autumn 1203"
    return hud
}

@Test("scenario: the top row holds no controls")
@MainActor
func theTopRowHoldsNoControls() {
    #expect(TopRowStat.shown(for: town(), typeSize: .large) == [.money, .population, .island, .date])
    #expect(TopRowStat.shown(for: HUDViewModel(), typeSize: .large) == [.money, .population])
}

@Test("scenario: large text hides the date")
@MainActor
func largeTextHidesTheDate() {
    let hud = town()
    #expect(TopRowStat.shown(for: hud, typeSize: .xxxLarge).contains(.date))
    #expect(!TopRowStat.shown(for: hud, typeSize: .accessibility1).contains(.date))
    let label = TopRowStat.spokenLabel(for: hud)
    for part in [hud.formattedMoney, "248", "Marrow", "Autumn 1203"] {
        #expect(label.contains(part), "\(label)")
    }
}

#if canImport(AppKit)
@Test("scenario: money keeps its digits", arguments: ["Marrow", "Ravenshore upon the Eastern Marches"])
@MainActor
func moneyKeepsItsDigits(island: String) {
    let hud = town(island: island)
    #expect(hud.formattedMoney(locale: Locale(identifier: "en_US")) == "$999,085")
    let session = GameSession(world: World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1))
    let layout = phone(375, 667)
    let hudWidth = 375 - 2 * layout.margin
    let bar = PhoneTopBar(
        row: StatusPillView(hud: hud, session: session, layout: layout) {},
        menus: Color.clear.frame(width: 44, height: 44)
    )
    let size = NSHostingController(rootView: bar).sizeThatFits(in: CGSize(width: hudWidth, height: 200))
    #expect(size.width <= hudWidth)
    #expect(size.height == 44)
}

@Test("the landscape row is as wide as the menus are told it is", arguments: ["Au", "Ravenshore upon the Eastern Marches"])
@MainActor
func theLandscapeRowHasAFixedWidth(island: String) {
    let session = GameSession(world: World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1))
    let layout = phone(667, 375)
    let row = StatusPillView(hud: town(island: island), session: session, layout: layout) {}
    let size = NSHostingController(rootView: row).sizeThatFits(in: CGSize(width: 587, height: 200))
    #expect(size == CGSize(width: HUDMenuRow.statusWidth, height: 44))
}

@Test("the menu buttons are 44 by 44 points on iPhone")
@MainActor
func menuButtonsAre44PointsSquare() {
    let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0))
    let root = CityRootView(session: session, pauseMenu: nil, settings: { EmptyView() })
    let layout = phone(874, 402)
    for menu in HUDMenu.allCases where root.hudMenus.contains(menu) {
        let button = root.menuButton(menu, layout: layout).environment(\.hudRoundButtonSide, HUDMenuRow.side)
        let size = NSHostingController(rootView: button).sizeThatFits(in: CGSize(width: 200, height: 200))
        #expect(size == CGSize(width: 44, height: 44), "\(menu): \(size)")
    }
    let more = NSHostingController(rootView: root.moreMenu(root.hudMenus).environment(\.hudRoundButtonSide, HUDMenuRow.side))
    #expect(more.sizeThatFits(in: CGSize(width: 200, height: 200)) == CGSize(width: 44, height: 44))
}

@Test("the upright iPhone's More carries the offer mark")
@MainActor
func thePhonesMoreCarriesTheOfferMark() {
    func picture(_ state: OrderState) -> Data? {
        let root = CityRootView(session: boardSession([order(1, state: state)]), pauseMenu: nil, settings: { EmptyView() })
        let layout = phone(375, 667)
        return ImageRenderer(content: root.phoneMenus(layout: layout, barWidth: 375).frame(width: 60, height: 60))
            .nsImage?.tiffRepresentation
    }
    #expect(picture(.accepted) == picture(.accepted), "the rendering is repeatable")
    #expect(picture(.offered) != picture(.accepted))
}
#endif

@Test("scenario: too many menus for a short phone")
func tooManyMenusForAShortPhone() {
    let free = HUDMenuRow.freeWidth(barWidth: barWidth(667, phone(667, 375)))
    let split = HUDMenuRow.split(Array(1 ... 7), width: free)
    #expect(split.row == [1, 2, 3, 4])
    #expect(split.more == [5, 6, 7])
    // Eight menus: the row and More still fit the free width.
    let eight = HUDMenuRow.split(Array(1 ... 8), width: free)
    #expect(eight.row == [1, 2, 3, 4])
    #expect(eight.more == [5, 6, 7, 8])
    let used = CGFloat(eight.row.count + 1) * (HUDMenuRow.side + HUDMenuRow.spacing) - HUDMenuRow.spacing
    #expect(used <= free)
}

@Test("scenario: enough room shows every menu")
func enoughRoomShowsEveryMenu() {
    let five = HUDMenuRow.split(Array(1 ... 5), width: HUDMenuRow.freeWidth(barWidth: barWidth(667, phone(667, 375))))
    #expect(five.row == Array(1 ... 5))
    #expect(five.more.isEmpty)
    let wide = HUDMenuRow.split(Array(1 ... 8), width: 8 * 44 + 7 * 8)
    #expect(wide.row == Array(1 ... 8))
    #expect(wide.more.isEmpty)
}

@Test("the First steps capsule's target is 44 points tall on a touch screen")
@MainActor
func theCapsulesTargetIs44PointsOnTouchScreens() {
    #expect(FirstStepsCardView.capsuleTargetHeight(layout: phone(402, 874)) == 44)
    let size = CGSize(width: 820, height: 1180)
    #expect(FirstStepsCardView.capsuleTargetHeight(layout: HUDLayout.make(size: size, idiom: .pad)) == 44)
    #expect(FirstStepsCardView.capsuleTargetHeight(layout: HUDLayout.make(size: size, idiom: .mac)) == 32)
}
