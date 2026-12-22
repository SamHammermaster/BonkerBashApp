import UIKit

/// Bundled Bonker PNG art, cropped to the opaque character so feet sit on the tile.
enum BonkerSpriteArt {
    private static var cache: [BonkerId: UIImage] = [:]

    static func image(for id: BonkerId) -> UIImage {
        if let cached = cache[id] {
            return cached
        }
        let name = BonkerRoster.definition(for: id).name
        let raw = ArenaAssets.image(named: name) ?? UIImage()
        let cropped = cropTransparentPadding(raw) ?? raw
        cache[id] = cropped
        return cropped
    }

    static func spriteHeight(for id: BonkerId) -> CGFloat {
        switch id {
        case .plonker, .splort:
            return 1.22
        case .bonklet:
            return 0.82
        default:
            return 1.08
        }
    }

    /// Web `getBaseUnitPixelSize` — combat sprite box in CSS pixels on the 1260-wide stage.
    static func webCombatPixelSize(for id: BonkerId) -> CGFloat {
        switch id {
        case .plonker: return 72
        case .splort: return 70
        case .grumple: return 54
        case .pricklet: return 52
        case .bonklet: return 42
        }
    }

    static func cropTransparentPadding(_ image: UIImage, alphaThreshold: UInt8 = 12) -> UIImage? {
        guard let cgImage = image.cgImage else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return nil }

        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        for y in 0..<height {
            for x in 0..<width {
                let alpha = pixels[y * bytesPerRow + x * bytesPerPixel + 3]
                if alpha > alphaThreshold {
                    if x < minX { minX = x }
                    if y < minY { minY = y }
                    if x > maxX { maxX = x }
                    if y > maxY { maxY = y }
                }
            }
        }
        guard maxX >= minX, maxY >= minY else { return image }

        let pad = 2
        minX = max(0, minX - pad)
        minY = max(0, minY - pad)
        maxX = min(width - 1, maxX + pad)
        maxY = min(height - 1, maxY + pad)
        let crop = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        guard let cropped = cgImage.cropping(to: crop) else { return image }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }
}
