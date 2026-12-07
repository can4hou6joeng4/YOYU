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
        YoyuTodayEntry(date: Date(), payload: .placeholder, draftText: "")
    }

    func getSnapshot(in context: Context, completion: @escaping (YoyuTodayEntry) -> Void) {
        let effective = WidgetQuickEntryStore.effectiveSnapshot()
        completion(YoyuTodayEntry(date: Date(), payload: effective.payload, draftText: effective.quickState.draftText))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<YoyuTodayEntry>) -> Void) {
        let now = Date()
        let calendar = BudgetCalendar()
        let effectiveNow = WidgetQuickEntryStore.effectiveSnapshot(calendar: calendar, now: now)
        let currentEntry = YoyuTodayEntry(
            date: now,
            payload: effectiveNow.payload,
            draftText: effectiveNow.quickState.draftText
        )

        var entries = [currentEntry]
        let nextMidnight = calendar.date(byAddingDays: 1, to: calendar.startOfDay(now))
        if nextMidnight > now {
            let effectiveMidnight = WidgetQuickEntryStore.effectiveSnapshot(calendar: calendar, now: nextMidnight)
            let midnightEntry = YoyuTodayEntry(
                date: nextMidnight,
                payload: effectiveMidnight.payload,
                draftText: effectiveMidnight.quickState.draftText
            )
            entries.append(midnightEntry)
        }

        let thirtyMinutesLater = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        let nextRefresh = min(thirtyMinutesLater, nextMidnight)
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}

struct YoyuTodayWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: YoyuTodayEntry

    var body: some View {
        Group {
            if family == .systemMedium {
                mediumBody
            } else {
                smallBody
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [YoyuWidgetColor.bgTop, YoyuWidgetColor.bgBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var smallBody: some View {
        let p = entry.payload
        let isOverspent = p.displayState == .overspent || p.todayAvailableCents < 0
        let isPending = p.displayState == .pending

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(p.isConfigured ? (isPending ? "预计每日可用" : "今天还可花") : "YOYU")
                    .font(YoyuWidgetFont.sans(12, weight: .semibold))
                    .foregroundStyle(YoyuWidgetColor.ink2)

                Spacer()

                if p.isConfigured && !isPending {
                    Circle()
                        .fill(YoyuWidgetColor.primaryCTA)
                        .frame(width: 22, height: 22)
                        .overlay {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(YoyuWidgetColor.primaryCTAFg)
                        }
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
                Text(MoneyFormatter.currency(cents: p.todayAvailableCents))
                    .font(YoyuWidgetFont.display(28))
                    .monospacedDigit()
                    .tracking(-0.8)
                    .foregroundStyle(isOverspent ? YoyuWidgetColor.coralText : YoyuWidgetColor.ink1)
                    .minimumScaleFactor(0.65)
                    .lineLimit(1)

                Text(isPending ? "周期即将开始" : "距发薪 \(p.daysUntilPayday) 天")
                    .font(YoyuWidgetFont.sans(11))
                    .foregroundStyle(YoyuWidgetColor.ink3)
                    .padding(.top, 3)
            }

            Spacer(minLength: 8)

            progressTrack(ratio: p.isConfigured ? p.remainingRatio : 0)
        }
        .padding(16)
        .widgetURL(URL(string: p.isConfigured && !isPending ? "yoyu://quick-entry" : "yoyu://today"))
    }

    private var mediumBody: some View {
        let p = entry.payload
        let isOverspent = p.displayState == .overspent || p.todayAvailableCents < 0
        let isPending = p.displayState == .pending
        let canInteract = p.isConfigured && !isPending
        let draftCents = NumericAmountInput.cents(from: entry.draftText)

        return HStack(spacing: 10) {
            // Left column: balance summary + live draft / quick-entry CTA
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
                        .lineLimit(1)
                        .padding(.top, 2)
                }

                progressTrack(ratio: p.isConfigured ? p.remainingRatio : 0)
                    .padding(.top, 7)

                Spacer(minLength: 4)

                if canInteract {
                    if !entry.draftText.isEmpty {
                        HStack(spacing: 2) {
                            Button(intent: YoyuClearWidgetDraftIntent()) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(YoyuWidgetColor.ink3)
                                    .frame(width: 32, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("清空金额")
                            .padding(.leading, -6)

                            Text("¥\(entry.draftText)")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(YoyuWidgetColor.ink1)
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)

                            Spacer(minLength: 2)

                            Button(intent: YoyuSubmitWidgetEntryIntent()) {
                                Text("记一笔")
                                    .font(YoyuWidgetFont.sans(11, weight: .bold))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .foregroundStyle(draftCents > 0 ? YoyuWidgetColor.primaryCTAFg : YoyuWidgetColor.ink2)
                                    .padding(.horizontal, 9)
                                    .frame(height: 28)
                                    .background(
                                        Capsule().fill(draftCents > 0 ? YoyuWidgetColor.primaryCTA : YoyuWidgetColor.surface)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(draftCents <= 0)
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
                            .frame(minHeight: 32)
                            .padding(.trailing, 8)
                            .contentShape(Rectangle())
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            // Right column: 3x4 interactive decimal keypad (1-9, ., 0, ⌫)
            let rows = [
                ["1", "2", "3"],
                ["4", "5", "6"],
                ["7", "8", "9"],
                [".", "0", "⌫"]
            ]

            VStack(spacing: 3) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 3) {
                        ForEach(row, id: \.self) { key in
                            Button(intent: YoyuWidgetKeypadIntent(key: key)) {
                                Group {
                                    if key == "⌫" {
                                        Image(systemName: "delete.left")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(YoyuWidgetColor.ink2)
                                    } else if key == "." {
                                        Circle()
                                            .fill(YoyuWidgetColor.ink1)
                                            .frame(width: 4, height: 4)
                                    } else {
                                        Text(key)
                                            .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                                            .foregroundStyle(YoyuWidgetColor.ink1)
                                    }
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(YoyuWidgetColor.surface)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(YoyuWidgetColor.surfaceBorder, lineWidth: 0.6)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(!canInteract)
                            .accessibilityLabel(key == "." ? "小数点" : (key == "⌫" ? "删除" : key))
                        }
                    }
                }
            }
            .frame(width: 150)
            .frame(maxHeight: .infinity)
            .opacity(canInteract ? 1 : 0.55)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .widgetURL(URL(string: "yoyu://today"))
    }

    private func progressTrack(ratio: Double) -> some View {
        let clamped = min(1.0, max(0.0, ratio))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(YoyuWidgetColor.track)
                Capsule()
                    .fill(YoyuWidgetColor.violet)
                    .frame(width: geo.size.width * clamped)
            }
        }
        .frame(height: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("今日可花进度")
        .accessibilityValue("\(Int((clamped * 100).rounded()))%")
    }
}

struct YoyuTodayWidget: Widget {
    let kind = "YoyuTodayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: YoyuTodayProvider()) { entry in
            YoyuTodayWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("今天还可花")
        .description("支持 2×2 查看与 4×2 桌面小键盘直接记一笔。")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
