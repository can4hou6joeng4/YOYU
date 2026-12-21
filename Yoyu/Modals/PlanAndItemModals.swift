import PhotosUI
import SwiftUI
import UIKit
import YoyuCore

struct CoverUploadRow: View {
    @Environment(AppModel.self) private var model

    let itemTitle: String
    let previewData: Data?
    let existingFileName: String?
    let onPickedData: (Data) -> Void
    let onRemove: () -> Void

    @State private var pickerItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var isGeneratingAI = false
    @State private var aiErrorMessage: String?

    private var previewImage: UIImage? {
        if let previewData, let img = UIImage(data: previewData) {
            return img
        }
        if let existingFileName,
           let data = LocalThumbnailStore.loadImageData(fileName: existingFileName),
           let img = UIImage(data: data) {
            return img
        }
        return nil
    }

    private var trimmedTitle: String {
        itemTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Group {
                if let previewImage {
                    Image(uiImage: previewImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        YoyuColor.coverPlaceholder
                        if isGeneratingAI || isLoadingPhoto {
                            ProgressView()
                                .controlSize(.small)
                                .tint(YoyuColor.violetControl)
                        } else {
                            Image(systemName: "photo")
                                .font(.system(size: 13))
                                .foregroundStyle(YoyuColor.ink3)
                        }
                    }
                }
            }
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("封面缩略图（本地存储）")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(YoyuColor.ink1)
                    .lineLimit(1)
                Text(subtitleText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(aiErrorMessage != nil ? YoyuColor.coralText : YoyuColor.ink3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            HStack(spacing: 4) {
                if previewImage != nil {
                    Button {
                        aiErrorMessage = nil
                        pickerItem = nil
                        onRemove()
                    } label: {
                        Text("移除")
                            .font(.system(size: 13))
                            .foregroundStyle(YoyuColor.ink3)
                            .padding(.horizontal, 6)
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.94))
                    .disabled(isLoadingPhoto)
                } else if model.isAICoverEnabled {
                    Button {
                        triggerAIGeneration()
                    } label: {
                        let aiDisabled = trimmedTitle.isEmpty || isGeneratingAI || isLoadingPhoto
                        HStack(spacing: 4) {
                            if isGeneratingAI {
                                ProgressView().controlSize(.mini).tint(YoyuColor.lavenderText)
                            } else {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 11))
                            }
                            Text(isGeneratingAI ? "生成中" : "AI 生成")
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundStyle(aiDisabled ? YoyuColor.ink3 : YoyuColor.lavenderText)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(Capsule().fill(aiDisabled ? YoyuColor.surface : YoyuColor.lavenderSurface))
                        .overlay(Capsule().strokeBorder(aiDisabled ? YoyuColor.cardBorder : YoyuColor.lavenderBorder, lineWidth: 0.75))
                        .opacity(trimmedTitle.isEmpty && !isGeneratingAI ? 0.65 : 1.0)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(trimmedTitle.isEmpty || isGeneratingAI || isLoadingPhoto)
                    .accessibilityIdentifier("ai-cover-generate-button")
                }

                let uploadTitle = isLoadingPhoto ? "读取中" : (previewImage != nil ? "更换" : "上传")
                let uploadColor = isLoadingPhoto ? YoyuColor.ink3 : YoyuColor.lavenderText
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Text(uploadTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(uploadColor)
                        .padding(.horizontal, 6)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44)
                }
                .disabled(isLoadingPhoto || isGeneratingAI)
            }
            .fixedSize()
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { YoyuDivider() }
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            aiErrorMessage = nil
            isLoadingPhoto = true
            Task {
                do {
                    if let rawData = try await newValue.loadTransferable(type: Data.self),
                       let compressed = ImageCompression.compressToJPEG(rawData) {
                        await MainActor.run {
                            isLoadingPhoto = false
                            pickerItem = nil
                            onPickedData(compressed)
                        }
                    } else {
                        await MainActor.run {
                            isLoadingPhoto = false
                            pickerItem = nil
                            aiErrorMessage = "图片格式不支持或读取失败"
                        }
                    }
                } catch {
                    await MainActor.run {
                        isLoadingPhoto = false
                        pickerItem = nil
                        aiErrorMessage = "图片读取失败，请重试"
                    }
                }
            }
        }
    }

    private var subtitleText: String {
        if let aiErrorMessage {
            return aiErrorMessage
        }
        if previewImage != nil {
            return "已选本地图片"
        }
        if isLoadingPhoto {
            return "正在处理本地图片..."
        }
        if isGeneratingAI {
            return "正在生成「\(trimmedTitle)」封面..."
        }
        if model.isAICoverEnabled {
            return trimmedTitle.isEmpty ? "输入名称后可 AI 生图或自动补全" : "可点右侧「AI 生成」，未传图保存后自动生图"
        }
        return "未传图将使用默认占位（可在余额设置开启 AI 生图）"
    }

    private func triggerAIGeneration() {
        let query = trimmedTitle
        guard !query.isEmpty, !isGeneratingAI else { return }
        aiErrorMessage = nil
        isGeneratingAI = true
        Task {
            do {
                let data = try await model.generateAICoverData(forTitle: query)
                await MainActor.run {
                    isGeneratingAI = false
                    onPickedData(data)
                }
            } catch {
                await MainActor.run {
                    isGeneratingAI = false
                    aiErrorMessage = (error as? LocalizedError)?.errorDescription ?? "AI 生成失败"
                }
            }
        }
    }
}

