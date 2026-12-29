import CityCore

/// Settlers who came back, until their card is read.
struct SettlementNews: Equatable {
    let island: IslandID
    let paid: Int64
}

/// The card of an island to settle, of the voyage there, or of the settlers' return, as plain
/// values. Spec: `platform-shells` / The offer stands on the island, The offer says what is
/// missing, The voyage can be called back in one tap.
struct SettlementCard: Equatable {
    struct Offer: Equatable {
        let price: Int64
        /// What stays in the till on top of the price.
        let reserve: Int64
        let balance: Int64
        /// The order waits for its tick.
        let isSending: Bool
    }

    struct Voyage: Equatable {
        /// Until the landing, rounded up to fives.
        let seconds: Int
        let paid: Int64
        let isCallingBack: Bool
    }

    enum Content: Equatable {
        case offer(Offer)
        /// No ship can get there.
        case noWay
        /// Not its turn: the island that comes before it.
        case later(first: String)
        case voyage(Voyage)
        case back(paid: Int64)
    }

    let island: IslandID
    let name: String
    let content: Content
}

extension SettlementCard {
    var title: String {
        switch content {
        case .voyage: GameText.string("settle.voyage.title", name)
        case .back: GameText.string("settle.back.title")
        case .offer, .noWay, .later: name
        }
    }

    /// The line under an island's name.
    var caption: String? {
        switch content {
        case .offer, .noWay, .later: GameText.string("settle.card.unowned")
        case .voyage, .back: nil
        }
    }

    var laterText: String? {
        if case let .later(first) = content { GameText.string("settle.card.later", first) } else { nil }
    }

    var noWayText: String? {
        content == .noWay ? GameText.string("settle.card.noWay", name) : nil
    }

    var backText: String? {
        if case let .back(paid) = content { GameText.string("settle.back.text", HUDViewModel.formatMoney(paid), name) } else { nil }
    }

    /// Nil when no island is behind `island`: none to settle, or settled already.
    static func make(island: IslandID, world: World, speed: GameSpeed, news: SettlementNews?) -> SettlementCard? {
        guard world.settlementSite(on: island) != nil else { return nil }
        let content: Content
        if let news, news.island == island {
            content = .back(paid: news.paid)
        } else if let voyage = world.settlerVoyage {
            content = voyage.islandID == island
                ? .voyage(Self.voyage(voyage, world: world, speed: speed))
                : .later(first: PortHomeSection.islandName(voyage.islandID, in: world))
        } else if let offer = world.settlementOffer {
            if offer.islandID != island {
                content = .later(first: PortHomeSection.islandName(offer.islandID, in: world))
            } else if world.settlementRefusal(of: island) == .noSeaPath {
                content = .noWay
            } else {
                content = .offer(Offer(
                    price: offer.price, reserve: offer.reserve, balance: world.economy.balance,
                    isSending: world.pendingCommands.contains(.settleIsland(island))
                ))
            }
        } else {
            return nil
        }
        return SettlementCard(island: island, name: PortHomeSection.islandName(island, in: world), content: content)
    }

    /// Until the landing at `speed`, rounded up to fives.
    static func seconds(in world: World, speed: GameSpeed) -> Int {
        let seconds = Double(world.settlerTicksLeft ?? 0) / Double(10 * speed.rawValue)
        return max(5, Int((seconds / 5).rounded(.up)) * 5)
    }

    private static func voyage(_ voyage: SettlerVoyage, world: World, speed: GameSpeed) -> Voyage {
        Voyage(
            seconds: seconds(in: world, speed: speed), paid: voyage.paid,
            isCallingBack: world.pendingCommands.contains(.recallSettlers)
        )
    }
}

extension SettlementCard.Offer {
    var canPay: Bool {
        balance >= price + reserve
    }

    var canSend: Bool {
        canPay && !isSending
    }

    var settlers: String {
        let stock = IslandStartCatalog.settlerStock
        return GameText.string("settle.card.pays", stock[.wood] ?? 0, stock[.planks] ?? 0)
    }

    var priceText: String {
        HUDViewModel.formatMoney(price)
    }

    var staysText: String? {
        canPay ? HUDViewModel.formatMoney(balance - price) : nil
    }

    var sendTitle: String? {
        canPay ? GameText.string("settle.card.send", priceText) : nil
    }

    var missingText: String? {
        canPay ? nil : GameText.string("settle.card.missing", HUDViewModel.formatMoney(price + reserve - balance))
    }

    var reserveText: String {
        GameText.string("settle.card.reserve", priceText, HUDViewModel.formatMoney(reserve))
    }

    /// How much of what sailing takes is in the till, 0...1.
    var fill: Double {
        min(1, max(0, Double(balance) / Double(price + reserve)))
    }
}

extension SettlementCard.Voyage {
    var text: String {
        GameText.string("settle.voyage.text", seconds, HUDViewModel.formatMoney(paid))
    }
}
