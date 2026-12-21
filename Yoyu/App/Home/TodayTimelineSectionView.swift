import SwiftUI
import UIKit
import YoyuCore

struct TodayTimelineSectionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var longPressedRecordID: UUID?
    @State private var swipedRecordID: UUID?
    @State private var tagHapticTrigger = 0

    private let calendar = BudgetCalendar()

    private static let dayHeaderFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let formatter = DateFormatter()
        formatter.calendar = cal.calendar
        formatter.timeZone = cal.calendar.timeZone
        formatter.locale = cal.calendar.locale
        formatter.dateFormat = "M月d日 EEEE"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let cal = BudgetCalendar()
        let formatter = DateFormatter()
        formatter.calendar = cal.calendar
        formatter.timeZone = cal.calendar.timeZone
        formatter.locale = cal.calendar.locale
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private var groupedDays: [(day: Date, records: [TransactionRecord], startIndex: Int)] {
        let grouped = Dictionary(grouping: model.state.records) { rec in
            calendar.startOfDay(rec.createdAt)
        }
        let sortedDays = grouped
            .map { (day: $0.key, records: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.day > $1.day }
        var offset = 0
        return sortedDays.map { entry in
            let item = (day: entry.day, records: entry.records, startIndex: offset)
            offset += entry.records.count
            return item
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text("收支时间轴")
                    .yoyuFont(size: 17, weight: .semibold, relativeTo: .headline)
                    .foregroundStyle(YoyuColor.ink1)

                Spacer()

                if !groupedDays.isEmpty {
                    Text("\(model.state.records.count) 笔")
                        .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                        .monospacedDigit()
                        .foregroundStyle(YoyuColor.ink3)
                }
            }

            if groupedDays.isEmpty {
                let isPending = model.snapshot.displayState == .pending
                let emptyContent = VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(YoyuColor.lavenderSurface)
                            .frame(width: 48, height: 48)
                        Image(systemName: isPending ? "calendar.badge.clock" : "tray")
                            .yoyuFont(size: 20, weight: .medium, relativeTo: .title3)
                            .foregroundStyle(YoyuColor.lavenderText)
                    }

                    Text(isPending ? "周期尚未开始" : "今天还没有支出记录")
                        .yoyuFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(YoyuColor.ink1)

                    Text(isPending
                         ? "到达起始日后自动开放记账"
                         : "点击下方 + 记一笔，或使用桌面小组件随手直录")
                        .yoyuFont(size: 12.5, relativeTo: .footnote)
                        .foregroundStyle(YoyuColor.ink3)
                        .multilineTextAlignment(.center)

                    if !isPending {
                        Text("点此记下第一笔")
                            .yoyuFont(size: 12.5, weight: .semibold, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.lavenderText)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(YoyuColor.lavenderSurface))
                            .overlay(Capsule().strokeBorder(YoyuColor.lavenderBorder, lineWidth: 0.75))
                            .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .padding(.horizontal, 18)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(YoyuColor.waterfallCard)
                        .shadow(color: YoyuColor.cardShadow.opacity(0.6), radius: 8, y: 3)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                if isPending {
                    emptyContent
                } else {
                    Button {
                        model.isQuickEntryPresented = true
                    } label: {
                        emptyContent
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.86))
                }
            }

            ForEach(groupedDays, id: \.day) { group in
                let dayExp = group.records
                    .filter { $0.type == .expense }
                    .reduce(0) { $0 + $1.netCents }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(Self.dayHeaderFormatter.string(from: group.day))
                            .yoyuFont(size: 12.5, weight: .medium, relativeTo: .footnote)
                            .foregroundStyle(YoyuColor.ink2)
                        Spacer()
                        Text("支 \(MoneyFormatter.currency(cents: dayExp))")
                            .yoyuFont(size: 12, weight: .semibold, relativeTo: .footnote)
                            .monospacedDigit()
                            .foregroundStyle(YoyuColor.ink3)
                            .blur(radius: model.privacyBlur ? 6 : 0)
                            .accessibilityLabel(model.privacyBlur ? "当日支出已隐藏" : "当日支出 \(MoneyFormatter.currency(cents: dayExp))")
                    }
                    .padding(.horizontal, 4)

                    ZStack(alignment: .leading) {
                        if group.records.count > 1 {
                            Rectangle()
                                .fill(YoyuColor.timelineRail)
                                .frame(width: 1)
                                .padding(.leading, 33.5)
                                .padding(.vertical, 28)
                                .accessibilityHidden(true)
                        }

                        VStack(spacing: 0) {
                            ForEach(Array(group.records.enumerated()), id: \.element.id) { idx, rec in
                                let globalIdx = group.startIndex + idx
                                let iconStyle = YoyuCategoryVisual.style(for: rec)
                                let isIncome = rec.type == .income

                                SwipeableTimelineRow(
                                    recordID: rec.id,
                                    openRecordID: $swipedRecordID,
                                    deleteIdentifier: "timeline-delete-\(globalIdx)",
                                    onDelete: {
                                        Task {
                                            await model.deleteRecord(rec.id)
                                        }
                                    },
                                    onLongPress: {
                                        swipedRecordID = nil
                                        longPressedRecordID = rec.id
                                        tagHapticTrigger += 1
                                        model.tagEditingRecord = rec
                                    }
                                ) {
                                    Button {
                                        if swipedRecordID != nil {
                                            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.86)) {
                                                swipedRecordID = nil
                                            }
                                            return
                                        }
                                        if longPressedRecordID == rec.id {
                                            longPressedRecordID = nil
                                            return
                                        }
                                        model.editingRecord = rec
                                    } label: {
                                        HStack(alignment: .center, spacing: 12) {
                                            ZStack {
                                                Circle()
                                                    .fill(iconStyle.bg)
                                                    .frame(width: 38, height: 38)
                                                    .overlay(
                                                        Circle()
                                                            .strokeBorder(YoyuColor.waterfallCard, lineWidth: 3)
                                                    )
                                                Image(systemName: iconStyle.symbol)
                                                    .yoyuFont(size: 15, weight: .medium, relativeTo: .subheadline)
                                                    .foregroundStyle(iconStyle.fg)
                                            }
                                            .accessibilityHidden(true)

                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 6) {
                                                    if rec.hasTag && rec.hasCustomNote {
                                                        Text(rec.category)
                                                            .foregroundStyle(YoyuColor.lavenderText)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.8)
                                                            .layoutPriority(1)
                                                        Text(rec.note)
                                                            .foregroundStyle(YoyuColor.ink1)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.85)
                                                    } else if rec.hasTag {
                                                        Text(rec.category)
                                                            .foregroundStyle(YoyuColor.ink1)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.85)
                                                    } else if rec.hasCustomNote {
                                                        Text(rec.note)
                                                            .foregroundStyle(YoyuColor.ink1)
                                                            .lineLimit(1)
                                                            .minimumScaleFactor(0.85)
                                                    } else {
                                                        Text(isIncome ? "收入" : "支出")
                                                            .foregroundStyle(YoyuColor.ink2)
                                                            .lineLimit(1)
                                                    }
                                                }
                                                .yoyuFont(size: 14.5, weight: .semibold, relativeTo: .body)

                                                HStack(spacing: 6) {
                                                    Text(Self.timeFormatter.string(from: rec.createdAt))
                                                        .monospacedDigit()
                                                    if rec.refundedCents > 0 {
                                                        Text("已退 \(MoneyFormatter.wholeOrCurrency(cents: rec.refundedCents))")
                                                            .foregroundStyle(YoyuColor.sage)
                                                    }
                                                }
                                                .yoyuFont(size: 11.5, relativeTo: .caption)
                                                .foregroundStyle(YoyuColor.ink3)
                                            }

                                            Spacer(minLength: 8)

                                            SplitAmountText(
                                                cents: rec.netCents,
                                                prefix: isIncome ? "+¥" : "-¥",
                                                integerFont: .system(size: 15.5, weight: .bold, design: .rounded),
                                                fractionFont: .system(size: 12, weight: .semibold, design: .rounded),
                                                integerColor: isIncome ? YoyuColor.sage : YoyuColor.ink1,
                                                fractionColor: isIncome ? YoyuColor.sage.opacity(0.75) : YoyuColor.ink3
                                            )
                                            .lineLimit(1)
                                            .layoutPriority(1)
                                            .blur(radius: model.privacyBlur ? 6 : 0)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .background(YoyuColor.waterfallCard)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.78))
                                    .accessibilityIdentifier("timeline-record-\(globalIdx)")
                                    .accessibilityLabel(recordAccessibilityLabel(rec))
                                    .accessibilityHint("轻点查看详情，左滑删除，长按编辑标签")
                                    .accessibilityAction(named: "编辑标签") {
                                        model.tagEditingRecord = rec
                                    }
                                    .accessibilityAction(named: "删除") {
                                        Task {
                                            await model.deleteRecord(rec.id)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(YoyuColor.waterfallCard)
                            .shadow(color: YoyuColor.cardShadow.opacity(0.7), radius: 8, y: 3)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                    )
                }
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: tagHapticTrigger)
        .onChange(of: model.tagEditingRecord == nil) { _, isNil in
            if isNil {
                longPressedRecordID = nil
            }
        }
    }

    private func recordAccessibilityLabel(_ rec: TransactionRecord) -> String {
        let kind = rec.type == .income ? "收入" : "支出"
        let titlePart = rec.hasTag && rec.hasCustomNote
            ? "\(rec.category) \(rec.note)"
            : rec.displayPrimaryText
        if model.privacyBlur {
            return "\(kind) \(titlePart)，金额已隐藏"
        }
        return "\(kind) \(titlePart) \(MoneyFormatter.currency(cents: rec.netCents))"
    }
}