struct CreatePlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    enum Field: Hashable {
        case title, price, dailyAmount
    }

    let editingPlan: WishPlan?

    @State private var title: String
    @State private var priceText: String
    @State private var dailyAmountText: String
    @State private var deductionMode: PlanDeductionMode
    @State private var thumbnailData: Data?
    @State private var removedExistingThumbnail = false
    @State private var confirmDeletePlan = false
    @State private var isSubmitting = false
    @FocusState private var focusedField: Field?
    private let calendar = BudgetCalendar()

    init(editingPlan: WishPlan? = nil) {
        self.editingPlan = editingPlan
        _title = State(initialValue: editingPlan?.title ?? "")
        _priceText = State(
            initialValue: editingPlan.map {
                MoneyFormatter.yuan(cents: $0.targetCents, decimals: $0.targetCents % 100 == 0 ? 0 : 2)
                    .replacingOccurrences(of: ",", with: "")
            } ?? ""
        )
        let initialDaily = editingPlan?.plannedDailyCents ?? 5_000
        _dailyAmountText = State(
            initialValue: MoneyFormatter.yuan(cents: initialDaily, decimals: initialDaily % 100 == 0 ? 0 : 2)
                .replacingOccurrences(of: ",", with: "")
        )
        _deductionMode = State(initialValue: editingPlan?.deductionMode ?? .fixed)
    }

    private var targetCents: Int {
        MoneyParser.cents(from: priceText) ?? 0
    }

    private var plannedDailyCents: Int {
        MoneyParser.cents(from: dailyAmountText) ?? 0
    }

    private var remainingNeededCents: Int {
        let saved = editingPlan?.savedCents ?? 0
        return max(0, targetCents - saved)
    }

    private var estimatedDays: Int {
        guard remainingNeededCents > 0, plannedDailyCents > 0 else { return 0 }
        return (remainingNeededCents + plannedDailyCents - 1) / plannedDailyCents
    }

    private var estimatedCompletionDate: Date {
        calendar.date(byAddingDays: estimatedDays, to: Date())
    }

    private var todayBaselineForNewReserve: Int {
        let existingReserve = (editingPlan?.status == .active && editingPlan?.deductionMode == .fixed)
            ? (editingPlan?.dailyReserveCents ?? 0)
            : 0
        return model.snapshot.todayAvailableCents + existingReserve
    }

    private var afterDailyLeft: Int {
        let reserve = deductionMode == .fixed ? min(plannedDailyCents, remainingNeededCents) : 0
        return todayBaselineForNewReserve - reserve
    }

    private var quickDailyOptionsCents: [Int] {
        var options = [2_000, 3_000, 5_000, 10_000, 20_000]
        let todayAvail = max(0, model.snapshot.todayAvailableCents)
        if todayAvail >= 100 && !options.contains(todayAvail) {
            options.append(todayAvail)
        }
        return options
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(editingPlan == nil ? "立下心愿" : "修订心愿")
                    .yoyuFont(size: 17, weight: .bold, relativeTo: .headline)
                    .foregroundStyle(YoyuColor.ink1)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("取消")
                        .font(.system(size: 13.5))
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.leading, 8)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.bottom, 6)

            TextField("想买什么？（例如：降噪头戴耳机）", text: $title)
                .font(.system(size: 14.5))
                .foregroundStyle(YoyuColor.ink1)
                .tint(YoyuColor.violetControl)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .title)
                .submitLabel(.next)
                .onSubmit { focusedField = .price }
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) { YoyuDivider() }

            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("目标总价（元）")
                        .font(.system(size: 11))
                        .foregroundStyle(YoyuColor.ink3)
                    HStack(spacing: 4) {
                        Text("¥")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(YoyuColor.ink3)
                        TextField("总价（元）", text: $priceText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink1)
                            .tint(YoyuColor.violetControl)
                            .focused($focusedField, equals: .price)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(YoyuColor.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                    )
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text("每日计划存入（元）")
                        .font(.system(size: 11))
                        .foregroundStyle(YoyuColor.ink3)
                    HStack(spacing: 4) {
                        Text("¥")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(YoyuColor.ink3)
                        TextField("每日金额", text: $dailyAmountText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink1)
                            .tint(YoyuColor.violetControl)
                            .focused($focusedField, equals: .dailyAmount)
                            .accessibilityIdentifier("plan-daily-amount-field")
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(YoyuColor.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                    )
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(quickDailyOptionsCents, id: \.self) { cents in
                        let isSelected = plannedDailyCents == cents
                        let isTodayMatch = cents == max(0, model.snapshot.todayAvailableCents)
                            && ![2_000, 3_000, 5_000, 10_000, 20_000].contains(cents)
                        let chipText = isTodayMatch
                            ? "今日剩余 \(MoneyFormatter.wholeOrCurrency(cents: cents))"
                            : MoneyFormatter.wholeOrCurrency(cents: cents)

                        Button {
                            focusedField = nil
                            dailyAmountText = MoneyFormatter.yuan(cents: cents, decimals: cents % 100 == 0 ? 0 : 2)
                                .replacingOccurrences(of: ",", with: "")
                        } label: {
                            Text(chipText)
                                .yoyuFont(size: 12, weight: isSelected ? .semibold : .medium, relativeTo: .footnote)
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? YoyuColor.lavenderText : YoyuColor.ink2)
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 11)
                                .frame(height: 30)
                                .background(
                                    Capsule().fill(isSelected ? YoyuColor.lavenderSurface : YoyuColor.surface)
                                )
                                .overlay(
                                    Capsule().strokeBorder(isSelected ? YoyuColor.lavenderBorder : YoyuColor.cardBorder, lineWidth: 0.75)
                                )
                                .yoyuHitTarget(minHeight: 44)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .contentMargins(.horizontal, 22, for: .scrollContent)
            .mask(
                HStack(spacing: 0) {
                    Rectangle().fill(.black)
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 14)
                }
            )
            .padding(.horizontal, -22)
            .padding(.top, 5)

            VStack(alignment: .leading, spacing: 6) {
                Text("每日余钱攒法")
                    .yoyuFont(size: 11, relativeTo: .caption2)
                    .foregroundStyle(YoyuColor.ink3)

                HStack(spacing: 8) {
                    ForEach(PlanDeductionMode.allCases, id: \.self) { mode in
                        let isSelected = deductionMode == mode
                        Button {
                            focusedField = nil
                            deductionMode = mode
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.title)
                                    .yoyuFont(size: 13, weight: .semibold, relativeTo: .footnote)
                                    .foregroundStyle(isSelected ? YoyuColor.lavenderText : YoyuColor.ink1)
                                Text(mode == .fixed ? "每日固定留出此额" : "每日余钱悉数攒入")
                                    .yoyuFont(size: 11, relativeTo: .caption2)
                                    .foregroundStyle(YoyuColor.ink3)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isSelected ? YoyuColor.lavenderSurface : YoyuColor.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(isSelected ? YoyuColor.lavenderBorder : YoyuColor.cardBorder, lineWidth: 1)
                            )
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityIdentifier("plan-mode-\(mode.rawValue)")
                    }
                }
            }
            .padding(.top, 10)
            .sensoryFeedback(.selection, trigger: deductionMode)

            CoverUploadRow(
                itemTitle: title,
                previewData: thumbnailData,
                existingFileName: removedExistingThumbnail ? nil : editingPlan?.thumbnailFileName,
                onPickedData: {
                    thumbnailData = $0
                    removedExistingThumbnail = false
                },
                onRemove: {
                    thumbnailData = nil
                    removedExistingThumbnail = true
                }
            )
            .padding(.top, 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("预计完成时间")
                        .yoyuFont(size: 13, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink2)
                    Spacer()
                    if targetCents >= 100 && plannedDailyCents > 0 {
                        if remainingNeededCents == 0 {
                            Text("已攒够目标金额")
                                .yoyuFont(size: 16, weight: .semibold, relativeTo: .headline)
                                .foregroundStyle(YoyuColor.sage)
                        } else {
                            Text("约 \(estimatedDays) 天 · \(calendar.chineseDateString(estimatedCompletionDate))")
                                .yoyuFont(size: 16, weight: .semibold, design: .rounded, relativeTo: .headline)
                                .monospacedDigit()
                                .foregroundStyle(deductionMode == .fixed && afterDailyLeft < 0 ? YoyuColor.coralText : YoyuColor.ink1)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    } else {
                        Text("待测算")
                            .yoyuFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                            .foregroundStyle(YoyuColor.ink3)
                    }
                }

                Text(summarySubtitle)
                    .yoyuFont(size: 12, relativeTo: .footnote)
                    .foregroundStyle(targetCents > 0 && targetCents < 100 ? YoyuColor.coralText : YoyuColor.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 14)
            .padding(.bottom, 16)

            let valid = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && targetCents >= 100
                && plannedDailyCents > 0
            HStack(spacing: 12) {
                if editingPlan != nil {
                    Button {
                        focusedField = nil
                        confirmDeletePlan = true
                    } label: {
                        Text("作罢")
                            .yoyuFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                            .foregroundStyle(YoyuColor.destructive)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Capsule().fill(YoyuColor.surface))
                            .overlay(Capsule().strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                    .disabled(isSubmitting)
                }

                Button {
                    focusedField = nil
                    guard valid, !isSubmitting else { return }
                    isSubmitting = true
                    let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    Task {
                        if let editingPlan {
                            await model.updatePlan(
                                planId: editingPlan.id,
                                title: cleanTitle,
                                targetCents: targetCents,
                                plannedDailyCents: plannedDailyCents,
                                deductionMode: deductionMode,
                                existingThumbnailFileName: editingPlan.thumbnailFileName,
                                newThumbnailData: thumbnailData,
                                removedThumbnail: removedExistingThumbnail
                            )
                        } else {
                            await model.createPlan(
                                title: cleanTitle,
                                targetCents: targetCents,
                                plannedDailyCents: plannedDailyCents,
                                deductionMode: deductionMode,
                                thumbnailData: thumbnailData
                            )
                        }
                        isSubmitting = false
                        dismiss()
                    }
                } label: {
                    YoyuCTALabel(
                        title: editingPlan == nil ? "立下" : "记下",
                        loadingTitle: "记下中…",
                        isEnabled: valid && !isSubmitting,
                        isSubmitting: isSubmitting,
                        height: 48
                    )
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                .disabled(!valid || isSubmitting)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 22)
        .padding(.top, 18)
        .padding(.bottom, focusedField != nil ? 62 : 14)
        .scrollDismissesKeyboard(.interactively)
        .yoyuKeyboardDoneToolbar { focusedField = nil }
        .interactiveDismissDisabled(isSubmitting)
        .yoyuAutoSheet(initialHeight: editingPlan == nil ? 520 : 532)
        .alert("让「\(editingPlan?.title ?? "")」作罢？", isPresented: $confirmDeletePlan) {
            Button("作罢并释回余额", role: .destructive) {
                guard let plan = editingPlan, !isSubmitting else { return }
                isSubmitting = true
                Task {
                    await model.deletePlan(plan.id)
                    isSubmitting = false
                    dismiss()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            if let plan = editingPlan, plan.savedCents > 0 {
                Text("将释回已攒的 \(MoneyFormatter.currency(cents: plan.savedCents)) 至可用余额。")
            } else {
                Text("作罢后随时可重新许愿。")
            }
        }
    }

    private var summarySubtitle: String {
        if targetCents > 0 && targetCents < 100 {
            return "目标总价需不少于 ¥1"
        }
        guard targetCents >= 100 && plannedDailyCents > 0 else {
            return "输入总价与每日存入即可实时测算完成时间"
        }
        if let editingPlan, editingPlan.savedCents > targetCents {
            let refund = editingPlan.savedCents - targetCents
            return "记下后将把超出新目标的 \(MoneyFormatter.currency(cents: refund)) 释回可用余额"
        }
        switch deductionMode {
        case .fixed:
            if afterDailyLeft >= 0 {
                return "每日定额留出 \(MoneyFormatter.wholeOrCurrency(cents: min(plannedDailyCents, remainingNeededCents)))，今日仍可花 \(MoneyFormatter.currency(cents: afterDailyLeft))"
            } else {
                return "超出今日剩余能力 \(MoneyFormatter.currency(cents: abs(afterDailyLeft)))，后续将每日自动重算"
            }
        case .fullRemaining:
            return "每日结束将余钱悉数攒入；按日均 \(MoneyFormatter.wholeOrCurrency(cents: plannedDailyCents)) 约 \(estimatedDays) 天完成"
        }
    }
}

struct DeductPlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let plan: WishPlan

    @State private var selectedMode: PlanDeductionMode
    @State private var fixedAmountText: String
    @State private var isSubmitting = false
    @FocusState private var isAmountFocused: Bool
    private let calendar = BudgetCalendar()

    init(plan: WishPlan) {
        self.plan = plan
        _selectedMode = State(initialValue: plan.deductionMode)
        let defaultFixed = min(plan.plannedDailyCents, plan.remainingCents)
        _fixedAmountText = State(
            initialValue: MoneyFormatter.yuan(cents: defaultFixed, decimals: defaultFixed % 100 == 0 ? 0 : 2)
                .replacingOccurrences(of: ",", with: "")
        )
    }

    private var livePlan: WishPlan {
        model.state.plans.first { $0.id == plan.id } ?? plan
    }

    private var availableTodayCents: Int {
        max(0, model.snapshot.todayAvailableCents)
    }

    private var maxDeductibleCents: Int {
        min(availableTodayCents, model.state.cycle.currentBalanceCents, livePlan.remainingCents)
    }

    private var effectiveDeductCents: Int {
        switch selectedMode {
        case .fullRemaining:
            return maxDeductibleCents
        case .fixed:
            let parsed = MoneyParser.cents(from: fixedAmountText) ?? 0
            return min(max(0, parsed), maxDeductibleCents)
        }
    }

    private func releasedFixedReserveCents(projectedRemaining: Int) -> Int {
        guard livePlan.status == .active, livePlan.deductionMode == .fixed else { return 0 }
        let nextReserve = projectedRemaining == 0 ? 0 : min(livePlan.dailyReserveCents, projectedRemaining)
        return max(0, livePlan.dailyReserveCents - nextReserve)
    }

    private func projectedDailyRate(projectedRemaining: Int) -> Int {
        guard projectedRemaining > 0 else { return 1 }
        guard livePlan.deductionMode == .fixed else { return max(1, livePlan.plannedDailyCents) }
        let remDays = BudgetResolver.remainingDays(for: livePlan, on: Date(), calendar: calendar)
        guard remDays > 0 else { return max(1, livePlan.plannedDailyCents) }
        let neededDaily = (projectedRemaining + remDays - 1) / remDays
        return min(projectedRemaining, max(livePlan.plannedDailyCents, neededDaily))
    }

    var body: some View {
        let projectedSaved = livePlan.savedCents + effectiveDeductCents
        let projectedRemaining = max(0, livePlan.targetCents - projectedSaved)
        let nextDaily = projectedDailyRate(projectedRemaining: projectedRemaining)
        let projectedDays = projectedRemaining == 0
            ? 0
            : (projectedRemaining + nextDaily - 1) / nextDaily
        let projectedDate = calendar.date(byAddingDays: projectedDays, to: Date())
        let projectedTodayAvailable = max(
            0,
            availableTodayCents + releasedFixedReserveCents(projectedRemaining: projectedRemaining) - effectiveDeductCents
        )

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("拨入心愿")
                    .yoyuFont(size: 17, weight: .bold, relativeTo: .headline)
                    .foregroundStyle(YoyuColor.ink1)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("关闭")
                        .yoyuFont(size: 13.5, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.leading, 8)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.bottom, 8)

            Text(livePlan.title)
                .yoyuFont(size: 15.5, weight: .bold, relativeTo: .headline)
                .foregroundStyle(YoyuColor.ink1)
            Text("已存 \(MoneyFormatter.wholeOrCurrency(cents: livePlan.savedCents)) / \(MoneyFormatter.wholeOrCurrency(cents: livePlan.targetCents)) · 今日可花剩余 \(MoneyFormatter.currency(cents: availableTodayCents))")
                .yoyuFont(size: 12, relativeTo: .footnote)
                .monospacedDigit()
                .foregroundStyle(YoyuColor.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 3)
                .padding(.bottom, 12)
                .overlay(alignment: .bottom) { YoyuDivider() }

            HStack(spacing: 8) {
                ForEach([PlanDeductionMode.fullRemaining, PlanDeductionMode.fixed], id: \.self) { mode in
                    let isSelected = selectedMode == mode
                    Button {
                        isAmountFocused = false
                        selectedMode = mode
                    } label: {
                        Text(mode.title)
                            .yoyuFont(size: 13, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(isSelected ? YoyuColor.lavenderText : YoyuColor.ink2)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isSelected ? YoyuColor.lavenderSurface : YoyuColor.surface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(isSelected ? YoyuColor.lavenderBorder : YoyuColor.cardBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("deduct-mode-\(mode.rawValue)")
                }
            }
            .padding(.top, 12)
            .sensoryFeedback(.selection, trigger: selectedMode)

            if selectedMode == .fullRemaining {
                VStack(alignment: .leading, spacing: 4) {
                    Text(MoneyFormatter.currency(cents: maxDeductibleCents))
                        .yoyuFont(size: 32, weight: .heavy, design: .rounded, relativeTo: .largeTitle)
                        .monospacedDigit()
                        .foregroundStyle(maxDeductibleCents > 0 ? YoyuColor.ink1 : YoyuColor.ink3)
                    Text(maxDeductibleCents <= 0
                         ? "今日暂无可拨入的余钱"
                         : (maxDeductibleCents == livePlan.remainingCents && livePlan.remainingCents < availableTodayCents
                            ? "将拨入所需差额直接圆梦"
                            : "将今日剩余可花全额拨入此愿"))
                        .yoyuFont(size: 12, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)
                }
                .padding(.vertical, 14)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text("¥")
                            .yoyuFont(size: 20, weight: .medium, design: .rounded, relativeTo: .title3)
                            .foregroundStyle(YoyuColor.ink3)
                        TextField("0.00", text: $fixedAmountText)
                            .keyboardType(.decimalPad)
                            .yoyuFont(size: 26, weight: .bold, design: .rounded, relativeTo: .title2)
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink1)
                            .tint(YoyuColor.violetControl)
                            .focused($isAmountFocused)
                            .accessibilityIdentifier("deduct-fixed-amount-field")
                    }
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { YoyuDivider() }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            let candidates = Array(Set([livePlan.plannedDailyCents, 2_000, 5_000, 10_000]))
                                .filter { $0 > 0 }
                                .sorted()
                            ForEach(candidates, id: \.self) { cents in
                                Button {
                                    isAmountFocused = false
                                    let clamped = min(cents, maxDeductibleCents > 0 ? maxDeductibleCents : cents)
                                    fixedAmountText = MoneyFormatter.yuan(cents: clamped, decimals: clamped % 100 == 0 ? 0 : 2)
                                        .replacingOccurrences(of: ",", with: "")
                                } label: {
                                    Text(cents == livePlan.plannedDailyCents
                                         ? "计划日额 \(MoneyFormatter.wholeOrCurrency(cents: cents))"
                                         : MoneyFormatter.wholeOrCurrency(cents: cents))
                                        .yoyuFont(size: 12, weight: .medium, relativeTo: .footnote)
                                        .monospacedDigit()
                                        .foregroundStyle(YoyuColor.ink2)
                                        .padding(.horizontal, 10)
                                        .frame(height: 30)
                                        .background(Capsule().fill(YoyuColor.surface))
                                        .overlay(Capsule().strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75))
                                        .yoyuHitTarget(minHeight: 44)
                                }
                                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                            }
                        }
                    }
                }
                .padding(.top, 10)
                .padding(.bottom, 6)
            }

            if effectiveDeductCents > 0 {
                Text(projectedRemaining == 0
                     ? "拨入后即刻圆梦！今日仍可花 \(MoneyFormatter.currency(cents: projectedTodayAvailable))"
                     : "拨入后预计 \(projectedDays) 天完成（\(calendar.chineseDateString(projectedDate))）· 今日仍可花 \(MoneyFormatter.currency(cents: projectedTodayAvailable))")
                    .yoyuFont(size: 12, weight: .medium, relativeTo: .footnote)
                    .foregroundStyle(projectedRemaining == 0 ? YoyuColor.sage : YoyuColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 14)
            } else {
                Text("本次最多可拨 \(MoneyFormatter.currency(cents: maxDeductibleCents))")
                    .yoyuFont(size: 12, relativeTo: .footnote)
                    .foregroundStyle(YoyuColor.ink3)
                    .padding(.bottom, 14)
            }

            Button {
                isAmountFocused = false
                guard effectiveDeductCents > 0, !isSubmitting else { return }
                isSubmitting = true
                Task {
                    await model.deductToPlan(
                        livePlan.id,
                        mode: selectedMode,
                        fixedAmountCents: selectedMode == .fixed ? effectiveDeductCents : nil
                    )
                    isSubmitting = false
                    dismiss()
                }
            } label: {
                YoyuCTALabel(
                    title: effectiveDeductCents > 0
                        ? "拨入 \(MoneyFormatter.wholeOrCurrency(cents: effectiveDeductCents))"
                        : "今日无余可拨",
                    loadingTitle: "拨入中…",
                    isEnabled: effectiveDeductCents > 0 && !isSubmitting,
                    isSubmitting: isSubmitting,
                    height: 48
                )
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
            .disabled(effectiveDeductCents <= 0 || isSubmitting)
            .accessibilityIdentifier("deduct-confirm-button")
        }
        .padding(.horizontal, 22)
        .padding(.top, 16)
        .padding(.bottom, isAmountFocused ? 62 : 14)
        .scrollDismissesKeyboard(.interactively)
        .yoyuKeyboardDoneToolbar { isAmountFocused = false }
        .interactiveDismissDisabled(isSubmitting)
        .yoyuAutoSheet(initialHeight: 374)
    }
}

