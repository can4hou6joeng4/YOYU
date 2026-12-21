import SwiftUI
import YoyuCore

struct TodayHomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var bindableModel = model
        let snap = model.snapshot

        ZStack(alignment: .bottom) {
            YoyuColor.canvas.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    TodayHeroHeaderView(snap: snap)

                    VStack(alignment: .leading, spacing: 16) {
                        if let overdue = model.state.plans.first(where: { $0.status == .overdue }) {
                            TodayOverdueBannerView(overdue: overdue)
                        }

                        TodayOverviewCardsView(snap: snap)

                        TodayTimelineSectionView()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 108)
                }
            }
            .ignoresSafeArea(edges: .top)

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
        }
        .overlay(alignment: .top) {
            if let banner = model.toastBanner {
                HStack(spacing: 8) {
                    if let symbol = banner.systemImage {
                        Image(systemName: symbol)
                            .yoyuFont(size: 14, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(Color(hex: 0x34C759))
                    }

                    Text(banner.message)
                        .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.toastFg)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)

                    if banner.undoRecordID != nil {
                        Button {
                            Task {
                                await model.undoToastRecord()
                            }
                        } label: {
                            Text("撤销")
                                .yoyuFont(size: 12, weight: .bold, relativeTo: .caption)
                                .foregroundStyle(Color(hex: 0xFFD60A))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.white.opacity(0.14)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("toast-undo-button")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(YoyuColor.toastBg)
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75))
                        .shadow(color: Color.black.opacity(0.24), radius: 12, y: 5)
                )
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.84), value: model.toastBanner?.id)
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
        .sheet(item: $bindableModel.celebratingItem) { item in
            WishCelebrationSheet(item: item)
        }
        .sheet(item: $bindableModel.editingItemTarget) { target in
            SimpleItemSheet(item: target.item)
                .environment(model)
        }
        .task {
            model.consumePendingDeepLinkIfNeeded()
        }
    }
}
