import CityCore
import CityRender2D
import Foundation

/// The kinds the player may place. World-gen seeds the town center for
/// free and fire leaves ruins, so neither is offered, and held kinds wait
/// for their mechanics.
public enum BuildPalette {
    /// Drawn, but not offered yet, while their mechanics wait. Empty now
    /// that the granary is drawn last (`add-event-counterplay` task 5.2).
    public static let held: Set<BuildingKind> = []

    public static let kinds = BuildingKind.allCases.filter {
        $0 != .townCenter && $0 != .ruins && !held.contains($0)
    }

    /// Palette kinds minus hidden ones (obsolete or other-culture buildings).
    /// Spec: `platform-shells` / Palette hides obsolete buildings.
    public static func visibleKinds(isHidden: (BuildingKind) -> Bool) -> [BuildingKind] {
        kinds.filter { !isHidden($0) }
    }
}

/// The build rail's drawers: three of buildings and one of decorations. Spec: `platform-shells` / Build categories,
/// rail and drawers.
public enum BuildCategory: String, CaseIterable, Hashable, Sendable {
    case town
    case gather
    case craft
    case decor

    public var label: String {
        switch self {
        case .town: GameText.string("build.category.town")
        case .gather: GameText.string("build.category.gather")
        case .craft: GameText.string("build.category.craft")
        case .decor: GameText.string("build.category.decor")
        }
    }

    public var hotkey: Character {
        switch self {
        case .town: "1"
        case .gather: "2"
        case .craft: "3"
        case .decor: "4"
        }
    }

    /// What stands for the category on the rail and the iPhone's bar.
    public var representative: BuildItem {
        switch self {
        case .town: .building(.house)
        case .gather: .building(.lumberjackHut)
        case .craft: .building(.sawmill)
        case .decor: .decoration(.tree)
        }
    }

    /// Nil for the road, which has its own rail item, and the town center,
    /// which is never offered.
    public static func of(_ kind: BuildingKind) -> BuildCategory? {
        kind.category.flatMap(BuildCategory.init(rawValue:))
    }

    public static func of(_ item: BuildItem) -> BuildCategory? {
        switch item {
        case let .building(kind): of(kind)
        case .decoration: .decor
        }
    }

    /// The category's buildings; none for Decor.
    public static func kinds(in category: BuildCategory, isHidden: (BuildingKind) -> Bool) -> [BuildingKind] {
        BuildPalette.visibleKinds(isHidden: isHidden).filter { of($0) == category }
    }

    /// Everything the category offers, in the order shown. Decorations are never hidden.
    public static func items(in category: BuildCategory, isHidden: (BuildingKind) -> Bool) -> [BuildItem] {
        category == .decor
            ? DecorationKind.allCases.map(BuildItem.decoration)
            : kinds(in: category, isHidden: isHidden).map(BuildItem.building)
    }
}

/// Which drawer is open, or on iPhone where the build tray is. Picking a drawer's kind closes it;
/// picking a tray's kind leaves the tray open.
public struct BuildRailModel: Equatable, Sendable {
    public static let roadHotkey: Character = "r"
    public static let demolishHotkey: Character = "x"

    public private(set) var openDrawer: BuildCategory?
    /// The tray's tile at its leading edge: where it is scrolled to, and whose category it highlights.
    public var leadingTile: BuildItem?
    /// The tray was closed when the bar's picture opened it, so leaving without a pick closes it.
    private var openedForChoosing = false

    public init() {}

    @MainActor
    public mutating func toggle(_ category: BuildCategory) {
        openDrawer = openDrawer == category ? nil : category
        UISounds.play(openDrawer == nil ? .close : .open)
    }

    public mutating func close() {
        openDrawer = nil
    }

    @MainActor
    public mutating func arm(_ kind: BuildingKind, in session: GameSession, keepsOpen: Bool = false) {
        arm(.building(kind), in: session, keepsOpen: keepsOpen)
    }

    @MainActor
    public mutating func arm(_ item: BuildItem, in session: GameSession, keepsOpen: Bool = false) {
        if let kind = item.building, session.isLocked(kind) { return }
        if session.isChoosingBuilding {
            openedForChoosing = false
            session.changePendingBuilding(to: item)
        } else if session.selectedTool != item.tool {
            // Setting the tool again would drop a pending building.
            session.selectTool(item.tool)
        }
        if !keepsOpen { close() }
    }

