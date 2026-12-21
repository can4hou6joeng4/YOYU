import SwiftUI
import YoyuCore

struct TodayOverdueBannerView: View {
    @Environment(AppModel.self) private var model
    let overdue: WishPlan

    var body: some View {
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
}

struct TodayOverviewCardsView: View {
    @Environment(AppModel.self) private var model
    let snap: YoyuSnapshot

    var body: some View {
        let activePlan = model.state.plans.first
        let totalWishSaved = model.state.plans.reduce(0) { $0 + $1.savedCents }

        HStack(spacing: 12) {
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
                                .yoyuFont(size: 13.5, weight: .semibold, relativeTo: .subheadline)
                                .foregroundStyle(YoyuColor.ink1)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "creditcard")
                            .yoyuFont(size: 16, weight: .regular, relativeTo: .body)
                            .foregroundStyle(YoyuColor.violetControl)
                    }

                    Spacer(minLength: 10)

                    Text(MoneyFormatter.wholeOrCurrency(cents: snap.currentBalanceCents))
                        .yoyuFont(size: 21, weight: .bold, design: .rounded, relativeTo: .title3)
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
                        .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(YoyuColor.waterfallCard)
                        .shadow(color: YoyuColor.cardShadow, radius: 8, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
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
                                .yoyuFont(size: 13.5, weight: .semibold, relativeTo: .subheadline)
                                .foregroundStyle(YoyuColor.ink1)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: activePlan != nil ? "sparkles" : "square.grid.2x2")
                            .yoyuFont(size: 16, weight: .regular, relativeTo: .body)
                            .foregroundStyle(YoyuColor.violetControl)
                    }

                    Spacer(minLength: 10)

                    if let plan = activePlan {
                        let pct = Int((min(1.0, Double(plan.savedCents) / Double(max(1, plan.targetCents))) * 100).rounded())
                        Text(MoneyFormatter.wholeOrCurrency(cents: totalWishSaved))
                            .yoyuFont(size: 21, weight: .bold, design: .rounded, relativeTo: .title3)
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
                            .padding(.top, 2)
                    } else {
                        Text("\(model.state.ownedItems.count) 件")
                            .yoyuFont(size: 21, weight: .bold, design: .rounded, relativeTo: .title3)
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink1)
                            .lineLimit(1)

                        Text("点此立下心愿或添物")
                            .yoyuFont(size: 11, relativeTo: .caption2)
                            .foregroundStyle(YoyuColor.ink2)
                            .lineLimit(1)
                            .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(YoyuColor.cardTinted)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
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
