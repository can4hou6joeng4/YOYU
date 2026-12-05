import SwiftUI
import UIKit
import YoyuCore

enum YoyuColor {
    private static func adaptive(
        light: UInt32,
        lightAlpha: Double = 1.0,
        dark: UInt32,
        darkAlpha: Double = 1.0
    ) -> Color {
        Color(uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor(hex: dark, alpha: darkAlpha)
            }
            return UIColor(hex: light, alpha: lightAlpha)
        })
    }

    // MARK: - Adaptive Surfaces (Scheme D: Pure Paper White & Warm Clay Minimal)
    static let canvas = adaptive(light: 0xF7F6F3, dark: 0x111110)
    static let sheet = adaptive(light: 0xF6F5F1, dark: 0x171615)
    static let waterfallCard = adaptive(light: 0xFFFFFF, dark: 0x1B1A18)
    static let cardTinted = adaptive(light: 0xF2EFE8, dark: 0x22201D)
    static let surface = adaptive(light: 0xEFECE5, dark: 0x24221F)
    static let surfacePressed = adaptive(light: 0xE5E1D8, dark: 0x2E2B27)
    static let keypadKey = adaptive(light: 0xFFFFFF, dark: 0x22201E)
    static let keypadKeyPressed = adaptive(light: 0xF2ECE6, dark: 0x2E2A26)
    static let divider = adaptive(light: 0xE8E5DE, dark: 0xFFFFFF, darkAlpha: 0.08)
    static let cardBorder = adaptive(light: 0xE7E4DC, dark: 0xFFFFFF, darkAlpha: 0.09)
    static let cardShadow = adaptive(light: 0x1D1C1A, lightAlpha: 0.06, dark: 0x000000, darkAlpha: 0.34)
    static let heroShadow = adaptive(light: 0x1D1C1A, lightAlpha: 0.07, dark: 0x000000, darkAlpha: 0.42)
    static let coverPlaceholder = adaptive(light: 0xECE9E1, dark: 0x211F1C)
    static let segmentedTrack = adaptive(light: 0xEAE7DF, dark: 0x141312)
    static let segmentedActive = adaptive(light: 0xFFFFFF, dark: 0x2A2724)

    // MARK: - Adaptive Inks (WCAG AA Verified on Warm Paper & Charcoal)
    static let ink1 = adaptive(light: 0x1D1C1A, dark: 0xF4F2EE)
    static let ink2 = adaptive(light: 0x605D57, dark: 0xABA79F)
    static let ink3 = adaptive(light: 0x858178, dark: 0x848078)

    // MARK: - Muted Terracotta / Warm Clay Interactive Accents
    static let lavenderText = adaptive(light: 0x9C5540, dark: 0xDF9C86)
    static let lavenderSurface = adaptive(light: 0xF5EAE6, dark: 0xC47962, darkAlpha: 0.18)
    static let lavenderBorder = adaptive(light: 0xE4C7BC, dark: 0xDF9C86, darkAlpha: 0.34)
    static let violetControl = adaptive(light: 0xAE644E, dark: 0xD48872)

    // MARK: - Trend Chart Tokens
    static let chartStroke = adaptive(light: 0xAE644E, dark: 0xD9917B)
    static let chartAreaTop = adaptive(light: 0xB86B55, lightAlpha: 0.24, dark: 0xD48872, darkAlpha: 0.30)
    static let chartGrid = adaptive(light: 0xE2DFD7, dark: 0xFFFFFF, darkAlpha: 0.10)

    // MARK: - Charcoal Ink Primary CTA & Spotlight Surfaces
    /// Signature quiet charcoal primary CTA (`#23211F` in light, warm alabaster `#ECE8E1` in dark)
    static let primaryCTABg = adaptive(light: 0x23211F, dark: 0xECE8E1)
    static let primaryCTAFg = adaptive(light: 0xFAF9F6, dark: 0x171615)
    static let primaryCTAShadow = adaptive(light: 0x23211F, lightAlpha: 0.18, dark: 0x000000, darkAlpha: 0.36)
    /// Dark contrast spotlight card (`#23211F` in light, elevated `#1E1C1A` in dark)
    static let spotlightCardBg = adaptive(light: 0x23211F, dark: 0x1E1C1A)
    static let spotlightCardBorder = adaptive(light: 0xFFFFFF, lightAlpha: 0.08, dark: 0xFFFFFF, darkAlpha: 0.10)
    static let spotlightPrimary = Color(hex: 0xF8F6F2)
    static let spotlightSecondary = Color(hex: 0xF8F6F2).opacity(0.70)
    static let spotlightMuted = Color(hex: 0xF8F6F2).opacity(0.50)
    static let spotlightAccentCyan = Color(hex: 0xE2AB97)
    static let spotlightAccentLavender = Color(hex: 0xE8C8BA)
    static let spotlightPillBg = Color(hex: 0xD48872).opacity(0.22)

    // MARK: - Financial Core Semantic Accents
    static let coral = Color(hex: 0xC85A44)
    /// Tuned >= 4.5:1 WCAG AA contrast with white label text
    static let coralButton = Color(hex: 0xB34B36)
    /// Tuned >= 5.0:1 contrast on both warm paper & dark charcoal surfaces
    static let coralText = adaptive(light: 0xB34432, dark: 0xF08B7B)
    /// Semantic destructive red distinct from primary CTAs
    static let destructive = adaptive(light: 0xC53B30, dark: 0xF07167)
    static let sage = adaptive(light: 0x3D7A5E, dark: 0x7BC9A4)
    /// Vertical timeline connector rail
    static let timelineRail = adaptive(light: 0xE0DDD5, dark: 0xFFFFFF, darkAlpha: 0.12)

    // MARK: - Semantic Status Badges (Muted Sage / Warm Ochre)
    static let mintBadgeBg = adaptive(light: 0xEAF4EE, dark: 0x1C3128)
    static let mintBadgeFg = adaptive(light: 0x387056, dark: 0xA8DFC3)
    static let amberBadgeBg = adaptive(light: 0xF8EFE1, dark: 0x362A1B)
    static let amberBadgeFg = adaptive(light: 0x94612B, dark: 0xEBC996)

    // MARK: - Disabled & Toast Surfaces
    static let disabledCTABg = adaptive(light: 0xE8E5DD, dark: 0xFFFFFF, darkAlpha: 0.08)
    static let disabledCTAFg = adaptive(light: 0x9A968E, dark: 0x7A7770)
    static let toastBg = adaptive(light: 0x23211F, dark: 0x2C2A27)
    static let toastFg = Color(hex: 0xF7F5F0)

    // MARK: - Adaptive Foreground Tokens on Soft Paper Hero Surfaces (Scheme D)
    static let onHeroPrimary = adaptive(light: 0x1D1C1A, dark: 0xF5F3EF)
    static let onHeroSecondary = adaptive(light: 0x5C5952, dark: 0xB8B3AA)
    static let onHeroMuted = adaptive(light: 0x858178, dark: 0x8A857D)
    static let onHeroPillBg = adaptive(light: 0x1D1C1A, lightAlpha: 0.05, dark: 0xFFFFFF, darkAlpha: 0.08)
    static let onHeroPillBorder = adaptive(light: 0x1D1C1A, lightAlpha: 0.09, dark: 0xFFFFFF, darkAlpha: 0.13)
    static let onHeroReadoutScrim = adaptive(light: 0x1D1C1A, lightAlpha: 0.045, dark: 0xFFFFFF, darkAlpha: 0.055)
    static let onHeroTrackBg = adaptive(light: 0x1D1C1A, lightAlpha: 0.10, dark: 0xFFFFFF, darkAlpha: 0.14)
    static let onHeroTrackFill = adaptive(light: 0xB86B55, dark: 0xD48872)
    static let onHeroOverspent = adaptive(light: 0xB34432, dark: 0xF08B7B)
    static let opaqueGlassFallback = adaptive(light: 0xECE9E1, dark: 0x282522)

    // MARK: - Soft Paper Hero Gradient Stops (Adaptive Light / Dark)
    static let heroTop = adaptive(light: 0xFFFFFF, dark: 0x1F1E1C)
    static let heroMid = adaptive(light: 0xF5F2EB, dark: 0x25221F)
    static let heroBottom = adaptive(light: 0xECE6DB, dark: 0x2B2723)
    static let heroGlowWarm = adaptive(light: 0xD8B094, lightAlpha: 0.22, dark: 0xD48872, darkAlpha: 0.14)
    static let heroGlowSoft = adaptive(light: 0xE3D9C8, lightAlpha: 0.35, dark: 0x161412, darkAlpha: 0.45)
    static let heroBorder = adaptive(light: 0xE5E1D8, dark: 0xFFFFFF, darkAlpha: 0.10)
}

