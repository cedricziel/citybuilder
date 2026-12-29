import CityCore
import Foundation

/// The manifest of one port while the player edits it. Spec:
/// `platform-shells` / Manifest editor sheet.
public struct ManifestDraft: Equatable, Sendable {
    public private(set) var actions: [ManifestAction]

    /// 5 to 100 in steps of 5; 100 is a ship's default capacity.
    public static let quantityRange = 5 ... ShipClass.default.capacity
    public static let quantityStep = 5
    public static let defaultQuantity = 20

    public init(actions: [ManifestAction]) {
        self.actions = actions
    }

    public mutating func add(_ verb: ManifestVerb, good: Good, quantity: Int) {
        actions.append(verb == .load ? .loadUpTo(good: good, qty: quantity) : .unloadUpTo(good: good, qty: quantity))
    }

    public mutating func remove(at index: Int) {
        guard actions.indices.contains(index) else { return }
        actions.remove(at: index)
    }

    public mutating func remove(atOffsets offsets: IndexSet) {
        for index in offsets.sorted(by: >) {
            remove(at: index)
        }
    }
}

public extension ManifestEditorModel {
    /// "Load 20 Wood" at the player's port, "Buy 20 Wood — $5" at a
    /// rival's.
    func line(for action: ManifestAction) -> String {
        switch action {
        case let .loadUpTo(good, qty): line(.load, good: good, quantity: qty)
        case let .unloadUpTo(good, qty): line(.unload, good: good, quantity: qty)
        }
    }

    /// What a port's row in the route planner says: a line for each action,
    /// or the first and how many more from three on.
    static func shortLines(for actions: [ManifestAction], atRival: Bool) -> [String] {
        guard actions.count > 2 else { return actions.map { shortLine(for: $0, atRival: atRival) } }
        return [shortLine(for: actions[0], atRival: atRival), GameText.string("routes.line.more", actions.count - 1)]
    }

    /// "Load 20 planks", or "Buy 20 planks · $10 each" at a rival's port.
    static func shortLine(for action: ManifestAction, atRival: Bool) -> String {
        switch action {
        case let .loadUpTo(good, qty): shortLine(.load, good: good, quantity: qty, atRival: atRival)
        case let .unloadUpTo(good, qty): shortLine(.unload, good: good, quantity: qty, atRival: atRival)
        }
    }

    private static func shortLine(_ verb: ManifestVerb, good: Good, quantity: Int, atRival: Bool) -> String {
        let name = GameText.inSentence(good.name(counting: quantity))
        guard atRival else {
            return verb == .load
                ? GameText.string("routes.line.load", quantity, name)
                : GameText.string("routes.line.unload", quantity, name)
        }
        return verb == .load
            ? GameText.string("routes.line.buy", quantity, name, price(of: good, verb))
            : GameText.string("routes.line.sell", quantity, name, price(of: good, verb))
    }

    private func line(_ verb: ManifestVerb, good: Good, quantity: Int) -> String {
        let text = "\(label(for: verb)) \(quantity) \(good.name(counting: quantity))"
        guard rival != nil else { return text }
        return "\(text) — \(Self.price(of: good, verb))"
    }
}

public extension ManifestGoodRow {
    /// "Wood", or at a rival port "Wood — $5 — 12" / "Iron — no offer" /
    /// "Planks — ordered: 39 by Summer 1203".
    var title: String {
        let name = good.displayName
        return ([name] + [price, offer, ordered].compactMap(\.self)).joined(separator: " — ")
    }
}
