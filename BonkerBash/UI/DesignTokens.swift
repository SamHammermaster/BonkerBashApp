import SwiftUI

extension Color {
    /// Warm storybook outline used across web CSS (`#3b2416`).
    static let bbEspressoInk = Color(bbHex: 0x3B2416)
    static let bbEspressoInkSoft = Color(bbHex: 0x4A2D1B)

    static let bbInk = Color(bbHex: 0x0F172A)
    static let bbStroke = Color(bbHex: 0x0D1526)
    static let bbNavyHi = Color(bbHex: 0x2A4068)
    static let bbNavy = Color(bbHex: 0x1D2D4A)
    static let bbNavyDeep = Color(bbHex: 0x121C30)
    static let bbSlateCard = Color(bbHex: 0x243759)

    static let bbText = Color(bbHex: 0xF4F8FF)
    static let bbTextSoft = Color(bbHex: 0xBFD1EE)
    static let bbTextMuted = Color(bbHex: 0x8EA7CC)

    static let bbGoldHi = Color(bbHex: 0xFFE866)
    static let bbGold = Color(bbHex: 0xFFBE26)
    static let bbGoldDeep = Color(bbHex: 0xD98200)
    static let bbGoldLip = Color(bbHex: 0x9E5600)

    static let bbBlueHi = Color(bbHex: 0x5CC3FF)
    static let bbBlue = Color(bbHex: 0x2389F5)
    static let bbBlueDeep = Color(bbHex: 0x155EC2)
    static let bbBlueLip = Color(bbHex: 0x0D3E87)

    static let bbEmeraldHi = Color(bbHex: 0x70F054)
    static let bbEmerald = Color(bbHex: 0x34C724)
    static let bbEmeraldDeep = Color(bbHex: 0x1E9616)
    static let bbEmeraldLip = Color(bbHex: 0x12690C)

    static let bbPurpleHi = Color(bbHex: 0xD896FF)
    static let bbPurple = Color(bbHex: 0x9B4DFF)
    static let bbPurpleDeep = Color(bbHex: 0x6B21D4)

    static let bbRedHi = Color(bbHex: 0xFF7B7B)
    static let bbRed = Color(bbHex: 0xE53935)
    static let bbRedDeep = Color(bbHex: 0xB71C1C)

    static let bbSkyTop = Color(bbHex: 0x5CC3FF)
    static let bbTurfTop = Color(bbHex: 0x4EE034)

    /// Home sky from the v1 mock, kept inside the storybook purple/gold set.
    static let bbHomeSkyHi = Color(bbHex: 0xC9A6FF)
    static let bbHomeSky = Color(bbHex: 0x8B62E8)
    static let bbHomeSkyDeep = Color(bbHex: 0x5B3BB5)
    static let bbHomePanel = Color(bbHex: 0x6A45C4)
    static let bbHomePill = Color(bbHex: 0x3D2478)
    static let bbParchment = Color(bbHex: 0xFFF4DC)
    static let bbParchmentDeep = Color(bbHex: 0xF0D7A8)

    init(bbHex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((bbHex >> 16) & 0xFF) / 255,
            green: Double((bbHex >> 8) & 0xFF) / 255,
            blue: Double(bbHex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

extension Font {
    static func bbDisplay(_ size: CGFloat) -> Font {
        .custom("ArchivoBlack-Regular", size: size)
    }

    static func bbUI(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .custom("Rubik", size: size).weight(weight)
    }
}

enum BBMetrics {
    static let minTouch: CGFloat = 44
    static let cardRadius: CGFloat = 16
    static let controlRadius: CGFloat = 12
    static let screenPadding: CGFloat = 16
}

extension Color {
    init(bbHexString: String) {
        let cleaned = bbHexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(bbHex: UInt32(value))
    }
}