enum YoyuGradient {
    /// Scheme D soft warm-paper gradient (Trend & Secondary Hero)
    static let hero = LinearGradient(
        stops: [
            .init(color: YoyuColor.heroTop, location: 0.0),
            .init(color: YoyuColor.heroMid, location: 0.58),
            .init(color: YoyuColor.heroBottom, location: 1.0),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Home & Setup airy alabaster-to-linen gradient
    static let welcome = LinearGradient(
        stops: [
            .init(color: YoyuColor.heroTop, location: 0.0),
            .init(color: YoyuColor.heroMid, location: 0.62),
            .init(color: YoyuColor.heroBottom, location: 1.0),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Quiet charcoal-to-warm-umber celebratory card gradient (WishCelebrationSheet & Welcome emblem)
    static let outcome = LinearGradient(
        stops: [
            .init(color: Color(hex: 0x23211F), location: 0.0),
            .init(color: Color(hex: 0x352E2A), location: 0.58),
            .init(color: Color(hex: 0x5C463C), location: 1.0),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Full-bleed curved soft-paper hero header backdrop (`rounded-b-[2.75rem]`).
struct YoyuAerisHeaderBackdrop: View {
    var gradient: LinearGradient = YoyuGradient.welcome
    var bottomCornerRadius: CGFloat = 40

    var body: some View {
        let shape = UnevenRoundedRectangle(
            cornerRadii: .init(
                topLeading: 0,
                bottomLeading: bottomCornerRadius,
                bottomTrailing: bottomCornerRadius,
                topTrailing: 0
            ),
            style: .continuous
        )

        shape
            .fill(gradient)
            .overlay {
                ZStack {
                    RadialGradient(
                        colors: [
                            YoyuColor.heroGlowWarm,
                            YoyuColor.heroGlowWarm.opacity(0.35),
                            .clear,
                        ],
                        center: UnitPoint(x: 0.88, y: 0.14),
                        startRadius: 8,
                        endRadius: 240
                    )

                    RadialGradient(
                        colors: [
                            YoyuColor.heroGlowSoft.opacity(0.72),
                            .clear,
                        ],
                        center: UnitPoint(x: 0.12, y: 0.92),
                        startRadius: 6,
                        endRadius: 210
                    )
                }
                .clipShape(shape)
            }
            .overlay(
                shape.strokeBorder(YoyuColor.heroBorder, lineWidth: 1)
            )
            .shadow(color: YoyuColor.heroShadow, radius: 18, y: 8)
            .accessibilityHidden(true)
    }
}

/// Soft-paper curved gradient card with subtle warm glow and hairline border.
struct YoyuHeroSurface: View {
    var gradient: LinearGradient = YoyuGradient.hero
    var cornerRadius: CGFloat = 28

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        gradient
            .overlay {
                // 使用全边界 RadialGradient 绘制柔和氛围光晕，避免内部子视图尺寸引发矩形硬裁切。
                ZStack {
                    RadialGradient(
                        colors: [
                            YoyuColor.heroGlowWarm,
                            YoyuColor.heroGlowWarm.opacity(0.3),
                            .clear,
                        ],
                        center: UnitPoint(x: 0.86, y: 0.16),
                        startRadius: 6,
                        endRadius: 190
                    )

                    RadialGradient(
                        colors: [
                            YoyuColor.heroGlowSoft.opacity(0.65),
                            .clear,
                        ],
                        center: UnitPoint(x: 0.14, y: 0.90),
                        startRadius: 6,
                        endRadius: 180
                    )
                }
            }
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(YoyuColor.heroBorder, lineWidth: 1)
            )
            .shadow(color: YoyuColor.heroShadow, radius: 14, y: 6)
            .accessibilityHidden(true)
    }
}

/// Adaptive top-bar / status capsule with soft glass tint and opaque Reduce-Transparency fallback.
struct YoyuGlassCapsule: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    var isOnHero: Bool = false

    var body: some View {
        if isOnHero {
            Capsule()
                .fill(reduceTransparency ? YoyuColor.opaqueGlassFallback : YoyuColor.onHeroPillBg)
                .overlay(
                    Capsule()
                        .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                )
        } else if reduceTransparency {
            Capsule()
                .fill(YoyuColor.opaqueGlassFallback)
                .overlay(
                    Capsule()
                        .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                )
        } else {
            Capsule()
                .fill(colorScheme == .dark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(YoyuColor.waterfallCard))
                .overlay(
                    Capsule()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.clear)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                )
                .shadow(color: YoyuColor.cardShadow.opacity(colorScheme == .dark ? 0 : 0.7), radius: 6, y: 2)
        }
    }
}

enum YoyuBadgeTone {
    case mint
    case amber
    case lavender

    var background: Color {
        switch self {
        case .mint: YoyuColor.mintBadgeBg
        case .amber: YoyuColor.amberBadgeBg
        case .lavender: YoyuColor.lavenderSurface
        }
    }

    var foreground: Color {
        switch self {
        case .mint: YoyuColor.mintBadgeFg
        case .amber: YoyuColor.amberBadgeFg
        case .lavender: YoyuColor.lavenderText
        }
    }
}

struct YoyuStatusBadge: View {
    let text: String
    let tone: YoyuBadgeTone

    var body: some View {
        Text(text)
            .yoyuFont(size: 11.5, weight: .medium, relativeTo: .caption)
            .foregroundStyle(tone.foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(tone.background))
    }
}

private struct YoyuScaledFontModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo textStyle: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

struct YoyuDivider: View {
    var body: some View {
        Rectangle()
            .fill(YoyuColor.divider)
            .frame(height: 1)
    }
}

/// Shared tactile press feedback style for interactive pills, cards, and action rows.
/// Honors `@Environment(\.accessibilityReduceMotion)` by falling back to opacity-only feedback.
struct YoyuPressButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var pressedScale: CGFloat = 0.97
    var pressedOpacity: Double = 0.84

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? pressedOpacity : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Warm-paper styled bottom sheet for confirming tag removal, matching YOYU's Scheme D sheet aesthetic.
struct YoyuDeleteTagConfirmationSheet: View {
    let tag: String
    let hintText: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(YoyuColor.destructive.opacity(0.11))
                        .frame(width: 40, height: 40)
                        .overlay(
                            Circle()
                                .strokeBorder(YoyuColor.destructive.opacity(0.22), lineWidth: 0.75)
                        )
                    Image(systemName: "tag.slash")
                        .yoyuFont(size: 16, weight: .semibold, relativeTo: .body)
                        .foregroundStyle(YoyuColor.destructive)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("移出标签")
                        .yoyuFont(size: 17, weight: .bold, relativeTo: .headline)
                        .foregroundStyle(YoyuColor.ink1)
                    Text("确认后将从备选标签栏移除")
                        .yoyuFont(size: 12, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)
                }

                Spacer(minLength: 8)

                Text(tag)
                    .yoyuFont(size: 13, weight: .semibold, relativeTo: .footnote)
                    .foregroundStyle(YoyuColor.ink1)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Capsule().fill(YoyuColor.waterfallCard))
                    .overlay(Capsule().strokeBorder(YoyuColor.cardBorder, lineWidth: 0.85))
            }

