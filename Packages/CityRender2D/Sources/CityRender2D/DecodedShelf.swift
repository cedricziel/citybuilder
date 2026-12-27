import os

/// Runs a piece of decoding: off the main thread in the game, in place in tests.
typealias LightDecoder = @Sendable (@escaping @Sendable () -> Void) -> Void

/// What a shelf has under a key.
enum Decoded<Value: Sendable>: Sendable {
    /// On its way.
    case pending
    /// Made, nil where there is none to be had.
    case done(Value?)

    var isPending: Bool {
        if case .pending = self { true } else { false }
    }

    var value: Value? {
        if case let .done(value) = self { value } else { nil }
    }
}

/// Values decoded away from the caller, by key: each is asked for once and kept.
final class DecodedShelf<Value: Sendable>: Sendable {
    private let entries = OSAllocatedUnfairLock(initialState: [String: Decoded<Value>]())

    /// The first ask for `key` hands `decoder` the work of making it.
    func value(for key: String, decoder: LightDecoder, make: @escaping @Sendable () -> Value?) -> Decoded<Value> {
        let known: Decoded<Value>? = entries.withLock { entries in
            if let known = entries[key] { return known }
            entries[key] = .pending
            return nil
        }
        if let known { return known }
        decoder { [entries] in
            let made = make()
            entries.withLock { $0[key] = .done(made) }
        }
        // Decoded in place, it is there already.
        return entries.withLock { $0[key] ?? .pending }
    }
}
