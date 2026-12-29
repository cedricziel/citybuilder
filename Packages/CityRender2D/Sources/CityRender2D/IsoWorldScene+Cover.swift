import SpriteKit

extension IsoWorldScene {
    /// A covered map that changes size runs one frame, or its last one would keep the old size in
    /// the middle of a larger window (#900).
    override public func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard isCovered, size != oldSize else { return }
        owesCoveredFrame = true
        view?.isPaused = false
    }

    /// Pauses a covered map's view, unless it owes a frame: true when this update is to do nothing.
    func stopsUnderCover() -> Bool {
        guard isCovered else { return false }
        if owesCoveredFrame {
            owesCoveredFrame = false
            return false
        }
        view?.isPaused = true
        return true
    }
}
