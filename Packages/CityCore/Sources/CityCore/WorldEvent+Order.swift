extension [WorldEvent] {
    /// Stable sort by `(primaryEntityID, caseOrdinal, insertion-index)` so the
    /// concatenated event log across ticks is byte-identical between two
    /// runs that share state and inputs. Entity-bearing events sort by
    /// ascending `EntityID.raw`; events with `primaryEntityID == nil`
    /// (economy, tile-only) sort after all entity-bearing events, by their
    /// declared `caseOrdinal`. Insertion order is preserved as the tertiary
    /// key (Swift's `sort` is not stable — we decorate-sort-undecorate).
    func stablySortedForEmission() -> [WorldEvent] {
        // Decorate with original index.
        let decorated = enumerated().map { (idx: $0.offset, event: $0.element) }
        let sorted = decorated.sorted { lhs, rhs in
            let lhsId = lhs.event.primaryEntityID?.raw ?? .max
            let rhsId = rhs.event.primaryEntityID?.raw ?? .max
            if lhsId != rhsId { return lhsId < rhsId }
            if lhs.event.caseOrdinal != rhs.event.caseOrdinal {
                return lhs.event.caseOrdinal < rhs.event.caseOrdinal
            }
            return lhs.idx < rhs.idx
        }
        return sorted.map(\.event)
    }
}
