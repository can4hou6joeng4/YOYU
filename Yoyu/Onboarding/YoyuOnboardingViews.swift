import SwiftUI
import YoyuCore

enum WelcomeController {
    private static let hasSeenKey = "yoyu.hasSeenWelcome"

    static var shouldShow: Bool {
        if ProcessInfo.processInfo.arguments.contains("--uitest-skip-welcome") {
            return false
        }
        return !UserDefaults.standard.bool(forKey: hasSeenKey)
    }

    static func markSeen() {
        UserDefaults.standard.set(true, forKey: hasSeenKey)
    }

    static func resetForOnboarding() {
        UserDefaults.standard.set(false, forKey: hasSeenKey)
    }
}

/// 首次启动品牌过渡层（不读取任何财务数据，参考 ALIVE WelcomeView 并融入 YOYU 深色极简视觉）
struct YoyuWelcomeView: View {
    let onComplete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cardVisible = false
    @State private var ringProgress: CGFloat = 0
    @State private var dotVisible = false
    @State private var brandVisible = false
    @State private var taglineVisible = false
    @State private var containerOpacity = 1.0
    @State private var didComplete = false

    private func finish() {
        guard !didComplete else { return }
        didComplete = true
        onComplete()
    }

    var body: some View {
        ZStack {
            YoyuColor.canvas.ignoresSafeArea()

            RadialGradient(
                colors: [
                    YoyuColor.violetControl.opacity(0.20),
                    YoyuColor.violetControl.opacity(0)
                ],
                center: UnitPoint(x: 0.5, y: 0.36),
                startRadius: 16,
                endRadius: 320
            )
            .ignoresSafeArea()
            .accessibilityHidden(true)

            VStack(spacing: 30) {
                ZStack {
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .fill(YoyuGradient.outcome)
                        .shadow(color: YoyuColor.heroShadow, radius: 22, y: 12)
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)

                    WelcomeHorizonWave()
                        .trim(from: 0, to: ringProgress)
                        .stroke(
                            LinearGradient(
                                colors: [.white, Color(hex: 0xF3E7DE), Color(hex: 0xE2B8A6)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 7.5, lineCap: .round, lineJoin: .round)
                        )
                        .shadow(color: Color(hex: 0x1D1C1A).opacity(0.28), radius: 8, y: 3)
                        .padding(32)

                    Circle()
                        .fill(.white)
                        .frame(width: 9, height: 9)
                        .shadow(color: Color.white.opacity(0.8), radius: 6)
                        .offset(x: -23, y: -25)
                        .scaleEffect(dotVisible ? 1 : 0.2)
                        .opacity(dotVisible ? 1 : 0)
                }
                .frame(width: 152, height: 152)
                .scaleEffect(cardVisible ? 1 : 0.94)
                .opacity(cardVisible ? 1 : 0)
                .accessibilityHidden(true)

                VStack(spacing: 8) {
                    Text("YOYU")
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .tracking(6)
                        .padding(.leading, 6)
                        .foregroundStyle(YoyuColor.ink1)
                        .opacity(brandVisible ? 1 : 0)

                    Text("让余额稳稳活到发薪日")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(YoyuColor.ink2)
                        .opacity(taglineVisible ? 1 : 0)
                }
            }
            .padding(.bottom, 40)

            VStack {
                Spacer()
                Button(action: finish) {
                    Text("跳过")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(YoyuColor.ink3)
                        .padding(.horizontal, 22)
                        .yoyuHitTarget(minHeight: 44)
                }
                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.96))
                .accessibilityIdentifier("welcome-skip-button")
            }
            .padding(.bottom, 12)
        }
        .opacity(containerOpacity)
        .contentShape(Rectangle())
        .onTapGesture(perform: finish)
        .task {
            await runIntro()
        }
    }

    @MainActor
    private func runIntro() async {
        if reduceMotion {
            cardVisible = true
            ringProgress = 1
            dotVisible = true
            brandVisible = true
            taglineVisible = true
            try? await Task.sleep(for: .milliseconds(750))
            finish()
            return
        }

        do {
            await Task.yield()
            try Task.checkCancellation()

            withAnimation(.easeOut(duration: 0.34)) { cardVisible = true }
            try await Task.sleep(for: .milliseconds(90))

            withAnimation(.timingCurve(0.22, 0.7, 0.18, 1, duration: 0.54)) { ringProgress = 1 }
            try await Task.sleep(for: .milliseconds(240))

            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { dotVisible = true }
            withAnimation(.easeOut(duration: 0.26)) { brandVisible = true }
            try await Task.sleep(for: .milliseconds(100))

            withAnimation(.easeOut(duration: 0.26)) { taglineVisible = true }
            try await Task.sleep(for: .milliseconds(260))

            withAnimation(.easeInOut(duration: 0.3)) { containerOpacity = 0 }
            try await Task.sleep(for: .milliseconds(310))

            try Task.checkCancellation()
            finish()
        } catch {
            // Cancelled when dismissed early.
        }
    }
}

