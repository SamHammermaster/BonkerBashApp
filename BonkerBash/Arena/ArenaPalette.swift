import SceneKit
import UIKit

nonisolated enum ArenaPalette {
    static let ink = UIColor(red: 59 / 255, green: 36 / 255, blue: 22 / 255, alpha: 1)
    static let skyTop = UIColor(red: 92 / 255, green: 195 / 255, blue: 1, alpha: 1)
    static let water = UIColor(red: 36 / 255, green: 122 / 255, blue: 184 / 255, alpha: 1)
    static let waterDeep = UIColor(red: 22 / 255, green: 78 / 255, blue: 128 / 255, alpha: 1)
    static let islandGrass = UIColor(red: 78 / 255, green: 176 / 255, blue: 62 / 255, alpha: 1)
    static let islandDirt = UIColor(red: 168 / 255, green: 112 / 255, blue: 58 / 255, alpha: 1)
    static let islandDirtDeep = UIColor(red: 112 / 255, green: 70 / 255, blue: 36 / 255, alpha: 1)
    static let gold = UIColor(red: 1, green: 190 / 255, blue: 38 / 255, alpha: 1)
    static let goldHi = UIColor(red: 1, green: 232 / 255, blue: 102 / 255, alpha: 1)
    static let text = UIColor(red: 244 / 255, green: 248 / 255, blue: 1, alpha: 1)
    static let navy = UIColor(red: 18 / 255, green: 28 / 255, blue: 48 / 255, alpha: 1)

    static let bluePath = UIColor(red: 73 / 255, green: 195 / 255, blue: 1, alpha: 1)
    static let bluePathCasing = UIColor(red: 28 / 255, green: 62 / 255, blue: 104 / 255, alpha: 1)
    static let redPath = UIColor(red: 1, green: 100 / 255, blue: 112 / 255, alpha: 1)
    static let redPathCasing = UIColor(red: 99 / 255, green: 27 / 255, blue: 36 / 255, alpha: 1)
    static let draftPath = UIColor(red: 1, green: 229 / 255, blue: 102 / 255, alpha: 1)

    static func ground(_ side: ArenaSide, tone: Int) -> UIColor {
        switch (side, tone % 3) {
        case (.blue, 0): return UIColor(red: 163 / 255, green: 204 / 255, blue: 232 / 255, alpha: 1)
        case (.blue, 1): return UIColor(red: 149 / 255, green: 193 / 255, blue: 224 / 255, alpha: 1)
        case (.blue, _): return UIColor(red: 174 / 255, green: 212 / 255, blue: 238 / 255, alpha: 1)
        case (.red, 0): return UIColor(red: 242 / 255, green: 164 / 255, blue: 147 / 255, alpha: 1)
        case (.red, 1): return UIColor(red: 232 / 255, green: 150 / 255, blue: 132 / 255, alpha: 1)
        case (.red, _): return UIColor(red: 247 / 255, green: 177 / 255, blue: 161 / 255, alpha: 1)
        }
    }

    static func mortar(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 92 / 255, green: 132 / 255, blue: 168 / 255, alpha: 1)
            : UIColor(red: 181 / 255, green: 104 / 255, blue: 89 / 255, alpha: 1)
    }

    static func wallTop(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 122 / 255, green: 169 / 255, blue: 212 / 255, alpha: 1)
            : UIColor(red: 224 / 255, green: 131 / 255, blue: 111 / 255, alpha: 1)
    }

    static func wallFront(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 47 / 255, green: 83 / 255, blue: 125 / 255, alpha: 1)
            : UIColor(red: 143 / 255, green: 58 / 255, blue: 48 / 255, alpha: 1)
    }

    static func gatePad(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 226 / 255, green: 244 / 255, blue: 1, alpha: 1)
            : UIColor(red: 1, green: 236 / 255, blue: 232 / 255, alpha: 1)
    }

    static func gateChevron(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 43 / 255, green: 112 / 255, blue: 186 / 255, alpha: 1)
            : UIColor(red: 200 / 255, green: 66 / 255, blue: 57 / 255, alpha: 1)
    }

    static func teamRing(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 58 / 255, green: 168 / 255, blue: 1, alpha: 1)
            : UIColor(red: 1, green: 82 / 255, blue: 99 / 255, alpha: 1)
    }

    static func toyBody(_ id: BonkerId) -> UIColor {
        switch id {
        case .grumple: return UIColor(red: 0.93, green: 0.38, blue: 0.16, alpha: 1)
        case .plonker: return UIColor(red: 0.86, green: 0.62, blue: 0.38, alpha: 1)
        case .pricklet: return UIColor(red: 0.42, green: 0.78, blue: 0.28, alpha: 1)
        case .splort: return UIColor(red: 0.28, green: 0.78, blue: 0.72, alpha: 1)
        case .bonklet: return UIColor(red: 0.62, green: 0.38, blue: 0.86, alpha: 1)
        }
    }

    static func toyAccent(_ id: BonkerId) -> UIColor {
        switch id {
        case .grumple: return UIColor(red: 0.96, green: 0.78, blue: 0.52, alpha: 1)
        case .plonker: return UIColor(red: 0.38, green: 0.62, blue: 0.28, alpha: 1)
        case .pricklet: return UIColor(red: 0.92, green: 0.28, blue: 0.48, alpha: 1)
        case .splort: return UIColor(red: 0.98, green: 0.62, blue: 0.28, alpha: 1)
        case .bonklet: return UIColor(red: 0.96, green: 0.86, blue: 0.78, alpha: 1)
        }
    }
}

nonisolated enum ArenaAssets {
    static func image(named name: String) -> UIImage? {
        BundleImage.uiImage(named: name)
    }
}

enum ArenaMaterials {
    static func lambert(_ color: UIColor, roughness: CGFloat = 0.72) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .lambert
        material.diffuse.contents = color
        material.locksAmbientWithDiffuse = true
        material.roughness.contents = roughness
        return material
    }

    static func unlit(_ color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = color
        return material
    }
}
