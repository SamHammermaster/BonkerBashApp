import SpriteKit
import UIKit

enum ArenaPalette {
    static let ink = SKColor(red: 59 / 255, green: 36 / 255, blue: 22 / 255, alpha: 1)
    static let skyTop = SKColor(red: 92 / 255, green: 195 / 255, blue: 1, alpha: 1)
    static let water = SKColor(red: 36 / 255, green: 122 / 255, blue: 184 / 255, alpha: 1)
    static let waterDeep = SKColor(red: 22 / 255, green: 78 / 255, blue: 128 / 255, alpha: 1)
    static let islandGrass = SKColor(red: 78 / 255, green: 176 / 255, blue: 62 / 255, alpha: 1)
    static let islandDirt = SKColor(red: 168 / 255, green: 112 / 255, blue: 58 / 255, alpha: 1)
    static let gold = SKColor(red: 1, green: 190 / 255, blue: 38 / 255, alpha: 1)
    static let goldHi = SKColor(red: 1, green: 232 / 255, blue: 102 / 255, alpha: 1)
    static let text = SKColor(red: 244 / 255, green: 248 / 255, blue: 1, alpha: 1)
    static let navy = SKColor(red: 18 / 255, green: 28 / 255, blue: 48 / 255, alpha: 1)

    static let bluePath = SKColor(red: 73 / 255, green: 195 / 255, blue: 1, alpha: 1)
    static let bluePathCasing = SKColor(red: 28 / 255, green: 62 / 255, blue: 104 / 255, alpha: 1)
    static let redPath = SKColor(red: 1, green: 100 / 255, blue: 112 / 255, alpha: 1)
    static let redPathCasing = SKColor(red: 99 / 255, green: 27 / 255, blue: 36 / 255, alpha: 1)
    static let draftPath = SKColor(red: 1, green: 229 / 255, blue: 102 / 255, alpha: 1)

    static func ground(_ side: ArenaSide, tone: Int) -> SKColor {
        switch (side, tone % 3) {
        case (.blue, 0): return SKColor(red: 163 / 255, green: 204 / 255, blue: 232 / 255, alpha: 1)
        case (.blue, 1): return SKColor(red: 149 / 255, green: 193 / 255, blue: 224 / 255, alpha: 1)
        case (.blue, _): return SKColor(red: 174 / 255, green: 212 / 255, blue: 238 / 255, alpha: 1)
        case (.red, 0): return SKColor(red: 242 / 255, green: 164 / 255, blue: 147 / 255, alpha: 1)
        case (.red, 1): return SKColor(red: 232 / 255, green: 150 / 255, blue: 132 / 255, alpha: 1)
        case (.red, _): return SKColor(red: 247 / 255, green: 177 / 255, blue: 161 / 255, alpha: 1)
        }
    }

    static func mortar(_ side: ArenaSide) -> SKColor {
        side == .blue
            ? SKColor(red: 92 / 255, green: 132 / 255, blue: 168 / 255, alpha: 1)
            : SKColor(red: 181 / 255, green: 104 / 255, blue: 89 / 255, alpha: 1)
    }

    static func wallTop(_ side: ArenaSide) -> SKColor {
        side == .blue
            ? SKColor(red: 122 / 255, green: 169 / 255, blue: 212 / 255, alpha: 1)
            : SKColor(red: 224 / 255, green: 131 / 255, blue: 111 / 255, alpha: 1)
    }

    static func wallFront(_ side: ArenaSide) -> SKColor {
        side == .blue
            ? SKColor(red: 47 / 255, green: 83 / 255, blue: 125 / 255, alpha: 1)
            : SKColor(red: 143 / 255, green: 58 / 255, blue: 48 / 255, alpha: 1)
    }

    static func gatePad(_ side: ArenaSide) -> SKColor {
        side == .blue
            ? SKColor(red: 226 / 255, green: 244 / 255, blue: 1, alpha: 1)
            : SKColor(red: 1, green: 236 / 255, blue: 232 / 255, alpha: 1)
    }

    static func gateChevron(_ side: ArenaSide) -> SKColor {
        side == .blue
            ? SKColor(red: 43 / 255, green: 112 / 255, blue: 186 / 255, alpha: 1)
            : SKColor(red: 200 / 255, green: 66 / 255, blue: 57 / 255, alpha: 1)
    }

    static func teamRing(_ side: ArenaSide) -> SKColor {
        side == .blue
            ? SKColor(red: 58 / 255, green: 168 / 255, blue: 1, alpha: 1)
            : SKColor(red: 1, green: 82 / 255, blue: 99 / 255, alpha: 1)
    }
}

enum ArenaAssets {
    static func image(named name: String) -> UIImage? {
        if let image = UIImage(named: name) { return image }
        let candidates = [
            "Resources/Images/\(name)",
            "Images/\(name)",
            name,
        ]
        for candidate in candidates {
            if let url = Bundle.main.url(forResource: candidate, withExtension: "png"),
               let image = UIImage(contentsOfFile: url.path) {
                return image
            }
            if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: candidate),
               let image = UIImage(contentsOfFile: url.path) {
                return image
            }
        }
        return nil
    }

    static func texture(named name: String) -> SKTexture? {
        guard let image = image(named: name) else { return nil }
        return SKTexture(image: image)
    }
}
