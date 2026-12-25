import SpriteKit

/// Where each building texture's roof is: the height of its topmost opaque row, as a fraction of its
/// height. Reading an atlas texture back takes tens of milliseconds, so it happens once per texture, and
/// for status icons off the main thread.
@MainActor
final class RoofLines {
    typealias Read = @Sendable (SKTexture) -> CGImage

    /// The game's roof lines: the atlas never changes while the app runs.
    static let shared = RoofLines()

    private var tops: [ObjectIdentifier: CGFloat] = [:]
    /// The measurements under way, which every asker for the same texture shares.
    private(set) var measurements: [ObjectIdentifier: Task<Void, Never>] = [:]
    /// The same serialized read the ground's look strips use off the main thread.
    private let read: Read

    init(read: @escaping Read = GroundLookStrips.copy) {
        self.read = read
    }

    /// The roof line, or nil while it is measured off the main thread.
    func top(of texture: SKTexture?) -> CGFloat? {
        guard let texture else { return 1 }
        let key = ObjectIdentifier(texture)
        if let top = tops[key] { return top }
        if measurements[key] == nil {
            let unchanging = Unchanging(texture: texture)
            measurements[key] = Task.detached(priority: .userInitiated) { [weak self, read] in
                let top = StatusIcons.measureContentTop(read(unchanging.texture))
                await self?.keep(top, for: key)
            }
        }
        return nil
    }

    /// The roof line, measured here and now when none is known yet.
    func topNow(of texture: SKTexture?) -> CGFloat {
        guard let texture else { return 1 }
        let key = ObjectIdentifier(texture)
        if let top = tops[key] { return top }
        let top = StatusIcons.measureContentTop(read(texture))
        tops[key] = top
        return top
    }

    private func keep(_ top: CGFloat, for key: ObjectIdentifier) {
        tops[key] = top
        measurements[key] = nil
    }
}

/// SKTexture is not Sendable, but it never changes once made.
private struct Unchanging: @unchecked Sendable {
    let texture: SKTexture
}
