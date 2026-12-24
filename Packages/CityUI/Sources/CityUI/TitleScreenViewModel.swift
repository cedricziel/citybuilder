import CityCore
import Foundation
import os

/// Lightweight summary of a save file, surfaced through the title-
/// screen `Continue` row. Mirrors `CityPersistence.SaveMetadata` but
/// lives in CityUI so the view-model stays free of any disk dependency.
/// The app shell adapts the persistence type into this one. Spec:
/// `add-title-screen-and-new-game` / `title-screen`.
public struct SaveSummary: Sendable, Equatable {
    public let gameID: UUID
    public let writeDate: Date
    public let displayName: String

    public init(gameID: UUID, writeDate: Date, displayName: String) {
        self.gameID = gameID
        self.writeDate = writeDate
        self.displayName = displayName
    }
}

/// A Continue load that failed. `reason` carries the underlying error
/// text for the log; the player sees `title`. Spec:
/// `surface-save-load-failure` / `persistence-save-load` Requirement:
/// Failed load is visible on the title screen.
public struct SaveLoadFailure: Sendable, Equatable {
    public static var title: String {
        GameText.string("title.loadFailedTitle")
    }

    public let gameID: UUID
    public let reason: String

    public init(gameID: UUID, reason: String) {
        self.gameID = gameID
        self.reason = reason
    }
}

/// The backup a town was read from because its save was damaged.
public struct LoadedBackup: Equatable, Sendable {
    public let writtenAt: Date?
    /// Filled in by the title screen, for the card.
    var townName: String?

    public init(writtenAt: Date?) {
        self.writtenAt = writtenAt
    }
}

/// A town as opened from its save, or from `backup`.
public struct LoadedTown: Sendable {
    public let world: World
    public let backup: LoadedBackup?

    public init(world: World, backup: LoadedBackup? = nil) {
        self.world = world
        self.backup = backup
    }
}

/// Injection seam for the title-screen view-model: the app shell wires
/// a real `CityPersistence.SaveStore` adapter; tests use a fake.
public protocol SaveStoreFacade: Sendable {
    func mostRecentSave() throws -> SaveSummary?
    /// Every save, readable or not.
    func listSaves() throws -> [SaveSummary]
    func load(gameID: UUID) throws -> World
    /// `load`, saying whether the backup was read.
    func loadReportingBackup(gameID: UUID) throws -> LoadedTown
    /// An ID for a town that is about to start.
    func newTownID() -> UUID
    /// Kept for the town's first save: the save doesn't hold a scenario.
    func noteScenario(_ scenario: Scenario, for gameID: UUID)
    /// The town's details when knowing them takes no read of its save.
    func cachedDetails(gameID: UUID) -> TownDetails?
    /// What was stored about the town, whether or not its save has changed since.
    func storedDetails(gameID: UUID) -> TownDetails?
    /// The town's details, read from its save if need be: call it off the main actor.
    func readTown(gameID: UUID) -> TownReading
    /// The player's own name for a town, nil for its original one. The save
    /// is left as it is.
    func renameTown(gameID: UUID, to name: String?) throws
    /// Removes the town and every file kept for it. A game still held can't
    /// save it back.
    func deleteTown(gameID: UUID) throws
    /// The details of a town just loaded, taken from `world` if none are
    /// stored, so its save isn't read twice.
    func loadedDetails(gameID: UUID, world: World) -> TownDetails?
    /// The title is on screen, so a game still held from before ends, which saves it.
    @MainActor func endLeftoverGame()
}

public extension SaveStoreFacade {
    /// For a shell that holds no game past its views.
    @MainActor func endLeftoverGame() {}

    /// For a store that names no towns.
    func newTownID() -> UUID {
        UUID()
    }

    /// For a store that names no towns.
    func renameTown(gameID _: UUID, to _: String?) throws {}

    func loadedDetails(gameID _: UUID, world: World) -> TownDetails? {
        TownDetails(world: world)
    }

