import CoreGraphics
import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / The menu hides and shows the guide, A banner ends the first steps, The guide
// folds into its capsule (openspec/changes/keep-first-steps).

/// Four of the five steps met; a sale at the market meets the last.
private func almostDone() -> World {
    var world = town([.farm, .lumberjackHut, .sawmill])
    addHousesOnRoad(3, in: &world)
    return world
}

@MainActor
private func session(_ world: World, flags: MemoryFlags = MemoryFlags()) -> GameSession {
    let session = GameSession(world: world)
    session.firstStepsFlags = flags
    return session
}

@MainActor
@Test("scenario: hiding the guide is kept on the device")
func hidingTheGuideIsKept() {
    let flags = MemoryFlags()
    let first = session(town([]), flags: flags)
    #expect(first.firstStepsMenu == .hide)
    first.chooseFirstStepsMenu()
    #expect(first.guideCard == nil)
    #expect(first.firstStepsMenu == .show)
    #expect(session(town([]), flags: flags).guideCard == nil, "also after the app starts again")
}

@MainActor
@Test("scenario: the menu brings the guide back")
func theMenuBringsTheGuideBack() throws {
    let session = session(town([.farm, .lumberjackHut, .sawmill]))
    session.chooseFirstStepsMenu()
    session.chooseFirstStepsMenu()
    let guide = try #require(session.firstStepsGuide)
    #expect(guide.metCount == 2)
    #expect(session.hud.isFirstStepsExpanded, "the card opens")
    #expect(!session.firstStepsFlags.flag(forKey: GameSession.firstStepsHiddenKey))
}

@MainActor
@Test("The UI tests' launch flag hides the guide and leaves the setting alone")
func theLaunchFlagKeepsNoSetting() {
    let flags = MemoryFlags()
    let session = session(town([]), flags: flags)
    session.hideFirstSteps()
    #expect(session.guideCard == nil)
    #expect(!flags.flag(forKey: GameSession.firstStepsHiddenKey))
}

@MainActor
@Test("scenario: the last step is met")
func theLastStepShowsABanner() {
    let session = session(almostDone())
    #expect(session.firstStepsGuide?.metCount == 4)
    session.world.market.record(5, of: .planks, .sold)
    session.refreshFirstSteps()
    #expect(session.firstStepsGuide == nil)
    #expect(session.banner?.title == "First steps done")
    #expect(session.banner?.description == "You know the basics. Your next goal is up here.")
}

@MainActor
@Test("scenario: nothing to show once all steps are met")
func nothingToShowOnceMet() {
    var world = almostDone()
    world.market.record(5, of: .planks, .sold)
    // The entry is the next goal's from here on; in the last age there is none.
    #expect(session(world).firstStepsMenu == .hideGoal)
    world.age = .modern
    #expect(session(world).firstStepsMenu == nil)
}

@MainActor
@Test("scenario: a loaded town knows the basics")
func aLoadedTownShowsNoBanner() {
    var world = almostDone()
    world.market.record(5, of: .planks, .sold)
    let session = session(world)
    #expect(session.firstStepsGuide == nil)
    #expect(session.guideCard?.title == "Next goal: Merchants")
    #expect(session.banner == nil)
}

@MainActor
@Test("A hidden guide ends without a banner")
func aHiddenGuideEndsQuietly() {
    let session = session(almostDone())
    session.chooseFirstStepsMenu()
    session.world.market.record(5, of: .planks, .sold)
    session.refreshFirstSteps()
    #expect(session.banner == nil)
    #expect(session.guideCard == nil)
    #expect(session.firstStepsMenu == .showGoal)
}

@MainActor
@Test("The menu closes Set sail, and First steps takes its place again")
func theMenuClosesSetSail() {
    let town = PortTown.islandGame()
    town.session.showSailingSteps()
    #expect(town.session.firstStepsMenu == .hideSailing)
    town.session.chooseFirstStepsMenu()
    #expect(town.session.sailingCard == nil)
}

@MainActor
@Test("The menu names what it does, in English and German")
func theMenuIsNamed() {
    let entries: [FirstStepsMenu] = [.show, .hide, .hideSailing]
    #expect(entries.map(\.title) == ["Show First Steps", "Hide First Steps", "Hide Set Sail"])
    Language.$scoped.withValue(.de) {
        #expect(entries.map(\.title) == ["Erste Schritte zeigen", "Erste Schritte ausblenden", "Segel setzen ausblenden"])
    }
}

@Test("The guide's line stands after the minimap's in the menus")
func theGuideFollowsTheMinimap() {
    let menus = HUDMenu.allCases
    #expect(menus.firstIndex(of: .firstSteps) == menus.firstIndex(of: .minimap).map { $0 + 1 })
}

@MainActor
@Test("scenario: the card folds on a wide screen")
func theCardFoldsOnAWideScreen() {
    let session = session(town([]))
    let pad = HUDLayout.make(size: CGSize(width: 1180, height: 820), idiom: .pad)
    #expect(!session.hudLayout(pad, showsBoard: false).collapsesFirstSteps, "the card starts open")
    session.hud.foldFirstSteps()
    #expect(session.hudLayout(pad, showsBoard: false).collapsesFirstSteps)
    #expect(!session.hud.isFirstStepsExpanded)
    session.expandFirstSteps()
    #expect(!session.hudLayout(pad, showsBoard: false).collapsesFirstSteps)
}

@Test("scenario: the first fold shows where the guide went")
func theFoldGoesTowardTheCapsule() {
    #expect(PanelMotion.style(.fold, reduceMotion: false) == .fold)
    #expect(PanelMotion.duration(reduceMotion: false) == 0.3)
}

@MainActor
@Test("scenario: the corner button folds the card")
func theCornerButtonFolds() {
    let session = session(town([]))
    let phone = HUDLayout.make(size: CGSize(width: 402, height: 874), idiom: .phone)
    session.expandFirstSteps()
    #expect(!phone.showsGuideCapsule(session.hud))
    session.hud.foldFirstSteps()
    #expect(phone.showsGuideCapsule(session.hud))
    #expect(session.guideCard?.collapsedText == "First steps 0/5")
    #expect(FirstStepsCardView.foldTarget >= 44)
}

@Test("scenario: folding under reduce motion")
func foldingFadesUnderReduceMotion() {
    #expect(PanelMotion.style(.fold, reduceMotion: true) == .fade)
    #expect(PanelMotion.duration(reduceMotion: true) == 0.15)
}