struct OverduePlanSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let plan: WishPlan
    @State private var busyRowIndex: Int?

    private var shortfall: Int { plan.remainingCents }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                YoyuStatusBadge(
                    text: "到达计划日 · 尚差 \(MoneyFormatter.wholeOrCurrency(cents: shortfall))",
                    tone: .amber
                )
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("关闭")
                        .yoyuFont(size: 13.5, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.leading, 8)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.bottom, 6)

            Text(plan.title)
                .yoyuFont(size: 19, weight: .semibold, relativeTo: .title3)
                .foregroundStyle(YoyuColor.ink1)
                .fixedSize(horizontal: false, vertical: true)
            Text("目标 \(MoneyFormatter.wholeOrCurrency(cents: plan.targetCents)) · 已存入 \(MoneyFormatter.wholeOrCurrency(cents: plan.savedCents))")
                .yoyuFont(size: 12.5, relativeTo: .footnote)
                .foregroundStyle(YoyuColor.ink3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
                .padding(.bottom, 14)
                .overlay(alignment: .bottom) { YoyuDivider() }

            actionRow(
                index: 0,
                title: "宽限 7 天重算",
                subtitle: "按每日 \(MoneyFormatter.wholeOrCurrency(cents: (shortfall + 6) / 7)) 重新留出",
                tint: YoyuColor.ink1,
                symbol: "chevron.right"
            ) {
                await model.postponePlan(plan.id, additionalDays: 7)
                dismiss()
            }

            actionRow(
                index: 1,
                title: "宽限 14 天放缓",
                subtitle: "每日只需多留 \(MoneyFormatter.wholeOrCurrency(cents: (shortfall + 13) / 14))",
                tint: YoyuColor.ink1,
                symbol: "chevron.right"
            ) {
                await model.postponePlan(plan.id, additionalDays: 14)
                dismiss()
            }

            actionRow(
                index: 2,
                title: "补齐差额入手",
                subtitle: "补扣 \(MoneyFormatter.wholeOrCurrency(cents: shortfall))，归入旧物志",
                tint: YoyuColor.sage,
                symbol: "checkmark"
            ) {
                await model.completeBuyPlan(plan.id)
                dismiss()
            }

            actionRow(
                index: 3,
                title: "就此作罢，释回已攒",
                subtitle: "释回 \(MoneyFormatter.wholeOrCurrency(cents: plan.savedCents)) 至可用余额",
                tint: YoyuColor.destructive,
                symbol: "xmark",
                showsDivider: false
            ) {
                await model.deletePlan(plan.id)
                dismiss()
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 14)
        .interactiveDismissDisabled(busyRowIndex != nil)
        .yoyuAutoSheet(initialHeight: 400, allowsExpandToLarge: false)
    }

    private func actionRow(
        index: Int,
        title: String,
        subtitle: String,
        tint: Color,
        symbol: String,
        showsDivider: Bool = true,
        action: @escaping () async -> Void
    ) -> some View {
        let isThisRowBusy = busyRowIndex == index
        let isAnyBusy = busyRowIndex != nil

        return Button {
            guard !isAnyBusy else { return }
            busyRowIndex = index
            Task {
                await action()
                busyRowIndex = nil
            }
        } label: {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(YoyuColor.ink3)
                }
                Spacer(minLength: 8)
                if isThisRowBusy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(tint)
                        .frame(width: 20, height: 20, alignment: .center)
                } else {
                    Image(systemName: symbol)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(tint == YoyuColor.ink1 ? YoyuColor.ink3 : tint)
                        .frame(width: 20, height: 20, alignment: .center)
                }
            }
            .padding(.vertical, 14)
            .opacity(isAnyBusy && !isThisRowBusy ? 0.45 : 1)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if showsDivider {
                    YoyuDivider()
                }
            }
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.78))
        .disabled(isAnyBusy)
    }
}

