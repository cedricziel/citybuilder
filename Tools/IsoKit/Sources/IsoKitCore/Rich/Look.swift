/// Which art a build makes (change `raise-building-detail`).
public enum Look: String, CaseIterable, Sendable {
    /// The art the game ships today.
    case classic
    /// Shared parts with real relief, lit by many soft lights, on plots that fade into the grass.
    case rich

    /// The one switch. It stays `.classic` until every family is ready: the two looks differ too much
    /// in light and colour to show together.
    public static let shipped = Look.classic
}
