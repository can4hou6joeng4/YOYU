import AppIntents
import SwiftUI
import WidgetKit
import YoyuCore

struct YoyuTodayEntry: TimelineEntry {
    let date: Date
    let payload: YoyuWidgetPayload
    let draftText: String
}

struct YoyuTodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> YoyuTodayEntry {
        YoyuTodayEntry(
            date: Date(),
            payload: .placeholder,
            draftText: ""
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (YoyuTodayEntry) -> Void) {
        let effective = WidgetQuickEntryStore.effectiveSnapshot()
        completion(
            YoyuTodayEntry(
                date: Date(),
                payload: effective.payload,
                draftText: effective.quickState.draftText
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<YoyuTodayEntry>) -> Void) {
        let now = Date()
        let effective = WidgetQuickEntryStore.effectiveSnapshot(now: now)
        let entry = YoyuTodayEntry(
            date: now,
            payload: effective.payload,
            draftText: effective.quickState.draftText
        )
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct YoyuTodayWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: YoyuTodayEntry

    private var configuredTags: [String] {
        ["餐饮", "饮品", "交通"]
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumBody
            case .systemLarge:
                largeBody
            case .accessoryCircular:
                accessoryCircularBody
            case .accessoryRectangular:
                accessoryRectangularBody
            default:
                smallBody
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryCircular || family == .accessoryRectangular {
                Color.clear
            } else {
                LinearGradient(
                    colors: [YoyuWidgetColor.bgTop, YoyuWidgetColor.bgBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    // MARK: - 2x2 Small Widget

    private var smallBody: some View {
        let p = entry.payload
        let isOverspent = p.displayState == .overspent || p.todayAvailableCents < 0
        let isPending = p.displayState == .pending
        let ratio = p.isConfigured ? min(1.0, max(0.0, p.remainingRatio)) : 0
        let metricInfo = smallMetricInfo(payload: p)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(p.isConfigured ? (isPending ? "预计每日可用" : metricInfo.title) : "YOYU")
                    .font(YoyuWidgetFont.sans(12, weight: .semibold))
                    .foregroundStyle(YoyuWidgetColor.ink2)

                Spacer()

                if p.isConfigured && !isPending {
                    ZStack {
                        Circle()
                            .stroke(YoyuWidgetColor.surface, lineWidth: 3.5)
                        Circle()
                            .trim(from: 0, to: ratio)
                            .stroke(
                                isOverspent ? YoyuWidgetColor.coral : YoyuWidgetColor.primaryCTA,
                                style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(YoyuWidgetColor.ink1)
                    }
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
                }
            }

            Spacer(minLength: 6)

            if !p.isConfigured {
                Text("未设置")
                    .font(YoyuWidgetFont.display(24))
                    .foregroundStyle(YoyuWidgetColor.ink1)
                Text("轻点完成首次设置")
                    .font(YoyuWidgetFont.sans(11))
                    .foregroundStyle(YoyuWidgetColor.ink3)
                    .padding(.top, 4)
            } else {
                Text(MoneyFormatter.currency(cents: metricInfo.cents))
                    .font(YoyuWidgetFont.display(27))
                    .monospacedDigit()
                    .tracking(-0.8)
                    .foregroundStyle(metricInfo.isAlert ? YoyuWidgetColor.coralText : YoyuWidgetColor.ink1)
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(isPending ? "周期即将开始" : "距发薪 \(p.daysUntilPayday) 天")
                    if !isPending {
                        Text("· \(Int((ratio * 100).rounded()))%")
                            .foregroundStyle(isOverspent ? YoyuWidgetColor.coralText : YoyuWidgetColor.ink2)
                    }
                }
                .font(YoyuWidgetFont.sans(11))
                .foregroundStyle(YoyuWidgetColor.ink3)
                .padding(.top, 3)
            }

            Spacer(minLength: 8)

            progressTrack(ratio: ratio)
        }
        .padding(16)
        .widgetURL(URL(string: p.isConfigured && !isPending ? "yoyu://quick-entry" : "yoyu://today"))
    }

    private func smallMetricInfo(payload p: YoyuWidgetPayload) -> (title: String, cents: Int, isAlert: Bool) {
        let overspent = p.displayState == .overspent || p.todayAvailableCents < 0
        return ("今天还可花", p.todayAvailableCents, overspent)
    }

    // MARK: - 4x2 Medium Widget

    private var mediumBody: some View {
        let p = entry.payload
        let isOverspent = p.displayState == .overspent || p.todayAvailableCents < 0
        let isPending = p.displayState == .pending
        let canInteract = p.isConfigured && !isPending
        let draftCents = NumericAmountInput.cents(from: entry.draftText)

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(p.isConfigured ? (isPending ? "预计每日可用" : "今天还可花") : "YOYU")
                    .font(YoyuWidgetFont.sans(11.5, weight: .semibold))
                    .foregroundStyle(YoyuWidgetColor.ink2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 4)

                if !p.isConfigured {
                    Text("未设置")
                        .font(YoyuWidgetFont.display(24))
                        .foregroundStyle(YoyuWidgetColor.ink1)
                    Text("轻点完成首次设置")
                        .font(YoyuWidgetFont.sans(10.5))
                        .foregroundStyle(YoyuWidgetColor.ink3)
                        .padding(.top, 3)
                } else {
                    Text(MoneyFormatter.currency(cents: p.todayAvailableCents))
                        .font(YoyuWidgetFont.display(25))
                        .monospacedDigit()
                        .tracking(-0.7)
                        .foregroundStyle(isOverspent ? YoyuWidgetColor.coralText : YoyuWidgetColor.ink1)
                        .minimumScaleFactor(0.55)
                        .lineLimit(1)

                    Text(isPending ? "周期即将开始" : "距发薪 \(p.daysUntilPayday) 天")
                        .font(YoyuWidgetFont.sans(10.5))
                        .foregroundStyle(YoyuWidgetColor.ink3)
                        .padding(.top, 2)
                }

                Spacer(minLength: 6)

                progressTrack(ratio: p.isConfigured ? p.remainingRatio : 0)

                Spacer(minLength: 6)

                if canInteract {
                    mediumBottomAction(draftCents: draftCents)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            keypadGrid(canInteract: canInteract, keyHeight: 25)
                .frame(width: 146)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .widgetURL(URL(string: canInteract ? "yoyu://quick-entry" : "yoyu://today"))
    }

    @ViewBuilder
    private func mediumBottomAction(draftCents: Int) -> some View {
        if !entry.draftText.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Button(intent: YoyuClearWidgetDraftIntent()) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(YoyuWidgetColor.ink3)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清空金额")

                    Text("¥\(entry.draftText)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(YoyuWidgetColor.ink1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)

                    Spacer(minLength: 2)

                    Button(intent: YoyuSubmitWidgetEntryIntent()) {
                        Text("记一笔")
                            .font(YoyuWidgetFont.sans(10.5, weight: .bold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(draftCents > 0 ? YoyuWidgetColor.primaryCTAFg : YoyuWidgetColor.ink2)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(
                                Capsule().fill(draftCents > 0 ? YoyuWidgetColor.primaryCTA : YoyuWidgetColor.surface)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(draftCents <= 0)
                }

                if draftCents > 0 && !configuredTags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(configuredTags.prefix(3), id: \.self) { tag in
                            Button(intent: YoyuSubmitWidgetEntryIntent(category: tag)) {
                                Text(tag)
                                    .font(YoyuWidgetFont.sans(10, weight: .semibold))
                                    .foregroundStyle(YoyuWidgetColor.ink1)
                                    .lineLimit(1)
                                    .padding(.horizontal, 7)
                                    .frame(height: 20)
                                    .background(
                                        Capsule().fill(YoyuWidgetColor.surface)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        } else {
            Link(destination: URL(string: "yoyu://quick-entry")!) {
                HStack(spacing: 3) {
                    Text("详情记账")
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                }
                .font(YoyuWidgetFont.sans(11, weight: .medium))
                .foregroundStyle(YoyuWidgetColor.ink3)
                .lineLimit(1)
                .frame(minHeight: 28)
                .padding(.trailing, 8)
                .contentShape(Rectangle())
            }
        }
    }

    // MARK: - 4x4 Large Widget

    private var largeBody: some View {
        let p = entry.payload
        let isOverspent = p.displayState == .overspent || p.todayAvailableCents < 0
        let isPending = p.displayState == .pending
        let canInteract = p.isConfigured && !isPending
        let draftCents = NumericAmountInput.cents(from: entry.draftText)
        let ratio = p.isConfigured ? min(1.0, max(0.0, p.remainingRatio)) : 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.isConfigured ? (isPending ? "预计每日可用" : "今天还可花") : "YOYU")
                        .font(YoyuWidgetFont.sans(12, weight: .semibold))
                        .foregroundStyle(YoyuWidgetColor.ink2)

                    Text(p.isConfigured ? MoneyFormatter.currency(cents: p.todayAvailableCents) : "未设置")
                        .font(YoyuWidgetFont.display(30))
                        .monospacedDigit()
                        .foregroundStyle(isOverspent ? YoyuWidgetColor.coralText : YoyuWidgetColor.ink1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)

                    if p.isConfigured {
                        Text("已花 \(MoneyFormatter.wholeOrCurrency(cents: p.todaySpentCents)) · 剩 \(p.daysUntilPayday) 天")
                            .font(YoyuWidgetFont.sans(11))
                            .foregroundStyle(YoyuWidgetColor.ink3)
                    }
                }

                Spacer()

                if p.isConfigured && !isPending {
                    ZStack {
                        Circle()
                            .stroke(YoyuWidgetColor.surface, lineWidth: 5)
                        Circle()
                            .trim(from: 0, to: ratio)
                            .stroke(
                                isOverspent ? YoyuWidgetColor.coral : YoyuWidgetColor.primaryCTA,
                                style: StrokeStyle(lineWidth: 5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        Text("\(Int((ratio * 100).rounded()))%")
                            .font(YoyuWidgetFont.sans(11, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(YoyuWidgetColor.ink1)
                    }
                    .frame(width: 46, height: 46)
                }
            }

            if p.isConfigured && !p.recentRecords.isEmpty {
                VStack(spacing: 5) {
                    ForEach(p.recentRecords.prefix(3)) { rec in
                        HStack {
                            Text(rec.title)
                                .font(YoyuWidgetFont.sans(11.5, weight: .medium))
                                .foregroundStyle(YoyuWidgetColor.ink1)
                                .lineLimit(1)
                            Spacer()
                            Text("\(rec.isIncome ? "+" : "-")\(MoneyFormatter.currency(cents: rec.amountCents))")
                                .font(YoyuWidgetFont.sans(11.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(rec.isIncome ? YoyuWidgetColor.ink2 : YoyuWidgetColor.ink1)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(YoyuWidgetColor.surface.opacity(0.65))
                )
            } else {
                HStack(spacing: 6) {
                    Image(systemName: p.isConfigured ? "tray" : "slider.horizontal.3")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(YoyuWidgetColor.ink3)
                    Text(p.isConfigured ? "暂无近期流水，输入金额即可随手记" : "打开 YOYU 设置预算周期后启用直录")
                        .font(YoyuWidgetFont.sans(11.5))
                        .foregroundStyle(YoyuWidgetColor.ink3)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(YoyuWidgetColor.surface.opacity(0.55))
                )
                Spacer(minLength: 0)
            }

            if canInteract {
                largeInteractiveSection(draftCents: draftCents, canInteract: canInteract)
            }
        }
        .padding(16)
        .widgetURL(URL(string: canInteract ? "yoyu://quick-entry" : "yoyu://today"))
    }

    private func largeInteractiveSection(draftCents: Int, canInteract: Bool) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                if !entry.draftText.isEmpty {
                    Button(intent: YoyuClearWidgetDraftIntent()) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(YoyuWidgetColor.ink3)
                    }
                    .buttonStyle(.plain)

                    Text("¥\(entry.draftText)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(YoyuWidgetColor.ink1)
                } else {
                    Text("输入金额后点标签或「记一笔」")
                        .font(YoyuWidgetFont.sans(11))
                        .foregroundStyle(YoyuWidgetColor.ink3)
                }

                Spacer()

                Button(intent: YoyuSubmitWidgetEntryIntent()) {
                    Text("记一笔")
                        .font(YoyuWidgetFont.sans(11.5, weight: .bold))
                        .foregroundStyle(draftCents > 0 ? YoyuWidgetColor.primaryCTAFg : YoyuWidgetColor.ink2)
                        .padding(.horizontal, 12)
                        .frame(height: 28)
                        .background(
                            Capsule().fill(draftCents > 0 ? YoyuWidgetColor.primaryCTA : YoyuWidgetColor.surface)
                        )
                }
                .buttonStyle(.plain)
                .disabled(draftCents <= 0)
            }

            if draftCents > 0 && !configuredTags.isEmpty {
                HStack(spacing: 6) {
                    ForEach(configuredTags.prefix(3), id: \.self) { tag in
                        Button(intent: YoyuSubmitWidgetEntryIntent(category: tag)) {
                            Text(tag)
                                .font(YoyuWidgetFont.sans(11, weight: .semibold))
                                .foregroundStyle(YoyuWidgetColor.ink1)
                                .frame(maxWidth: .infinity)
                                .frame(height: 26)
                                .background(
                                    Capsule().fill(YoyuWidgetColor.surface)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            keypadGrid(canInteract: canInteract, keyHeight: 30)
        }
    }

    // MARK: - Lock Screen Widgets

    private var accessoryCircularBody: some View {
        let p = entry.payload
        let ratio = p.isConfigured ? min(1.0, max(0.0, p.remainingRatio)) : 0

        return Gauge(value: ratio, in: 0...1) {
            Text("可花")
        } currentValueLabel: {
            Text(p.isConfigured ? MoneyFormatter.wholeOrCurrency(cents: p.todayAvailableCents) : "--")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.55)
                .lineLimit(1)
        }
        .gaugeStyle(.accessoryCircular)
        .widgetURL(URL(string: "yoyu://quick-entry"))
    }

    private var accessoryRectangularBody: some View {
        let p = entry.payload
        let ratio = p.isConfigured ? min(1.0, max(0.0, p.remainingRatio)) : 0

        return VStack(alignment: .leading, spacing: 3) {
            Text(p.isConfigured ? "今天还可花" : "YOYU 尚未设置")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(p.isConfigured ? MoneyFormatter.currency(cents: p.todayAvailableCents) : "轻点开始")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            if p.isConfigured {
                ProgressView(value: ratio)
            }
        }
        .widgetURL(URL(string: "yoyu://quick-entry"))
    }

    // MARK: - Shared Helpers

    private func keypadGrid(canInteract: Bool, keyHeight: CGFloat) -> some View {
        let rows = [
            ["1", "2", "3"],
            ["4", "5", "6"],
            ["7", "8", "9"],
            [".", "0", "⌫"]
        ]

        return VStack(spacing: 3) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 3) {
                    ForEach(row, id: \.self) { key in
                        keypadButton(key: key, canInteract: canInteract, keyHeight: keyHeight)
                    }
                }
            }
        }
    }

    private func keypadButton(key: String, canInteract: Bool, keyHeight: CGFloat) -> some View {
        Button(intent: YoyuWidgetKeypadIntent(key: key)) {
            Group {
                if key == "⌫" {
                    Image(systemName: "delete.left")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(YoyuWidgetColor.ink2)
                } else {
                    Text(key)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(YoyuWidgetColor.ink1)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: keyHeight)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(YoyuWidgetColor.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(YoyuWidgetColor.surfaceBorder, lineWidth: 0.5)
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(!canInteract)
        .accessibilityLabel(key == "⌫" ? "退格" : (key == "." ? "小数点" : key))
    }

    private func progressTrack(ratio: Double) -> some View {
        GeometryReader { geo in
            let clamped = min(1.0, max(0.0, ratio))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(YoyuWidgetColor.surface)
                Capsule()
                    .fill(YoyuWidgetColor.primaryCTA)
                    .frame(width: geo.size.width * clamped)
            }
        }
        .frame(height: 3)
    }
}

struct YoyuTodayWidget: Widget {
    let kind: String = "YoyuTodayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: YoyuTodayProvider()) { entry in
            YoyuTodayWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("YOYU 今日可花")
        .description("展示今日可花与进度，支持桌面 4×2 / 4×4 快捷直录与锁屏速览。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}