private struct SwipeableTimelineRow<Content: View>: View {
    let recordID: UUID
    @Binding var openRecordID: UUID?
    let deleteIdentifier: String
    let onDelete: () -> Void
    var onLongPress: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
    @State private var deleteHapticTrigger = 0

    private let actionWidth: CGFloat = 76

    private var isOpen: Bool {
        openRecordID == recordID
    }

    private var effectiveOffset: CGFloat {
        let base = isOpen ? -actionWidth : 0
        return min(0, max(-actionWidth * 1.18, base + dragOffset))
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            if effectiveOffset < -1 {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Button(role: .destructive) {
                        deleteHapticTrigger += 1
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            openRecordID = nil
                            dragOffset = 0
                        }
                        onDelete()
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "trash")
                                .yoyuFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                            Text("删除")
                                .yoyuFont(size: 11, weight: .semibold, relativeTo: .caption2)
                        }
                        .foregroundStyle(Color.white)
                        .frame(width: actionWidth)
                        .frame(maxHeight: .infinity)
                        .background(YoyuColor.destructive)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(deleteIdentifier)
                }
            }

            content()
                .offset(x: effectiveOffset)
                .background(
                    HorizontalSwipeDetector(
                        isOpen: isOpen,
                        actionWidth: actionWidth,
                        onBegan: {
                            if openRecordID != nil && openRecordID != recordID {
                                openRecordID = nil
                            }
                        },
                        onChanged: { dx in
                            if dx < 0 || isOpen {
                                dragOffset = dx
                            }
                        },
                        onEnded: { projectedDx in
                            let projected = (isOpen ? -actionWidth : 0) + projectedDx
                            withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.86)) {
                                if projected < -actionWidth * 0.4 {
                                    openRecordID = recordID
                                } else if isOpen {
                                    openRecordID = nil
                                }
                                dragOffset = 0
                            }
                        },
                        onLongPress: onLongPress
                    )
                )
        }
        .clipped()
        .sensoryFeedback(.impact(weight: .medium), trigger: deleteHapticTrigger)
    }
}