            Text(hintText)
                .yoyuFont(size: 13, relativeTo: .footnote)
                .foregroundStyle(YoyuColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(YoyuColor.surface)
                )
                .padding(.top, 14)

            HStack(spacing: 10) {
                Button {
                    onCancel()
                } label: {
                    Text("取消")
                        .yoyuFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(YoyuColor.surface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                .accessibilityIdentifier("delete-tag-cancel-button")

                Button(role: .destructive) {
                    onConfirm()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash")
                            .yoyuFont(size: 13.5, weight: .semibold, relativeTo: .footnote)
                        Text("删除标签")
                            .yoyuFont(size: 14.5, weight: .bold, relativeTo: .subheadline)
                    }
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(YoyuColor.destructive)
                            .shadow(color: YoyuColor.destructive.opacity(0.22), radius: 10, y: 4)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                .accessibilityIdentifier("delete-tag-confirm-button")
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .yoyuAutoSheet(initialHeight: 224)
    }
}

/// Shared primary rounded-rect CTA content enforcing Aeris deep plum button styling (`rounded-2xl`, `#211a35`).
struct YoyuCTALabel: View {
    let title: String
    var icon: String? = nil
    var loadingTitle: String? = nil
    var isEnabled: Bool = true
    var isSubmitting: Bool = false
    var height: CGFloat = 48
    var cornerRadius: CGFloat = 16

    private var showsActiveStyle: Bool {
        isEnabled || isSubmitting
    }

    var body: some View {
        HStack(spacing: 8) {
            if isSubmitting {
                ProgressView()
                    .controlSize(.small)
                    .tint(YoyuColor.primaryCTAFg)
            } else if let icon {
                Image(systemName: icon)
                    .yoyuFont(size: 14, weight: .semibold, relativeTo: .subheadline)
            }
            Text(isSubmitting ? (loadingTitle ?? title) : title)
                .yoyuFont(size: 15, weight: .bold, relativeTo: .headline)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(showsActiveStyle ? YoyuColor.primaryCTAFg : YoyuColor.disabledCTAFg)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(showsActiveStyle ? YoyuColor.primaryCTABg : YoyuColor.disabledCTABg)
                .shadow(
                    color: showsActiveStyle ? YoyuColor.primaryCTAShadow : .clear,
                    radius: 12,
                    y: 5
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// Aeris Screen 2/3 soft circular icon button (`h-10/11 w-10/11 rounded-full bg-[#f0edf4]`).
struct YoyuCircleIconButtonLabel: View {
    let systemImage: String
    var size: CGFloat = 36
    var iconSize: CGFloat = 14
    var isTinted: Bool = false

    var body: some View {
        Image(systemName: systemImage)
            .yoyuFont(size: iconSize, weight: .semibold, relativeTo: .subheadline)
            .foregroundStyle(isTinted ? YoyuColor.lavenderText : YoyuColor.ink2)
            .frame(width: size, height: size)
            .background(
                Circle()
                    .fill(isTinted ? YoyuColor.lavenderSurface : YoyuColor.surface)
                    .overlay(
                        Circle()
                            .strokeBorder(isTinted ? YoyuColor.lavenderBorder : YoyuColor.cardBorder, lineWidth: 0.75)
                    )
            )
            .yoyuHitTarget(minWidth: 44, minHeight: 44)
    }
}

/// Semantic icon & soft tint mapping for YOYU transaction categories (mirrors Aeris Screen 3 timeline badges).
enum YoyuCategoryVisual {
    struct Style {
        let symbol: String
        let bg: Color
        let fg: Color
    }

    static func style(for record: TransactionRecord) -> Style {
        if record.type == .income {
            return Style(symbol: "arrow.down.left", bg: YoyuColor.mintBadgeBg, fg: YoyuColor.mintBadgeFg)
        }
        let key = record.category.trimmingCharacters(in: .whitespacesAndNewlines)
        switch key {
        case "餐饮":
            return Style(symbol: "fork.knife", bg: YoyuColor.amberBadgeBg, fg: YoyuColor.amberBadgeFg)
        case "饮品", "咖啡":
            return Style(symbol: "cup.and.saucer", bg: YoyuColor.amberBadgeBg, fg: YoyuColor.amberBadgeFg)
        case "出行":
            return Style(symbol: "tram.fill", bg: YoyuColor.lavenderSurface, fg: YoyuColor.lavenderText)
        case "购物":
            return Style(symbol: "bag", bg: YoyuColor.lavenderSurface, fg: YoyuColor.lavenderText)
        case "运动":
            return Style(symbol: "figure.run", bg: YoyuColor.mintBadgeBg, fg: YoyuColor.mintBadgeFg)
        case "日用":
            return Style(symbol: "basket", bg: YoyuColor.surface, fg: YoyuColor.ink2)
        default:
            if key.isEmpty {
                return Style(symbol: "yensign", bg: YoyuColor.surface, fg: YoyuColor.ink2)
            }
            return Style(symbol: "tag", bg: YoyuColor.lavenderSurface, fg: YoyuColor.lavenderText)
        }
    }
}

/// Automatically sizes a bottom sheet to hug its intrinsic content cleanly without awkward dead space at the bottom,
/// capping neatly at `maxFraction` of window height with internal scrolling when content grows.
private struct YoyuAutoSheetModifier: ViewModifier {
    let initialHeight: CGFloat
    let minHeight: CGFloat
    let maxFraction: CGFloat
    let allowsExpandToLarge: Bool

    @State private var measuredContentHeight: CGFloat
    @State private var selectedDetent: PresentationDetent

    init(
        initialHeight: CGFloat,
        minHeight: CGFloat = 120,
        maxFraction: CGFloat = 0.82,
        allowsExpandToLarge: Bool = false
    ) {
        self.initialHeight = initialHeight
        self.minHeight = minHeight
        self.maxFraction = maxFraction
        self.allowsExpandToLarge = allowsExpandToLarge
        _measuredContentHeight = State(initialValue: initialHeight)
        _selectedDetent = State(initialValue: .height(initialHeight))
    }

    private var screenHeight: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windowScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return windowScene?.keyWindow?.bounds.height ?? windowScene?.screen.bounds.height ?? 852
    }

    private var resolvedDetentHeight: CGFloat {
        // PresentationDetent.height measures the safe-area interior height; UIKit adds bottom safe-area inset outside it.
        let maxAllowed = max(minHeight, floor(screenHeight * maxFraction))
        return min(maxAllowed, max(minHeight, measuredContentHeight))
    }

    func body(content: Content) -> some View {
        let primaryDetent = PresentationDetent.height(resolvedDetentHeight)
        let detents: Set<PresentationDetent> = allowsExpandToLarge
            ? [primaryDetent, .large]
            : [primaryDetent]

        return ScrollView(showsIndicators: false) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    ceil(proxy.size.height)
                } action: { newHeight in
                    guard newHeight > 0, abs(newHeight - measuredContentHeight) > 1 else { return }
                    measuredContentHeight = newHeight
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity)
        .presentationDetents(detents, selection: $selectedDetent)
        .onChange(of: resolvedDetentHeight) { _, newHeight in
            if selectedDetent != .large {
                selectedDetent = .height(newHeight)
            }
        }
        .presentationDragIndicator(.visible)
        .presentationBackground(YoyuColor.sheet)
        .presentationCornerRadius(28)
    }
}

extension View {
    func yoyuFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        relativeTo textStyle: Font.TextStyle = .body
    ) -> some View {
        modifier(YoyuScaledFontModifier(size: size, weight: weight, design: design, relativeTo: textStyle))
    }

    func yoyuSheet(detents: Set<PresentationDetent>) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .top)
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationBackground(YoyuColor.sheet)
            .presentationCornerRadius(28)
    }

    func yoyuAutoSheet(
        initialHeight: CGFloat,
        minHeight: CGFloat = 120,
        maxFraction: CGFloat = 0.82,
        allowsExpandToLarge: Bool = false
    ) -> some View {
        modifier(
            YoyuAutoSheetModifier(
                initialHeight: initialHeight,
                minHeight: minHeight,
                maxFraction: maxFraction,
                allowsExpandToLarge: allowsExpandToLarge
            )
        )
    }

    func yoyuKeyboardDoneToolbar(onDone: @escaping () -> Void) -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成", action: onDone)
                    .yoyuFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                    .foregroundStyle(YoyuColor.lavenderText)
            }
        }
    }

    /// Expands an inline button or pill's interactive tap target to meet 44×44pt ergonomics without inflating visual size.
    nonisolated func yoyuHitTarget(minWidth: CGFloat = 44, minHeight: CGFloat = 44, alignment: Alignment = .center) -> some View {
        frame(minWidth: minWidth, minHeight: minHeight, alignment: alignment)
            .contentShape(Rectangle())
    }
}