    /// For a store that deletes nothing.
    func deleteTown(gameID _: UUID) throws {
        throw CocoaError(.featureUnsupported)
    }

    /// For a store that records no origins.
    func noteScenario(_: Scenario, for _: UUID) {}

    /// For a store that keeps no details.
    func cachedDetails(gameID _: UUID) -> TownDetails? {
        nil
    }

    func storedDetails(gameID _: UUID) -> TownDetails? {
        nil
    }

    func readTown(gameID: UUID) -> TownReading {
        (try? load(gameID: gameID)).map { .ready(TownDetails(world: $0)) } ?? .unreadable(nil)
    }

    /// For a store that keeps no backups.
    func loadReportingBackup(gameID: UUID) throws -> LoadedTown {
        try LoadedTown(world: load(gameID: gameID))
    }

    /// For a store that holds one save.
    func listSaves() throws -> [SaveSummary] {
        try mostRecentSave().map { [$0] } ?? []
    }
}

/// How settling a save conflict ended. `superseded`: the iCloud copy
/// changed after the player was asked, so the player chooses again.
public enum SaveConflictResolution: Equatable, Sendable {
    case resolved
    case unreachable
    case superseded
}

/// iCloud hooks for a title screen whose saves need iCloud to survive,
/// as on Apple TV. `restoreSaves` downloads saves missing locally, runs
/// before the Continue row is read, and returns the games whose iCloud
/// copy is newer than the local one. `resolveConflict` keeps the iCloud
/// copy (true) or the local one (false), and says how that ended.
/// Spec: `icloud-sync`.
public struct TitleScreenCloudSync: Sendable {
    public let restoreSaves: @Sendable () async -> [UUID]
    public let isAccountAvailable: @Sendable () async -> Bool
    public let resolveConflict: @Sendable (UUID, Bool) async -> SaveConflictResolution

    public init(
        restoreSaves: @escaping @Sendable () async -> [UUID],
        isAccountAvailable: @escaping @Sendable () async -> Bool,
        resolveConflict: @escaping @Sendable (UUID, Bool) async -> SaveConflictResolution = { _, _ in .resolved }
    ) {
        self.restoreSaves = restoreSaves
        self.isAccountAvailable = isAccountAvailable
        self.resolveConflict = resolveConflict
    }
}

/// Closure that builds a `GameSession` from a committed world. The
/// title screen calls this when the player picks New Game or Continue,
/// so `GameSession` construction is deferred until commit (no eager
/// 10 Hz timer against a soon-to-be-discarded world).
public typealias GameSessionFactory = @MainActor (World) -> GameSession

/// View-model behind `TitleScreenView`. Owns the visible state on the
/// title screen and routes the player's choice into a `GameSession` via
/// the injected factory. Spec: `add-title-screen-and-new-game` /
/// `title-screen` Requirement: Title screen view-model surface.
@MainActor
@Observable
public final class TitleScreenViewModel {
    public private(set) var mostRecentSave: SaveSummary?
    /// "Saltmere · 1206" under Continue; nil until the town is read.
    var continueTown: String?
    /// From the first save on: a single town can be renamed there too.
    private(set) var offersSavedTowns = false
    /// Continue offers the newest town; this says whether there are more.
    private(set) var hasOtherTowns = false
    /// The Your Towns sheet while it shows.
    var savedTowns: SavedTownsModel?
    public var presentingNewGameDialog: Bool = false
    public var presentingSettings: Bool = false
    /// Chapter select while it shows. Spec: `platform-shells` / Campaigns
    /// on the title screen.
    public private(set) var chapterSelect: ChapterSelectModel?
    /// The test town, when the app shell has one.
    public var testTown: TestTownSource?
    /// True once this build is known to offer the test town.
    private(set) var offersTestTown = false
    /// The player's campaign progress, from the app shell's store.
    public let campaignProgress: CampaignProgressModel
    /// Campaigns is worth a button once a chapter can be played.
    var offersCampaigns: Bool {
        campaignProgress.hasPlayableChapter
    }

