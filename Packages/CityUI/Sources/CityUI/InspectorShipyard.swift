import CityCore
import SwiftUI

/// The shipyard's line and button. Spec: `platform-shells` / The shipyard's card takes orders.
public struct ShipyardCard: Equatable, Sendable {
    public let line: String
    public let title: String
    public let subtitle: String?
    /// What a tap asks for: an order, or its end.
    public let orders: Bool
    public let isEnabled: Bool

    var spoken: String {
        [title, subtitle].compactMap(\.self).joined(separator: ", ")
    }
}

extension ShipyardCard {
    /// Nil unless `building` is a standing shipyard of the player's.
    init?(for building: Building, in world: World) {
        guard building.kind == .shipyard, building.owner == .player, building.state == .operational,
              let recipe = ProductionCatalog.recipe(for: .shipyard)
        else { return nil }
        let isOrdered = world.isShipOnOrder(at: building.id)
        if !isOrdered {
            line = GameText.string("shipyard.none")
        } else if recipe.isSupplied(by: world.stockpiles[building.id]) {
            let left = recipe.cycleTicks - min(recipe.cycleTicks, world.productions[building.id]?.ticksThisCycle ?? 0)
            line = GameText.string("shipyard.readyIn", InspectorViewModel.clock(ticks: UInt32(left)))
        } else {
            line = GameText.string("shipyard.ordered")
        }
        let isOver = world.economy.gameOver
        orders = isOver || !isOrdered
        isEnabled = !isOver
        title = GameText.string(orders ? "shipyard.order" : "shipyard.cancel")
        let cost = RecipeSummary.ordered(recipe.inputs).map { PortHomeSection.amount($0.amount, $0.good) }
        subtitle = isOver ? TownMarketSection.Block.gameOver.text : orders ? cost.joined(separator: ", ") : nil
    }
}

/// Green to order, paper to cancel; the cost or the reason stands under the title.
struct ShipyardButton: View {
    let card: ShipyardCard
    let onTap: (Bool) -> Void

    var body: some View {
        Button { onTap(card.orders) } label: {
            VStack(spacing: 0) {
                Text(card.title)
                if let subtitle = card.subtitle {
                    Text(subtitle).font(.caption)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PortButtonStyle(isPrimary: card.orders, saysWhyOff: true))
        .disabled(!card.isEnabled)
        .accessibilityLabel(card.spoken)
    }
}

extension GameSession {
    /// The button on the selected shipyard's card.
    func orderShip(_ order: Bool) {
        guard let tile = selectedTile, let id = world.occupiedTiles[tile] else { return }
        enqueue(.orderShip(id, order))
    }
}
