import SwiftUI
import UIKit

enum YoyuWidgetColor {
    private static func dynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            let alpha = traits.userInterfaceStyle == .dark ? darkAlpha : lightAlpha
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: alpha
            )
        })
    }

    static let bgTop = dynamic(light: 0xFFFFFF, dark: 0x1D1C1A)
    static let bgBottom = dynamic(light: 0xF2EFE8, dark: 0x111110)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x24221F, lightAlpha: 0.94, darkAlpha: 0.95)
    static let surfaceBorder = dynamic(light: 0xE6E2D9, dark: 0x33302B)
    static let track = dynamic(light: 0xE5E1D8, dark: 0x2D2A26)

    static let coral = Color(red: 200 / 255, green: 90 / 255, blue: 68 / 255)
    static let coralText = dynamic(light: 0xB34432, dark: 0xF08B7B)
    static let coralButton = Color(red: 179 / 255, green: 75 / 255, blue: 54 / 255)
    static let primaryCTA = dynamic(light: 0x23211F, dark: 0xECE8E1)
    static let primaryCTAFg = dynamic(light: 0xFAF9F6, dark: 0x171615)
    static let violet = dynamic(light: 0xB86B55, dark: 0xD48872)

    static let ink1 = dynamic(light: 0x1D1C1A, dark: 0xF4F2EE)
    static let ink2 = dynamic(light: 0x605D57, dark: 0xABA79F)
    static let ink3 = dynamic(light: 0x858178, dark: 0x848078)
}

enum YoyuWidgetFont {
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy, design: .rounded)
    }

    static func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}
