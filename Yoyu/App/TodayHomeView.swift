import SwiftUI
import UIKit
import YoyuCore

struct TodayHomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var heroPrefixSize: CGFloat = 28
    @ScaledMetric(relativeTo: .largeTitle) private var heroDigitsSize: CGFloat = 48
    @State private var longPressedRecordID: UUID?
    @State private var swipedRecordID: UUID?
    @State private var tagHapticTrigger = 0
    @State private var privacyHapticTrigger = 0
    private let calendar = BudgetCalendar()

    private static let dayHeaderFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let formatter = DateFormatter()
        formatter.calendar = cal.calendar
        formatter.timeZone = cal.calendar.timeZone
        formatter.locale = cal.calendar.locale
        formatter.dateFormat = "M月d日 EEEE"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let formatter = DateFormatter()
        formatter.calendar = cal.calendar
        formatter.timeZone = cal.calendar.timeZone
        formatter.locale = cal.calendar.locale
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let shortDayFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let formatter = DateFormatter()
        formatter.calendar = cal.calendar
        formatter.timeZone = cal.calendar.timeZone
        formatter.locale = cal.calendar.locale
        formatter.dateFormat = "M/d"
        return formatter
    }()

    private var greetingText: String {
        let hour = calendar.calendar.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "早上好"
        case 12..<18: return "下午好"
        default: return "晚上好"
        }
    }

    private var recentFourDays: DailySpendingSeries {
        DailySpendingSeriesBuilder.build(
            records: model.state.records,
            cycle: model.state.cycle,
            range: .sevenDays,
            now: Date(),
            calendar: calendar
        )
    }

    var body: some View {
        @Bindable var bindableModel = model
        let snap = model.snapshot

        ZStack(alignment: .bottom) {
            YoyuColor.canvas.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // Aeris Screen 1 Full-bleed curved atmospheric hero header
                    aerisHeroHeader(snap: snap)

                    VStack(alignment: .leading, spacing: 18) {
                        // Overdue wish alert banner (if any)
                        if let overdue = model.state.plans.first(where: { $0.status == .overdue }) {
                            overdueBanner(overdue)
                        }

                        // Aeris Screen 1 dual highlight cards ("Your places" -> 周期概览 + 攒愿/物志速览)
                        overviewCardsSection(snap: snap)

                        // Aeris Screen 1 dark spotlight card ("Next 3 hours" -> 近期消费节奏 + 趋势入口)
                        recentRhythmSpotlightCard(snap: snap)

                        // Aeris Screen 3 carded vertical timeline ("Afternoon timeline" -> 流水时间轴)
                        timelineSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 108)
                }
            }
            .ignoresSafeArea(edges: .top)

            // Floating "+ 记一笔" CTA (no bottom scrim/tab bar so cards below stay crisp)
            if snap.displayState != .pending {
                Button {
                    model.isQuickEntryPresented = true
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "plus")
                            .yoyuFont(size: 13.5, weight: .bold, relativeTo: .subheadline)
                        Text("记一笔")
                            .yoyuFont(size: 14.5, weight: .bold, relativeTo: .subheadline)
                    }
                    .foregroundStyle(YoyuColor.primaryCTAFg)
                    .frame(height: 50)
                    .padding(.horizontal, 28)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(YoyuColor.primaryCTABg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                            )
                            .shadow(color: YoyuColor.primaryCTAShadow.opacity(0.35), radius: 5, y: 2)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95, pressedOpacity: 0.92))
                .accessibilityIdentifier("home-quick-entry")
                .padding(.bottom, 16)
            }

            if let toast = model.toastMessage {
                Text(toast)
                    .yoyuFont(size: 12, weight: .medium, relativeTo: .footnote)
                    .foregroundStyle(YoyuColor.toastFg)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(YoyuColor.toastBg)
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75))
                            .shadow(color: Color.black.opacity(0.24), radius: 12, y: 5)
                    )
                    .padding(.horizontal, 24)
                    .padding(.bottom, snap.displayState == .pending ? 26 : 84)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: model.toastMessage != nil)
        .sensoryFeedback(.impact(weight: .medium), trigger: tagHapticTrigger)
        .sensoryFeedback(.selection, trigger: privacyHapticTrigger)
        .sheet(isPresented: $bindableModel.isQuickEntryPresented) {
            QuickEntrySheetView()
                .environment(model)
        }
        .sheet(isPresented: $bindableModel.isChecklistPresented) {
            ChecklistSheetView()
                .environment(model)
        }
        .sheet(isPresented: $bindableModel.isBalanceSettingsPresented) {
            BalanceSettingsSheet()
                .environment(model)
        }
        .sheet(isPresented: $bindableModel.isTrendSheetPresented) {
            SpendingTrendSheet()
                .environment(model)
        }
        .sheet(item: $bindableModel.editingRecord) { record in
            RecordDetailSheet(record: record)
                .environment(model)
        }
        .sheet(item: $bindableModel.tagEditingRecord) { record in
            EditRecordTagSheet(record: record)
                .environment(model)
        }
        .sheet(isPresented: $bindableModel.isCreatePlanPresented) {
            CreatePlanSheet()
                .environment(model)
        }
        .sheet(item: $bindableModel.editingPlan) { plan in
            CreatePlanSheet(editingPlan: plan)
                .environment(model)
        }
        .sheet(item: $bindableModel.deductingPlan) { plan in
            DeductPlanSheet(plan: plan)
                .environment(model)
        }
        .sheet(item: $bindableModel.overduePlan) { plan in
            OverduePlanSheet(plan: plan)
                .environment(model)
        }
        .onChange(of: model.tagEditingRecord == nil) { _, isNil in
            if isNil {
                longPressedRecordID = nil
            }
        }
        .sheet(item: $bindableModel.celebratingItem) { item in
            WishCelebrationSheet(item: item)
        }
        .sheet(item: $bindableModel.editingItemTarget) { target in
            SimpleItemSheet(item: target.item)
                .environment(model)
        }
    }

    // MARK: - Aeris Screen 1 Full-Bleed Atmospheric Hero

    private func aerisHeroHeader(snap: YoyuSnapshot) -> some View {
        let isPending = snap.displayState == .pending
        let isOverspent = snap.todayAvailableCents < 0
        let clampedRatio = min(1.0, max(0.0, snap.todayRemainingRatio))

        return VStack(alignment: .leading, spacing: 0) {
            // Top bar inside atmospheric backdrop (mirrors Aeris Screen 1 header)
            HStack(alignment: .center, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(YoyuColor.onHeroPillBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                            )
                        Image(systemName: "waveform.path.ecg")
                            .yoyuFont(size: 16, weight: .medium, relativeTo: .body)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                    }
                    .frame(width: 38, height: 38)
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

                HStack(spacing: 7) {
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
                        .padding(.horizontal, 12)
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
                            .padding(.horizontal, 12)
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

            // Glass quick-trend bar (mirrors Aeris Screen 1 frosted bar)
            Button {
                model.isTrendSheetPresented = true
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "chart.xyaxis.line")
                        .yoyuFont(size: 14, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.onHeroPrimary)
                    Text("趋势分析 · 查看本周期消费曲线")
                        .yoyuFont(size: 13, weight: .regular, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.onHeroSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.right")
                        .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                        .foregroundStyle(YoyuColor.onHeroMuted)
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(YoyuColor.onHeroPillBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                        )
                )
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
            .accessibilityIdentifier("top-trend-button")
            .accessibilityLabel("查看支出趋势")
            .padding(.top, 14)

            // Main spendable figure + right circular status/privacy orb (Aeris Screen 1 hero row)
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

                    Text(heroAmountAttributedString(cents: snap.todayAvailableCents, isNegative: isOverspent))
                        .monospacedDigit()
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
                            .frame(width: 58, height: 58)
                            .overlay(
                                Circle()
                                    .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                            )
                        Image(systemName: model.privacyBlur ? "eye.slash" : "eye")
                            .yoyuFont(size: 20, weight: .regular, relativeTo: .title3)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                    }
                    .yoyuHitTarget(minWidth: 58, minHeight: 58)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.94))
                .accessibilityIdentifier("home-privacy-toggle")
                .accessibilityLabel(model.privacyBlur ? "显示金额" : "隐藏金额")
                .padding(.bottom, 4)
            }
            .padding(.top, 18)

            // Scrim budget breakdown & 4pt progress bar
            VStack(alignment: .leading, spacing: 9) {
                Group {
                    if isPending {
                        Text("距开始还有 \(snap.daysUntilStart) 天 · 当前余额 \(MoneyFormatter.currency(cents: snap.currentBalanceCents))")
                    } else if isOverspent {
                        Text("已超支 \(MoneyFormatter.currency(cents: abs(snap.todayAvailableCents))) · 明日自动重算")
                    } else if snap.todayPlanDeductedCents > 0 {
                        Text("日均 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents)) · 计划留 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyWishReserveCents)) · 已拨入 \(MoneyFormatter.wholeOrCurrency(cents: snap.todayPlanDeductedCents)) · 已花 \(MoneyFormatter.currency(cents: snap.todaySpentCents))")
                    } else {
                        Text("日均 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents)) · 计划留 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyWishReserveCents)) · 已花 \(MoneyFormatter.currency(cents: snap.todaySpentCents))")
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
                .accessibilityValue(model.privacyBlur ? "已隐藏" : "\(Int((clampedRatio * 100).rounded()))%")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(YoyuColor.onHeroReadoutScrim)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                    )
            )
            .padding(.top, 14)
        }
        .padding(.horizontal, 20)
        .padding(.top, 60)
        .padding(.bottom, 22)
        .background(YoyuAerisHeaderBackdrop(gradient: YoyuGradient.welcome, bottomCornerRadius: 38))
    }

    private func heroAmountAttributedString(cents: Int, isNegative: Bool) -> AttributedString {
        let prefixText = isNegative ? "-¥" : "¥"
        let numberText = MoneyFormatter.yuan(cents: abs(cents))

        var prefix = AttributedString(prefixText)
        prefix.font = .system(size: heroPrefixSize, weight: .bold, design: .rounded)
        prefix.foregroundColor = isNegative ? YoyuColor.onHeroOverspent.opacity(0.92) : YoyuColor.onHeroSecondary

        var digits = AttributedString(numberText)
        digits.font = .system(size: heroDigitsSize, weight: .heavy, design: .rounded)
        digits.foregroundColor = isNegative ? YoyuColor.onHeroOverspent : YoyuColor.onHeroPrimary

        prefix.append(digits)
        return prefix
    }

    // MARK: - Overdue Banner

    private func overdueBanner(_ overdue: WishPlan) -> some View {
        Button {
            model.overduePlan = overdue
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "clock.badge.exclamationmark")
                    .yoyuFont(size: 14, weight: .medium, relativeTo: .subheadline)
                    .foregroundStyle(YoyuColor.amberBadgeFg)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(YoyuColor.amberBadgeBg))

                Text("「\(overdue.title)」已到期未攒够")
                    .yoyuFont(size: 13.5, weight: .medium, relativeTo: .subheadline)
                    .foregroundStyle(YoyuColor.ink1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 8)

                HStack(spacing: 3) {
                    Text("续期")
                    Image(systemName: "chevron.right")
                        .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                }
                .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                .foregroundStyle(YoyuColor.amberBadgeFg)
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(YoyuColor.waterfallCard)
                    .shadow(color: YoyuColor.cardShadow.opacity(0.65), radius: 8, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(YoyuColor.amberBadgeFg.opacity(0.32), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.85))
    }

    // MARK: - Aeris Screen 1 Dual Cards ("Your places" -> 周期概览)

    private func overviewCardsSection(snap: YoyuSnapshot) -> some View {
        let activePlan = model.state.plans.first
        let totalWishSaved = model.state.plans.reduce(0) { $0 + $1.savedCents }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("周期速览")
                    .yoyuFont(size: 17, weight: .semibold, relativeTo: .headline)
                    .foregroundStyle(YoyuColor.ink1)

                Spacer()

                Button {
                    model.isBalanceSettingsPresented = true
                } label: {
                    HStack(spacing: 3) {
                        Text("校准")
                        Image(systemName: "chevron.right")
                            .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                    }
                    .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                    .foregroundStyle(YoyuColor.lavenderText)
                    .yoyuHitTarget(minWidth: 44, minHeight: 36, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }

            HStack(spacing: 12) {
                // Card 1: White elevated card (mirrors Aeris "Oslo" card) -> Available Balance
                Button {
                    model.isBalanceSettingsPresented = true
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("可用余额")
                                    .yoyuFont(size: 11.5, relativeTo: .caption)
                                    .foregroundStyle(YoyuColor.ink3)
                                Text(snap.cycleName)
                                    .yoyuFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                                    .foregroundStyle(YoyuColor.ink1)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "creditcard")
                                .yoyuFont(size: 18, weight: .regular, relativeTo: .body)
                                .foregroundStyle(YoyuColor.violetControl)
                        }

                        Spacer(minLength: 14)

                        Text(MoneyFormatter.wholeOrCurrency(cents: snap.currentBalanceCents))
                            .yoyuFont(size: 23, weight: .bold, design: .rounded, relativeTo: .title3)
                            .monospacedDigit()
                            .tracking(-0.5)
                            .foregroundStyle(YoyuColor.ink1)
                            .lineLimit(1)
                            .minimumScaleFactor(0.68)
                            .blur(radius: model.privacyBlur ? 6 : 0)

                        Text("日均 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents))")
                            .yoyuFont(size: 11, relativeTo: .caption2)
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink3)
                            .lineLimit(1)
                            .blur(radius: model.privacyBlur ? 5 : 0)
                            .padding(.top, 3)
                    }
                    .frame(maxWidth: .infinity, minHeight: 114, alignment: .leading)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(YoyuColor.waterfallCard)
                            .shadow(color: YoyuColor.cardShadow, radius: 10, y: 4)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                    )
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                .accessibilityIdentifier("home-balance-card")
                .accessibilityLabel(
                    model.privacyBlur
                        ? "可用余额，\(snap.cycleName)，金额已隐藏"
                        : "可用余额，\(snap.cycleName)，\(MoneyFormatter.wholeOrCurrency(cents: snap.currentBalanceCents))，日均 \(MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents))"
                )

                // Card 2: Soft Lavender tinted card (mirrors Aeris "Lisbon" card) -> Wish & Owned Summary
                Button {
                    model.isChecklistPresented = true
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(activePlan != nil ? "心愿攒钱" : "物志清单")
                                    .yoyuFont(size: 11.5, relativeTo: .caption)
                                    .foregroundStyle(YoyuColor.ink2)
                                Text(activePlan?.title ?? "旧物 \(model.state.ownedItems.count) 件")
                                    .yoyuFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                                    .foregroundStyle(YoyuColor.ink1)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Image(systemName: activePlan != nil ? "sparkles" : "square.grid.2x2")
                                .yoyuFont(size: 18, weight: .regular, relativeTo: .body)
                                .foregroundStyle(YoyuColor.violetControl)
                        }

                        Spacer(minLength: 14)

                        if let plan = activePlan {
                            let pct = Int((min(1.0, Double(plan.savedCents) / Double(max(1, plan.targetCents))) * 100).rounded())
                            Text(MoneyFormatter.wholeOrCurrency(cents: totalWishSaved))
                                .yoyuFont(size: 23, weight: .bold, design: .rounded, relativeTo: .title3)
                                .monospacedDigit()
                                .tracking(-0.5)
                                .foregroundStyle(YoyuColor.ink1)
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                                .blur(radius: model.privacyBlur ? 6 : 0)

                            Text(model.state.plans.count > 1
                                 ? "\(model.state.plans.count) 个攒愿 · 首项 \(pct)%"
                                 : "已攒 \(pct)% · 日留 \(MoneyFormatter.wholeOrCurrency(cents: plan.effectiveDailyCents))")
                                .yoyuFont(size: 11, relativeTo: .caption2)
                                .monospacedDigit()
                                .foregroundStyle(YoyuColor.ink2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                                .padding(.top, 3)
                        } else {
                            Text("\(model.state.ownedItems.count) 件")
                                .yoyuFont(size: 23, weight: .bold, design: .rounded, relativeTo: .title3)
                                .monospacedDigit()
                                .foregroundStyle(YoyuColor.ink1)
                                .lineLimit(1)

                            Text("点此立下心愿或添物")
                                .yoyuFont(size: 11, relativeTo: .caption2)
                                .foregroundStyle(YoyuColor.ink2)
                                .lineLimit(1)
                                .padding(.top, 3)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 114, alignment: .leading)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(YoyuColor.cardTinted)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(YoyuColor.lavenderBorder.opacity(0.65), lineWidth: 1)
                    )
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                .accessibilityIdentifier("home-checklist-card")
                .accessibilityLabel(
                    model.privacyBlur
                        ? "物志清单，金额已隐藏"
                        : (activePlan != nil
                            ? "心愿攒钱，已攒 \(MoneyFormatter.wholeOrCurrency(cents: totalWishSaved))"
                            : "物志清单，旧物 \(model.state.ownedItems.count) 件")
                )
            }
        }
    }

    // MARK: - Aeris Screen 1 Dark Spotlight Card ("Next 3 hours" -> 近 4 日支出节奏)

    private func recentRhythmSpotlightCard(snap: YoyuSnapshot) -> some View {
        let series = recentFourDays
        let tailPoints = Array(series.points.suffix(4))
        let isPending = snap.displayState == .pending

        return Button {
            model.isTrendSheetPresented = true
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(isPending ? "周期节奏" : "近期支出节奏")
                            .yoyuFont(size: 11.5, relativeTo: .caption)
                            .foregroundStyle(YoyuColor.spotlightMuted)

                        Text(spotlightHeadline(snap: snap, series: series))
                            .yoyuFont(size: 14, weight: .medium, relativeTo: .subheadline)
                            .foregroundStyle(YoyuColor.spotlightPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }

                    Spacer(minLength: 6)

                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(YoyuColor.spotlightPillBg)
                        Image(systemName: "chart.bar.xaxis")
                            .yoyuFont(size: 16, weight: .medium, relativeTo: .body)
                            .foregroundStyle(YoyuColor.spotlightAccentLavender)
                    }
                    .frame(width: 38, height: 38)
                }

                if !tailPoints.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(Array(tailPoints.enumerated()), id: \.element.id) { idx, pt in
                            let isToday = idx == tailPoints.count - 1
                            VStack(spacing: 5) {
                                Text(isToday ? "今天" : Self.shortDayFormatter.string(from: pt.day))
                                    .yoyuFont(size: 11, weight: isToday ? .semibold : .regular, relativeTo: .caption2)
                                    .foregroundStyle(isToday ? YoyuColor.spotlightAccentCyan : YoyuColor.spotlightMuted)
                                Text(model.privacyBlur ? "••" : MoneyFormatter.wholeOrCurrency(cents: pt.netExpenseCents))
                                    .yoyuFont(size: 13.5, weight: .bold, design: .rounded, relativeTo: .footnote)
                                    .monospacedDigit()
                                    .foregroundStyle(YoyuColor.spotlightPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                    .blur(radius: model.privacyBlur ? 4 : 0)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isToday ? Color.white.opacity(0.11) : Color.clear)
                            )
                        }
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(YoyuColor.spotlightCardBg)
                    .shadow(color: Color(hex: 0x1D1C1A).opacity(0.18), radius: 14, y: 6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(YoyuColor.spotlightCardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.985, pressedOpacity: 0.92))
        .accessibilityIdentifier("home-rhythm-card")
        .accessibilityLabel(model.privacyBlur ? "近期支出节奏，金额已隐藏" : "近期支出节奏，\(spotlightHeadline(snap: snap, series: series))")
    }

    private func spotlightHeadline(snap: YoyuSnapshot, series: DailySpendingSeries) -> String {
        if model.privacyBlur {
            return "隐私模糊已开启 · 轻点查看趋势面板"
        }
        if snap.displayState == .pending {
            return "距开始 \(snap.daysUntilStart) 天 · 轻点查看趋势面板"
        }
        if snap.todayAvailableCents < 0 {
            return "今日已超支，轻点查看本周期支出分布"
        }
        if series.hasAnyExpense {
            return "本周期已记 \(MoneyFormatter.wholeOrCurrency(cents: series.cycleTotalExpenseCents)) · 日均实花 \(MoneyFormatter.wholeOrCurrency(cents: series.averagePerElapsedDayCents))"
        }
        return "本周期暂无支出 · 稳稳守住今日额度"
    }

    // MARK: - Aeris Screen 3 Vertical Timeline Cards

    private var groupedDays: [(day: Date, records: [TransactionRecord], startIndex: Int)] {
        let grouped = Dictionary(grouping: model.state.records) { rec in
            calendar.startOfDay(rec.createdAt)
        }
        let sortedDays = grouped
            .map { (day: $0.key, records: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.day > $1.day }
        var offset = 0
        return sortedDays.map { entry in
            let item = (day: entry.day, records: entry.records, startIndex: offset)
            offset += entry.records.count
            return item
        }
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text("收支时间轴")
                    .yoyuFont(size: 17, weight: .semibold, relativeTo: .headline)
                    .foregroundStyle(YoyuColor.ink1)

                Spacer()

                if !groupedDays.isEmpty {
                    YoyuStatusBadge(
                        text: "共 \(model.state.records.count) 笔",
                        tone: .lavender
                    )
                }
            }

            if groupedDays.isEmpty {
                let isPending = model.snapshot.displayState == .pending
                let emptyContent = VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(YoyuColor.lavenderSurface)
                            .frame(width: 48, height: 48)
                        Image(systemName: isPending ? "calendar.badge.clock" : "tray")
                            .yoyuFont(size: 20, weight: .medium, relativeTo: .title3)
                            .foregroundStyle(YoyuColor.lavenderText)
                    }

                    Text(isPending ? "周期尚未开始" : "今天还没有支出记录")
                        .yoyuFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink1)

                    Text(isPending
                         ? "到达起始日后自动开放记账"
                         : "点击下方 + 记一笔，或使用桌面小组件随手直录")
                        .yoyuFont(size: 12.5, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)
                        .multilineTextAlignment(.center)

                    if !isPending {
                        Text("点此记下第一笔")
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.lavenderText)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(YoyuColor.lavenderSurface))
                            .overlay(Capsule().strokeBorder(YoyuColor.lavenderBorder, lineWidth: 0.75))
                            .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .padding(.horizontal, 18)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(YoyuColor.waterfallCard)
                        .shadow(color: YoyuColor.cardShadow.opacity(0.6), radius: 8, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                if isPending {
                    emptyContent
                } else {
                    Button {
                        model.isQuickEntryPresented = true
                    } label: {
                        emptyContent
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.86))
                }
            }

            ForEach(groupedDays, id: \.day) { group in
                let dayExp = group.records
                    .filter { $0.type == .expense }
                    .reduce(0) { $0 + $1.netCents }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(Self.dayHeaderFormatter.string(from: group.day))
                            .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.ink2)
                        Spacer()
                        Text("支 \(MoneyFormatter.currency(cents: dayExp))")
                            .yoyuFont(size: 12, weight: .semibold, relativeTo: .footnote)
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink3)
                            .blur(radius: model.privacyBlur ? 6 : 0)
                            .accessibilityLabel(model.privacyBlur ? "当日支出已隐藏" : "当日支出 \(MoneyFormatter.currency(cents: dayExp))")
                    }
                    .padding(.horizontal, 4)

                    // Aeris Screen 3 carded vertical timeline with 1px rail & soft circular icon nodes
                    ZStack(alignment: .leading) {
                        if group.records.count > 1 {
                            Rectangle()
                                .fill(YoyuColor.timelineRail)
                                .frame(width: 1)
                                .padding(.leading, 33.5)
                                .padding(.vertical, 28)
                                .accessibilityHidden(true)
                        }

                        VStack(spacing: 0) {
                            ForEach(Array(group.records.enumerated()), id: \.element.id) { idx, rec in
                                let globalIdx = group.startIndex + idx
                                let iconStyle = YoyuCategoryVisual.style(for: rec)

                                SwipeableTimelineRow(
                                    recordID: rec.id,
                                    openRecordID: $swipedRecordID,
                                    deleteIdentifier: "timeline-delete-\(globalIdx)",
                                    onDelete: {
                                        Task {
                                            await model.deleteRecord(rec.id)
                                        }
                                    }
                                ) {
                                    Button {
                                        if swipedRecordID != nil {
                                            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.86)) {
                                                swipedRecordID = nil
                                            }
                                            return
                                        }
                                        if longPressedRecordID == rec.id {
                                            longPressedRecordID = nil
                                            return
                                        }
                                        model.editingRecord = rec
                                    } label: {
                                        HStack(alignment: .center, spacing: 12) {
                                            ZStack {
                                                Circle()
                                                    .fill(iconStyle.bg)
                                                    .frame(width: 38, height: 38)
                                                    .overlay(
                                                        Circle()
                                                            .strokeBorder(YoyuColor.waterfallCard, lineWidth: 3)
                                                    )
                                                Image(systemName: iconStyle.symbol)
                                                    .yoyuFont(size: 15, weight: .medium, relativeTo: .subheadline)
                                                    .foregroundStyle(iconStyle.fg)
                                            }
                                            .accessibilityHidden(true)

                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 6) {
                                                    if rec.hasTag && rec.hasCustomNote {
                                                        Text(rec.category)
                                                            .foregroundStyle(YoyuColor.lavenderText)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.8)
                                                            .layoutPriority(1)
                                                        Text(rec.note)
                                                            .foregroundStyle(YoyuColor.ink1)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.85)
                                                    } else if rec.hasTag {
                                                        Text(rec.category)
                                                            .foregroundStyle(YoyuColor.ink1)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.85)
                                                    } else if rec.hasCustomNote {
                                                        Text(rec.note)
                                                            .foregroundStyle(YoyuColor.ink1)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.85)
                                                    } else {
                                                        Text(rec.type == .expense ? "支出" : "收入")
                                                            .foregroundStyle(YoyuColor.ink2)
                                                            .lineLimit(1)
                                                    }
                                                }
                                                .yoyuFont(size: 14.5, weight: .semibold, relativeTo: .body)

                                                HStack(spacing: 6) {
                                                    Text(Self.timeFormatter.string(from: rec.createdAt))
                                                        .monospacedDigit()
                                                    if rec.refundedCents > 0 {
                                                        Text("已退 \(MoneyFormatter.wholeOrCurrency(cents: rec.refundedCents))")
                                                            .foregroundStyle(YoyuColor.sage)
                                                    }
                                                }
                                                .yoyuFont(size: 11.5, relativeTo: .caption)
                                                .foregroundStyle(YoyuColor.ink3)
                                            }

                                            Spacer(minLength: 8)

                                            Text(rec.type == .income
                                                 ? "+\(MoneyFormatter.currency(cents: rec.netCents))"
                                                 : "-\(MoneyFormatter.currency(cents: rec.netCents))")
                                                .yoyuFont(size: 15.5, weight: .bold, design: .rounded, relativeTo: .body)
                                                .monospacedDigit()
                                                .lineLimit(1)
                                                .layoutPriority(1)
                                                .foregroundStyle(rec.type == .income ? YoyuColor.sage : YoyuColor.ink1)
                                                .blur(radius: model.privacyBlur ? 6 : 0)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .background(YoyuColor.waterfallCard)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.78))
                                    .simultaneousGesture(
                                        LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                                            swipedRecordID = nil
                                            longPressedRecordID = rec.id
                                            tagHapticTrigger += 1
                                            model.tagEditingRecord = rec
                                        }
                                    )
                                    .accessibilityIdentifier("timeline-record-\(globalIdx)")
                                    .accessibilityLabel(recordAccessibilityLabel(rec))
                                    .accessibilityHint("轻点查看详情，左滑删除，长按编辑标签")
                                    .accessibilityAction(named: "编辑标签") {
                                        model.tagEditingRecord = rec
                                    }
                                    .accessibilityAction(named: "删除") {
                                        Task {
                                            await model.deleteRecord(rec.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(YoyuColor.waterfallCard)
                            .shadow(color: YoyuColor.cardShadow.opacity(0.7), radius: 8, y: 3)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                    )
                }
            }

            if !groupedDays.isEmpty {
                Text("轻点详览或退款 · 左滑删除 · 长按快捷贴签")
                    .yoyuFont(size: 11.5, relativeTo: .caption2)
                    .foregroundStyle(YoyuColor.ink3)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 2)
            }
        }
    }

    private func recordAccessibilityLabel(_ rec: TransactionRecord) -> String {
        let kind = rec.type == .income ? "收入" : "支出"
        let titlePart = rec.hasTag && rec.hasCustomNote
            ? "\(rec.category) \(rec.note)"
            : rec.displayPrimaryText
        if model.privacyBlur {
            return "\(kind) \(titlePart)，金额已隐藏"
        }
        return "\(kind) \(titlePart) \(MoneyFormatter.currency(cents: rec.netCents))"
    }
}

