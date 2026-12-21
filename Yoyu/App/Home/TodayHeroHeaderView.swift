import SwiftUI
import YoyuCore

struct TodayHeroHeaderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var heroPrefixSize: CGFloat = 28
    @ScaledMetric(relativeTo: .largeTitle) private var heroDigitsSize: CGFloat = 48
    @ScaledMetric(relativeTo: .largeTitle) private var heroFractionSize: CGFloat = 30
    @State private var privacyHapticTrigger = 0

    let snap: YoyuSnapshot
    private let calendar = BudgetCalendar()

    private var greetingText: String {
        let hour = calendar.calendar.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "早上好"
        case 12..<18: return "下午好"
        default: return "晚上好"
        }
    }

    var body: some View {
        let isPending = snap.displayState == .pending
        let isOverspent = snap.todayAvailableCents < 0
        let clampedRatio = min(1.0, max(0.0, snap.todayRemainingRatio))

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(YoyuColor.onHeroPillBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                            )
                        YoyuBrandMark(size: 18, color: YoyuColor.onHeroPrimary)
                    }
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(greetingText)
                            .yoyuFont(size: 11.5, weight: .regular, relativeTo: .caption)
                            .foregroundStyle(YoyuColor.onHeroMuted)
                        Text("\(snap.cycleName) · 剩 \(snap.daysUntilPayday) 天")
                            .yoyuFont(size: 13.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Button {
                        model.isTrendSheetPresented = true
                    } label: {
                        Image(systemName: "chart.xyaxis.line")
                            .yoyuFont(size: 13.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                            .frame(width: 34, height: 34)
                            .background(YoyuGlassCapsule(isOnHero: true))
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
                    .accessibilityIdentifier("top-trend-button")
                    .accessibilityLabel("查看支出趋势")

                    Button {
                        model.isChecklistPresented = true
                    } label: {
                        let count = model.state.plans.count
                        HStack(spacing: 4) {
                            Text(count > 0 ? "物志 (\(count))" : "物志")
                            if snap.overduePlanCount > 0 {
                                Circle()
                                    .fill(YoyuColor.coral)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .yoyuFont(size: 13, weight: .semibold, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.onHeroPrimary)
                        .lineLimit(1)
                        .padding(.horizontal, 11)
                        .frame(height: 34)
                        .background(YoyuGlassCapsule(isOnHero: true))
                        .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
                    .accessibilityIdentifier("top-checklist-button")

                    Button {
                        model.isBalanceSettingsPresented = true
                    } label: {
                        Text("余额")
                            .yoyuFont(size: 13, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                            .lineLimit(1)
                            .padding(.horizontal, 11)
                            .frame(height: 34)
                            .background(YoyuGlassCapsule(isOnHero: true))
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
                    .accessibilityIdentifier("top-balance-button")
                }
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
            }

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: isPending ? "calendar.badge.clock" : (isOverspent ? "exclamationmark.triangle" : "sparkles"))
                            .yoyuFont(size: 12, weight: .medium, relativeTo: .caption)
                            .foregroundStyle(isOverspent ? YoyuColor.onHeroOverspent : YoyuColor.onHeroSecondary)
                        Text(isPending ? "待开始 · 预计每日可用" : "今天还可花")
                            .yoyuFont(size: 13.5, weight: .medium, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.onHeroSecondary)
                    }

                    SplitAmountText(
                        cents: snap.todayAvailableCents,
                        prefix: isOverspent ? "-¥" : "¥",
                        integerFont: .system(size: heroDigitsSize, weight: .heavy, design: .rounded),
                        fractionFont: .system(size: heroFractionSize, weight: .bold, design: .rounded),
                        integerColor: isOverspent ? YoyuColor.onHeroOverspent : YoyuColor.onHeroPrimary,
                        fractionColor: isOverspent ? YoyuColor.onHeroOverspent.opacity(0.75) : YoyuColor.onHeroSecondary.opacity(0.85),
                        prefixFont: .system(size: heroPrefixSize, weight: .bold, design: .rounded),
                        prefixColor: isOverspent ? YoyuColor.onHeroOverspent.opacity(0.92) : YoyuColor.onHeroSecondary
                    )
                    .tracking(-1.2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.52)
                    .blur(radius: model.privacyBlur ? 8 : 0)
                    .accessibilityLabel(model.privacyBlur ? "金额已隐藏" : MoneyFormatter.currency(cents: snap.todayAvailableCents))
                    .padding(.top, 2)
                }

                Spacer(minLength: 8)

                Button {
                    privacyHapticTrigger += 1
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                        model.privacyBlur.toggle()
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(YoyuColor.onHeroPillBg)
                            .frame(width: 44, height: 44)
                            .overlay(
                                Circle()
                                    .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                            )
                        Image(systemName: model.privacyBlur ? "eye.slash" : "eye")
                            .yoyuFont(size: 17, weight: .regular, relativeTo: .body)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                    }
                    .yoyuHitTarget(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.94))
                .accessibilityIdentifier("home-privacy-toggle")
                .accessibilityLabel(model.privacyBlur ? "显示金额" : "隐藏金额")
                .padding(.bottom, 6)
            }
            .padding(.top, 20)

            VStack(alignment: .leading, spacing: 9) {
                Group {
                    if isPending {
                        Text("距开始还有 \(snap.daysUntilStart) 天 · 当前余额 \(MoneyFormatter.currency(cents: snap.currentBalanceCents))")
                    } else if isOverspent {
                        Text("已超支 \(MoneyFormatter.currency(cents: abs(snap.todayAvailableCents))) · 明日自动重算")
                    } else if snap.todayPlanDeductedCents > 0 {
                        Text("日均 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents)) · 计划留 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyWishReserveCents)) · 已拨入 \(MoneyFormatter.wholeOrCurrency(cents: snap.todayPlanDeductedCents)) · 已花 \(MoneyFormatter.currency(cents: snap.todaySpentCents))")
                    } else if snap.dailyWishReserveCents > 0 {
                        Text("日均 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents)) · 计划留 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyWishReserveCents)) · 已花 \(MoneyFormatter.currency(cents: snap.todaySpentCents))")
                    } else {
                        Text("日均 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents)) · 已花 \(MoneyFormatter.currency(cents: snap.todaySpentCents))")
                    }
                }
                .yoyuFont(size: 12, weight: .regular, relativeTo: .footnote)
                .foregroundStyle(isOverspent ? YoyuColor.onHeroOverspent : YoyuColor.onHeroSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .blur(radius: model.privacyBlur ? 5 : 0)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(isOverspent ? YoyuColor.coral.opacity(0.28) : YoyuColor.onHeroTrackBg)
                        Capsule()
                            .fill(isOverspent ? YoyuColor.coral : YoyuColor.onHeroTrackFill)
                            .frame(width: geo.size.width * clampedRatio)
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: clampedRatio)
                    }
                }
                .frame(height: 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("今日可花进度")
                .accessibilityValue(isOverspent ? "已超支" : "剩余 \(Int((clampedRatio * 100).rounded()))%")
            }
            .padding(.top, 14)
        }
        .padding(.horizontal, 20)
        .padding(.top, 60)
        .padding(.bottom, 20)
        .background(YoyuAerisHeaderBackdrop(gradient: YoyuGradient.welcome, bottomCornerRadius: 38))
        .sensoryFeedback(.selection, trigger: privacyHapticTrigger)
    }
}
