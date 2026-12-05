import SwiftUI
import YoyuCore

private struct QuickKeypadButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(configuration.isPressed ? YoyuColor.keypadKeyPressed : YoyuColor.keypadKey)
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
    @State private var showCustomTagInput = false
    @State private var customTagDraft = ""
    @State private var localCustomTags: [String] = []
    @State private var pendingDeleteTag: TagToDelete?
    @State private var amountText: String = ""
    @State private var noteText: String = ""
    @State private var isSubmitting = false
    @FocusState private var focusedField: Field?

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

    private var amountCents: Int {
        NumericAmountInput.cents(from: amountText)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: Aeris soft circular dismiss + segmented 支出/收入 capsule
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
                    }
                    tabButton("收入", active: entryType == .income) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                            entryType = .income
                        }
                        selectedCategory = ""
                        customTagDraft = ""
                        localCustomTags = []
                        showCustomTagInput = false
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

            // Scrollable optional pill tags (default empty; tap again to deselect) + custom tag
            HStack(spacing: 4) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(categories, id: \.self) { cat in
                            let isSelected = selectedCategory == cat
                            Button {
                                focusedField = nil
                                selectedCategory = isSelected ? "" : cat
                            } label: {
                                Text(cat)
                                    .yoyuFont(size: 13, weight: isSelected ? .semibold : .medium, relativeTo: .footnote)
                                    .foregroundStyle(isSelected ? YoyuColor.ink1 : YoyuColor.ink2)
                                    .lineLimit(1)
                                    .fixedSize()
                                    .padding(.horizontal, 12)
                                    .frame(height: 32)
                                    .background(
                                        Capsule().fill(YoyuColor.surface)
                                    )
                                    .overlay(
                                        Capsule().strokeBorder(isSelected ? YoyuColor.ink1 : Color.clear, lineWidth: 1)
                                    )
                                    .yoyuHitTarget(minHeight: 44)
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
                                    .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                                Text("标签")
                            }
                            .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                            .foregroundStyle(showCustomTagInput ? YoyuColor.lavenderText : YoyuColor.ink2)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 11)
                            .frame(height: 32)
                            .background(
                                Capsule().fill(showCustomTagInput ? YoyuColor.lavenderSurface : YoyuColor.surface)
                            )
                            .overlay(
                                Capsule().strokeBorder(showCustomTagInput ? YoyuColor.lavenderBorder : YoyuColor.cardBorder, lineWidth: 0.75)
                            )
                            .yoyuHitTarget(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.95))
                        .accessibilityIdentifier("quick-add-custom-tag-button")
                    }
                    .padding(.leading, 22)
                    .padding(.trailing, 22)
                }
                .frame(height: 44)
                .overlay(alignment: .trailing) {
                    LinearGradient(
                        colors: [YoyuColor.sheet.opacity(0), YoyuColor.sheet],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 14)
                    .allowsHitTesting(false)
                }
            }
            .padding(.bottom, 6)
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

            // Centered amount + dismissible hairline note field
            VStack(spacing: 8) {
                HStack(spacing: 4) {
                    Color.clear.frame(width: 44, height: 44)

                    Text("¥\(amountText.isEmpty ? "0" : amountText)")
                        .yoyuFont(size: 40, weight: .heavy, design: .rounded, relativeTo: .largeTitle)
                        .monospacedDigit()
                        .foregroundStyle(YoyuColor.ink1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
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

                if amountCents > 0, entryType == .expense, model.snapshot.displayState != .pending {
                    let projected = model.snapshot.todayAvailableCents - amountCents
                    HStack(spacing: 6) {
                        Image(systemName: projected < 0 ? "exclamationmark.triangle.fill" : "sparkles")
                            .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                        Text(projected < 0
                             ? "记账后今日超支 \(MoneyFormatter.currency(cents: abs(projected)))"
                             : "记账后今日还可花 \(MoneyFormatter.currency(cents: projected))")
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .yoyuFont(size: 11.5, weight: .medium, relativeTo: .caption)
                    .foregroundStyle(projected < 0 ? YoyuColor.coralText : YoyuColor.lavenderText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule().fill(projected < 0 ? YoyuColor.coral.opacity(0.12) : YoyuColor.lavenderSurface)
                    )
                }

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
            .padding(.top, 14)
            .padding(.bottom, 10)

            // Tactile 3x4 numeric keypad with centered decimal circle & SF delete symbol
            let keys = [
                ["1", "2", "3"],
                ["4", "5", "6"],
                ["7", "8", "9"],
                [".", "0", "⌫"],
            ]
            VStack(spacing: 6) {
                ForEach(keys, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(row, id: \.self) { key in
                            Button {
                                focusedField = nil
                                pressKey(key)
                            } label: {
                                Group {
                                    if key == "⌫" {
                                        Image(systemName: "delete.left")
                                            .yoyuFont(size: 18, weight: .medium, relativeTo: .title3)
                                            .foregroundStyle(YoyuColor.ink2)
                                    } else if key == "." {
                                        Circle()
                                            .fill(YoyuColor.ink1)
                                            .frame(width: 4.5, height: 4.5)
                                    } else {
                                        Text(key)
                                            .yoyuFont(size: 23, weight: .semibold, design: .rounded, relativeTo: .title2)
                                            .foregroundStyle(YoyuColor.ink1)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(QuickKeypadButtonStyle())
                            .simultaneousGesture(
                                LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                                    guard key == "⌫", !amountText.isEmpty else { return }
                                    focusedField = nil
                                    amountText = ""
                                }
                            )
                            .accessibilityLabel(key == "." ? "小数点" : (key == "⌫" ? "删除" : key))
                            .accessibilityHint(key == "⌫" ? "长按清空金额" : "")
                            .accessibilityAction(named: "清空金额") {
                                if key == "⌫" {
                                    amountText = ""
                                }
                            }
                            .accessibilityIdentifier("quick-add-key-\(key)")
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: amountText)

            Button {
                focusedField = nil
                guard amountCents > 0, !isSubmitting else { return }
                isSubmitting = true
                let pendingCustom = showCustomTagInput ? customTagDraft.trimmingCharacters(in: .whitespacesAndNewlines) : ""
                let finalCategory = selectedCategory.isEmpty ? pendingCustom : selectedCategory
                let cleanNote = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
                Task {
                    await model.addRecord(
                        type: entryType,
                        category: finalCategory,
                        note: cleanNote,
                        amountCents: amountCents,
                        affectsToday: true
                    )
                    isSubmitting = false
                    dismiss()
                }
            } label: {
                YoyuCTALabel(
                    title: amountCents > 0 ? "记一笔 \(MoneyFormatter.currency(cents: amountCents))" : "输入金额",
                    loadingTitle: "保存中…",
                    isEnabled: amountCents > 0 && !isSubmitting,
                    isSubmitting: isSubmitting,
                    height: 48
                )
            }
            .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
            .disabled(amountCents <= 0 || isSubmitting)
            .accessibilityIdentifier("quick-add-submit")
            .padding(.horizontal, 22)
            .padding(.top, 14)
        }
        .padding(.top, 14)
        .padding(.bottom, 14)
        .scrollDismissesKeyboard(.interactively)
        .yoyuKeyboardDoneToolbar {
            focusedField = nil
        }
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
        .yoyuAutoSheet(initialHeight: 520)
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
        amountText = NumericAmountInput.apply(key: key, to: amountText)
    }
}