enum YoyuDateBounds {
    case unrestricted
    case from(Date)
    case through(Date)
}

/// Clock-style compact trigger chip showing the current date or count selection with active Aeris lavender state.
struct YoyuSelectorChipLabel: View {
    let title: String
    var isExpanded: Bool = false
    var fullWidth: Bool = false
    var height: CGFloat = 34

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .yoyuFont(size: 14, weight: .medium, relativeTo: .subheadline)
                .monospacedDigit()
                .foregroundStyle(isExpanded ? YoyuColor.lavenderText : YoyuColor.ink1)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            if fullWidth {
                Spacer(minLength: 4)
            }

            Image(systemName: "chevron.up.chevron.down")
                .yoyuFont(size: 11, weight: .medium, relativeTo: .caption2)
                .foregroundStyle(isExpanded ? YoyuColor.lavenderText : YoyuColor.ink3)
        }
        .padding(.horizontal, 11)
        .frame(maxWidth: fullWidth ? .infinity : nil, alignment: .leading)
        .frame(height: height)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isExpanded ? YoyuColor.lavenderSurface : YoyuColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isExpanded ? YoyuColor.lavenderBorder : YoyuColor.cardBorder, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Shared adaptive 3D wheel enclosure mirroring iPhone Clock's inline wheel surface.
