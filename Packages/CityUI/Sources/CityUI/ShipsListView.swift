import CityCore
import SwiftUI

/// "Ships & islands", the sheet the route list was: the open wish, the player's
/// islands, the ships and the routes. Spec: `platform-shells` / Ships and
/// islands, Routes button and route list.
struct ShipsListView: View {
    let session: GameSession
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let list = session.shipsList ?? ShipsList()
        return NavigationStack {
            ScrollViewReader { proxy in
                List {
                    if let notice = session.heldNotice {
                        Section {
                            HeldNoticeRow(text: notice, resume: session.dismissHeldCard)
                        }
                    }
                    if let settling = list.settling, let title = settling.readyTitle {
                        Section {
                            ReadyRow(title: title) { session.showOffer(of: settling.island, animated: !reduceMotion) }
                        }
                    }
                    if let wish = list.wish {
                        Section {
                            WishRow(wish: wish) { session.showWish(wish, animated: !reduceMotion) }
                        }
                    }
                    Section(GameText.string("ships.islands")) {
                        ForEach(list.ownIslands) { islandRow($0) }
                        if let settling = list.settling { settlingRow(settling) }
                        ForEach(list.islands.dropFirst(list.ownIslands.count)) { islandRow($0) }
                    }
                    Section(GameText.string("ships.section")) {
                        ForEach(list.ships) { ship in
                            ShipRow(
                                ship: ship, isGameOver: session.isGameOver,
                                follow: { session.followFromList(ship.id) },
                                stop: session.stopFromList,
                                recall: session.recallSettlers
                            )
                        }
                        planRow
                    }
                    if !list.routes.isEmpty {
                        routes(list.routes)
                    }
                }
                .task {
                    // Brings the row of the route a note was about into view.
                    guard let route = session.routeToReveal else { return }
                    session.routeToReveal = nil
                    // The list lays its rows out first.
                    await Task.yield()
                    proxy.scrollTo(route, anchor: .center)
                }
            }
            .navigationTitle(GameText.string("ships.title"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(GameText.string("common.done"), action: done).cancelActionHotkey()
                }
            }
        }
        .presentationDetents([.fraction(0.75), .large])
        .macSheetFloor()
    }

    private func islandRow(_ island: ShipsList.Place) -> some View {
        Button {
            session.showIsland(island, animated: !reduceMotion)
        } label: {
            ShipsRow(title: island.name, detail: island.detail) {
                IslandDot(colour: Color(hex: island.rivalColour?.hex ?? RivalColour.playerHex))
            } trailing: {
                RowChevron()
            }
        }
        .buttonStyle(.plain)
    }

    /// Nobody's island: a white dot, and its price where the others lead on.
    private func settlingRow(_ settling: ShipsList.Settling) -> some View {
        Button {
            session.showOffer(of: settling.island, animated: !reduceMotion)
        } label: {
            ShipsRow(title: settling.name, detail: settling.detail) {
                IslandDot(colour: .white)
            } trailing: {
                if let price = settling.price {
                    Text(price).font(.system(.subheadline, design: .monospaced).weight(.semibold))
                } else {
                    RowChevron()
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var planRow: some View {
        Button(action: session.planRoute) {
            ShipsRow(title: GameText.string("ships.plan"), detail: GameText.string("ships.plan.detail")) {
                Image(systemName: "plus").font(.headline).foregroundStyle(Color.accentColor)
            } trailing: {
                RowChevron()
            }
        }
        .buttonStyle(.plain)
        .disabled(session.isGameOver)
        .accessibilityIdentifier("ships.plan")
    }

    private func routes(_ rows: [RouteListRow]) -> some View {
        let idle = session.routeList.idleShipCount
        return Section {
            ForEach(rows) { row in
                RouteRowView(
                    row: row, list: session.routeList, isSelected: session.routeList.selectedRouteID == row.id,
                    canAssignShip: idle > 0
                )
                .disabled(session.isGameOver)
            }
        } header: {
            Text(l10n: "routes.title")
        } footer: {
            Text(l10n: "routes.idleShips", idle)
        }
    }
}

/// Why the sheet's orders wait, and the way on: the card that says so is behind the sheet.
struct HeldNoticeRow: View {
    let text: String
    let resume: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(text, systemImage: "pause.circle.fill")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Button(GameText.string("pause.resume"), action: resume)
                .buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 4)
    }
}

/// The open wish for the luxury; the whole row shows the island it grows on.
struct WishRow: View {
    let wish: ShipsList.Wish
    let show: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: show) {
            // Beside the text at the largest sizes, "Show" breaks inside the word.
            ShipsRow(title: wish.title, detail: wish.detail, stacksTrailing: typeSize.isAccessibilitySize) {
                GoodIcon(good: wish.good, size: 32)
            } trailing: {
                Text(l10n: "ships.wish.show").font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentColor)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(wish.spoken)
        .accessibilityValue(String("\(wish.title). \(wish.detail)"))
        // Apple TV marks focus with the row's own background.
        #if !os(tvOS)
        .foregroundStyle(Parchment.ink)
        .listRowBackground(Parchment.paper)
        #endif
    }
}

