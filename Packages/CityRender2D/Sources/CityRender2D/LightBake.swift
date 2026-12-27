import CoreGraphics
import Foundation

/// A light's pixels: premultiplied RGBA, the top row first.
struct LightBitmap: Equatable {
    let width: Int
    let height: Int
    var rgba: [UInt8]
}

/// What a sprite hides: the alpha of its pixels, the top row first.
struct AlphaMask: Equatable {
    let width: Int
    let height: Int
    let alpha: [UInt8]
}

/// What is left of a light behind the sprites drawn after its building. Pixel arithmetic on shipped art,
/// the same on every platform; no texture is read back (#652).
enum LightBake {
    /// Something drawn in front: its frame in scene points and what it hides.
    struct Cover {
        let frame: CGRect
        let mask: AlphaMask
    }

    enum Result: Equatable {
        /// Nothing reaches the lit pixels.
        case clear
        case hidden
        case baked(LightBitmap)
    }

    /// `light`, filling `frame`, each pixel dimmed by the alpha the covers have at its centre.
    static func bake(_ light: LightBitmap, at frame: CGRect, behind covers: [Cover]) -> Result {
        var left = light
        var dimmed = false
        for cover in covers where dim(&left, at: frame, behind: cover) {
            dimmed = true
        }
        guard dimmed else { return .clear }
        return left.rgba.contains { $0 != 0 } ? .baked(left) : .hidden
    }

    /// True where the cover reached a lit pixel.
    private static func dim(_ light: inout LightBitmap, at frame: CGRect, behind cover: Cover) -> Bool {
        let (width, height, mask) = (light.width, light.height, cover.mask)
        // The mask column under each light column, and the row under each row; nil outside the cover.
        let columns = (0 ..< width).map { column in
            let x = frame.minX + (CGFloat(column) + 0.5) * frame.width / CGFloat(width)
            return index((x - cover.frame.minX) * CGFloat(mask.width) / cover.frame.width, below: mask.width)
        }
        let rows = (0 ..< height).map { row in
            let y = frame.maxY - (CGFloat(row) + 0.5) * frame.height / CGFloat(height)
            return index((cover.frame.maxY - y) * CGFloat(mask.height) / cover.frame.height, below: mask.height)
        }
        // Only where the cover lies over the light.
        guard let left = columns.firstIndex(where: { $0 != nil }), let right = columns.lastIndex(where: { $0 != nil }),
              let top = rows.firstIndex(where: { $0 != nil }), let bottom = rows.lastIndex(where: { $0 != nil })
        else { return false }
        var reached = false
        light.rgba.withUnsafeMutableBufferPointer { pixels in
            mask.alpha.withUnsafeBufferPointer { alpha in
                for row in top ... bottom {
                    guard let maskRow = rows[row] else { continue }
                    for column in left ... right {
                        guard let maskColumn = columns[column] else { continue }
                        let hidden = Int(alpha[maskRow * mask.width + maskColumn])
                        guard hidden > 0 else { continue }
                        let start = (row * width + column) * 4
                        for channel in start ..< start + 4 where pixels[channel] > 0 {
                            pixels[channel] = UInt8((Int(pixels[channel]) * (255 - hidden) + 127) / 255)
                            reached = true
                        }
                    }
                }
            }
        }
        return reached
    }

    private static func index(_ position: CGFloat, below count: Int) -> Int? {
        position >= 0 && position < CGFloat(count) ? Int(position) : nil
    }
}

extension LightBitmap {
    /// The colour space of the atlas art, read and written alike so that no colour is converted.
    private static let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    /// `image` drawn to `width` x `height` pixels.
    init?(_ image: CGImage, width: Int, height: Int) {
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: Self.space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.init(width: width, height: height, rgba: rgba)
    }

    /// The part of it that shows anything, and the box that part fills, as fractions of the whole from
    /// the bottom left. A light lights a small part of its building's cell; only that part is kept.
    func cropped() -> (bitmap: LightBitmap, box: CGRect) {
        var (left, right, top, bottom) = (width, -1, height, -1)
        for row in 0 ..< height {
            for column in 0 ..< width {
                let start = (row * width + column) * 4
                guard rgba[start ..< start + 4].contains(where: { $0 != 0 }) else { continue }
                (left, right) = (min(left, column), max(right, column))
                (top, bottom) = (min(top, row), row)
            }
        }
        guard right >= left, right - left + 1 < width || bottom - top + 1 < height else {
            return (self, CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let (kept, rows) = (right - left + 1, bottom - top + 1)
        var pixels: [UInt8] = []
        pixels.reserveCapacity(kept * rows * 4)
        for row in top ... bottom {
            pixels += rgba[(row * width + left) * 4 ..< (row * width + right + 1) * 4]
        }
        let box = CGRect(
            x: CGFloat(left) / CGFloat(width), y: CGFloat(height - 1 - bottom) / CGFloat(height),
            width: CGFloat(kept) / CGFloat(width), height: CGFloat(rows) / CGFloat(height)
        )
        return (LightBitmap(width: kept, height: rows, rgba: pixels), box)
    }

    var image: CGImage? {
        guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: Self.space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}

extension AlphaMask {
    /// The pixels of one of the shipped grey masks, as they are: no colour matching.
    init?(_ image: CGImage) {
        guard image.bitsPerPixel == 8, let data = image.dataProvider?.data as Data? else { return nil }
        let (width, height, stride) = (image.width, image.height, image.bytesPerRow)
        var alpha: [UInt8] = []
        alpha.reserveCapacity(width * height)
        data.withUnsafeBytes { bytes in
            for row in 0 ..< height {
                alpha.append(contentsOf: UnsafeRawBufferPointer(rebasing: bytes[row * stride ..< row * stride + width]))
            }
        }
        self.init(width: width, height: height, alpha: alpha)
    }
}