    /// Saves a game before a card leaves it. A failed save keeps the game
    /// open, as the Mac's Quit does.
    public var saveGame: (@MainActor (GameSession) throws -> Void)?
    /// The culture the player last picked for a chapter that leaves it open.
    private var pickedCulture: Culture?
    /// Set once the player has committed a world. Apps watch this to
    /// transition from the title screen to `CityRootView`.
    public private(set) var committedSession: GameSession?
    public private(set) var loadFailure: SaveLoadFailure?
    /// Shown, and never dismissible, while no iCloud account is signed in
    /// on a title screen with cloud sync.
    public private(set) var iCloudNotice: String?
    /// Games whose iCloud save is newer than the local one, waiting for
    /// the player to pick which copy to keep.
    public private(set) var saveConflicts: [UUID] = []
    /// True while iCloud saves are being restored; Continue and New Game
    /// wait for it, so neither acts on a save the restore is replacing.
    public private(set) var isPreparingCloudSaves: Bool
    /// Why the last attempt to settle the first conflict failed.
    public private(set) var saveConflictFailure: String?
    /// True while a conflict is being settled.
    public private(set) var isResolvingSaveConflict = false

    public static var saveConflictSupersededText: String {
        GameText.string("title.conflictChanged")
    }

    public static var saveConflictFailureText: String {
        GameText.string("title.cloudUnreachable")
    }

    public static var iCloudNoticeText: String {
        GameText.string("title.cloudSignIn")
    }

    private static let logger = Logger(subsystem: "com.cedricziel.citybuilder", category: "TitleScreen")

    let saveStore: SaveStoreFacade
    private let sessionFactory: GameSessionFactory
    private let cloudSync: TitleScreenCloudSync?

    public init(
        saveStore: SaveStoreFacade,
        sessionFactory: @escaping GameSessionFactory,
        cloudSync: TitleScreenCloudSync? = nil,
        campaignProgress: CampaignProgressModel = CampaignProgressModel()
    ) {
        self.campaignProgress = campaignProgress
        self.saveStore = saveStore
        self.sessionFactory = sessionFactory
        self.cloudSync = cloudSync
        self.isPreparingCloudSaves = cloudSync != nil
        refreshMostRecentSave()
    }

    /// Restores saves from iCloud, then re-reads the Continue row and the
    /// account notice. Does nothing without cloud sync.
    public func prepareCloudSaves() async {
        guard let cloudSync else { return }
        isPreparingCloudSaves = true
        saveConflicts = await cloudSync.restoreSaves()
        refreshMostRecentSave()
        isPreparingCloudSaves = false
        iCloudNotice = await cloudSync.isAccountAvailable() ? nil : Self.iCloudNoticeText
    }

    /// Settles the first pending conflict by keeping the iCloud copy or
    /// the local one, which then replaces the other. A conflict that could
    /// not be settled stays, with `saveConflictFailure` set.
    public func resolveSaveConflict(keepICloud: Bool) async {
        guard let cloudSync, let gameID = saveConflicts.first, !isResolvingSaveConflict else { return }
        isResolvingSaveConflict = true
        defer { isResolvingSaveConflict = false }
        let resolution = await cloudSync.resolveConflict(gameID, keepICloud)
        guard resolution == .resolved else {
            saveConflictFailure = resolution == .superseded ? Self.saveConflictSupersededText : Self.saveConflictFailureText
            return
        }
        saveConflictFailure = nil
        saveConflicts.removeAll { $0 == gameID }
        refreshMostRecentSave()
    }

    /// The title screen came on screen. A game left behind, as by the Mac's
    /// closed window, is saved before the saves are read.
    public func titleAppeared() {
        guard committedSession == nil else { return }
        saveStore.endLeftoverGame()
        refreshMostRecentSave()
    }

