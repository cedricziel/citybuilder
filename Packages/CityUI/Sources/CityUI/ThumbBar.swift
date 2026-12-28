import Foundation

/// The iPhone's thumb bar. Spec: `platform-shells` / Thumb bar on iPhone.
enum ThumbBarItem: Hashable, Sendable {
    case build, road, demolish, stocks, done
    case category(BuildCategory)
    case pause, speed

    /// Pause and speed keep their places while the others swap between resting and building.
    var swaps: Bool {
        self != .pause && self != .speed
    }

    /// Whether it builds or demolishes, or leads there: off once the game is over.
    var changesTheTown: Bool {
        switch self {
        case .build, .road, .demolish, .category: true
        case .stocks, .done, .pause, .speed: false
        }
    }
}

extension GameSession {
    /// The items that change places with the tray, before pause and speed. Demolish stands where
    /// Town does while building: Build opens the tray there, so a thumb rarely goes back for it.
    var swappingThumbBarItems: [ThumbBarItem] {
        buildRail.openDrawer == nil
            ? [.build, .demolish, .road, .stocks]
            : [.done] + BuildCategory.allCases.map(ThumbBarItem.category)
    }

    var thumbBarItems: [ThumbBarItem] {
        swappingThumbBarItems + [.pause, .speed]
    }

    /// A tap on the bar. An item that just took another's place ignores it, so a double tap on
    /// Build cannot reach Done. Spec: `platform-shells` / Swapped thumb bar items ignore early taps.
    /// A VoiceOver activation is no stray second tap, so it is never held back.
    func tapThumbBar(_ item: ThumbBarItem, holdsEarlyTaps: Bool = true, at now: Date = Date()) {
        guard !holdsEarlyTaps || !item.swaps
            || BarSwapGuard.accepts(tapAt: now, swappedAt: hud.thumbBarSwappedAt)
        else { return }
        switch item {
        case .build: withBuildRail { $0.showTray(at: .town, in: self) }
        case .done:
            withBuildRail { $0.closeTray(in: self) }
            UISounds.play(.close)
        case let .category(category): withBuildRail { $0.showTray(at: category, in: self) }
        case .road: withBuildRail { $0.armPathTool(.place(.road), in: self) }
        case .demolish: withBuildRail { $0.armPathTool(.demolish, in: self) }
        case .stocks: toggleStocks()
        case .pause: togglePause()
        case .speed: stepSpeed()
        }
    }

    /// A lost town takes no changes, and a rival's stocks are its own.
    func isThumbBarItemDisabled(_ item: ThumbBarItem) -> Bool {
        (isGameOver && item.changesTheTown) || (item == .stocks && hud.currentIslandRival != nil)
    }
}
