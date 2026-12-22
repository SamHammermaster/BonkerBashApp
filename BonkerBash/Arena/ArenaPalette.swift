import SceneKit
import SwiftUI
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

    static func teamShadow(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 18 / 255, green: 42 / 255, blue: 78 / 255, alpha: 1)
            : UIColor(red: 78 / 255, green: 22 / 255, blue: 28 / 255, alpha: 1)
    }

    static func wallTopBevel(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 177 / 255, green: 213 / 255, blue: 244 / 255, alpha: 1)
            : UIColor(red: 247 / 255, green: 179 / 255, blue: 163 / 255, alpha: 1)
    }

    static func wallFrontTop(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 73 / 255, green: 121 / 255, blue: 170 / 255, alpha: 1)
            : UIColor(red: 188 / 255, green: 89 / 255, blue: 73 / 255, alpha: 1)
    }

    static func wallSide(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 41 / 255, green: 72 / 255, blue: 109 / 255, alpha: 1)
            : UIColor(red: 123 / 255, green: 48 / 255, blue: 39 / 255, alpha: 1)
    }

    static func wallMortar(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 34 / 255, green: 59 / 255, blue: 90 / 255, alpha: 1)
            : UIColor(red: 101 / 255, green: 36 / 255, blue: 29 / 255, alpha: 1)
    }

    static func wallShadow(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 24 / 255, green: 38 / 255, blue: 60 / 255, alpha: 0.34)
            : UIColor(red: 60 / 255, green: 22 / 255, blue: 18 / 255, alpha: 0.34)
    }

    static func rimTop(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 184 / 255, green: 219 / 255, blue: 242 / 255, alpha: 1)
            : UIColor(red: 246 / 255, green: 184 / 255, blue: 170 / 255, alpha: 1)
    }

    static func rimFront(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 111 / 255, green: 158 / 255, blue: 198 / 255, alpha: 1)
            : UIColor(red: 207 / 255, green: 116 / 255, blue: 101 / 255, alpha: 1)
    }

    static func rimSide(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 85 / 255, green: 130 / 255, blue: 171 / 255, alpha: 1)
            : UIColor(red: 176 / 255, green: 91 / 255, blue: 78 / 255, alpha: 1)
    }

    static func cliffLight(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 107 / 255, green: 155 / 255, blue: 196 / 255, alpha: 1)
            : UIColor(red: 212 / 255, green: 124 / 255, blue: 109 / 255, alpha: 1)
    }

    static func cliffMid(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 76 / 255, green: 121 / 255, blue: 163 / 255, alpha: 1)
            : UIColor(red: 181 / 255, green: 91 / 255, blue: 78 / 255, alpha: 1)
    }

    static func cliffDark(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 51 / 255, green: 88 / 255, blue: 125 / 255, alpha: 1)
            : UIColor(red: 140 / 255, green: 62 / 255, blue: 53 / 255, alpha: 1)
    }

    static func cliffDeep(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 35 / 255, green: 63 / 255, blue: 92 / 255, alpha: 1)
            : UIColor(red: 102 / 255, green: 42 / 255, blue: 36 / 255, alpha: 1)
    }

    static func groundHighlight(_ side: ArenaSide) -> UIColor {
        side == .blue
            ? UIColor(red: 235 / 255, green: 248 / 255, blue: 1, alpha: 0.42)
            : UIColor(red: 1, green: 238 / 255, blue: 232 / 255, alpha: 0.42)
    }
}

extension Color {
    static func arena(_ color: UIColor) -> Color {
        Color(uiColor: color)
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