struct WishCelebrationSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: OwnedItem

    var body: some View {
        VStack(spacing: 16) {
            // Aeris Screen 3 Outcome Card: 140° purple-rose celebratory surface
            VStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    ThumbnailCoverView(theme: item.coverTheme, thumbnailFileName: item.thumbnailFileName, tall: false)
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.32), lineWidth: 1.5)
                        )
                        .shadow(color: Color(hex: 0x1D1C1A).opacity(0.32), radius: 12, y: 6)

                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(YoyuColor.mintBadgeBg, YoyuColor.mintBadgeFg)
                        .background(Circle().fill(Color(hex: 0x23211F)).padding(2))
                        .offset(x: 6, y: 6)
                        .accessibilityHidden(true)
                }
                .padding(.top, 4)

                VStack(spacing: 6) {
                    Text("心愿落袋")
                        .yoyuFont(size: 22, weight: .semibold, relativeTo: .title3)
                        .foregroundStyle(YoyuColor.spotlightPrimary)
                        .multilineTextAlignment(.center)

                    Text("「\(item.title)」已入手，归入旧物志")
                        .yoyuFont(size: 13.5, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.spotlightSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 8)
                }

                Text(MoneyFormatter.wholeOrCurrency(cents: item.priceCents))
                    .yoyuFont(size: 13, weight: .semibold, design: .rounded, relativeTo: .footnote)
                    .monospacedDigit()
                    .foregroundStyle(YoyuColor.spotlightPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75))
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.vertical, 22)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(YoyuGradient.outcome)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
            )
            .shadow(color: YoyuColor.heroShadow, radius: 18, y: 8)

                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(YoyuColor.lavenderSurface)
                        Image(systemName: "calendar")
                            .yoyuFont(size: 16, weight: .medium, relativeTo: .body)
                            .foregroundStyle(YoyuColor.lavenderText)
                    }
                    .frame(width: 38, height: 38)
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("已归入旧物志")
                            .yoyuFont(size: 13.5, weight: .semibold, relativeTo: .subheadline)
                            .foregroundStyle(YoyuColor.ink1)
                        Text("今日起自动按自然日摊薄每日持有成本")
                            .yoyuFont(size: 11.5, relativeTo: .caption)
                            .foregroundStyle(YoyuColor.ink3)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "checkmark.circle")
                        .yoyuFont(size: 18, weight: .medium, relativeTo: .body)
                        .foregroundStyle(YoyuColor.sage)
                        .accessibilityHidden(true)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(YoyuColor.waterfallCard)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                        )
                )

            Button {
                dismiss()
            } label: {
                YoyuCTALabel(title: "收下", icon: "checkmark.circle", height: 48)
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 12)
        .yoyuAutoSheet(initialHeight: 410, allowsExpandToLarge: false)
    }
}

