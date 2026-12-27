/// Which art a build makes (change `raise-building-detail`).
public enum Look: String, CaseIterable, Sendable {
    /// Flat parts under one sun; kept to compare against.
    case classic
    /// Shared parts with real relief, lit by many soft lights, on plots that fade into the grass.
    case rich

    /// The one switch. Every sprite ships in one look: the two differ too much in light and colour to
    /// show together.
    public static let shipped = Look.rich
}