struct YoyuWheelContainer<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .scaleEffect(0.88)
            .frame(maxWidth: .infinity)
            .frame(height: 186)
            .clipped()
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(YoyuColor.waterfallCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                    )
            )
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .tint(YoyuColor.violetControl)
    }
}

/// Shared inline 3D wheel date picker supporting open, lower-bounded, or upper-bounded date ranges.
struct YoyuWheelDatePicker: View {
    let label: String
    @Binding var selection: Date
    var bounds: YoyuDateBounds = .unrestricted

    var body: some View {
        YoyuWheelContainer {
            Group {
                switch bounds {
                case .unrestricted:
                    DatePicker(label, selection: $selection, displayedComponents: .date)
                case .from(let minDate):
                    DatePicker(label, selection: $selection, in: minDate..., displayedComponents: .date)
                case .through(let maxDate):
                    DatePicker(label, selection: $selection, in: ...maxDate, displayedComponents: .date)
                }
            }
            .datePickerStyle(.wheel)
            .labelsHidden()
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: Double = 1.0) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: CGFloat(alpha))
    }
}

enum ImageCompression {
    static func compressToJPEG(_ data: Data, maxDimension: CGFloat = 480) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1.0, maxDimension / max(size.width, size.height))
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return rendered.jpegData(compressionQuality: 0.82)
    }
}