/// 方案 A：仅录入物品名称、购入金额、购买日期及本地封面；不展示天数预览与扣款开关，绝不扣除可用余额。
struct SimpleItemSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let item: OwnedItem?

    enum Field: Hashable {
        case title, price
    }

    enum ActiveAction {
        case none, saving, deleting
    }

    @State private var title: String
    @State private var priceText: String
    @State private var purchaseDate: Date
    @State private var isDateWheelExpanded = false
    @State private var thumbnailData: Data?
    @State private var removedExistingThumbnail = false
    @State private var activeAction: ActiveAction = .none
    @State private var confirmDelete = false
    @FocusState private var focusedField: Field?
    private let calendar = BudgetCalendar()

    private func toggleDateWheel() {
        focusedField = nil
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.88)) {
            isDateWheelExpanded.toggle()
        }
    }

    init(item: OwnedItem?) {
        self.item = item
        _title = State(initialValue: item?.title ?? "")
        _priceText = State(initialValue: item.map { MoneyFormatter.yuan(cents: $0.priceCents, decimals: $0.priceCents % 100 == 0 ? 0 : 2) } ?? "")
        _purchaseDate = State(initialValue: item?.purchaseDate ?? Date())
    }

    private var priceCents: Int {
        MoneyParser.cents(from: priceText) ?? 0
    }

    private var isSubmitting: Bool {
        activeAction != .none
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(item == nil ? "添入旧物" : "修订旧物")
                    .yoyuFont(size: 17, weight: .bold, relativeTo: .headline)
                    .foregroundStyle(YoyuColor.ink1)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("取消")
                        .yoyuFont(size: 13.5, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.leading, 8)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.bottom, 6)

            TextField("物品名称（例如：机械键盘）", text: $title)
                .font(.system(size: 14.5))
                .foregroundStyle(YoyuColor.ink1)
                .tint(YoyuColor.violetControl)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .title)
                .submitLabel(.next)
                .onSubmit { focusedField = .price }
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) { YoyuDivider() }

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("购入金额（元）")
                        .font(.system(size: 11))
                        .foregroundStyle(YoyuColor.ink3)
                    HStack(spacing: 4) {
                        Text("¥")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(YoyuColor.ink3)
                        TextField("0.00", text: $priceText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink1)
                            .tint(YoyuColor.violetControl)
                            .focused($focusedField, equals: .price)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(YoyuColor.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                    )
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text("购买日期")
                        .font(.system(size: 11))
                        .foregroundStyle(YoyuColor.ink3)
                    Button {
                        toggleDateWheel()
                    } label: {
                        YoyuSelectorChipLabel(
                            title: calendar.chineseDateString(purchaseDate),
                            isExpanded: isDateWheelExpanded,
                            fullWidth: true,
                            height: 36
                        )
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                    .accessibilityIdentifier("item-date-picker-button")
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 12)

            if isDateWheelExpanded {
                YoyuWheelDatePicker(
                    label: "购买日期",
                    selection: $purchaseDate,
                    bounds: .through(Date())
                )
                .padding(.top, 10)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                .sensoryFeedback(.selection, trigger: purchaseDate)
            }

            CoverUploadRow(
                itemTitle: title,
                previewData: thumbnailData,
                existingFileName: removedExistingThumbnail ? nil : item?.thumbnailFileName,
                onPickedData: {
                    thumbnailData = $0
                    removedExistingThumbnail = false
                },
                onRemove: {
                    thumbnailData = nil
                    removedExistingThumbnail = true
                }
            )

            let valid = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && priceCents > 0
            HStack(spacing: 12) {
                if item != nil {
                    Button {
                        focusedField = nil
                        confirmDelete = true
                    } label: {
                        HStack(spacing: 6) {
                            if activeAction == .deleting {
                                ProgressView().controlSize(.small).tint(YoyuColor.destructive)
                            }
                            Text(activeAction == .deleting ? "移出中…" : "移出")
                        }
                        .yoyuFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.destructive)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Capsule().fill(YoyuColor.surface))
                        .overlay(Capsule().strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75))
                        .opacity(activeAction == .saving ? 0.5 : 1)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.97))
                    .disabled(isSubmitting)
                }

                Button {
                    focusedField = nil
                    guard valid, !isSubmitting else { return }
                    activeAction = .saving
                    let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    Task {
                        await model.saveOwnedItem(
                            id: item?.id,
                            title: cleanTitle,
                            priceCents: priceCents,
                            purchaseDate: purchaseDate,
                            existingThumbnailFileName: item?.thumbnailFileName,
                            newThumbnailData: thumbnailData,
                            removedThumbnail: removedExistingThumbnail
                        )
                        activeAction = .none
                        dismiss()
                    }
                } label: {
                    YoyuCTALabel(
                        title: "记下",
                        loadingTitle: "记下中…",
                        isEnabled: valid && !isSubmitting,
                        isSubmitting: activeAction == .saving,
                        height: 48
                    )
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                .disabled(!valid || isSubmitting)
            }
            .padding(.top, 18)
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, focusedField != nil ? 62 : 14)
        .scrollDismissesKeyboard(.interactively)
        .yoyuKeyboardDoneToolbar { focusedField = nil }
        .onChange(of: focusedField) { _, newValue in
            guard newValue != nil, isDateWheelExpanded else { return }
            withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.9)) {
                isDateWheelExpanded = false
            }
        }
        .interactiveDismissDisabled(isSubmitting)
        .yoyuAutoSheet(initialHeight: 344)
        .alert("移出此件旧物？", isPresented: $confirmDelete) {
            Button("移出", role: .destructive) {
                guard let existing = item, !isSubmitting else { return }
                activeAction = .deleting
                Task {
                    await model.deleteOwnedItem(existing.id)
                    activeAction = .none
                    dismiss()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("仅从旧物志移出，不影响你的周期可用余额。")
        }
    }
}