    /// Re-query the facade — useful after returning from the game to
    /// the title screen, so a freshly-written save shows up.
    public func refreshMostRecentSave() {
        mostRecentSave = (try? saveStore.mostRecentSave()) ?? nil
        let towns = (try? saveStore.listSaves().count) ?? 0
        offersSavedTowns = towns >= 1
        hasOtherTowns = towns >= 2
        continueTown = cachedContinueTown()
    }

    public func continueRequested() {
        UISounds.play(.tap)
        guard !isPreparingCloudSaves, let summary = mostRecentSave else { return }
        loadFailure = open(gameID: summary.gameID)
    }

    /// Opens a save as the town it is, so saving writes back to it. Returns
    /// why it could not be loaded.
    func open(gameID: UUID) -> SaveLoadFailure? {
        let town: LoadedTown
        do {
            town = try saveStore.loadReportingBackup(gameID: gameID)
        } catch {
            let failure = SaveLoadFailure(gameID: gameID, reason: String(describing: error))
            Self.logger.error(
                "Failed to load save \(failure.gameID, privacy: .public): \(failure.reason, privacy: .public)"
            )
            return failure
        }
        var backup = town.backup
        backup?.townName = townName(gameID: gameID, loaded: town.world)
        commit(world: town.world, gameID: gameID, backup: backup)
        return nil
    }

    /// With other towns saved, it points to them: Continue only offers the newest.
    var loadFailureMessage: String {
        GameText.string(hasOtherTowns ? "title.loadFailedOtherTowns" : "title.loadFailed")
    }

    public func dismissLoadFailure() {
        loadFailure = nil
    }

    func savedTownsRequested() {
        UISounds.play(.tap)
        guard !isPreparingCloudSaves else { return }
        loadFailure = nil
        savedTowns = SavedTownsModel(
            saves: (try? saveStore.listSaves()) ?? [],
            saveStore: saveStore,
            progress: campaignProgress,
            renamed: { [weak self] in self?.refreshContinueTown() },
            deleted: { [weak self] in self?.townDeleted() },
            open: { [weak self] gameID in self?.open(gameID: gameID) }
        )
    }

    public func newGameRequested() {
        UISounds.play(.tap)
        guard !isPreparingCloudSaves else { return }
        loadFailure = nil
        presentingNewGameDialog = true
    }

    public func campaignsRequested() {
        UISounds.play(.tap)
        guard !isPreparingCloudSaves else { return }
        loadFailure = nil
        chapterSelect = ChapterSelectModel(progress: campaignProgress)
    }

    public func dismissCampaigns() {
        chapterSelect = nil
    }

    /// Starts `chapter` on `world` and shows its intro card. `pickedCulture`
    /// is the player's pick, kept for later chapters that leave it open.
    public func startChapter(_ chapter: Chapter, world: World, pickedCulture: Culture? = nil) {
        if let pickedCulture { self.pickedCulture = pickedCulture }
        chapterSelect = nil
        commit(world: world, isNewGame: true)
        committedSession?.chapter = chapter
        committedSession?.showChapterIntro()
    }

    /// A card's action: the next chapter or a retry at the same difficulty
    /// and culture, or chapter select.
    func perform(_ action: ChapterAction, from session: GameSession) {
        switch action {
        case let .start(chapter):
            guard saveBeforeLeaving(session) else { return }
            restart(chapter, like: session.world, culture: pickedCulture ?? session.world.culture)
        case .retry:
            if let chapter = session.currentChapter { restart(chapter, like: session.world, culture: session.world.culture) }
        case .backToChapters:
            guard saveBeforeLeaving(session) else { return }
            returnToTitle()
            campaignsRequested()
        }
    }

    /// Saves a game a card is about to leave; a lost town keeps its last live
    /// save. On failure the game stays open and says why.
    private func saveBeforeLeaving(_ session: GameSession) -> Bool {
        do {
            if !session.world.isLost { try saveGame?(session) }
            return true
        } catch {
            session.noteSaveFailure(error)
            return false
        }
    }

