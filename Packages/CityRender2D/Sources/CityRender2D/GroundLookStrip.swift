import CoreGraphics
import SpriteKit
import Synchronization

/// One season's look strip before it is drawn: the sprite in each cell and round it, and each of
/// those sprites' textures once.
/// SKTexture is not Sendable, but it never changes once made.
struct GroundLookStripPlan: @unchecked Sendable {
    /// The sprite names the strip shows: what it is cached under.
    let key: String
    /// Per look row and frame column: the sprite in the cell's middle, and the one round it.
    let cells: [[(look: String, base: String)]]
    let textures: [String: SKTexture]

    /// The strip, one row per look and one column per frame. `read` copies a texture back from the
    /// GPU, which takes some 13 ms, and runs once per texture: the cells show each one many times.
    func draw(read: (SKTexture) -> CGImage) -> CGImage? {
        let images = textures.mapValues(read)
        guard let columns = cells.first?.count, let first = cells.first?.first, let width = images[first.base]?.width else { return nil }
        let scale = CGFloat(width) / IsoMath.tileWidth
        let tile = CGSize(width: IsoMath.tileWidth * scale, height: IsoMath.tileHeight * scale)
        let cell = CGSize(width: tile.width * 2, height: tile.height * 2)
        guard let context = CGContext(
            data: nil, width: Int(cell.width) * columns, height: Int(cell.height) * cells.count, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        else { return nil }
        for (row, rowCells) in cells.enumerated() {
            for (column, names) in rowCells.enumerated() {
                let origin = CGPoint(x: CGFloat(column) * cell.width, y: CGFloat(row) * cell.height)
                context.saveGState()
                context.clip(to: CGRect(origin: origin, size: cell))
                // The eight neighbours, then the look itself on top, centred in the cell.
                for (dx, dy) in [(-2, 0), (2, 0), (0, -2), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)] {
                    guard let image = images[dx == 0 && dy == 0 ? names.look : names.base] else { continue }
                    let centre = CGPoint(
                        x: origin.x + cell.width / 2 + CGFloat(dx) * tile.width / 2,
                        y: origin.y + cell.height / 2 + CGFloat(dy) * tile.height / 2
                    )
                    context.draw(
                        image,
                        in: CGRect(x: centre.x - tile.width / 2, y: centre.y - tile.height / 2, width: tile.width, height: tile.height)
                    )
                }
                context.restoreGState()
            }
        }
        return context.makeImage()
    }
}

/// The look strips drawn so far, and the one being drawn ahead off the main thread.
@MainActor
final class GroundLookStrips {
    typealias Read = @Sendable (SKTexture) -> CGImage

    /// The game's strips, by the sprite names they show: the atlas never changes while the app runs.
    static let shared = GroundLookStrips()

    private var drawn: [String: SKTexture] = [:]
    /// The strip on its way, one at a time.
    private(set) var preparation: Task<Void, Never>?
    private let read: Read

    init(read: @escaping Read = GroundLookStrips.copy) {
        self.read = read
    }

    private nonisolated static let copying = Mutex(())

    /// Copies a texture back from the GPU, one at a time: a season that arrives early wants the
    /// images its preparation is still reading.
    nonisolated static func copy(_ texture: SKTexture) -> CGImage {
        copying.withLock { _ in texture.cgImage() }
    }

    func contains(_ key: String) -> Bool {
        drawn[key] != nil
    }

    /// The strip cached under `key`, or else `plan`'s, drawn here and now.
    func strip(for key: String, plan: () -> GroundLookStripPlan) -> SKTexture {
        drawn[key] ?? keep(plan().draw(read: read), as: key)
    }

    /// Draws `plan` off the main thread, unless it is drawn or another strip is on its way.
    func prepare(_ plan: GroundLookStripPlan) {
        guard preparation == nil, !contains(plan.key) else { return }
        preparation = Task.detached(priority: .utility) { [weak self, read] in
            let image = plan.draw(read: read)
            await self?.finishPreparation(image, as: plan.key)
        }
    }

    private func finishPreparation(_ image: CGImage?, as key: String) {
        preparation = nil
        // The season may have arrived first: the strip drawn for it stays.
        if !contains(key) {
            _ = keep(image, as: key)
        }
    }

    private func keep(_ image: CGImage?, as key: String) -> SKTexture {
        guard let image else { return SKTexture() }
        let texture = SKTexture(cgImage: image)
        texture.filteringMode = .linear
        drawn[key] = texture
        return texture
    }
}