private struct SwipeableTimelineRow<Content: View>: View {
    let recordID: UUID
    @Binding var openRecordID: UUID?
    let deleteIdentifier: String
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
    @State private var deleteHapticTrigger = 0

    private let actionWidth: CGFloat = 76

    private var isOpen: Bool {
        openRecordID == recordID
    }

    private var effectiveOffset: CGFloat {
        let base = isOpen ? -actionWidth : 0
        return min(0, max(-actionWidth * 1.18, base + dragOffset))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            if effectiveOffset < -1 {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Button(role: .destructive) {
                        deleteHapticTrigger += 1
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            openRecordID = nil
                            dragOffset = 0
                        }
                        onDelete()
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "trash")
                                .yoyuFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                            Text("删除")
                                .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                        }
                        .foregroundStyle(Color.white)
                        .frame(width: actionWidth)
                        .frame(maxHeight: .infinity)
                        .background(YoyuColor.destructive)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(deleteIdentifier)
                }
            }

            content()
                .offset(x: effectiveOffset)
                .background(
                    HorizontalSwipeDetector(
                        isOpen: isOpen,
                        actionWidth: actionWidth,
                        onBegan: {
                            if openRecordID != nil && openRecordID != recordID {
                                openRecordID = nil
                            }
                        },
                        onChanged: { dx in
                            if dx < 0 || isOpen {
                                dragOffset = dx
                            }
                        },
                        onEnded: { projectedDx in
                            let projected = (isOpen ? -actionWidth : 0) + projectedDx
                            withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.86)) {
                                if projected < -actionWidth * 0.4 {
                                    openRecordID = recordID
                                } else if isOpen {
                                    openRecordID = nil
                                }
                                dragOffset = 0
                            }
                        }
                    )
                )
        }
        .clipped()
        .sensoryFeedback(.impact(weight: .medium), trigger: deleteHapticTrigger)
    }
}