    /// `culture` applies only when the chapter leaves the culture open.
    private func restart(_ chapter: Chapter, like world: World, culture: Culture) {
        let difficulty = chapter.difficulty(preferring: world.difficulty)
        startChapter(chapter, world: World.newGame(chapter: chapter, difficulty: difficulty, culture: culture))
    }

    /// Asks whether this build offers the test town.
    func checkTestTown() async {
        offersTestTown = await testTown?.isOffered() ?? false
    }

    func openTestTown() {
        guard offersTestTown, !isPreparingCloudSaves, let testTown else { return }
        do {
            var world = try testTown.load()
            world.camera = Camera.overTown(of: world) ?? world.camera
            presentingSettings = false
            commit(world: world, isScratch: true)
            // Nobody needs a guide in a test town, and its card would squeeze the reading.
            committedSession?.hideFirstSteps()
        } catch {
            Self.logger.error("Failed to load the test town: \(String(describing: error), privacy: .public)")
        }
    }

    public func settingsRequested() {
        UISounds.play(.tap)
        presentingSettings = true
    }

    /// With `-uiTestStartGame` (Debug only) the game starts without the title: the app's session
    /// factory swaps in the seed the other flags ask for.
    public func startGameIfRequested(arguments: [String]) {
        guard committedSession == nil, UITestSeed.startsGame(fromArguments: arguments) else { return }
        commit(world: World.newGame(layout: .singleIsland, seed: 0))
        if UITestSeed.opensStocks(fromArguments: arguments) {
            committedSession?.hud.toggleStocksTray()
        }
        if UITestSeed.opensOrders(fromArguments: arguments) {
            committedSession?.isOrdersPresented = true
        }
        if UITestSeed.opensStatistics(fromArguments: arguments) {
            committedSession?.isStatisticsPresented = true
            committedSession?.statisticsTab = UITestSeed.statisticsTab(fromArguments: arguments)
        }
        committedSession?.applyTestTool(fromArguments: arguments)
    }

    /// Only opening a save passes `gameID`; every other commit is a new town.
    /// A scratch game is never saved and takes no part in campaign progress.
    public func commit(
        world: World, isNewGame: Bool = false, gameID: UUID? = nil, isScratch: Bool = false, backup: LoadedBackup? = nil,
        scenario: Scenario? = nil
    ) {
        // End the old game before the factory starts the new one's sounds.
        committedSession?.end()
        let session = sessionFactory(world)
        let townID = gameID ?? saveStore.newTownID()
        session.gameID = townID
        if let scenario { saveStore.noteScenario(scenario, for: townID) }
        if let backup {
            session.backupCard = GameSession.backupCard(writtenAt: backup.writtenAt, town: backup.townName)
        }
        session.offersPinchHint = isNewGame
        session.isScratch = isScratch
        if !isScratch {
            session.campaignProgress = campaignProgress
            session.onChapterAction = { [weak self, weak session] action in
                guard let self, let session else { return }
                perform(action, from: session)
            }
        }
        // A chapter save from before its first tick still owes the intro.
        if world.chapterRules.chapterID != nil, world.tickCount == 0 {
            session.showChapterIntro()
        }
        presentingNewGameDialog = false
        savedTowns = nil
        committedSession = session
    }

    /// Tear down the active session reference and rebuild the title
    /// view. The pause-menu auto-save runs *before* this is invoked
    /// (per `add-game-pause-menu` Requirement: Quit to Title
    /// auto-saves), so refreshing `mostRecentSave` here surfaces that
    /// save in the `Continue` row immediately. Spec:
    /// `wire-quit-to-title` / `title-screen` Requirement: Return-to-
    /// title transition.
    public func returnToTitle() {
        committedSession?.end()
        committedSession = nil
        refreshMostRecentSave()
    }
}