struct RecordDetailSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    enum ActiveAction {
        case none, refunding, deleting
    }

    let record: TransactionRecord
    @State private var refundText = ""
    @State private var activeAction: ActiveAction = .none
    @FocusState private var isRefundFocused: Bool
    private let calendar = BudgetCalendar()

    private var isSubmitting: Bool { activeAction != .none }

    private var trimmedRefundInput: String {
        refundText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var resolvedRefundCents: Int? {
        if trimmedRefundInput.isEmpty {
            return record.netCents > 0 ? record.netCents : nil
        }
        guard let parsed = MoneyParser.cents(from: trimmedRefundInput), parsed > 0 else {
            return nil
        }
        return min(record.netCents, parsed)
    }

    var body: some View {
        let isRefundable = record.type == .expense && record.netCents > 0
        let canRefund = resolvedRefundCents != nil && !isSubmitting

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.displayPrimaryText)
                        .yoyuFont(size: 16, weight: .bold, relativeTo: .headline)
                        .foregroundStyle(YoyuColor.ink1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    HStack(spacing: 4) {
                        Text("\(record.hasTag ? record.category : "留白") · \(calendar.chineseDateString(record.createdAt))")
                            .yoyuFont(size: 12, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.ink3)
                        Button {
                            dismiss()
                            model.tagEditingRecord = record
                        } label: {
                            Text("贴签")
                                .yoyuFont(size: 12, weight: .semibold, relativeTo: .footnote)
                                .foregroundStyle(YoyuColor.lavenderText)
                                .padding(.horizontal, 6)
                                .yoyuHitTarget(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    }
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("关闭")
                        .yoyuFont(size: 13.5, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.leading, 8)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 4) {
                Text(record.type == .expense
                     ? "-\(MoneyFormatter.currency(cents: record.netCents))"
                     : "+\(MoneyFormatter.currency(cents: record.netCents))")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(record.type == .income ? YoyuColor.sage : YoyuColor.ink1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if record.refundedCents > 0 {
                    Text("原 \(MoneyFormatter.currency(cents: record.amountCents)) · 已退 \(MoneyFormatter.currency(cents: record.refundedCents))")
                        .font(.system(size: 12))
                        .foregroundStyle(YoyuColor.sage)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(YoyuColor.waterfallCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                    )
            )
            .padding(.vertical, 8)

            if isRefundable {
                HStack(spacing: 6) {
                    TextField("退款金额（默认全额）", text: $refundText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 14))
                        .foregroundStyle(YoyuColor.ink1)
                        .tint(YoyuColor.violetControl)
                        .focused($isRefundFocused)

                    if refundText.isEmpty {
                        Button {
                            refundText = MoneyFormatter.yuan(cents: record.netCents)
                        } label: {
                            Text("全额")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(YoyuColor.ink2)
                                .padding(.horizontal, 9)
                                .frame(height: 28)
                                .background(Capsule().fill(YoyuColor.surface))
                                .overlay(Capsule().strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75))
                                .yoyuHitTarget(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                        .disabled(isSubmitting)
                    }

                    Button {
                        isRefundFocused = false
                        guard let cents = resolvedRefundCents, !isSubmitting else { return }
                        activeAction = .refunding
                        Task {
                            await model.refundRecord(record.id, refundCents: cents)
                            activeAction = .none
                            dismiss()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if activeAction == .refunding {
                                ProgressView().controlSize(.mini).tint(YoyuColor.coralText)
                            }
                            Text(trimmedRefundInput.isEmpty ? "全额退款" : "确认退款")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(canRefund || activeAction == .refunding ? YoyuColor.coralText : YoyuColor.ink3)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Capsule().fill(canRefund || activeAction == .refunding ? YoyuColor.coral.opacity(0.14) : YoyuColor.surface))
                        .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(!canRefund)
                }
                .padding(.vertical, 6)
                .overlay(alignment: .bottom) { YoyuDivider() }
            }

            Button {
                isRefundFocused = false
                guard !isSubmitting else { return }
                activeAction = .deleting
                Task {
                    await model.deleteRecord(record.id)
                    activeAction = .none
                    dismiss()
                }
            } label: {
                HStack(spacing: 6) {
                    if activeAction == .deleting {
                        ProgressView().controlSize(.small).tint(YoyuColor.destructive)
                    }
                    Text(activeAction == .deleting ? "抹去中…" : "抹去此笔")
                }
                .yoyuFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                .foregroundStyle(YoyuColor.destructive)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .opacity(activeAction == .refunding ? 0.45 : 1)
                .contentShape(Rectangle())
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
            .disabled(isSubmitting)
            .padding(.top, 6)
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, isRefundFocused ? 62 : 14)
        .scrollDismissesKeyboard(.interactively)
        .yoyuKeyboardDoneToolbar { isRefundFocused = false }
        .interactiveDismissDisabled(isSubmitting)
        .yoyuAutoSheet(initialHeight: isRefundable ? 286 : 226)
    }
}

struct EditRecordTagSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct TagToDelete: Identifiable {
        let name: String
        var id: String { name }
    }

    let record: TransactionRecord
    @State private var selectedTag: String
    @State private var customTagInput = ""
    @State private var noteInput: String
    @State private var pendingDeleteTag: TagToDelete?
    @State private var isSubmitting = false
    @FocusState private var focusedField: Field?
    private let calendar = BudgetCalendar()

    enum Field: Hashable {
        case customTag, note
    }

    init(record: TransactionRecord) {
        self.record = record
        _selectedTag = State(initialValue: record.category.trimmingCharacters(in: .whitespacesAndNewlines))
        _noteInput = State(initialValue: record.hasCustomNote ? record.note.trimmingCharacters(in: .whitespacesAndNewlines) : "")
    }

    private var availableTags: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for tag in model.state.availableTags(for: record.type) + (selectedTag.isEmpty ? [] : [selectedTag]) {
            let trimmed = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }

    private var resolvedTagToSave: String {
        let pendingCustom = customTagInput.trimmingCharacters(in: .whitespacesAndNewlines)
        return pendingCustom.isEmpty ? selectedTag : pendingCustom
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("贴标签")
                    .yoyuFont(size: 17, weight: .bold, relativeTo: .headline)
                    .foregroundStyle(YoyuColor.ink1)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("取消")
                        .yoyuFont(size: 13.5, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.leading, 8)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.bottom, 6)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.displayPrimaryText)
                        .yoyuFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(calendar.chineseDateString(record.createdAt))
                        .yoyuFont(size: 12, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)
                }
                Spacer()
                Text(record.type == .income
                     ? "+\(MoneyFormatter.currency(cents: record.netCents))"
                     : "-\(MoneyFormatter.currency(cents: record.netCents))")
                    .yoyuFont(size: 16, weight: .bold, design: .rounded, relativeTo: .headline)
                    .monospacedDigit()
                    .foregroundStyle(record.type == .income ? YoyuColor.sage : YoyuColor.ink1)
            }
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { YoyuDivider() }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 8)], alignment: .leading, spacing: 4) {
                tagPill(title: "留白", isSelected: selectedTag.isEmpty && customTagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                    focusedField = nil
                    customTagInput = ""
                    selectedTag = ""
                }
                .accessibilityIdentifier("edit-tag-clear")

                ForEach(availableTags, id: \.self) { tag in
                    let isSelected = selectedTag == tag && customTagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    tagPill(title: tag, isSelected: isSelected) {
                        focusedField = nil
                        customTagInput = ""
                        selectedTag = (selectedTag == tag) ? "" : tag
                    }
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                            focusedField = nil
                            pendingDeleteTag = TagToDelete(name: tag)
                        }
                    )
                    .accessibilityLabel(tag)
                    .accessibilityHint("轻点选中，长按删除标签")
                    .accessibilityAction(named: "删除标签") {
                        deleteTag(tag)
                    }
                    .accessibilityIdentifier("edit-tag-option-\(tag)")
                }
            }
            .padding(.top, 10)
            .sensoryFeedback(.selection, trigger: selectedTag)

            HStack(spacing: 8) {
                TextField("输入自定义标签（可选）", text: $customTagInput)
                    .yoyuFont(size: 13.5, relativeTo: .subheadline)
                    .foregroundStyle(YoyuColor.ink1)
                    .tint(YoyuColor.violetControl)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .customTag)
                    .submitLabel(.done)
                    .onSubmit { applyCustomTag() }
                    .accessibilityIdentifier("edit-tag-custom-field")

                if !customTagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        applyCustomTag()
                    } label: {
                        Text("使用")
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.lavenderText)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(Capsule().fill(YoyuColor.lavenderSurface))
                            .overlay(Capsule().strokeBorder(YoyuColor.lavenderBorder, lineWidth: 0.75))
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                }
            }
            .frame(minHeight: 44)
            .overlay(alignment: .bottom) { YoyuDivider() }
            .padding(.top, 8)

            HStack(spacing: 8) {
                TextField("备注（可选，留空即清除）", text: $noteInput)
                    .yoyuFont(size: 13.5, relativeTo: .subheadline)
                    .foregroundStyle(YoyuColor.ink1)
                    .tint(YoyuColor.violetControl)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .note)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
                    .accessibilityIdentifier("edit-tag-note-field")

                if !noteInput.isEmpty {
                    Button {
                        noteInput = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(YoyuColor.ink3)
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.92))
                    .accessibilityLabel("清除备注")
                }
            }
            .frame(minHeight: 44)
            .overlay(alignment: .bottom) { YoyuDivider() }
            .padding(.top, 4)

            Button {
                focusedField = nil
                guard !isSubmitting else { return }
                isSubmitting = true
                let finalTag = resolvedTagToSave
                let finalNote = noteInput.trimmingCharacters(in: .whitespacesAndNewlines)
                Task {
                    await model.updateRecordTag(record.id, category: finalTag, note: finalNote)
                    isSubmitting = false
                    dismiss()
                }
            } label: {
                YoyuCTALabel(
                    title: resolvedTagToSave.isEmpty ? "设为留白" : "贴上「\(resolvedTagToSave)」",
                    loadingTitle: "保存中…",
                    isEnabled: !isSubmitting,
                    isSubmitting: isSubmitting,
                    height: 48
                )
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
            .disabled(isSubmitting)
            .accessibilityIdentifier("edit-tag-save-button")
            .padding(.top, 14)
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 14)
        .scrollDismissesKeyboard(.interactively)
        .interactiveDismissDisabled(isSubmitting)
        .sheet(item: $pendingDeleteTag) { target in
            YoyuDeleteTagConfirmationSheet(
                tag: target.name,
                hintText: "不会影响已记流水，之后仍可通过输入重新添加。",
                onConfirm: {
                    deleteTag(target.name)
                    pendingDeleteTag = nil
                },
                onCancel: {
                    pendingDeleteTag = nil
                }
            )
        }
        .yoyuAutoSheet(initialHeight: 404)
    }

    private func applyCustomTag() {
        focusedField = nil
        let trimmed = customTagInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        selectedTag = trimmed
        customTagInput = ""
    }

    private func deleteTag(_ tag: String) {
        if selectedTag == tag {
            selectedTag = ""
        }
        Task {
            await model.deleteCustomTag(tag, type: record.type)
        }
    }

    private func tagPill(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .yoyuFont(size: 13, weight: isSelected ? .semibold : .medium, relativeTo: .footnote)
                .foregroundStyle(isSelected ? YoyuColor.ink1 : YoyuColor.ink2)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .padding(.horizontal, 8)
                .background(
                    Capsule().fill(YoyuColor.surface)
                )
                .overlay(
                    Capsule().strokeBorder(
                        isSelected ? YoyuColor.ink1 : YoyuColor.cardBorder,
                        lineWidth: isSelected ? 1 : 0.75
                    )
                )
                .yoyuHitTarget(minHeight: 44)
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct BalanceSettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var balanceText = ""
    @State private var isAICoverEnabled = false
    @State private var confirmReset = false
    @State private var isSubmitting = false
    @FocusState private var isBalanceFocused: Bool
    private let calendar = BudgetCalendar()

    private var parsedBalanceCents: Int? {
        MoneyParser.cents(from: balanceText)
    }

    private var previewDailyBudgetCents: Int? {
        guard let bal = parsedBalanceCents else { return nil }
        let today = calendar.startOfDay(Date())
        let anchorDate = model.snapshot.displayState == .pending
            ? max(today, calendar.startOfDay(model.state.cycle.cycleStartDate))
            : today
        let spentOffset = model.snapshot.displayState == .pending
            ? 0
            : (model.snapshot.todaySpentCents + model.snapshot.todayPlanDeductedCents)
        return BudgetResolver.computeDailyAnchorCents(
            balanceCents: bal + spentOffset,
            today: anchorDate,
            payday: model.state.cycle.paydayDate,
            calendar: calendar
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text("周期余额与设置")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(YoyuColor.ink1)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("取消")
                        .font(.system(size: 13.5))
                        .foregroundStyle(YoyuColor.ink2)
                        .padding(.leading, 8)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.bottom, 10)

            Text("本周期可用总余额（元）")
                .font(.system(size: 12))
                .foregroundStyle(YoyuColor.ink3)

            HStack(alignment: .center, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("¥")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(YoyuColor.ink3)
                    TextField("0.00", text: $balanceText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(YoyuColor.ink1)
                        .tint(YoyuColor.violetControl)
                        .focused($isBalanceFocused)
                        .accessibilityIdentifier("balance-override-field")
                }

                Spacer(minLength: 4)

                if !balanceText.isEmpty {
                    Button {
                        balanceText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(YoyuColor.ink3)
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.92))
                    .accessibilityLabel("清空余额")
                }
            }
            .padding(.vertical, 6)
            .overlay(alignment: .bottom) { YoyuDivider() }

            Group {
                if let dailyCents = previewDailyBudgetCents {
                    if model.snapshot.dailyWishReserveCents > 0 {
                        Text("校准后预计日均 \(MoneyFormatter.currency(cents: dailyCents)) · 含日均心愿留存 \(MoneyFormatter.wholeOrCurrency(cents: model.snapshot.dailyWishReserveCents))")
                    } else {
                        Text("校准后预计每日可花 \(MoneyFormatter.currency(cents: dailyCents))")
                    }
                } else {
                    Text("请输入有效周期可用总余额")
                        .foregroundStyle(YoyuColor.coralText)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(YoyuColor.ink2)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.top, 8)

            HStack(alignment: .center, spacing: 8) {
                Text("发薪周期")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(YoyuColor.ink1)
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("\(calendar.chineseDateString(model.state.cycle.paydayDate)) · 剩 \(model.snapshot.daysUntilPayday) 天")
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(YoyuColor.lavenderText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(YoyuColor.lavenderSurface))
            }
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { YoyuDivider() }
            .padding(.top, 8)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("发薪周期已锁定，\(calendar.chineseDateString(model.state.cycle.paydayDate))，剩 \(model.snapshot.daysUntilPayday) 天")

            VStack(spacing: 10) {
                if model.snapshot.displayState != .pending {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(YoyuColor.waterfallCard)
                                .shadow(color: YoyuColor.cardShadow.opacity(0.6), radius: 4, y: 1)
                            YoyuBrandMark(size: 18, color: YoyuColor.lavenderText)
                        }
                        .frame(width: 40, height: 40)
                        .accessibilityHidden(true)

                        Toggle(isOn: Binding(
                            get: { model.isLiveActivityActive },
                            set: { _ in
                                Task {
                                    await model.toggleLiveActivity()
                                }
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("灵动岛实时余额")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(YoyuColor.ink1)
                                Text("在锁屏与灵动岛常驻今日可花，轻点直达记账")
                                    .font(.system(size: 11))
                                    .foregroundStyle(YoyuColor.ink3)
                            }
                        }
                        .tint(YoyuColor.violetControl)
                        .accessibilityIdentifier("balance-live-activity-toggle")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(YoyuColor.surface)
                    )
                }

                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(YoyuColor.waterfallCard)
                            .shadow(color: YoyuColor.cardShadow.opacity(0.6), radius: 4, y: 1)
                        Image(systemName: "sparkles")
                            .yoyuFont(size: 16, weight: .medium, relativeTo: .body)
                            .foregroundStyle(YoyuColor.lavenderText)
                    }
                    .frame(width: 40, height: 40)
                    .accessibilityHidden(true)

                    Toggle(isOn: $isAICoverEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("AI 生成商品封面")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(YoyuColor.ink1)
                            Text("未手动传图时可实时预览或在保存后补全")
                                .font(.system(size: 11))
                                .foregroundStyle(YoyuColor.ink3)
                        }
                    }
                    .tint(YoyuColor.violetControl)
                    .accessibilityIdentifier("balance-ai-toggle-button")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(YoyuColor.surface)
                )
            }
            .padding(.top, 12)

            let canSave = parsedBalanceCents != nil && !isSubmitting
            Button {
                isBalanceFocused = false
                guard let bal = parsedBalanceCents, !isSubmitting else { return }
                isSubmitting = true
                model.isAICoverEnabled = isAICoverEnabled
                Task {
                    await model.calibrateBalance(balanceCents: bal)
                    isSubmitting = false
                    dismiss()
                }
            } label: {
                YoyuCTALabel(
                    title: "保存并重算",
                    loadingTitle: "保存中…",
                    isEnabled: canSave,
                    isSubmitting: isSubmitting,
                    height: 48
                )
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
            .disabled(!canSave)
            .accessibilityIdentifier("balance-save-button")
            .padding(.top, 16)

            Button {
                isBalanceFocused = false
                confirmReset = true
            } label: {
                Text("清空数据并重新开始")
                    .yoyuFont(size: 13, weight: .semibold, relativeTo: .footnote)
                    .foregroundStyle(YoyuColor.destructive)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
            .disabled(isSubmitting)
            .accessibilityIdentifier("balance-reset-button")
            .padding(.top, 6)

            #if DEBUG
            Text("小组件通道：\(WidgetSnapshotStore.diagnosticSummary())")
                .yoyuFont(size: 11, relativeTo: .caption2)
                .foregroundStyle(YoyuColor.ink3)
                .frame(maxWidth: .infinity, alignment: .center)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.top, 2)
            #endif
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, isBalanceFocused ? 62 : 14)
        .scrollDismissesKeyboard(.interactively)
        .yoyuKeyboardDoneToolbar { isBalanceFocused = false }
        .interactiveDismissDisabled(isSubmitting)
        .yoyuAutoSheet(initialHeight: 536)
        .alert("清空全部本地数据？", isPresented: $confirmReset) {
            Button("清空并重新初始化", role: .destructive) {
                Task {
                    await model.resetAllData()
                    dismiss()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将清除当前周期流水、攒愿与旧物记录，回到首次引导页面。")
        }
        .onAppear {
            balanceText = MoneyFormatter.yuan(cents: model.state.cycle.currentBalanceCents)
                .replacingOccurrences(of: ",", with: "")
            isAICoverEnabled = model.isAICoverEnabled
        }
    }
}
