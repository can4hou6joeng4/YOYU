import SwiftUI
import WidgetKit
import YoyuCore

#if canImport(ActivityKit)
import ActivityKit

struct YoyuBudgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: YoyuBudgetActivityAttributes.self) { context in
            lockScreenView(context: context)
                .activityBackgroundTint(YoyuWidgetColor.bgTop.opacity(0.95))
                .activitySystemActionForegroundColor(YoyuWidgetColor.ink1)
                .widgetURL(URL(string: "yoyu://quick-entry"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            yoyuMarkBadge(size: 16, cornerRadius: 4.5, isOverspent: context.state.isOverspent)
                            Text("今天还可花")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.78))
                        }
                        Text("\(context.attributes.cycleName) · 剩 \(context.state.daysUntilPayday) 天")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(.white.opacity(0.58))
                            .lineLimit(1)
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(MoneyFormatter.currency(cents: context.state.todayAvailableCents))
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(context.state.isOverspent ? YoyuWidgetColor.coral : .white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("已花 \(MoneyFormatter.wholeOrCurrency(cents: context.state.todaySpentCents))")
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        expandedProgressTrack(state: context.state)

                        HStack(spacing: 8) {
                            if let title = context.state.latestRecordTitle,
                               let cents = context.state.latestRecordAmountCents {
                                Text("最近 · \(title) \(context.state.latestRecordIsIncome ? "+" : "-")\(MoneyFormatter.currency(cents: cents))")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(.white.opacity(0.75))
                                    .lineLimit(1)
                            } else {
                                Text("今日余额剩余 \(Int((context.state.remainingRatio * 100).rounded()))%")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(.white.opacity(0.75))
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            Link(destination: URL(string: "yoyu://quick-entry")!) {
                                HStack(spacing: 3) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 10, weight: .bold))
                                    Text("记一笔")
                                        .font(.system(size: 11.5, weight: .bold))
                                }
                                .foregroundStyle(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(.white))
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 2)
                }
            } compactLeading: {
                yoyuMarkBadge(size: 16, cornerRadius: 4.5, isOverspent: context.state.isOverspent)
            } compactTrailing: {
                Text(MoneyFormatter.wholeOrCurrency(cents: context.state.todayAvailableCents))
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(context.state.isOverspent ? YoyuWidgetColor.coral : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } minimal: {
                yoyuMarkBadge(size: 16, cornerRadius: 4.5, isOverspent: context.state.isOverspent)
            }
            .widgetURL(URL(string: "yoyu://quick-entry"))
        }
    }

    private func lockScreenView(context: ActivityViewContext<YoyuBudgetActivityAttributes>) -> some View {
        let state = context.state
        let ratio = min(1.0, max(0.0, state.remainingRatio))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        yoyuMarkBadge(size: 18, cornerRadius: 5, isOverspent: state.isOverspent)
                        Text("今天还可花 · \(context.attributes.cycleName)")
                            .font(YoyuWidgetFont.sans(11.5, weight: .semibold))
                            .foregroundStyle(YoyuWidgetColor.ink2)
                            .lineLimit(1)
                    }

                    Text(MoneyFormatter.currency(cents: state.todayAvailableCents))
                        .font(YoyuWidgetFont.display(28))
                        .monospacedDigit()
                        .foregroundStyle(state.isOverspent ? YoyuWidgetColor.coralText : YoyuWidgetColor.ink1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }

                Spacer(minLength: 6)

                Link(destination: URL(string: "yoyu://quick-entry")!) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text("记一笔")
                            .font(YoyuWidgetFont.sans(12, weight: .bold))
                    }
                    .foregroundStyle(YoyuWidgetColor.primaryCTAFg)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(YoyuWidgetColor.primaryCTA))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(YoyuWidgetColor.track)
                        Capsule()
                            .fill(state.isOverspent ? YoyuWidgetColor.coral : YoyuWidgetColor.primaryCTA)
                            .frame(width: geo.size.width * ratio)
                    }
                }
                .frame(height: 4)

                HStack(spacing: 6) {
                    Text("已花 \(MoneyFormatter.wholeOrCurrency(cents: state.todaySpentCents)) · 剩 \(state.daysUntilPayday) 天")
                        .font(YoyuWidgetFont.sans(11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(YoyuWidgetColor.ink3)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if let title = state.latestRecordTitle,
                       let cents = state.latestRecordAmountCents {
                        Text("\(title) \(state.latestRecordIsIncome ? "+" : "-")\(MoneyFormatter.currency(cents: cents))")
                            .font(YoyuWidgetFont.sans(11, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(YoyuWidgetColor.ink2)
                            .lineLimit(1)
                    } else {
                        Text("余 \(Int((ratio * 100).rounded()))%")
                            .font(YoyuWidgetFont.sans(11, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(state.isOverspent ? YoyuWidgetColor.coralText : YoyuWidgetColor.ink2)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func yoyuMarkBadge(size: CGFloat, cornerRadius: CGFloat, isOverspent: Bool) -> some View {
        ZStack(alignment: .topTrailing) {
            Image("YoyuMark")
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            isOverspent ? YoyuWidgetColor.coral : Color.white.opacity(0.18),
                            lineWidth: isOverspent ? 1.2 : 0.5
                        )
                )

            if isOverspent {
                Circle()
                    .fill(YoyuWidgetColor.coral)
                    .frame(width: 5, height: 5)
                    .offset(x: 1.5, y: -1.5)
            }
        }
        .frame(width: size, height: size)
    }

    private func expandedProgressTrack(state: YoyuBudgetActivityAttributes.ContentState) -> some View {
        let ratio = min(1.0, max(0.0, state.remainingRatio))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                Capsule()
                    .fill(state.isOverspent ? YoyuWidgetColor.coral : Color.white)
                    .frame(width: geo.size.width * ratio)
            }
        }
        .frame(height: 4)
    }
}
#endif
