import SwiftUI
import YoyuCore

struct ChecklistSheetView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum SubTab: String, CaseIterable {
        case wishes
        case items
    }

    enum LayoutMode: String, CaseIterable {
        case waterfall
        case list

        var label: String {
            switch self {
            case .waterfall: "瀑布流"
            case .list: "列表"
            }
        }

        var symbol: String {
            switch self {
            case .waterfall: "square.grid.2x2"
            case .list: "list.bullet"
            }
        }
    }

    private static let shortDateFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let f = DateFormatter()
        f.calendar = cal.calendar
        f.timeZone = cal.calendar.timeZone
        f.locale = cal.calendar.locale
        f.dateFormat = "M月d日"
        return f
    }()

    private static let fullDateFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let f = DateFormatter()
        f.calendar = cal.calendar
        f.timeZone = cal.calendar.timeZone
        f.locale = cal.calendar.locale
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    private static let compactYearDateFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let f = DateFormatter()
        f.calendar = cal.calendar
        f.timeZone = cal.calendar.timeZone
        f.locale = cal.calendar.locale
        f.dateFormat = "yyyy/M/d"
        return f
    }()

    private func purchaseDateText(_ date: Date, relativeTo now: Date, compact: Bool) -> String {
        let sameYear = calendar.calendar.component(.year, from: date) == calendar.calendar.component(.year, from: now)
        if sameYear {
            return Self.shortDateFormatter.string(from: date)
        }
        return (compact ? Self.compactYearDateFormatter : Self.fullDateFormatter).string(from: date)
    }

    @State private var subTab: SubTab = .wishes
    @State private var measuredHeaderHeight: CGFloat = 48
    @State private var measuredContentHeight: CGFloat = 120
    @State private var busyPlanID: UUID?
    @State private var pendingDeletePlan: WishPlan?
    @State private var pendingBuyPlan: WishPlan?
    @AppStorage("yoyu.checklistLayoutMode") private var layoutModeRaw = LayoutMode.waterfall.rawValue
    @Namespace private var layoutSwitchNamespace
    private let calendar = BudgetCalendar()

    private var screenHeight: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return (scenes.first { $0.activationState == .foregroundActive } ?? scenes.first)?
            .screen.bounds.height ?? 852
    }

    private var resolvedSheetHeight: CGFloat {
        let maxAllowed = max(220, floor(screenHeight * 0.72))
        let target = 14 + measuredHeaderHeight + measuredContentHeight
        return min(maxAllowed, max(100, target))
    }

    private var layoutMode: LayoutMode {
        LayoutMode(rawValue: layoutModeRaw) ?? .waterfall
    }

    private func setLayoutMode(_ mode: LayoutMode) {
        guard layoutMode != mode else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
            layoutModeRaw = mode.rawValue
        }
    }

    private var hasContent: Bool {
        switch subTab {
        case .wishes: !model.state.plans.isEmpty
        case .items: !model.state.ownedItems.isEmpty
        }
    }

    var body: some View {
        let detent = PresentationDetent.height(resolvedSheetHeight)

        VStack(spacing: 0) {
            headerBar
                .padding(.bottom, 10)
                .onGeometryChange(for: CGFloat.self) { ceil($0.size.height) } action: { h in
                    if h > 0, abs(h - measuredHeaderHeight) > 1 {
                        measuredHeaderHeight = h
                    }
                }

            if !hasContent {
                VStack(spacing: 12) {
                    Text(subTab == .wishes ? "暂无进行中攒愿，轻点右上角「+ 许愿」" : "暂无旧物记录，轻点右上角「+ 添物」")
                        .font(.system(size: 13))
                        .foregroundStyle(YoyuColor.ink3)
                        .multilineTextAlignment(.center)

                    Button {
                        openPrimaryCreate()
                    } label: {
                        Text(subTab == .wishes ? "立即许愿" : "立即添物")
                            .yoyuFont(size: 13.5, weight: .semibold, relativeTo: .subheadline)
                            .foregroundStyle(YoyuColor.primaryCTAFg)
                            .padding(.horizontal, 22)
                            .frame(height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(YoyuColor.primaryCTABg)
                                    .shadow(color: YoyuColor.primaryCTAShadow, radius: 10, y: 4)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 4)
                .onGeometryChange(for: CGFloat.self) { ceil($0.size.height) } action: { h in
                    if h > 0, abs(h - measuredContentHeight) > 1 {
                        measuredContentHeight = h
                    }
                }
            } else {
                ScrollView(showsIndicators: false) {
                    Group {
                        switch layoutMode {
                        case .waterfall:
                            waterfallGrid
                        case .list:
                            listRows
                        }
                    }
                    .padding(.bottom, 12)
                    .onGeometryChange(for: CGFloat.self) { ceil($0.size.height) } action: { h in
                        if h > 0, abs(h - measuredContentHeight) > 1 {
                            measuredContentHeight = h
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .yoyuSheet(detents: [detent])
        .sensoryFeedback(.selection, trigger: layoutModeRaw)
        .sensoryFeedback(.selection, trigger: subTab)
        .onAppear {
            model.backfillMissingCoversIfNeeded()
        }
        .alert(
            "让「\(pendingDeletePlan?.title ?? "")」作罢？",
            isPresented: Binding(
                get: { pendingDeletePlan != nil },
                set: { if !$0 { pendingDeletePlan = nil } }
            )
        ) {
            Button("作罢并释回余额", role: .destructive) {
                guard let plan = pendingDeletePlan else { return }
                pendingDeletePlan = nil
                guard busyPlanID == nil else { return }
                busyPlanID = plan.id
                Task {
                    await model.deletePlan(plan.id)
                    busyPlanID = nil
                }
            }
            Button("取消", role: .cancel) {
                pendingDeletePlan = nil
            }
        } message: {
            if let plan = pendingDeletePlan, plan.savedCents > 0 {
                Text("将释回已攒的 \(MoneyFormatter.currency(cents: plan.savedCents)) 至可用余额。")
            } else {
                Text("作罢后随时可重新许愿。")
            }
        }
        .alert(
            "提前入手「\(pendingBuyPlan?.title ?? "")」？",
            isPresented: Binding(
                get: { pendingBuyPlan != nil },
                set: { if !$0 { pendingBuyPlan = nil } }
            )
        ) {
            Button("补足差额入手") {
                guard let plan = pendingBuyPlan else { return }
                pendingBuyPlan = nil
                executeBuyPlan(plan)
            }
            Button("取消", role: .cancel) {
                pendingBuyPlan = nil
            }
        } message: {
            if let plan = pendingBuyPlan {
                Text("将从可用余额补扣差额 \(MoneyFormatter.currency(cents: plan.remainingCents))，并归入旧物志。")
            }
        }
    }

    private func requestBuyPlan(_ plan: WishPlan) {
        guard busyPlanID == nil else { return }
        if plan.remainingCents > 0 && plan.status != .ready {
            pendingBuyPlan = plan
        } else {
            executeBuyPlan(plan)
        }
    }

    private func executeBuyPlan(_ plan: WishPlan) {
        guard busyPlanID == nil else { return }
        busyPlanID = plan.id
        Task {
            await model.completeBuyPlan(plan.id)
            busyPlanID = nil
            dismiss()
        }
    }

    private func openPrimaryCreate() {
        dismiss()
        if subTab == .wishes {
            model.isCreatePlanPresented = true
        } else {
            model.editingItemTarget = AppModel.ItemEditTarget(item: nil)
        }
    }

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 6) {
            HStack(spacing: 12) {
                tabButton("攒愿 (\(model.state.plans.count))", active: subTab == .wishes) {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                        subTab = .wishes
                    }
                }
                tabButton("旧物 (\(model.state.ownedItems.count))", active: subTab == .items) {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                        subTab = .items
                    }
                }
            }
            .lineLimit(1)

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                if hasContent {
                    layoutPillSwitcher
                }

                Button {
                    openPrimaryCreate()
                } label: {
                    Text(subTab == .wishes ? "+ 许愿" : "+ 添物")
                        .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.lavenderText)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(Capsule().fill(YoyuColor.lavenderSurface))
                        .overlay(Capsule().strokeBorder(YoyuColor.lavenderBorder, lineWidth: 0.75))
                        .yoyuHitTarget(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))

                Button {
                    dismiss()
                } label: {
                    Text("关闭")
                        .yoyuFont(size: 13, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.horizontal, 4)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .fixedSize()
        }
    }

    private var layoutPillSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(LayoutMode.allCases, id: \.self) { mode in
                let isSelected = layoutMode == mode
                Button {
                    setLayoutMode(mode)
                } label: {
                    Image(systemName: mode.symbol)
                        .yoyuFont(size: 12, weight: isSelected ? .semibold : .medium, relativeTo: .caption)
                        .foregroundStyle(isSelected ? YoyuColor.ink1 : YoyuColor.ink3)
                        .frame(width: 34, height: 30)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(YoyuColor.segmentedActive)
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.5)
                                    )
                                    .shadow(color: YoyuColor.cardShadow.opacity(0.5), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "checklist-layout-pill", in: layoutSwitchNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                        .frame(minHeight: 44)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.94))
                .accessibilityLabel("切换\(mode.label)布局")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("checklist-layout-\(mode.rawValue)")
            }
        }
        .padding(.horizontal, 3)
        .background(
            Capsule()
                .fill(YoyuColor.segmentedTrack)
                .overlay(
                    Capsule()
                        .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                )
                .frame(height: 36)
        )
    }

    private func tabButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .yoyuFont(size: 14, weight: active ? .semibold : .medium, relativeTo: .subheadline)
                .foregroundStyle(active ? YoyuColor.ink1 : YoyuColor.ink3)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    if active {
                        Capsule()
                            .fill(YoyuColor.violetControl)
                            .frame(height: 2.5)
                            .matchedGeometryEffect(id: "checklist-tab-underline", in: layoutSwitchNamespace)
                    }
                }
                .yoyuHitTarget(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    @ViewBuilder
    private var waterfallGrid: some View {
        switch subTab {
        case .wishes:
            if model.state.plans.count == 1, let singlePlan = model.state.plans.first {
                HStack {
                    Spacer(minLength: 0)
                    wishCard(singlePlan, tall: false)
                        .frame(maxWidth: 248)
                    Spacer(minLength: 0)
                }
            } else {
                let enumerated = Array(model.state.plans.enumerated())
                let left = enumerated.filter { $0.offset.isMultiple(of: 2) }
                let right = enumerated.filter { !$0.offset.isMultiple(of: 2) }

                HStack(alignment: .top, spacing: 10) {
                    VStack(spacing: 10) {
                        ForEach(left, id: \.element.id) { idx, plan in
                            wishCard(plan, tall: idx.isMultiple(of: 2))
                        }
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 10) {
                        ForEach(right, id: \.element.id) { idx, plan in
                            wishCard(plan, tall: idx.isMultiple(of: 2))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }

        case .items:
            if model.state.ownedItems.count == 1, let singleItem = model.state.ownedItems.first {
                HStack {
                    Spacer(minLength: 0)
                    itemCard(singleItem, tall: false)
                        .frame(maxWidth: 248)
                    Spacer(minLength: 0)
                }
            } else {
                let enumerated = Array(model.state.ownedItems.enumerated())
                let left = enumerated.filter { $0.offset.isMultiple(of: 2) }
                let right = enumerated.filter { !$0.offset.isMultiple(of: 2) }

                HStack(alignment: .top, spacing: 10) {
                    VStack(spacing: 10) {
                        ForEach(left, id: \.element.id) { idx, item in
                            itemCard(item, tall: idx.isMultiple(of: 2))
                        }
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 10) {
                        ForEach(right, id: \.element.id) { idx, item in
                            itemCard(item, tall: idx.isMultiple(of: 2))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func wishCard(_ plan: WishPlan, tall: Bool) -> some View {
        let ratio = min(1.0, Double(plan.savedCents) / Double(max(1, plan.targetCents)))
        let pct = Int((ratio * 100).rounded())
        let estDays = plan.estimatedDays()
        let estDate = plan.estimatedCompletionDate(from: Date(), calendar: calendar)
        let isOverdue = plan.status == .overdue
        let isReady = plan.status == .ready

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                dismiss()
                model.editingPlan = plan
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .top) {
                        ThumbnailCoverView(
                            theme: plan.coverTheme,
                            thumbnailFileName: plan.thumbnailFileName,
                            tall: tall,
                            isGenerating: model.generatingPlanIDs.contains(plan.id)
                        )

                        HStack {
                            Text(plan.deductionMode.shortLabel)
                                .yoyuFont(size: 11, weight: .medium, relativeTo: .caption2)
                                .foregroundStyle(.white.opacity(0.94))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color(hex: 0x23211F).opacity(0.76)))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))

                            Spacer(minLength: 4)

                            Text(isOverdue ? "已到期" : (isReady ? "可入手" : "\(pct)%"))
                                .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                                .monospacedDigit()
                                .foregroundStyle(
                                    isOverdue ? YoyuColor.amberBadgeFg
                                    : (isReady ? YoyuColor.mintBadgeFg : .white)
                                )
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule().fill(
                                        isOverdue ? YoyuColor.amberBadgeBg
                                        : (isReady ? YoyuColor.mintBadgeBg : Color(hex: 0x23211F).opacity(0.76))
                                    )
                                )
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))
                        }
                        .padding(8)
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        Text(plan.title)
                            .yoyuFont(size: 14, weight: .medium, relativeTo: .subheadline)
                            .foregroundStyle(isOverdue ? YoyuColor.coralText : YoyuColor.ink1)
                            .lineLimit(2)

                        HStack(spacing: 3) {
                            Text(MoneyFormatter.wholeOrCurrency(cents: plan.savedCents))
                                .foregroundStyle(YoyuColor.ink1)
                                .fontWeight(.semibold)
                            Text("/ \(MoneyFormatter.wholeOrCurrency(cents: plan.targetCents))")
                                .foregroundStyle(YoyuColor.ink3)
                        }
                        .yoyuFont(size: 12, relativeTo: .footnote)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.top, 6)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(YoyuColor.segmentedTrack)
                                Capsule()
                                    .fill(isOverdue ? YoyuColor.coral : (isReady ? YoyuColor.sage : YoyuColor.violetControl))
                                    .frame(width: geo.size.width * (ratio > 0 ? max(0.04, ratio) : 0))
                            }
                        }
                        .frame(height: 3.5)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("存钱进度")
                        .accessibilityValue("\(pct)%")
                        .padding(.top, 7)

                        Text(planStatusSubtitle(plan: plan, estDays: estDays, estDate: estDate))
                            .yoyuFont(size: 11, relativeTo: .caption2)
                            .foregroundStyle(isOverdue ? YoyuColor.coralText : (isReady ? YoyuColor.sage : YoyuColor.ink3))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.85))
            .accessibilityHint("轻点修订心愿")

            YoyuDivider()
                .padding(.top, 10)
                .padding(.horizontal, 12)

            let isBusy = busyPlanID == plan.id
            HStack(spacing: 8) {
                if isOverdue {
                    Button {
                        dismiss()
                        model.deductingPlan = plan
                    } label: {
                        Text("拨入")
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.lavenderText)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(busyPlanID != nil)

                    Button {
                        dismiss()
                        model.overduePlan = plan
                    } label: {
                        HStack(spacing: 3) {
                            Text("续期")
                            Image(systemName: "chevron.right")
                                .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                        }
                        .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink2)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                    .disabled(busyPlanID != nil)
                } else if isReady {
                    Button {
                        pendingDeletePlan = plan
                    } label: {
                        Text("作罢")
                            .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.destructive)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(busyPlanID != nil)

                    Button {
                        requestBuyPlan(plan)
                    } label: {
                        HStack(spacing: 4) {
                            if isBusy {
                                ProgressView().controlSize(.mini).tint(YoyuColor.sage)
                            }
                            Text("确认入手")
                        }
                        .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.sage)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(busyPlanID != nil)
                } else {
                    Button {
                        dismiss()
                        model.deductingPlan = plan
                    } label: {
                        Text("拨入")
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.lavenderText)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(busyPlanID != nil)

                    Button {
                        requestBuyPlan(plan)
                    } label: {
                        HStack(spacing: 4) {
                            if isBusy {
                                ProgressView().controlSize(.mini).tint(YoyuColor.ink1)
                            }
                            Text("入手")
                        }
                        .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink2)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(busyPlanID != nil)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 2)
            .opacity(isBusy ? 0.65 : 1)
        }
        .background(YoyuColor.waterfallCard)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(isOverdue ? YoyuColor.amberBadgeFg.opacity(0.45) : YoyuColor.cardBorder, lineWidth: 1)
        )
        .shadow(color: YoyuColor.cardShadow.opacity(0.65), radius: 8, y: 3)
        .contextMenu {
            Button {
                dismiss()
                model.editingPlan = plan
            } label: {
                Label("修订心愿", systemImage: "slider.horizontal.3")
            }
            if !isReady {
                Button {
                    dismiss()
                    model.deductingPlan = plan
                } label: {
                    Label("拨入余钱", systemImage: "arrow.down.circle")
                }
            }
            Button(role: .destructive) {
                pendingDeletePlan = plan
            } label: {
                Label("作罢", systemImage: "trash")
            }
        }
    }

    private func planStatusSubtitle(plan: WishPlan, estDays: Int, estDate: Date) -> String {
        if plan.status == .overdue {
            return "未达成 · 差 \(MoneyFormatter.wholeOrCurrency(cents: plan.remainingCents))"
        }
        if plan.status == .ready {
            return "已攒够，随时可入"
        }
        let dateStr = Self.shortDateFormatter.string(from: estDate)
        if plan.deductionMode == .fullRemaining {
            return "余全攒 · 约 \(estDays) 天（\(dateStr)）"
        }
        return "日存 \(MoneyFormatter.wholeOrCurrency(cents: plan.effectiveDailyCents)) · 预计 \(dateStr)（\(estDays)天）"
    }

    private func itemCard(_ item: OwnedItem, tall: Bool) -> some View {
        let now = Date()
        let durationText = item.holdingDurationText(on: now, calendar: calendar)
        let dailyCents = item.dailyCostCents(on: now, calendar: calendar)

        return Button {
            dismiss()
            model.editingItemTarget = AppModel.ItemEditTarget(item: item)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    ThumbnailCoverView(
                        theme: item.coverTheme,
                        thumbnailFileName: item.thumbnailFileName,
                        tall: tall,
                        isGenerating: model.generatingItemIDs.contains(item.id)
                    )

                    Text("已用 \(durationText)")
                        .yoyuFont(size: 10.5, weight: .medium, relativeTo: .caption2)
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.94))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(hex: 0x23211F).opacity(0.76)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.5))
                        .padding(8)
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text(item.title)
                        .yoyuFont(size: 14, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink1)
                        .lineLimit(2)

                    Text(MoneyFormatter.wholeOrCurrency(cents: item.priceCents))
                        .yoyuFont(size: 17, weight: .bold, design: .rounded, relativeTo: .headline)
                        .monospacedDigit()
                        .foregroundStyle(YoyuColor.ink1)
                        .lineLimit(1)
                        .padding(.top, 6)

                    Text("购于 \(purchaseDateText(item.purchaseDate, relativeTo: now, compact: true)) · 日均 \(MoneyFormatter.currency(cents: dailyCents))")
                        .yoyuFont(size: 11, relativeTo: .caption2)
                        .foregroundStyle(YoyuColor.ink3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.top, 3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .background(YoyuColor.waterfallCard)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
            )
            .shadow(color: YoyuColor.cardShadow.opacity(0.65), radius: 8, y: 3)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.985, pressedOpacity: 0.85))
    }

    @ViewBuilder
    private var listRows: some View {
        switch subTab {
        case .wishes:
            VStack(spacing: 0) {
                ForEach(Array(model.state.plans.enumerated()), id: \.element.id) { idx, plan in
                    wishListRow(plan)
                        .overlay(alignment: .bottom) {
                            if idx < model.state.plans.count - 1 {
                                YoyuDivider()
                            }
                        }
                }
            }
        case .items:
            VStack(spacing: 0) {
                ForEach(Array(model.state.ownedItems.enumerated()), id: \.element.id) { idx, item in
                    itemListRow(item)
                        .overlay(alignment: .bottom) {
                            if idx < model.state.ownedItems.count - 1 {
                                YoyuDivider()
                            }
                        }
                }
            }
        }
    }

    private func wishListRow(_ plan: WishPlan) -> some View {
        let ratio = min(1.0, Double(plan.savedCents) / Double(max(1, plan.targetCents)))
        let pct = Int((ratio * 100).rounded())
        let estDays = plan.estimatedDays()
        let estDate = plan.estimatedCompletionDate(from: Date(), calendar: calendar)
        let isOverdue = plan.status == .overdue
        let isReady = plan.status == .ready

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                dismiss()
                model.editingPlan = plan
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(plan.title)
                            .yoyuFont(size: 15, weight: .semibold, relativeTo: .headline)
                            .foregroundStyle(isOverdue ? YoyuColor.coralText : YoyuColor.ink1)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Text(plan.deductionMode.shortLabel)
                            .yoyuFont(size: 11, weight: .medium, relativeTo: .caption2)
                            .foregroundStyle(YoyuColor.lavenderText)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(YoyuColor.lavenderSurface))
                        Spacer(minLength: 8)
                        Text(isOverdue ? "已到期" : (isReady ? "可入手" : "\(pct)%"))
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .monospacedDigit()
                            .layoutPriority(1)
                            .foregroundStyle(isOverdue ? YoyuColor.coralText : (isReady ? YoyuColor.sage : YoyuColor.ink2))
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(YoyuColor.segmentedTrack)
                            Capsule()
                                .fill(isOverdue ? YoyuColor.coral : (isReady ? YoyuColor.sage : YoyuColor.violetControl))
                                .frame(width: geo.size.width * ratio)
                        }
                    }
                    .frame(height: 3.5)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("存钱进度")
                    .accessibilityValue("\(pct)%")

                    HStack {
                        HStack(spacing: 3) {
                            Text(MoneyFormatter.wholeOrCurrency(cents: plan.savedCents))
                                .fontWeight(.bold)
                                .foregroundStyle(YoyuColor.ink2)
                            Text("/ \(MoneyFormatter.wholeOrCurrency(cents: plan.targetCents))")
                                .foregroundStyle(YoyuColor.ink3)
                        }
                        .monospacedDigit()

                        Spacer(minLength: 8)

                        Text(planStatusSubtitle(plan: plan, estDays: estDays, estDate: estDate))
                            .foregroundStyle(isOverdue ? YoyuColor.coralText : (isReady ? YoyuColor.sage : YoyuColor.ink3))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .yoyuFont(size: 12, relativeTo: .footnote)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.85))
            .accessibilityHint("轻点修订心愿")

            let isBusy = busyPlanID == plan.id
            HStack {
                Spacer()
                if isOverdue {
                    HStack(spacing: 10) {
                        Button {
                            dismiss()
                            model.deductingPlan = plan
                        } label: {
                            Text("拨入余钱")
                                .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                                .foregroundStyle(YoyuColor.lavenderText)
                                .padding(.horizontal, 6)
                                .yoyuHitTarget(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                        .disabled(busyPlanID != nil)

                        Button {
                            dismiss()
                            model.overduePlan = plan
                        } label: {
                            HStack(spacing: 3) {
                                Text("改期或作罢")
                                Image(systemName: "chevron.right")
                                    .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                            }
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.ink2)
                            .padding(.leading, 6)
                            .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                        .disabled(busyPlanID != nil)
                    }
                } else {
                    HStack(spacing: 10) {
                        Button {
                            pendingDeletePlan = plan
                        } label: {
                            Text("作罢")
                                .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                                .foregroundStyle(YoyuColor.destructive)
                                .padding(.horizontal, 6)
                                .yoyuHitTarget(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                        .disabled(busyPlanID != nil)

                        if !isReady {
                            Button {
                                dismiss()
                                model.deductingPlan = plan
                            } label: {
                                Text("拨入余钱")
                                    .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                                    .foregroundStyle(YoyuColor.lavenderText)
                                    .padding(.horizontal, 6)
                                    .yoyuHitTarget(minWidth: 44, minHeight: 44)
                            }
                            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                            .disabled(busyPlanID != nil)
                        }

                        Button {
                            requestBuyPlan(plan)
                        } label: {
                            HStack(spacing: 4) {
                                if isBusy {
                                    ProgressView().controlSize(.mini).tint(YoyuColor.ink1)
                                }
                                Text("确认入手")
                            }
                            .yoyuFont(size: 12.5, weight: .bold, relativeTo: .footnote)
                            .foregroundStyle(isReady ? YoyuColor.sage : YoyuColor.ink2)
                            .padding(.leading, 6)
                            .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                        .disabled(busyPlanID != nil)
                    }
                }
            }
            .opacity(isBusy ? 0.65 : 1)
        }
        .padding(.vertical, 8)
    }

    private func itemListRow(_ item: OwnedItem) -> some View {
        let now = Date()
        let durationText = item.holdingDurationText(on: now, calendar: calendar)
        let dailyCents = item.dailyCostCents(on: now, calendar: calendar)

        return Button {
            dismiss()
            model.editingItemTarget = AppModel.ItemEditTarget(item: item)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(YoyuColor.ink1)
                        .lineLimit(1)

                    Text("购于 \(purchaseDateText(item.purchaseDate, relativeTo: now, compact: false)) · 已用 \(durationText) · 折合每天约 \(MoneyFormatter.currency(cents: dailyCents))")
                        .font(.system(size: 12))
                        .foregroundStyle(YoyuColor.ink3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 8)

                Text(MoneyFormatter.wholeOrCurrency(cents: item.priceCents))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .layoutPriority(1)
                    .foregroundStyle(YoyuColor.ink1)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.8))
    }
}