/// Direction-locked horizontal pan recognizer attached to the row host view.
/// Because `gestureRecognizerShouldBegin` rejects vertical drags before claiming touches,
/// the parent `ScrollView` retains completely native vertical scrolling everywhere on the row.
private struct HorizontalSwipeDetector: UIViewRepresentable {
    let isOpen: Bool
    let actionWidth: CGFloat
    let onBegan: () -> Void
    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PassthroughView {
        let view = PassthroughView()
        view.backgroundColor = .clear
        view.onMoveToWindow = { [weak coordinator = context.coordinator] proxy in
            coordinator?.attachIfNeeded(from: proxy)
        }
        return view
    }

    func updateUIView(_ uiView: PassthroughView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.attachIfNeeded(from: uiView)
    }

    static func dismantleUIView(_ uiView: PassthroughView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class PassthroughView: UIView {
        var onMoveToWindow: ((UIView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil {
                onMoveToWindow?(self)
            }
        }

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            nil
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: HorizontalSwipeDetector
        private weak var proxyViewRef: UIView?
        private weak var attachedView: UIView?
        private var panGesture: UIPanGestureRecognizer?

        init(parent: HorizontalSwipeDetector) {
            self.parent = parent
        }

        @MainActor
        func attachIfNeeded(from proxyView: UIView) {
            proxyViewRef = proxyView
            // Attach to the nearest enclosing UIScrollView (or hosting superview) so touches anywhere
            // within this row's frame are observed reliably without blocking taps, long presses, or vertical scrolling.
            var cursor = proxyView.superview
            var scrollHost: UIView?
            while let current = cursor {
                if current is UIScrollView {
                    scrollHost = current
                    break
                }
                cursor = current.superview
            }
            guard let target = scrollHost ?? proxyView.superview else { return }
            if attachedView === target, panGesture != nil { return }
            detach()
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pan.delegate = self
            pan.cancelsTouchesInView = true
            target.addGestureRecognizer(pan)
            attachedView = target
            panGesture = pan
        }

        @MainActor
        func detach() {
            if let pan = panGesture, let view = attachedView {
                view.removeGestureRecognizer(pan)
            }
            panGesture = nil
            attachedView = nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let proxy = proxyViewRef else { return false }
            let point = touch.location(in: proxy)
            return proxy.bounds.contains(point)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let view = pan.view,
                  let proxy = proxyViewRef else { return false }
            // Restrict recognition strictly to this row's own frame inside the hosting view.
            let point = pan.location(in: proxy)
            guard proxy.bounds.contains(point) else { return false }
            let velocity = pan.velocity(in: view)
            // Strictly require horizontal-dominant drag; let vertical scrolling pass directly to ScrollView.
            guard abs(velocity.x) > abs(velocity.y) * 1.4 else { return false }
            // Only begin on left swipe, or right swipe when already open.
            return velocity.x < 0 || parent.isOpen
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // When our horizontal pan decides to begin, make the parent ScrollView's vertical pan yield to it.
            // Because `gestureRecognizerShouldBegin` fails immediately on vertical drags, vertical scrolling has zero delay.
            otherGestureRecognizer === (attachedView as? UIScrollView)?.panGestureRecognizer
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        @MainActor
        @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
            guard let view = pan.view else { return }
            let translation = pan.translation(in: view)
            let velocity = pan.velocity(in: view)
            switch pan.state {
            case .began:
                parent.onBegan()
            case .changed:
                parent.onChanged(translation.x)
            case .ended, .cancelled, .failed:
                let projected = translation.x + velocity.x * 0.16
                parent.onEnded(projected)
            default:
                break
            }
        }
    }
}