private struct HorizontalSwipeDetector: UIViewRepresentable {
    let isOpen: Bool
    let actionWidth: CGFloat
    let onBegan: () -> Void
    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat) -> Void
    var onLongPress: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PassthroughView {
        let view = PassthroughView()
        view.backgroundColor = .clear
        view.onMoveToWindow = { [weak coordinator = context.coordinator] proxy in
            coordinator?.attachIfNeeded(from: proxy)
        }
        return view
    }

    func updateUIView(_ uiView: PassthroughView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.attachIfNeeded(from: uiView)
    }

    static func dismantleUIView(_ uiView: PassthroughView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class PassthroughView: UIView {
        var onMoveToWindow: ((UIView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil {
                onMoveToWindow?(self)
            }
        }

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            nil
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: HorizontalSwipeDetector
        private weak var proxyViewRef: UIView?
        private weak var attachedView: UIView?
        private var panGesture: UIPanGestureRecognizer?
        private var longPressGesture: UILongPressGestureRecognizer?

        init(parent: HorizontalSwipeDetector) {
            self.parent = parent
        }

        @MainActor
        func attachIfNeeded(from proxyView: UIView) {
            proxyViewRef = proxyView
            var cursor = proxyView.superview
            var scrollHost: UIView?
            while let current = cursor {
                if current is UIScrollView {
                    scrollHost = current
                    break
                }
                cursor = current.superview
            }
            guard let target = scrollHost ?? proxyView.superview else { return }
            if attachedView === target, panGesture != nil { return }
            detach()
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pan.delegate = self
            pan.cancelsTouchesInView = true
            target.addGestureRecognizer(pan)

            let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
            longPress.minimumPressDuration = 0.45
            longPress.allowableMovement = 12
            longPress.cancelsTouchesInView = true
            longPress.delegate = self
            target.addGestureRecognizer(longPress)

            attachedView = target
            panGesture = pan
            longPressGesture = longPress
        }

        @MainActor
        func detach() {
            if let pan = panGesture, let view = attachedView {
                view.removeGestureRecognizer(pan)
            }
            if let longPress = longPressGesture, let view = attachedView {
                view.removeGestureRecognizer(longPress)
            }
            panGesture = nil
            longPressGesture = nil
            attachedView = nil
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            if gestureRecognizer === longPressGesture, (parent.onLongPress == nil || parent.isOpen) {
                return false
            }
            guard let proxy = proxyViewRef else { return false }
            let point = touch.location(in: proxy)
            return proxy.bounds.contains(point)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let proxy = proxyViewRef else { return false }
            if gestureRecognizer === longPressGesture {
                guard parent.onLongPress != nil, !parent.isOpen else { return false }
                if let scroll = attachedView as? UIScrollView, scroll.isDragging || scroll.isDecelerating {
                    return false
                }
                let point = gestureRecognizer.location(in: proxy)
                return proxy.bounds.contains(point)
            }
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let view = pan.view else { return false }
            let point = pan.location(in: proxy)
            guard proxy.bounds.contains(point) else { return false }
            let velocity = pan.velocity(in: view)
            guard abs(velocity.x) > abs(velocity.y) * 1.4 else { return false }
            return velocity.x < 0 || parent.isOpen
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            gestureRecognizer === panGesture
                && otherGestureRecognizer === (attachedView as? UIScrollView)?.panGestureRecognizer
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            // Allow longPress to observe touch-hold concurrently with SwiftUI's internal
            // UIKitResponderGestureRecognizer (which begins ~150ms after touch down inside
            // HostingScrollView), while still keeping pan exclusive for swipe/scroll.
            if gestureRecognizer === longPressGesture {
                return otherGestureRecognizer !== panGesture
                    && otherGestureRecognizer !== (attachedView as? UIScrollView)?.panGestureRecognizer
            }
            return false
        }

        @MainActor
        @objc private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard recognizer.state == .began else { return }
            guard !parent.isOpen else { return }
            parent.onLongPress?()
        }

        @MainActor
        @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
            guard let view = pan.view else { return }
            let translation = pan.translation(in: view)
            let velocity = pan.velocity(in: view)
            switch pan.state {
            case .began:
                parent.onBegan()
            case .changed:
                parent.onChanged(translation.x)
            case .ended, .cancelled, .failed:
                let projected = translation.x + velocity.x * 0.16
                parent.onEnded(projected)
            default:
                break
            }
        }
    }
}
