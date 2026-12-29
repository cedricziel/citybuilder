import CityCore

/// The line at the foot of the next goal card, as plain values: what the next
/// island takes, or where the settlers are. Spec: `platform-shells` / The goal
/// card saves for an island, The line leads on after paying.
struct SettlementLine: Equatable {
    let title: String
    let detail: String
    /// How much of what sailing takes is in the till; nil once nothing is missing.
    let fill: Double?
    /// The town can pay: the line and the folded card turn green.
    let isReady: Bool
    let tap: GuideTap

    /// Nil when no island is on offer that a ship can reach, and none is being sailed to.
    static func make(world: World, speed: GameSpeed) -> SettlementLine? {
        if let voyage = world.settlerVoyage {
            let name = PortHomeSection.islandName(voyage.islandID, in: world)
            return SettlementLine(
                title: GameText.string("settle.line.underWay"),
                detail: GameText.string("settle.line.underWay.detail", name, SettlementCard.seconds(in: world, speed: speed)),
                fill: nil, isReady: false, tap: .settlers
            )
        }
        // Islands without a way there are offered last, so none within reach is left.
        guard let offer = world.settlementOffer, world.canSail(to: offer.islandID) else { return nil }
        let name = PortHomeSection.islandName(offer.islandID, in: world)
        let needed = offer.price + offer.reserve, balance = world.economy.balance
        let isReady = balance >= needed
        let detail = isReady
            ? GameText.string("settle.line.ready.detail")
            : GameText.string(
                "settle.line.saving.detail", HUDViewModel.formatMoney(balance), HUDViewModel.formatMoney(needed)
            )
        return SettlementLine(
            title: GameText.string(isReady ? "settle.line.ready" : "settle.line.saving", name),
            detail: detail,
            fill: isReady ? nil : min(1, max(0, Double(balance) / Double(needed))),
            isReady: isReady, tap: .settlement(offer.islandID)
        )
    }
}