private struct IslandDot: View {
    let colour: Color

    var body: some View {
        Circle()
            .fill(colour)
            .frame(width: 12, height: 12)
            .overlay(Circle().strokeBorder(.secondary, lineWidth: 1))
            .accessibilityHidden(true)
    }
}

/// The town can pay for the island on offer.
private struct ReadyRow: View {
    let title: String
    let show: () -> Void

    var body: some View {
        Button(action: show) {
            ShipsRow(title: title, detail: GameText.string("settle.line.ready.detail")) {
                BuildingIconLoader.ship.resizable().scaledToFit().accessibilityHidden(true)
            } trailing: {
                RowChevron()
            }
        }
        .buttonStyle(.plain)
        // Apple TV marks focus with the row's own background.
        #if !os(tvOS)
        .foregroundStyle(Parchment.ink)
        .listRowBackground(Parchment.paper)
        #endif
    }
}

/// A ship, with "Stop" on a ship of a home route and "Call back" on the settlers': two buttons,
/// so that one is its own.
struct ShipRow: View {
    let ship: ShipsList.Vessel
    let isGameOver: Bool
    let follow: () -> Void
    let stop: (RouteID) -> Void
    var recall: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest text sizes a button beside the text breaks its words.
        let isStacked = typeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Button(action: follow) {
                ShipsRow(title: ship.title, detail: ship.detail) {
                    BuildingIconLoader.ship.resizable().scaledToFit().accessibilityHidden(true)
                } trailing: {
                    if ship.stop == nil, ship.recall == nil { RowChevron() }
                }
            }
            .buttonStyle(.plain)
            if let home = ship.stop {
                // The port's button: its 44 points are inside what a tap hits.
                Button(GameText.string("home.stop")) { stop(home.route) }
                    .buttonStyle(PortButtonStyle(isPrimary: false))
                    .accessibilityLabel(home.spoken)
                    .disabled(home.isStopping || isGameOver)
                    .padding(.leading, isStacked ? ShipsRowMetrics.textInset : 0)
            }
            if let settlers = ship.recall {
                Button(GameText.string("settle.voyage.callBack"), action: recall)
                    .buttonStyle(PortButtonStyle(isPrimary: false))
                    .disabled(settlers.isSending || isGameOver)
                    .padding(.leading, isStacked ? ShipsRowMetrics.textInset : 0)
            }
        }
    }
}

private enum ShipsRowMetrics {
    static let iconWidth: CGFloat = 36
    static let spacing: CGFloat = 11
    static let textInset = iconWidth + spacing
}

/// An icon, a title over its line, and what a tap leads to. The line wraps
/// and is never cut.
private struct ShipsRow<Icon: View, Trailing: View>: View {
    let title: String
    let detail: String
    /// What a tap leads to goes under the text, not beside it.
    var stacksTrailing = false
    @ViewBuilder let icon: Icon
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: ShipsRowMetrics.spacing) {
            icon.frame(width: ShipsRowMetrics.iconWidth, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).opacity(0.75)
                if stacksTrailing { trailing }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !stacksTrailing { trailing }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

private struct RowChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}