private struct WelcomeHorizonWave: Shape {
    func path(in rect: CGRect) -> Path {
        func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + nx * rect.width, y: rect.minY + (1 - ny) * rect.height)
        }
        var path = Path()
        path.move(to: pt(0.05, 0.24))
        path.addCurve(to: pt(0.24, 0.78), control1: pt(0.11, 0.42), control2: pt(0.17, 0.78))
        path.addCurve(to: pt(0.41, 0.22), control1: pt(0.30, 0.78), control2: pt(0.35, 0.22))
        path.addCurve(to: pt(0.57, 0.68), control1: pt(0.47, 0.22), control2: pt(0.51, 0.68))
        path.addCurve(to: pt(0.73, 0.24), control1: pt(0.62, 0.68), control2: pt(0.67, 0.24))
        path.addCurve(to: pt(0.95, 0.54), control1: pt(0.80, 0.24), control2: pt(0.86, 0.54))
        return path
    }
}

/// 首次周期初始化引导页（保留 ALIVE SetupView 规则，适配 YOYU 去框极简排版）
struct YoyuSetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum WheelField: Hashable {
        case payday, startDate
    }

    @State private var amountText = ""
    @State private var startDate: Date
    @State private var payday: Date
    @State private var expandedWheel: WheelField?
    @State private var isSubmitting = false
    @FocusState private var isAmountFocused: Bool

    private func toggleWheel(_ field: WheelField) {
        isAmountFocused = false
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.88)) {
            expandedWheel = expandedWheel == field ? nil : field
        }
    }

    private let calendar = BudgetCalendar()

    init() {
        let cal = BudgetCalendar()
        let today = cal.startOfDay(Date())
        let defaultPayday = cal.calendar.date(byAdding: .month, value: 1, to: today)
            ?? cal.date(byAddingDays: 30, to: today)
        _startDate = State(initialValue: today)
        _payday = State(initialValue: cal.startOfDay(defaultPayday))
    }

    private var amountCents: Int? {
        MoneyParser.cents(from: amountText)
    }

    private var datesAreValid: Bool {
        calendar.startOfDay(startDate) < calendar.startOfDay(payday)
    }

    private var projectedDailyCents: Int? {
        guard let amountCents, amountCents > 0, datesAreValid else { return nil }
        let start = calendar.startOfDay(startDate)
        let pay = calendar.startOfDay(payday)
        let anchor = max(calendar.startOfDay(Date()), start)
        return BudgetResolver.computeDailyAnchorCents(
            balanceCents: amountCents,
            today: anchor,
            payday: pay,
            calendar: calendar
        )
    }

    private var validationMessage: String? {
        let trimmed = amountText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            guard let cents = amountCents else {
                return "请输入有效金额，最多 9 位整数和 2 位小数。"
            }
            if cents <= 0 {
                return "请输入大于 0 的金额。"
            }
        }
        if !datesAreValid {
            return "发薪日必须晚于起始日。"
        }
        return nil
    }

    private var canSubmit: Bool {
        (amountCents ?? 0) > 0 && datesAreValid && !isSubmitting
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // Aeris Screen 1/2 top curved gradient banner
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(YoyuColor.onHeroPillBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(YoyuColor.onHeroPillBorder, lineWidth: 0.75)
                                )
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(YoyuColor.onHeroPrimary)
                        }
                        .frame(width: 34, height: 34)

                        Text("YOYU")
                            .font(.system(size: 13, weight: .semibold))
                            .tracking(2.4)
                            .foregroundStyle(YoyuColor.onHeroPrimary)
                    }

                    Text("让余额活到发薪日")
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundStyle(YoyuColor.onHeroPrimary)
                        .padding(.top, 4)

                    Text("把当前可用余额平均分给发薪前的每一天，数据仅保存在本机。")
                        .font(.system(size: 13.5))
                        .foregroundStyle(YoyuColor.onHeroSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 64)
                .padding(.bottom, 24)
                .background(YoyuAerisHeaderBackdrop(gradient: YoyuGradient.welcome, bottomCornerRadius: 36))

                VStack(alignment: .leading, spacing: 16) {
                    // 当前剩余金额卡片
                    VStack(alignment: .leading, spacing: 8) {
                        Text("当前剩余可用金额")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(YoyuColor.ink3)

                        HStack(alignment: .center, spacing: 8) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("¥")
                                    .font(.system(size: 30, weight: .bold, design: .rounded))
                                    .foregroundStyle(YoyuColor.ink3)

                                TextField("0.00", text: $amountText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(YoyuColor.ink1)
                                    .tint(YoyuColor.violetControl)
                                    .focused($isAmountFocused)
                                    .accessibilityIdentifier("setup-balance-field")
                            }

                            Spacer(minLength: 4)

                            if !amountText.isEmpty {
                                Button {
                                    amountText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 18))
                                        .foregroundStyle(YoyuColor.ink3)
                                        .yoyuHitTarget(minWidth: 44, minHeight: 44)
                                }
                                .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.92))
                                .accessibilityLabel("清空金额")
                            }
                        }
                        .padding(.bottom, 8)
                        .overlay(alignment: .bottom) {
                            YoyuDivider()
                        }

                        if let daily = projectedDailyCents {
                            let days = max(1, calendar.calendarDays(
                                from: max(calendar.startOfDay(Date()), calendar.startOfDay(startDate)),
                                to: calendar.startOfDay(payday)
                            ))
                            Text("共 \(days) 天 · 预计每天可花 \(MoneyFormatter.currency(cents: daily))")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(YoyuColor.lavenderText)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(YoyuColor.lavenderSurface))
                                .padding(.top, 4)
                        } else {
                            Text("人民币 CNY · 离线隐私优先")
                                .font(.system(size: 12))
                                .foregroundStyle(YoyuColor.ink3)
                                .padding(.top, 2)
                        }
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(YoyuColor.waterfallCard)
                            .shadow(color: YoyuColor.cardShadow.opacity(0.75), radius: 10, y: 4)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                    )

                    // 日期区间设置卡片（Clock 风格行内折叠滚轮 + 起始日校验联动）
                    let minPayday = calendar.date(byAddingDays: 1, to: calendar.startOfDay(startDate))
                    VStack(spacing: 0) {
                        Button {
                            toggleWheel(.payday)
                        } label: {
                            HStack {
                                Text("下一次发薪日")
                                    .font(.system(size: 14.5, weight: .medium))
                                    .foregroundStyle(YoyuColor.ink1)
                                Spacer()
                                YoyuSelectorChipLabel(
                                    title: calendar.chineseDateString(payday),
                                    isExpanded: expandedWheel == .payday
                                )
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.85))
                        .zIndex(1)
                        .accessibilityIdentifier("setup-payday-row")

                        if expandedWheel == .payday {
                            YoyuWheelDatePicker(
                                label: "下一次发薪日",
                                selection: $payday,
                                bounds: .from(minPayday)
                            )
                            .padding(.top, 4)
                            .padding(.bottom, 10)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                        }

                        YoyuDivider()

                        Button {
                            toggleWheel(.startDate)
                        } label: {
                            HStack {
                                Text("起始日")
                                    .font(.system(size: 14.5, weight: .medium))
                                    .foregroundStyle(YoyuColor.ink1)
                                Spacer()
                                YoyuSelectorChipLabel(
                                    title: calendar.chineseDateString(startDate),
                                    isExpanded: expandedWheel == .startDate
                                )
                            }
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.99, pressedOpacity: 0.85))
                        .zIndex(1)
                        .accessibilityIdentifier("setup-start-date-row")

                        if expandedWheel == .startDate {
                            YoyuWheelDatePicker(
                                label: "起始日",
                                selection: $startDate,
                                bounds: .unrestricted
                            )
                            .padding(.top, 4)
                            .padding(.bottom, 10)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(YoyuColor.waterfallCard)
                            .shadow(color: YoyuColor.cardShadow.opacity(0.65), radius: 8, y: 3)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(YoyuColor.cardBorder, lineWidth: 1)
                    )
                    .sensoryFeedback(.selection, trigger: expandedWheel)

                    Text("起始日默认是今天；选择未来的起始日会先进入待开始状态。")
                        .font(.system(size: 12))
                        .foregroundStyle(YoyuColor.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)

                    if let validationMessage {
                        Text(validationMessage)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(YoyuColor.coralText)
                            .padding(.horizontal, 4)
                    }

                    Button {
                        guard let amountCents, canSubmit else { return }
                        isAmountFocused = false
                        isSubmitting = true
                        Task {
                            await model.completeSetup(
                                initialBalanceCents: amountCents,
                                startDate: startDate,
                                payday: payday
                            )
                            isSubmitting = false
                        }
                    } label: {
                        YoyuCTALabel(
                            title: "开始",
                            loadingTitle: "正在初始化…",
                            isEnabled: canSubmit,
                            isSubmitting: isSubmitting,
                            height: 50
                        )
                    }
                    .buttonStyle(YoyuPressButtonStyle(pressedScale: 0.98))
                    .disabled(!canSubmit)
                    .accessibilityIdentifier("setup-start-button")
                    .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, isAmountFocused ? 68 : 32)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(YoyuColor.canvas.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
        .yoyuKeyboardDoneToolbar {
            isAmountFocused = false
        }
        .onChange(of: isAmountFocused) { _, focused in
            guard focused, expandedWheel != nil else { return }
            withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.9)) {
                expandedWheel = nil
            }
        }
        .onChange(of: startDate) { _, newStart in
            let nextMin = calendar.date(byAddingDays: 1, to: calendar.startOfDay(newStart))
            if calendar.startOfDay(payday) <= calendar.startOfDay(newStart) {
                payday = nextMin
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            isAmountFocused = true
        }
    }
}
