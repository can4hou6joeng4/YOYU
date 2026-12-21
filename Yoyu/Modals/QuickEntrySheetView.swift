import SwiftUI
import YoyuCore

private struct QuickKeypadButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var fill: Color?
    var pressedFill: Color?

    func makeBody(configuration: Configuration) -> some View {
        let baseFill = fill ?? YoyuColor.keypadKey
        let activeFill = pressedFill ?? YoyuColor.keypadKeyPressed
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(configuration.isPressed ? activeFill : baseFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 0.75)
                    )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct QuickEntrySheetView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabNamespace

    enum Field: Hashable {
        case note, customTag
    }

    private struct TagToDelete: Identifiable {
        let name: String
        var id: String { name }
    }

    @State private var entryType: EntryType = .expense
    @State private var selectedCategory: String = ""
    @State private var showAllTags = false
    @State private var showCustomTagInput = false
    @State private var customTagDraft = ""
    @State private var localCustomTags: [String] = []
    @State private var pendingDeleteTag: TagToDelete?
    @State private var amountText: String = ""
    @State private var noteText: String = ""
    @State private var isSubmitting = false
    @FocusState private var focusedField: Field?

    private let collapsedTagLimit = 7

    private var categories: [String] {
        var seen = Set<String>()
        var result: [String] = []
        let extras = model.state.availableTags(for: entryType) + localCustomTags + (selectedCategory.isEmpty ? [] : [selectedCategory])
        for tag in extras {
            let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, seen.insert(clean).inserted else { continue }
            result.append(clean)
        }
        return result
    }

    private var visibleCategories: [String] {
        if showAllTags || categories.count <= collapsedTagLimit {
            return categories
        }
        var slice = Array(categories.prefix(collapsedTagLimit))
        if !selectedCategory.isEmpty, !slice.contains(selectedCategory) {
            slice.removeLast()
            slice.append(selectedCategory)
        }
        return slice
    }

    private var hasExpressionOperator: Bool {
        NumericExpressionInput.hasOperator(amountText)
    }

    private var amountCents: Int {
        NumericExpressionInput.evaluateCents(from: amountText)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: segmented 支出/收入 capsule + dismiss
            HStack(alignment: .center) {
                Color.clear.frame(width: 44, height: 44)

                Spacer()

                HStack(spacing: 4) {
                    tabButton("支出", active: entryType == .expense) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                            entryType = .expense
                        }
                        selectedCategory = ""
                        customTagDraft = ""
                        localCustomTags = []
                        showCustomTagInput = false
                        showAllTags = false
                    }
                    tabButton("收入", active: entryType == .income) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                            entryType = .income
                        }
                        selectedCategory = ""
                        customTagDraft = ""
                        localCustomTags = []
                        showCustomTagInput = false
                        showAllTags = false
                    }
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(YoyuColor.segmentedTrack)
                )
                .sensoryFeedback(.selection, trigger: entryType)

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text("取消")
                        .yoyuFont(size: 13.5, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink2)
                        .yoyuHitTarget(minWidth: 44, minHeight: 44, alignment: .trailing)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 8)

            // Compact adaptive tag grid with inline expand for more & custom tag
            VStack(alignment: .leading, spacing: 8) {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 66), spacing: 7, alignment: .leading)],
                    alignment: .leading,
                    spacing: 7
                ) {
                    ForEach(visibleCategories, id: \.self) { cat in
                        tagPill(cat)
                    }

                    if categories.count > collapsedTagLimit {
                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.88)) {
                                showAllTags.toggle()
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Text(showAllTags ? "收起" : "更多(\(categories.count - collapsedTagLimit))")
                                Image(systemName: showAllTags ? "chevron.up" : "chevron.down")
                                    .yoyuFont(size: 10, weight: .semibold, relativeTo: .caption2)
                            }
                            .yoyuFont(size: 12, weight: .medium, relativeTo: .caption)
                            .foregroundStyle(YoyuColor.ink3)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(Capsule().fill(YoyuColor.surface.opacity(0.7)))
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    }

                    Button {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.88)) {
                            showCustomTagInput.toggle()
                        }
                        if showCustomTagInput {
                            focusedField = .customTag
                        } else {
                            customTagDraft = ""
                            focusedField = nil
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: showCustomTagInput ? "xmark" : "plus")
                                .yoyuFont(size: 10.5, weight: .semibold, relativeTo: .caption2)
                            Text("标签")
                        }
                        .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                        .foregroundStyle(showCustomTagInput ? YoyuColor.lavenderText : YoyuColor.ink2)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(
                            Capsule().fill(showCustomTagInput ? YoyuColor.lavenderSurface : YoyuColor.surface)
                        )
                        .overlay(
                            Capsule().strokeBorder(showCustomTagInput ? YoyuColor.lavenderBorder : YoyuColor.cardBorder, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .accessibilityIdentifier("quick-add-custom-tag-button")
                }
                .padding(.horizontal, 22)
            }
            .padding(.bottom, 10)
            .overlay(alignment: .bottom) {
                YoyuDivider()
                    .padding(.horizontal, 22)
            }
            .sensoryFeedback(.selection, trigger: selectedCategory)

            if showCustomTagInput {
                HStack(spacing: 8) {
                    TextField("输入自定义标签", text: $customTagDraft)
                        .yoyuFont(size: 13.5, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink1)
                        .tint(YoyuColor.violetControl)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .customTag)
                        .submitLabel(.done)
                        .onSubmit { applyCustomTag() }
                        .accessibilityIdentifier("quick-add-custom-tag-field")

                    Button {
                        applyCustomTag()
                    } label: {
                        Text("使用")
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(customTagDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? YoyuColor.ink3 : YoyuColor.lavenderText)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(Capsule().fill(YoyuColor.lavenderSurface))
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                    .disabled(customTagDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.vertical, 4)
                .overlay(alignment: .bottom) { YoyuDivider() }
                .padding(.horizontal, 22)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }

            // Centered amount + expression preview + dismissible hairline note field
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    Color.clear.frame(width: 44, height: 44)

                    Group {
                        if amountText.isEmpty {
                            Text("¥0")
                                .yoyuFont(size: 40, weight: .heavy, design: .rounded, relativeTo: .largeTitle)
                                .foregroundStyle(YoyuColor.ink3)
                        } else if hasExpressionOperator {
                            Text("¥\(amountText)")
                                .yoyuFont(size: 34, weight: .heavy, design: .rounded, relativeTo: .largeTitle)
                                .foregroundStyle(YoyuColor.ink1)
                        } else {
                            SplitAmountText(
                                cents: amountCents,
                                prefix: "¥",
                                integerFont: .system(size: 40, weight: .heavy, design: .rounded),
                                fractionFont: .system(size: 26, weight: .bold, design: .rounded),
                                integerColor: YoyuColor.ink1,
                                fractionColor: amountText.contains(".") ? YoyuColor.ink2 : YoyuColor.ink3,
                                prefixFont: .system(size: 26, weight: .bold, design: .rounded),
                                prefixColor: YoyuColor.ink2
                            )
                        }
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .center)

                    if !amountText.isEmpty {
                        Button {
                            amountText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .yoyuFont(size: 16, relativeTo: .body)
                                .foregroundStyle(YoyuColor.ink3)
                                .yoyuHitTarget(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.92))
                        .accessibilityLabel("清空金额")
                    } else {
                        Color.clear.frame(width: 44, height: 44)
                    }
                }

                // Fixed-height readout slot prevents keypad vertical jump on first digit
                ZStack {
                    if hasExpressionOperator && amountCents > 0 {
                        Button {
                            amountText = NumericExpressionInput.apply(key: "=", to: amountText)
                        } label: {
                            HStack(spacing: 6) {
                                Text("= \(MoneyFormatter.currency(cents: amountCents))")
                                    .fontWeight(.bold)
                                if entryType == .expense, model.snapshot.displayState != .pending {
                                    let projected = model.snapshot.todayAvailableCents - amountCents
                                    Text(projected < 0
                                         ? "· 超支 \(MoneyFormatter.currency(cents: abs(projected)))"
                                         : "· 余 \(MoneyFormatter.currency(cents: projected))")
                                }
                            }
                            .yoyuFont(size: 12, weight: .medium, design: .rounded, relativeTo: .caption)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(YoyuColor.lavenderText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(YoyuColor.lavenderSurface))
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
                    } else if entryType == .expense, model.snapshot.displayState != .pending {
                        let hasAmount = amountCents > 0
                        let projected = model.snapshot.todayAvailableCents - amountCents
                        let isOverspent = projected < 0
                        HStack(spacing: 6) {
                            Image(systemName: isOverspent ? "exclamationmark.triangle.fill" : "sparkles")
                                .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                            if hasAmount {
                                Text(isOverspent
                                     ? "记账后今日超支 \(MoneyFormatter.currency(cents: abs(projected)))"
                                     : "记账后今日还可花 \(MoneyFormatter.currency(cents: projected))")
                            } else {
                                Text(isOverspent
                                     ? "今日已超支 \(MoneyFormatter.currency(cents: abs(projected)))"
                                     : "今日还可花 \(MoneyFormatter.currency(cents: projected))")
                            }
                        }
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .yoyuFont(size: 11.5, weight: .medium, relativeTo: .caption)
                        .foregroundStyle(isOverspent ? YoyuColor.coralText : (hasAmount ? YoyuColor.lavenderText : YoyuColor.ink3))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            Capsule().fill(isOverspent ? YoyuColor.coral.opacity(0.12) : (hasAmount ? YoyuColor.lavenderSurface : YoyuColor.surface))
                        )
                    } else if entryType == .income {
                        Text(amountCents > 0
                             ? "将计入本周期可用余额 +\(MoneyFormatter.currency(cents: amountCents))"
                             : "收入将自动计入本周期可用余额")
                            .yoyuFont(size: 11.5, weight: .medium, relativeTo: .caption)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(amountCents > 0 ? YoyuColor.sage : YoyuColor.ink3)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(YoyuColor.surface))
                    }
                }
                .frame(height: 28)

                TextField(selectedCategory.isEmpty ? "备注（可选）" : "备注（\(selectedCategory)，可选）", text: $noteText)
                    .yoyuFont(size: 14, relativeTo: .subheadline)
                    .foregroundStyle(YoyuColor.ink1)
                    .tint(YoyuColor.violetControl)
                    .autocorrectionDisabled()
                    .multilineTextAlignment(.center)
                    .focused($focusedField, equals: .note)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
                    .padding(.vertical, 9)
                    .overlay(alignment: .bottom) { YoyuDivider() }
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 10)

            Spacer(minLength: 4)

            // Integrated 4x4 numeric + arithmetic + save keypad
            let rows = [
                ["1", "2", "3", "⌫"],
                ["4", "5", "6", "-"],
                ["7", "8", "9", "+"],
                ["00", "0", ".", "SAVE"],
            ]
            VStack(spacing: 6) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(row, id: \.self) { key in
                            if key == "SAVE" {
                                saveKeyButton
                            } else {
                                keypadButton(key)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
        }
        .padding(.top, 14)
        .padding(.bottom, 14)
        .scrollDismissesKeyboard(.interactively)
        .interactiveDismissDisabled(isSubmitting)
        .sheet(item: $pendingDeleteTag) { target in
            YoyuDeleteTagConfirmationSheet(
                tag: target.name,
                hintText: "不会影响已记流水，之后仍可通过「+ 标签」重新添加。",
                onConfirm: {
                    removeTag(target.name)
                    pendingDeleteTag = nil
                },
                onCancel: {
                    pendingDeleteTag = nil
                }
            )
        }
        .yoyuAutoSheet(initialHeight: 540)
    }

    private func tagPill(_ cat: String) -> some View {
        let isSelected = selectedCategory == cat
        return Button {
            focusedField = nil
            selectedCategory = isSelected ? "" : cat
        } label: {
            Text(cat)
                .yoyuFont(size: 13, weight: isSelected ? .semibold : .medium, relativeTo: .footnote)
                .foregroundStyle(isSelected ? YoyuColor.ink1 : YoyuColor.ink2)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(
                    Capsule().fill(isSelected ? YoyuColor.lavenderSurface : YoyuColor.surface)
                )
                .overlay(
                    Capsule().strokeBorder(isSelected ? YoyuColor.ink1 : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                focusedField = nil
                pendingDeleteTag = TagToDelete(name: cat)
            }
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel(cat)
        .accessibilityHint("轻点选中，长按删除标签")
        .accessibilityAction(named: "删除标签") {
            removeTag(cat)
        }
        .accessibilityIdentifier("quick-add-tag-\(cat)")
    }

    private func keypadButton(_ key: String) -> some View {
        let isOperator = key == "+" || key == "-"
        let isDelete = key == "⌫"
        return Button {
            focusedField = nil
            pressKey(key)
        } label: {
            Group {
                if isDelete {
                    Image(systemName: "delete.left")
                        .yoyuFont(size: 17, weight: .medium, relativeTo: .title3)
                        .foregroundStyle(YoyuColor.ink2)
                } else if isOperator {
                    Text(key)
                        .yoyuFont(size: 21, weight: .semibold, design: .rounded, relativeTo: .title3)
                        .foregroundStyle(YoyuColor.lavenderText)
                } else if key == "." {
                    Circle()
                        .fill(YoyuColor.ink1)
                        .frame(width: 4.5, height: 4.5)
                } else {
                    Text(key)
                        .yoyuFont(size: key == "00" ? 17 : 20, weight: .semibold, design: .rounded, relativeTo: .title3)
                        .foregroundStyle(YoyuColor.ink1)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(
            QuickKeypadButtonStyle(
                fill: isOperator ? YoyuColor.lavenderSurface : YoyuColor.keypadKey,
                pressedFill: isOperator ? YoyuColor.lavenderBorder : YoyuColor.keypadKeyPressed
            )
        )
        .accessibilityIdentifier("quick-add-key-\(key)")
        .accessibilityLabel(key == "⌫" ? "退格" : (key == "." ? "小数点" : key))
    }

    private var saveKeyButton: some View {
        let enabled = amountCents > 0 && !isSubmitting
        return Button {
            focusedField = nil
            guard enabled else { return }
            isSubmitting = true
            Task {
                await model.addRecord(
                    type: entryType,
                    category: selectedCategory,
                    note: noteText,
                    amountCents: amountCents,
                    affectsToday: true
                )
                isSubmitting = false
                dismiss()
            }
        } label: {
            Group {
                if isSubmitting {
                    ProgressView()
                        .tint(YoyuColor.primaryCTAFg)
                } else {
                    Text("保存")
                        .yoyuFont(size: 15, weight: .bold, relativeTo: .subheadline)
                        .foregroundStyle(enabled ? YoyuColor.primaryCTAFg : YoyuColor.ink3)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(
            QuickKeypadButtonStyle(
                fill: enabled ? YoyuColor.primaryCTABg : YoyuColor.surface,
                pressedFill: enabled ? YoyuColor.primaryCTABg.opacity(0.85) : YoyuColor.surface
            )
        )
        .disabled(!enabled)
        .accessibilityIdentifier("quick-add-submit")
        .accessibilityLabel(amountCents > 0 ? "保存 \(MoneyFormatter.currency(cents: amountCents))" : "输入金额后保存")
    }

    private func applyCustomTag() {
        focusedField = nil
        let clean = customTagDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if !localCustomTags.contains(clean) {
            localCustomTags.append(clean)
        }
        selectedCategory = clean
        customTagDraft = ""
        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.88)) {
            showCustomTagInput = false
        }
    }

    private func removeTag(_ tag: String) {
        let type = entryType
        localCustomTags.removeAll { $0 == tag }
        if selectedCategory == tag {
            selectedCategory = ""
        }
        Task {
            await model.deleteCustomTag(tag, type: type)
        }
    }

    private func tabButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .yoyuFont(size: 13.5, weight: active ? .semibold : .medium, relativeTo: .subheadline)
                .foregroundStyle(active ? YoyuColor.ink1 : YoyuColor.ink2)
                .frame(width: 66, height: 32)
                .background {
                    if active {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(YoyuColor.segmentedActive)
                            .shadow(color: YoyuColor.cardShadow.opacity(0.6), radius: 4, y: 1)
                            .matchedGeometryEffect(id: "quick-entry-tab-pill", in: tabNamespace)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func pressKey(_ key: String) {
        amountText = NumericExpressionInput.apply(key: key, to: amountText)
    }
}
