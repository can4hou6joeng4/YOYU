import SwiftUI
import YoyuCore

struct SpendingTrendSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var rangeNamespace

    @State private var selectedCycleOffset = 0
    @State private var selectedRange: SpendingTrendRange = .sevenDays
    @State private var selectedIndex: Int?
    @State private var isShowingDailyDetails = false

    private let calendar = BudgetCalendar()

    private static let shortDayFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let f = DateFormatter()
        f.calendar = cal.calendar
        f.timeZone = cal.calendar.timeZone
        f.locale = cal.calendar.locale
        f.dateFormat = "M/d"
        return f
    }()

    private static let detailDayFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let f = DateFormatter()
        f.calendar = cal.calendar
        f.timeZone = cal.calendar.timeZone
        f.locale = cal.calendar.locale
        f.dateFormat = "M月d日 EEEE"
        return f
    }()

    private var availableCycles: [SpendingTrendCycle] {
        DailySpendingSeriesBuilder.availableCycles(
            records: model.state.records,
            currentCycle: model.state.cycle,
            calendar: calendar
        )
    }

    private var activeCycle: SpendingTrendCycle {
        let cycles = availableCycles
        let safeIndex = min(max(0, selectedCycleOffset), max(0, cycles.count - 1))
        return cycles[safeIndex]
    }

    private var canGoPreviousCycle: Bool {
        selectedCycleOffset + 1 < availableCycles.count
    }

    private var canGoNextCycle: Bool {
        selectedCycleOffset > 0
    }

    private var series: DailySpendingSeries {
        DailySpendingSeriesBuilder.build(
            records: model.state.records,
            cycleWindow: activeCycle,
            range: selectedRange,
            now: Date(),
            calendar: calendar
        )
    }

    private func cycleDateSpanText(_ cycle: SpendingTrendCycle) -> String {
        let endDay = max(cycle.startDate, calendar.date(byAddingDays: -1, to: cycle.paydayDate))
        return "\(Self.shortDayFormatter.string(from: cycle.startDate)) - \(Self.shortDayFormatter.string(from: endDay))"
    }

    private func rangeTitle(for range: SpendingTrendRange, isCurrent: Bool) -> String {
        if range == .fullCycle && !isCurrent {
            return "整周期"
        }
        return range.title
    }

    private var activePoint: DailySpendingPoint? {
        guard !series.points.isEmpty else { return nil }
        if let idx = selectedIndex, series.points.indices.contains(idx) {
            return series.points[idx]
        }
        return series.points.last
    }

    var body: some View {
        let snap = model.snapshot
        let currentCycle = activeCycle
        let currentSeries = series

        VStack(alignment: .leading, spacing: 0) {
            // Fixed top bar outside scroll content so close button is always immediately hittable
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("支出趋势")
                        .yoyuFont(size: 18, weight: .semibold, relativeTo: .headline)
                        .foregroundStyle(YoyuColor.ink1)
                    if currentCycle.isCurrent {
                        Text("\(currentCycle.name) · \(snap.displayState == .pending ? "距开始 \(snap.daysUntilStart) 天" : "剩 \(snap.daysUntilPayday) 天")")
                            .yoyuFont(size: 12, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.ink3)
                    } else {
                        Text("\(currentCycle.name) · \(cycleDateSpanText(currentCycle))")
                            .yoyuFont(size: 12, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.ink3)
                    }
                }

                Spacer()

                Button {
                    model.isTrendSheetPresented = false
                    dismiss()
                } label: {
                    Text("关闭")
                        .yoyuFont(size: 13.5, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(
                            Capsule()
                                .fill(YoyuColor.surface)
                                .overlay(Capsule().strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75))
                        )
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
                .accessibilityIdentifier("trend-close-button")
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Minimal cycle switcher bar for current & historical cycles
                    HStack(spacing: 8) {
                        Button {
                            guard canGoPreviousCycle else { return }
                            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                                selectedCycleOffset += 1
                                selectedRange = .fullCycle
                                selectedIndex = nil
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .yoyuFont(size: 12, weight: .semibold, relativeTo: .footnote)
                                .foregroundStyle(canGoPreviousCycle ? YoyuColor.ink1 : YoyuColor.ink3.opacity(0.4))
                                .frame(width: 34, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.94))
                        .disabled(!canGoPreviousCycle)
                        .accessibilityIdentifier("trend-cycle-prev")
                        .accessibilityLabel("上一周期")

                        Spacer(minLength: 4)

                        Button {
                            guard !currentCycle.isCurrent else { return }
                            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                                selectedCycleOffset = 0
                                selectedIndex = nil
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(currentCycle.name)
                                    .yoyuFont(size: 13, weight: .semibold, relativeTo: .footnote)
                                    .foregroundStyle(YoyuColor.ink1)
                                Text(cycleDateSpanText(currentCycle))
                                    .yoyuFont(size: 12, relativeTo: .caption)
                                    .monospacedDigit()
                                    .foregroundStyle(YoyuColor.ink3)
                                if !currentCycle.isCurrent {
                                    Text("回到当前")
                                        .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                                        .foregroundStyle(YoyuColor.lavenderText)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(YoyuColor.lavenderSurface))
                                }
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        }
                        .buttonStyle(.plain)
                        .disabled(currentCycle.isCurrent)
                        .accessibilityIdentifier("trend-cycle-label")

                        Spacer(minLength: 4)

                        Button {
                            guard canGoNextCycle else { return }
                            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                                selectedCycleOffset = max(0, selectedCycleOffset - 1)
                                selectedIndex = nil
                            }
                        } label: {
                            Image(systemName: "chevron.right")
                                .yoyuFont(size: 12, weight: .semibold, relativeTo: .footnote)
                                .foregroundStyle(canGoNextCycle ? YoyuColor.ink1 : YoyuColor.ink3.opacity(0.4))
                                .frame(width: 34, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.94))
                        .disabled(!canGoNextCycle)
                        .accessibilityIdentifier("trend-cycle-next")
                        .accessibilityLabel("下一周期")
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(YoyuColor.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                            )
                    )
                    .sensoryFeedback(.selection, trigger: selectedCycleOffset)

                    // Aeris Screen 2 Summary Gradient Card
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(currentCycle.isCurrent ? "本周期已记支出" : "\(currentCycle.name)已记支出")
                            .yoyuFont(size: 12, weight: .medium, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.onHeroSecondary)
                        Text(model.privacyBlur ? "••••" : MoneyFormatter.currency(cents: currentSeries.cycleTotalExpenseCents))
                            .yoyuFont(size: 38, weight: .heavy, design: .rounded, relativeTo: .largeTitle)
                            .monospacedDigit()
                            .tracking(-0.8)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .blur(radius: model.privacyBlur ? 5 : 0)
                            .accessibilityLabel(model.privacyBlur ? "本周期支出已隐藏" : MoneyFormatter.currency(cents: currentSeries.cycleTotalExpenseCents))
                    }

                    Spacer(minLength: 10)

                    ZStack {
                        Circle()
                            .fill(YoyuColor.onHeroPillBg)
                            .frame(width: 44, height: 44)
                            .overlay(Circle().strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75))
                        Image(systemName: "chart.xyaxis.line")
                            .yoyuFont(size: 18, weight: .medium, relativeTo: .body)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                    }
                    .accessibilityHidden(true)
                }

                HStack {
                    if currentCycle.isCurrent {
                        Text(currentSeries.cycleElapsedDays > 0
                             ? "已过 \(currentSeries.cycleElapsedDays) 天 · 窗口有支出 \(currentSeries.activeDaysCount) 天"
                             : "周期尚未开始")
                    } else {
                        Text("共 \(currentSeries.cycleElapsedDays) 天 · 窗口有支出 \(currentSeries.activeDaysCount) 天")
                    }
                    Spacer(minLength: 8)
                    Text(model.privacyBlur ? "窗口合计已隐藏" : "窗口合计 \(MoneyFormatter.currency(cents: currentSeries.totalNetExpenseCents))")
                        .monospacedDigit()
                        .accessibilityIdentifier("trend-window-total")
                }
                .yoyuFont(size: 12, relativeTo: .footnote)
                .foregroundStyle(YoyuColor.onHeroSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(YoyuColor.onHeroReadoutScrim))
            }
            .padding(18)
            .background(YoyuHeroSurface(gradient: YoyuGradient.hero, cornerRadius: 24))

            // Aeris 3-segment range picker
            HStack(spacing: 4) {
                ForEach(SpendingTrendRange.allCases, id: \.self) { range in
                    let isSelected = selectedRange == range
                    Button {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                            selectedRange = range
                            selectedIndex = nil
                        }
                    } label: {
                        Text(rangeTitle(for: range, isCurrent: currentCycle.isCurrent))
                            .yoyuFont(size: 12.5, weight: isSelected ? .semibold : .medium, relativeTo: .footnote)
                            .foregroundStyle(isSelected ? YoyuColor.ink1 : YoyuColor.ink2)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(YoyuColor.segmentedActive)
                                        .shadow(color: YoyuColor.cardShadow.opacity(0.6), radius: 4, y: 1)
                                        .matchedGeometryEffect(id: "trend-range-pill", in: rangeNamespace)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("trend-range-\(range.rawValue)")
                }
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(YoyuColor.segmentedTrack)
            )
            .sensoryFeedback(.selection, trigger: selectedRange)

            // Aeris Bézier Area Chart Card
            trendChartCard(series: currentSeries, isCurrentCycle: currentCycle.isCurrent)

            // Aeris 2x2 Real Metrics Grid
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                if currentCycle.isCurrent {
                    metricTile(
                        icon: "calendar",
                        title: "日均基准",
                        value: MoneyFormatter.wholeOrCurrency(cents: snap.dailyBudgetCents),
                        subtitle: "发薪前每日基准"
                    )
                    metricTile(
                        icon: "flame",
                        title: "今日已花",
                        value: MoneyFormatter.currency(cents: snap.todaySpentCents),
                        subtitle: "计入今日预算"
                    )
                    metricTile(
                        icon: "chart.bar.xaxis",
                        title: "日均实花",
                        value: MoneyFormatter.currency(cents: currentSeries.averagePerElapsedDayCents),
                        subtitle: currentSeries.cycleElapsedDays > 0 ? "按已过 \(currentSeries.cycleElapsedDays) 天均值" : "待周期开始"
                    )
                    metricTile(
                        icon: "sparkles",
                        title: "心愿日留",
                        value: MoneyFormatter.wholeOrCurrency(cents: snap.dailyWishReserveCents),
                        subtitle: model.state.plans.isEmpty ? "暂无进行中攒愿" : "\(model.state.plans.count) 个进行中攒愿"
                    )
                } else {
                    let activeRatioPct = currentSeries.cycleElapsedDays > 0
                        ? Int((Double(currentSeries.cycleActiveDaysCount) / Double(currentSeries.cycleElapsedDays) * 100).rounded())
                        : 0
                    metricTile(
                        icon: "calendar",
                        title: "周期总计",
                        value: MoneyFormatter.currency(cents: currentSeries.cycleTotalExpenseCents),
                        subtitle: "共 \(currentSeries.cycleElapsedDays) 天"
                    )
                    metricTile(
                        icon: "chart.bar.xaxis",
                        title: "日均实花",
                        value: MoneyFormatter.currency(cents: currentSeries.averagePerElapsedDayCents),
                        subtitle: "按整周期均值"
                    )
                    metricTile(
                        icon: "flame",
                        title: "最高单日",
                        value: MoneyFormatter.currency(cents: currentSeries.cycleMaxDayExpenseCents),
                        subtitle: "该周期单日峰值"
                    )
                    metricTile(
                        icon: "checkmark.circle",
                        title: "消费天数",
                        value: "\(currentSeries.cycleActiveDaysCount) 天",
                        subtitle: "占全周期 \(activeRatioPct)%"
                    )
                }
            }
                    if currentCycle.isCurrent && snap.displayState != .pending {
                        Button {
                            model.isTrendSheetPresented = false
                            dismiss()
                            Task {
                                try? await Task.sleep(for: .milliseconds(220))
                                model.isQuickEntryPresented = true
                            }
                        } label: {
                            YoyuCTALabel(
                                title: "顺手记一笔",
                                icon: "plus",
                                height: 46
                            )
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                        .accessibilityIdentifier("trend-quick-entry-button")
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 18)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .yoyuSheet(detents: [.fraction(0.84), .large])
    }

    @ViewBuilder
    private func trendChartCard(series: DailySpendingSeries, isCurrentCycle: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("每日净支出")
                        .yoyuFont(size: 12, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)

                    if model.privacyBlur {
                        Text("隐私模糊已开启")
                            .yoyuFont(size: 14.5, weight: .medium, relativeTo: .subheadline)
                            .foregroundStyle(YoyuColor.ink2)
                    } else if let point = activePoint, series.hasAnyExpense {
                        Text("\(Self.detailDayFormatter.string(from: point.day)) · \(MoneyFormatter.currency(cents: point.netExpenseCents))")
                            .yoyuFont(size: 14.5, weight: .medium, relativeTo: .subheadline)
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink1)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    } else {
                        Text(series.points.isEmpty ? "周期尚未开始" : "区间内暂无支出记录")
                            .yoyuFont(size: 14.5, weight: .medium, relativeTo: .subheadline)
                            .foregroundStyle(YoyuColor.ink2)
                    }
                }

                Spacer(minLength: 8)

                YoyuStatusBadge(
                    text: series.hasAnyExpense ? "峰值 \(model.privacyBlur ? "•••" : MoneyFormatter.wholeOrCurrency(cents: series.maxDayExpenseCents))" : rangeTitle(for: selectedRange, isCurrent: isCurrentCycle),
                    tone: .lavender
                )
            }

            if model.privacyBlur {
                VStack(spacing: 8) {
                    Image(systemName: "eye.slash")
                        .yoyuFont(size: 20, weight: .light, relativeTo: .title3)
                        .foregroundStyle(YoyuColor.ink3)
                    Text("关闭首页的隐私模糊（小眼睛按钮）后查看曲线明细")
                        .yoyuFont(size: 12, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 112)
            } else if !series.hasAnyExpense || series.points.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .yoyuFont(size: 20, weight: .light, relativeTo: .title3)
                        .foregroundStyle(YoyuColor.lavenderText.opacity(0.8))
                    Text("记下一笔支出后，这里将绘制你的自然日净支出曲线")
                        .yoyuFont(size: 12, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 112)
            } else {
                AerisSmoothAreaChart(
                    points: series.points,
                    selectedIndex: Binding(
                        get: { selectedIndex ?? max(0, series.points.count - 1) },
                        set: { selectedIndex = $0 }
                    )
                )
                .frame(height: 92)

                let axisIndices = sampledAxisIndices(count: series.points.count, maxLabels: 5)
                HStack(spacing: 0) {
                    ForEach(axisIndices, id: \.self) { idx in
                        let pt = series.points[idx]
                        let isCurrent = (selectedIndex ?? (series.points.count - 1)) == idx
                        Button {
                            selectedIndex = idx
                        } label: {
                            VStack(spacing: 2) {
                                Text(Self.shortDayFormatter.string(from: pt.day))
                                    .yoyuFont(size: 11, weight: isCurrent ? .semibold : .regular, relativeTo: .caption2)
                                    .foregroundStyle(isCurrent ? YoyuColor.ink1 : YoyuColor.ink3)
                                Text(MoneyFormatter.wholeOrCurrency(cents: pt.netExpenseCents))
                                    .yoyuFont(size: 11.5, weight: isCurrent ? .semibold : .medium, relativeTo: .caption)
                                    .monospacedDigit()
                                    .foregroundStyle(isCurrent ? YoyuColor.ink1 : YoyuColor.ink2)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !model.privacyBlur && !series.points.isEmpty {
                DisclosureGroup("逐日明细", isExpanded: $isShowingDailyDetails) {
                    LazyVStack(spacing: 0) {
                        ForEach(series.points) { point in
                            HStack {
                                Text(Self.detailDayFormatter.string(from: point.day))
                                Spacer(minLength: 8)
                                Text(MoneyFormatter.currency(cents: point.netExpenseCents))
                                    .monospacedDigit()
                            }
                            .yoyuFont(size: 12, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.ink2)
                            .padding(.vertical, 8)
                            .accessibilityElement(children: .combine)
                            .overlay(alignment: .bottom) { YoyuDivider() }
                        }
                    }
                    .padding(.top, 4)
                }
                .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                .foregroundStyle(YoyuColor.ink2)
                .tint(YoyuColor.violetControl)
                .accessibilityIdentifier("trend-daily-details")
            }
        }
        .padding(16)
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

    private func metricTile(icon: String, title: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .yoyuFont(size: 13, weight: .medium, relativeTo: .footnote)
                    .foregroundStyle(YoyuColor.lavenderText)
                Text(title)
                    .yoyuFont(size: 12, weight: .medium, relativeTo: .footnote)
                    .foregroundStyle(YoyuColor.ink3)
            }

            Text(model.privacyBlur ? "••••" : value)
                .yoyuFont(size: 21, weight: .bold, design: .rounded, relativeTo: .title3)
                .monospacedDigit()
                .tracking(-0.4)
                .foregroundStyle(YoyuColor.ink1)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .blur(radius: model.privacyBlur ? 4 : 0)
                .padding(.top, 8)

            Text(subtitle)
                .yoyuFont(size: 11.5, relativeTo: .caption)
                .foregroundStyle(YoyuColor.ink3)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(YoyuColor.waterfallCard)
                .shadow(color: YoyuColor.cardShadow.opacity(0.75), radius: 8, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.privacyBlur ? "\(title)，金额已隐藏" : "\(title) \(value)，\(subtitle)")
    }

    private func sampledAxisIndices(count: Int, maxLabels: Int) -> [Int] {
        guard count > 0 else { return [] }
        if count <= maxLabels {
            return Array(0..<count)
        }
        let step = Double(count - 1) / Double(maxLabels - 1)
        var result: [Int] = []
        for i in 0..<maxLabels {
            let idx = Int((Double(i) * step).rounded())
            if !result.contains(idx) {
                result.append(idx)
            }
        }
        return result
    }
}

/// Aeris Screen 2 smooth cubic Bézier area chart with dashed gridlines and interactive focal node.
private struct AerisSmoothAreaChart: View {
    let points: [DailySpendingPoint]
    @Binding var selectedIndex: Int

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let coords = normalizedCoordinates(in: CGSize(width: w, height: h))
            let safeSelected = min(max(0, selectedIndex), max(0, coords.count - 1))

            ZStack {
                // Two subtle horizontal dashed gridlines (Aeris Screen 2)
                VStack {
                    dashedRule
                        .padding(.top, h * 0.16)
                    Spacer()
                    dashedRule
                        .padding(.bottom, h * 0.34)
                }

                if coords.count >= 2 {
                    let linePath = smoothLinePath(coords)
                    let areaPath = Path { path in
                        path = linePath
                        if let last = coords.last, let first = coords.first {
                            path.addLine(to: CGPoint(x: last.x, y: h))
                            path.addLine(to: CGPoint(x: first.x, y: h))
                            path.closeSubpath()
                        }
                    }

                    areaPath
                        .fill(
                            LinearGradient(
                                colors: [YoyuColor.chartAreaTop, YoyuColor.chartAreaTop.opacity(0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    linePath
                        .stroke(
                            YoyuColor.chartStroke,
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                        )
                } else if let only = coords.first {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: only.y))
                        p.addLine(to: CGPoint(x: w, y: only.y))
                    }
                    .stroke(
                        YoyuColor.chartStroke.opacity(0.45),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4])
                    )
                }

                // Active point circle (white fill + violet ring)
                if coords.indices.contains(safeSelected) {
                    let pt = coords[safeSelected]
                    Circle()
                        .fill(YoyuColor.waterfallCard)
                        .frame(width: 11, height: 11)
                        .overlay(
                            Circle()
                                .strokeBorder(YoyuColor.chartStroke, lineWidth: 3)
                        )
                        .shadow(color: YoyuColor.chartStroke.opacity(0.3), radius: 4, y: 2)
                        .position(pt)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard coords.count > 1 else { return }
                        let clampedX = min(max(0, value.location.x), w)
                        let ratio = clampedX / max(1, w)
                        let idx = Int((ratio * Double(coords.count - 1)).rounded())
                        if idx != selectedIndex {
                            selectedIndex = idx
                        }
                    }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("每日净支出趋势图")
        .accessibilityValue(selectedPointDescription)
        .accessibilityAdjustableAction { direction in
            guard !points.isEmpty else { return }
            let current = min(max(0, selectedIndex), points.count - 1)
            switch direction {
            case .increment: selectedIndex = min(points.count - 1, current + 1)
            case .decrement: selectedIndex = max(0, current - 1)
            @unknown default: break
            }
        }
    }

    private var selectedPointDescription: String {
        guard !points.isEmpty else { return "暂无支出" }
        let point = points[min(max(0, selectedIndex), points.count - 1)]
        return "\(BudgetCalendar().chineseDateString(point.day))，\(MoneyFormatter.currency(cents: point.netExpenseCents))"
    }

    private var dashedRule: some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: 0.5))
            p.addLine(to: CGPoint(x: 1000, y: 0.5))
        }
        .stroke(YoyuColor.chartGrid, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        .frame(height: 1)
        .clipped()
    }

    private func normalizedCoordinates(in size: CGSize) -> [CGPoint] {
        guard !points.isEmpty else { return [] }
        let maxCents = max(1, points.map(\.netExpenseCents).max() ?? 1)
        let topPad: CGFloat = 12
        let bottomPad: CGFloat = 10
        let usableH = max(1, size.height - topPad - bottomPad)

        if points.count == 1 {
            let ratio = CGFloat(points[0].netExpenseCents) / CGFloat(maxCents)
            return [CGPoint(x: size.width * 0.5, y: topPad + usableH * (1 - ratio))]
        }

        let insetX: CGFloat = 8
        let usableW = max(1, size.width - insetX * 2)
        return points.enumerated().map { idx, pt in
            let x = insetX + usableW * CGFloat(idx) / CGFloat(points.count - 1)
            let ratio = CGFloat(pt.netExpenseCents) / CGFloat(maxCents)
            let y = topPad + usableH * (1 - ratio)
            return CGPoint(x: x, y: y)
        }
    }

    private func smoothLinePath(_ coords: [CGPoint]) -> Path {
        var path = Path()
        guard let first = coords.first else { return path }
        path.move(to: first)
        guard coords.count > 1 else { return path }

        for i in 1..<coords.count {
            let prev = coords[i - 1]
            let curr = coords[i]
            let midX = (prev.x + curr.x) / 2
            path.addCurve(
                to: curr,
                control1: CGPoint(x: midX, y: prev.y),
                control2: CGPoint(x: midX, y: curr.y)
            )
        }
        return path
    }
}
