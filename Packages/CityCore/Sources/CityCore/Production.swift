import Foundation

/// Production recipe: inputs (per cycle) → outputs (per cycle) + duration.
public struct ProductionRecipe: Hashable, Sendable {
    public let inputs: [Good: Int]
    public let outputs: [Good: Int]
    public let cycleTicks: UInt64

    public init(inputs: [Good: Int] = [:], outputs: [Good: Int], cycleTicks: UInt64) {
        self.inputs = inputs
        self.outputs = outputs
        self.cycleTicks = cycleTicks
    }

    /// Whether `stockpile` holds what one cycle takes in.
    public func isSupplied(by stockpile: Stockpile?) -> Bool {
        inputs.allSatisfy { good, amount in (stockpile?.quantity(of: good) ?? 0) >= amount }
    }
}

/// Per-building progress through its current production cycle.
public struct ProductionProgress: Hashable, Codable, Sendable {
    public var ticksThisCycle: UInt64 = 0
    public var isStalled: Bool = false

    public init() {}
}