    /// Build or a category button on iPhone: it opens the tray at the category, or scrolls it back
    /// to the category's first tile. Done closes it.
    @MainActor
    public mutating func showTray(at category: BuildCategory, in session: GameSession) {
        // Behind the tray, an armed Road or Demolish would act on the next map tap unseen.
        if session.selectedTool == .demolish || session.selectedTool == .place(.road) { session.clearTool() }
        if openDrawer == nil { UISounds.play(.open) }
        openTray(at: category, in: session)
    }

    /// A resized iPad window turns its open drawer into the tray at the same category. An armed Road
    /// or Demolish stays and the drawer closes instead: behind the tray it would act unseen.
    @MainActor
    public mutating func turnDrawerIntoTray(in session: GameSession) {
        guard let openDrawer else { return }
        if session.selectedTool == .demolish || session.selectedTool == .place(.road) {
            close()
        } else {
            openTray(at: openDrawer, in: session)
        }
    }

    /// And back: the drawer of the category that the tray highlighted.
    public mutating func turnTrayIntoDrawer() {
        if openDrawer != nil { openDrawer = highlightedCategory(armed: .inspect) }
        leadingTile = nil
    }

    @MainActor
    private mutating func openTray(at category: BuildCategory, in session: GameSession) {
        openDrawer = category
        leadingTile = BuildCategory.items(in: category, isHidden: session.isHidden).first
        session.selectedTile = nil
        session.hud.closeStocksTray()
        session.yieldToPhonePanel()
    }

    /// "Show me": the tray or drawer opens at `kind`, without arming it.
    @MainActor
    public mutating func reveal(_ kind: BuildingKind, in session: GameSession) {
        guard let category = BuildCategory.of(kind) else { return }
        session.clearTool()
        if openDrawer == nil { UISounds.play(.open) }
        openTray(at: category, in: session)
        leadingTile = .building(kind)
    }

    /// The placement bar's picture: the tray opens over the waiting building, where it was left.
    @MainActor
    public mutating func chooseAnother(in session: GameSession) {
        guard let pending = session.pendingPlacement, let category = BuildCategory.of(pending.item) else { return }
        openedForChoosing = openDrawer == nil
        if openDrawer == nil { openTray(at: category, in: session) }
        UISounds.play(.open)
        session.chooseBuilding()
    }

    /// The bar is back. A tray that only the picture opened closes if nothing was picked.
    @MainActor
    public mutating func choosingEnded(in session: GameSession) {
        if openedForChoosing, !session.isChoosingBuilding { close() }
        openedForChoosing = false
    }

    /// Road and Demolish close the drawer and arm their tool.
    @MainActor
    public mutating func armPathTool(_ tool: BuildTool, in session: GameSession) {
        close()
        session.selectTool(tool)
        if session.showsPhonePanels { session.hud.closeStocksTray() }
        session.yieldToPhonePanel()
    }

    /// Closes the tray and drops the building it armed. A building waiting for confirmation keeps
    /// the tray, the tool and itself: the placement bar covers the tray meanwhile, and a tray
    /// reopened over the building only gives the bar back.
    @MainActor
    public mutating func closeTray(in session: GameSession) {
        guard openDrawer != nil else { return }
        if session.isChoosingBuilding {
            session.keepPendingBuilding()
            choosingEnded(in: session)
            return
        }
        guard !session.isPlacementPending else { return }
        switch session.selectedTool {
        case let .place(kind) where kind != .road: session.clearTool()
        case .decorate: session.clearTool()
        default: break
        }
        close()
    }

    /// A sheet, the pause menu among them, closes the drawer or tray.
    @MainActor
    public mutating func sheetOpened(in session: GameSession, isPhone: Bool) {
        if isPhone { closeTray(in: session) } else { close() }
    }

    /// The open drawer or the tray's leading tile, else the armed kind's category.
    public func highlightedCategory(armed: BuildTool) -> BuildCategory? {
        if let openDrawer { return leadingTile.flatMap(BuildCategory.of) ?? openDrawer }
        switch armed {
        case let .place(kind): return BuildCategory.of(kind)
        case .decorate: return .decor
        case .inspect, .demolish: return nil
        }
    }
}
