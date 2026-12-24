/// A save that didn't land. The player is told whether the town still has an
/// earlier one; `underlying` is for the log.
public struct SaveFailure: Error {
    public let townIsSaved: Bool
    public let underlying: any Error

    public init(townIsSaved: Bool, underlying: any Error) {
        self.townIsSaved = townIsSaved
        self.underlying = underlying
    }
}
