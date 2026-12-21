import XCTest

final class YoyuEndToEndUITests: XCTestCase {
    // 默认只保留 XCTest 附件；每个 Runner 的额外 PNG 独立输出，不删除其他进程的文件。
    private static let visualsRunID = UUID().uuidString
    private var visualsRoot: URL? {
        guard let path = ProcessInfo.processInfo.environment["YOYU_VISUALS_ROOT"], !path.isEmpty else {
            return nil
        }
        return URL(fileURLWithPath: path, isDirectory: true)
            .appendingPathComponent("yoyu-ui-visuals", isDirectory: true)
            .appendingPathComponent(Self.visualsRunID, isDirectory: true)
    }

    @MainActor
    private func prepareVisualsDirectoryIfNeeded() throws {
        guard let root = visualsRoot else { return }
        for sub in ["onboarding", "home", "sheets"] {
            try FileManager.default.createDirectory(
                at: root.appendingPathComponent(sub), withIntermediateDirectories: true
            )
        }
    }

    @MainActor
    func testCleanOnboardingEntryChecklistLayoutToggleAndCalibration() throws {
        continueAfterFailure = false
        try prepareVisualsDirectoryIfNeeded()

        let app = launchCleanApp()

        // 1. Clean install lands on ALIVE-style SetupView (zero mock data)
        let setupBalance = app.textFields["setup-balance-field"]
        XCTAssertTrue(setupBalance.waitForExistence(timeout: 12))
        setupBalance.tap()
        setupBalance.typeText("3000")
        try saveScreenshot(name: "01-setup")

        let setupPaydayRow = app.buttons["setup-payday-row"]
        XCTAssertTrue(setupPaydayRow.waitForExistence(timeout: 4))
        setupPaydayRow.tap()
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 0.4)
        try saveScreenshot(name: "01b-setup-wheel")
        setupPaydayRow.tap()
        Thread.sleep(forTimeInterval: 0.4)
        XCTAssertTrue(app.staticTexts["共 31 天 · 预计每天可花 ¥96.77"].waitForExistence(timeout: 3))

        let startBtn = app.buttons["setup-start-button"]
        XCTAssertTrue(startBtn.isEnabled)
        startBtn.tap()

        // 2. Clean TodayHomeView with no mock records
        XCTAssertTrue(app.staticTexts["今天还可花"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["home-quick-entry"].waitForExistence(timeout: 6))
        try saveScreenshot(name: "02-today-home")

        // 3. Pure 3x4 Quick Entry sheet (optional empty default tag)
        app.buttons["home-quick-entry"].tap()
        XCTAssertTrue(app.buttons["quick-add-key-2"].waitForExistence(timeout: 6))
        app.buttons["quick-add-key-2"].tap()
        app.buttons["quick-add-key-8"].tap()
        app.buttons["quick-add-key-."].tap()
        app.buttons["quick-add-key-5"].tap()
        try saveScreenshot(name: "03-quick-entry")
        app.buttons["quick-add-submit"].tap()
        XCTAssertTrue(app.staticTexts["今天还可花"].waitForExistence(timeout: 6))

        // Long press the new record on Home to add custom tag & edit back
        let firstRecord = app.buttons["timeline-record-0"]
        XCTAssertTrue(firstRecord.waitForExistence(timeout: 6))
        firstRecord.press(forDuration: 0.8)
        XCTAssertTrue(app.staticTexts["贴标签"].waitForExistence(timeout: 6))
        let customField = app.textFields["edit-tag-custom-field"]
        XCTAssertTrue(customField.waitForExistence(timeout: 4))
        customField.tap()
        customField.typeText("咖啡")
        let saveTagButton = app.buttons["edit-tag-save-button"]
        // Wait for the CJK keyboard candidate bar transition to settle so the tap hits the final button position.
        waitForStableFrame(saveTagButton, timeout: 6, "保存标签按钮位置应在键盘切换完成后稳定")
        saveTagButton.tap()
        XCTAssertTrue(app.staticTexts["咖啡"].waitForExistence(timeout: 6))

        // Verify long-press delete for both custom and preset tags in QuickEntrySheetView (no extra manage button)
        app.buttons["home-quick-entry"].tap()
        let coffeeTagBtn = app.buttons["quick-add-tag-咖啡"]
        XCTAssertTrue(coffeeTagBtn.waitForExistence(timeout: 6))
        coffeeTagBtn.press(forDuration: 0.7)
        let confirmDeleteTagBtn = app.buttons["delete-tag-confirm-button"]
        XCTAssertTrue(confirmDeleteTagBtn.waitForExistence(timeout: 4))
        try saveScreenshot(name: "03c-longpress-delete-tag")
        waitForHittable(confirmDeleteTagBtn, timeout: 8, "自定义标签的删除确认应可点击")
        confirmDeleteTagBtn.tap()
        // CI 慢速运行器上合成点击可能落在弹层入场动画中而丢失：仅当确认按钮仍可点击
        //（说明首次点击无效）时补点一次，并记录诊断；后续断言全部保留。
        if !waitForDisappearanceQuietly(confirmDeleteTagBtn, timeout: 4),
           confirmDeleteTagBtn.isHittable {
            keepDiagnostic(
                "补点前 confirmHittable=\(confirmDeleteTagBtn.isHittable)\n\(app.debugDescription)",
                name: "03d-delete-tag-retry"
            )
            confirmDeleteTagBtn.tap()
        }
        waitForDisappearance(confirmDeleteTagBtn, timeout: 8, "点击删除后确认弹层应关闭")
        waitForDisappearance(coffeeTagBtn, timeout: 6, "自定义标签应被删除")
        // 标签删除后列表会重排；等布局稳定再长按下一个标签，避免按到移动中的位置。
        Thread.sleep(forTimeInterval: 0.4)

        // Preset tag can also be deleted via long press
        let dailyPresetBtn = app.buttons["quick-add-tag-日用"]
        waitForHittable(dailyPresetBtn, timeout: 8, "预设标签应可长按")
        dailyPresetBtn.press(forDuration: 0.7)
        let dailyConfirmBtn = app.buttons["delete-tag-confirm-button"]
        waitForHittable(dailyConfirmBtn, timeout: 8, "预设标签的删除确认应可点击")
        dailyConfirmBtn.tap()
        if !waitForDisappearanceQuietly(dailyConfirmBtn, timeout: 4),
           dailyConfirmBtn.isHittable {
            keepDiagnostic(
                "补点前 presetConfirmHittable=\(dailyConfirmBtn.isHittable)\n\(app.debugDescription)",
                name: "03e-delete-preset-tag-retry"
            )
            dailyConfirmBtn.tap()
        }
        waitForDisappearance(dailyConfirmBtn, timeout: 8, "点击删除后确认弹层应关闭")
        waitForDisappearance(dailyPresetBtn, timeout: 6, "预设标签应被删除")
        app.buttons["取消"].tap()

        firstRecord.press(forDuration: 0.8)
        XCTAssertTrue(app.staticTexts["贴标签"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["edit-tag-option-日用"].exists)
        try saveScreenshot(name: "03b-edit-record-tag")
        app.buttons["edit-tag-option-餐饮"].tap()
        app.buttons["edit-tag-save-button"].tap()
        XCTAssertTrue(app.staticTexts["餐饮"].waitForExistence(timeout: 6))

        // 4. Checklist empty -> create WishPlan with daily saving amount & mode -> verify Waterfall & List layout toggle
        app.buttons["top-checklist-button"].tap()
        XCTAssertTrue(app.staticTexts["暂无进行中攒愿，轻点右上角「+ 许愿」"].waitForExistence(timeout: 6))
        let addWishButton = app.buttons["+ 许愿"]
        XCTAssertTrue(addWishButton.waitForExistence(timeout: 6))
        let addWishReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: addWishButton)
        XCTAssertEqual(XCTWaiter.wait(for: [addWishReady], timeout: 6), .completed)
        addWishButton.tap()

        let wishTitle = app.textFields["想买什么？（例如：降噪头戴耳机）"]
        XCTAssertTrue(wishTitle.waitForExistence(timeout: 6))
        wishTitle.tap()
        wishTitle.typeText("降噪头戴耳机")
        let wishPrice = app.textFields["总价（元）"]
        wishPrice.tap()
        wishPrice.typeText("1800")
        let dailyField = app.textFields["plan-daily-amount-field"]
        XCTAssertTrue(dailyField.waitForExistence(timeout: 4))
        app.buttons["plan-mode-fullRemaining"].tap()
        app.buttons["plan-mode-fixed"].tap()
        try saveScreenshot(name: "04b-create-plan-wheel")
        app.buttons["立下"].tap()
        waitForSheetDismissal(app.buttons["立下"], in: app)

        app.buttons["top-checklist-button"].tap()
        let plusWishBtn = app.buttons["+ 许愿"]
        XCTAssertTrue(plusWishBtn.waitForExistence(timeout: 6))
        let wishSheetReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: plusWishBtn)
        XCTAssertEqual(XCTWaiter.wait(for: [wishSheetReady], timeout: 6), .completed)
        XCTAssertTrue(app.staticTexts["降噪头戴耳机"].waitForExistence(timeout: 6))
        let sheetTopY = plusWishBtn.frame.minY
        XCTAssertGreaterThan(sheetTopY, 200)
        // Tapping the top sheet band must keep the sheet at half-screen instead of expanding to .large or dismissing
        let topBandCoord = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: 36, dy: sheetTopY + 2))
        topBandCoord.tap()
        Thread.sleep(forTimeInterval: 0.35)
        XCTAssertLessThan(abs(plusWishBtn.frame.minY - sheetTopY), 6)
        try saveScreenshot(name: "04-checklist-wishes-waterfall")

        app.buttons["checklist-layout-list"].tap()
        XCTAssertTrue(app.staticTexts["降噪头戴耳机"].waitForExistence(timeout: 4))
        try saveScreenshot(name: "05-checklist-wishes-list")

        // Deduct from today's remaining into the plan
        app.buttons["拨入余钱"].tap()
        XCTAssertTrue(app.staticTexts["拨入心愿"].waitForExistence(timeout: 6))
        app.buttons["deduct-mode-fullRemaining"].tap()
        try saveScreenshot(name: "05b-deduct-plan")
        app.buttons["deduct-confirm-button"].tap()
        XCTAssertTrue(app.staticTexts["今天还可花"].waitForExistence(timeout: 6))

        // Switch back to waterfall, add OwnedItem, verify OwnedItem waterfall & list toggle
        let checklistBtn = app.buttons["top-checklist-button"]
        let checklistReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: checklistBtn)
        XCTAssertEqual(XCTWaiter.wait(for: [checklistReady], timeout: 6), .completed)
        checklistBtn.tap()
        XCTAssertTrue(app.staticTexts["降噪头戴耳机"].waitForExistence(timeout: 6))
        app.buttons["checklist-layout-waterfall"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '旧物'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["暂无旧物记录，轻点右上角「+ 添物」"].waitForExistence(timeout: 6))
        let addItemButton = app.buttons["+ 添物"]
        XCTAssertTrue(addItemButton.waitForExistence(timeout: 6))
        let addItemReady = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: addItemButton)
        XCTAssertEqual(XCTWaiter.wait(for: [addItemReady], timeout: 6), .completed)
        addItemButton.tap()

        let itemTitle = app.textFields["物品名称（例如：机械键盘）"]
        XCTAssertTrue(itemTitle.waitForExistence(timeout: 6))
        itemTitle.tap()
        itemTitle.typeText("Babolat 网球拍")
        let itemPrice = app.textFields["0.00"]
        itemPrice.tap()
        itemPrice.typeText("1279")
        try saveScreenshot(name: "06-add-owned-item")
        let itemDateBtn = app.buttons["item-date-picker-button"]
        XCTAssertTrue(itemDateBtn.waitForExistence(timeout: 4))
        itemDateBtn.tap()
        try saveScreenshot(name: "06b-add-item-wheel")
        itemDateBtn.tap()
        app.buttons["记下"].tap()
        waitForSheetDismissal(app.staticTexts["添入旧物"], in: app)

        let checklistReopen = app.buttons["top-checklist-button"]
        waitForHittable(checklistReopen, timeout: 8, "保存旧物后首页「物志」入口应可点击")
        checklistReopen.tap()
        let itemsTab = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '旧物'")).firstMatch
        waitForHittable(itemsTab, timeout: 8, "物志中的「旧物」分段应可点击")
        itemsTab.tap()
        XCTAssertTrue(app.staticTexts["Babolat 网球拍"].waitForExistence(timeout: 6))
        try saveScreenshot(name: "07-checklist-items-waterfall")

        app.buttons["checklist-layout-list"].tap()
        XCTAssertTrue(app.staticTexts["Babolat 网球拍"].waitForExistence(timeout: 4))
        try saveScreenshot(name: "08-checklist-items-list")
        app.buttons["关闭"].tap()
        waitForSheetDismissal(app.buttons["关闭"], in: app)

        // 5. Balance calibration sheet (verify privacy blur toggle was removed from settings)
        app.buttons["top-balance-button"].tap()
        XCTAssertTrue(app.staticTexts["周期余额与设置"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.switches["隐私模糊数字"].exists)
        try saveScreenshot(name: "09-balance-settings")
        app.buttons["取消"].tap()

        // 6. 设置页消失并完成退场后，先补充数笔快记让时间轴超出单屏，再验证行内垂直滚动与左滑删除。
        waitForSheetDismissal(app.staticTexts["周期余额与设置"], in: app)
        for amountDigit in ["1", "2", "3", "4", "5", "6", "7"] {
            let quickBtn = app.buttons["home-quick-entry"]
            waitForHittable(quickBtn, timeout: 6, "补充测试流水前「记一笔」按钮应可点击")
            quickBtn.tap()
            let keyBtn = app.buttons["quick-add-key-\(amountDigit)"]
            waitForHittable(keyBtn, timeout: 6, "快速记账数字键 \(amountDigit) 应可点击")
            keyBtn.tap()
            let submitBtn = app.buttons["quick-add-submit"]
            waitForHittable(submitBtn, timeout: 4, "快速记账提交按钮应可点击")
            submitBtn.tap()
            waitForSheetDismissal(app.buttons["quick-add-submit"], in: app)
        }

        let recordToSwipe = app.buttons["timeline-record-0"]
        XCTAssertTrue(recordToSwipe.waitForExistence(timeout: 6))
        XCTAssertTrue(recordToSwipe.isHittable)
        try dragRowVertically(recordToSwipe, in: app, distance: -200, name: "scroll-up")

        XCTAssertTrue(recordToSwipe.isHittable)
        try dragRowVertically(recordToSwipe, in: app, distance: 240, name: "scroll-down")
        XCTAssertTrue(app.buttons["top-checklist-button"].isHittable)

        if !recordToSwipe.isHittable {
            app.swipeUp()
        }
        let lastRowBeforeDelete = app.buttons["timeline-record-7"]
        XCTAssertTrue(lastRowBeforeDelete.waitForExistence(timeout: 4), "删除前应有 8 笔流水记录")
        let swipeStart = recordToSwipe.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        let swipeEnd = recordToSwipe.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5))
        swipeStart.press(forDuration: 0.05, thenDragTo: swipeEnd)
        let swipeDeleteBtn = app.buttons["timeline-delete-0"]
        XCTAssertTrue(swipeDeleteBtn.waitForExistence(timeout: 4))
        try saveScreenshot(name: "02b-timeline-swipe-delete")
        swipeDeleteBtn.tap()
        let recordDeleted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: lastRowBeforeDelete)
        XCTAssertEqual(XCTWaiter.wait(for: [recordDeleted], timeout: 6), .completed)
    }

    @MainActor
    func testSpendingTrendRangesRefundAndPrivacy() throws {
        continueAfterFailure = false
        try prepareVisualsDirectoryIfNeeded()

        let app = launchCleanApp()

        let balance = app.textFields["setup-balance-field"]
        XCTAssertTrue(balance.waitForExistence(timeout: 12))
        balance.tap()
        balance.typeText("3000")
        app.buttons["setup-start-button"].tap()

        let trendButton = app.buttons["top-trend-button"]
        XCTAssertTrue(trendButton.waitForExistence(timeout: 8))
        trendButton.tap()
        XCTAssertTrue(app.staticTexts["支出趋势"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["trend-cycle-prev"].exists)
        XCTAssertFalse(app.buttons["trend-cycle-prev"].isEnabled)
        XCTAssertTrue(app.buttons["trend-cycle-next"].exists)
        XCTAssertFalse(app.buttons["trend-cycle-next"].isEnabled)
        XCTAssertTrue(app.staticTexts["区间内暂无支出记录"].exists)
        try saveScreenshot(name: "10-trend-empty")
        closeTrend(in: app)

        app.buttons["home-quick-entry"].tap()
        XCTAssertTrue(app.buttons["quick-add-key-2"].waitForExistence(timeout: 6))
        for key in ["2", "8", ".", "5"] {
            app.buttons["quick-add-key-\(key)"].tap()
        }
        app.buttons["quick-add-submit"].tap()
        XCTAssertTrue(trendButton.waitForExistence(timeout: 6))
        trendButton.tap()
        XCTAssertTrue(app.staticTexts["支出趋势"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["窗口合计 ¥28.50"].exists)
        try saveScreenshot(name: "11-trend-recorded")

        for range in ["fourteenDays", "fullCycle", "sevenDays"] {
            let option = app.buttons["trend-range-\(range)"]
            XCTAssertTrue(option.exists)
            option.tap()
            XCTAssertTrue(option.isSelected)
            XCTAssertTrue(app.staticTexts["窗口合计 ¥28.50"].exists)
        }
        closeTrend(in: app)

        // 全额退款回写原记账日，趋势合计应归零。
        let record = app.buttons["timeline-record-0"]
        XCTAssertTrue(record.waitForExistence(timeout: 6))
        record.tap()
        let refund = app.buttons["全额退款"]
        XCTAssertTrue(refund.waitForExistence(timeout: 6))
        refund.tap()
        XCTAssertTrue(trendButton.waitForExistence(timeout: 6))
        trendButton.tap()
        XCTAssertTrue(app.staticTexts["区间内暂无支出记录"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["窗口合计 ¥0.00"].exists)
        closeTrend(in: app)

        app.buttons["home-quick-entry"].tap()
        XCTAssertTrue(app.buttons["quick-add-key-7"].waitForExistence(timeout: 6))
        app.buttons["quick-add-key-7"].tap()
        app.buttons["quick-add-submit"].tap()
        XCTAssertTrue(trendButton.waitForExistence(timeout: 6))
        let homePrivacyToggle = app.buttons["home-privacy-toggle"]
        XCTAssertTrue(homePrivacyToggle.waitForExistence(timeout: 6))
        homePrivacyToggle.tap()
        trendButton.tap()
        XCTAssertTrue(app.staticTexts["隐私模糊已开启"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["本周期支出已隐藏"].exists)
        XCTAssertFalse(app.staticTexts["¥7.00"].exists)
        try saveScreenshot(name: "12-trend-private")
        closeTrend(in: app)
    }

    @MainActor
    private func launchCleanApp() -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "cn.bobochang.yoyu")
        addTeardownBlock { @MainActor in
            app.terminate()
        }
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        app.launchArguments = ["--uitest-reset", "--uitest-skip-welcome"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
        return app
    }

    @MainActor
    private func dragRowVertically(
        _ row: XCUIElement, in app: XCUIApplication, distance: CGFloat, name: String
    ) throws {
        try saveScreenshot(name: "02c-\(name)-before")
        let originalFrame = row.frame
        let originalY = originalFrame.minY
        let viewport = app.frame.insetBy(dx: 12, dy: 32)
        let visibleRow = originalFrame.insetBy(dx: 12, dy: 6).intersection(viewport)
        let cta = app.buttons["home-quick-entry"].frame.insetBy(dx: -12, dy: -12)
        var details = "\(Date()) \(name)\nrow=\(originalFrame) label=\(row.label)\nviewport=\(viewport) CTA=\(cta)\n"
        let candidateXs = [visibleRow.minX, visibleRow.maxX, visibleRow.midX]
        guard !visibleRow.isNull, visibleRow.height > 4,
              let x = candidateXs.first(where: { $0 < cta.minX || $0 > cta.maxX }) else {
            keepDiagnostic(details + app.debugDescription, name: name)
            throw NSError(domain: "YoyuUITests", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "流水行没有避开悬浮 CTA 的可见拖动区域"
            ])
        }
        let startPoint = CGPoint(x: x, y: visibleRow.midY)
        let endPoint = CGPoint(x: x, y: min(viewport.maxY, max(viewport.minY, startPoint.y + distance)))
        guard abs(endPoint.y - startPoint.y) > 60 else {
            keepDiagnostic(details + "start=\(startPoint) end=\(endPoint)\n", name: name)
            throw NSError(domain: "YoyuUITests", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "行内拖动需要超过 60pt 的屏内距离"
            ])
        }
        details += "start=\(startPoint) end=\(endPoint)\n"
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: startPoint.x - app.frame.minX, dy: startPoint.y - app.frame.minY))
        let end = origin.withOffset(CGVector(dx: endPoint.x - app.frame.minX, dy: endPoint.y - app.frame.minY))
        details += "rowHittable=\(row.isHittable) ctaHittable=\(app.buttons["home-quick-entry"].isHittable)"
        details += " settingsSheet=\(app.staticTexts["周期余额与设置"].exists)\n"
        print("YOYU-SCROLL-DIAG[\(name)] \(details.replacingOccurrences(of: "\n", with: " | "))")
        // 慢速拖动并在松手前停留，避免 CI 上把 press-drag 折叠成瞬时位移。
        start.press(
            forDuration: 0.12,
            thenDragTo: end,
            withVelocity: .slow,
            thenHoldForDuration: 0.25
        )

        // XCUITest 的 press-drag 在 CI 上偶发被完全丢弃：行位置全程不变，也无任何弹层。
        // 先按时间取样记录行位置，再等待滚动稳定。仅当第一次拖动位移为 0 时补发一次，
        // 用于容忍合成事件丢失；20pt 位移与“不得打开弹层”的断言不变。
        var elapsed: TimeInterval = 0
        var samples: [String] = []
        for target in [0.25, 0.75, 1.5, 3.0] {
            Thread.sleep(forTimeInterval: target - elapsed)
            elapsed = target
            let rowY = row.frame.minY
            let anchorY = app.staticTexts["今天还可花"].frame.minY
            samples.append(String(format: "t=%.2f rowY=%.1f delta=%.1f anchorY=%.1f", target, rowY, rowY - originalY, anchorY))
        }
        details += "samples:\n" + samples.joined(separator: "\n") + "\n"
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
            guard let element = object as? XCUIElement, element.exists else { return false }
            let y = element.frame.minY
            return abs(y - originalY) > 20
        }, object: row)
        var result = XCTWaiter.wait(for: [settled], timeout: 6)
        var finalY = row.frame.minY
        if result != .completed, abs(finalY - originalY) < 0.5 {
            print("YOYU-SCROLL-DIAG[\(name)] retry after zero movement")
            details += "retry: first drag produced zero movement; re-issuing once\n"
            Thread.sleep(forTimeInterval: 1.0)
            start.press(
                forDuration: 0.12,
                thenDragTo: end,
                withVelocity: .slow,
                thenHoldForDuration: 0.25
            )
            let retried = XCTNSPredicateExpectation(predicate: NSPredicate { object, _ in
                guard let element = object as? XCUIElement, element.exists else { return false }
                return abs(element.frame.minY - originalY) > 20
            }, object: row)
            result = XCTWaiter.wait(for: [retried], timeout: 6)
            finalY = row.frame.minY
            details += "retry result=\(result) finalDelta=\(finalY - originalY)\n"
        }
        try saveScreenshot(name: "02d-\(name)-after")
        let tagSheetOpen = app.textFields["edit-tag-custom-field"].exists
        let detailSheetOpen = app.buttons["全额退款"].exists
        let quickEntryOpen = app.buttons["quick-add-key-2"].exists
        let balanceSheetOpen = app.staticTexts["周期余额与设置"].exists
        details += "\(Date()) result=\(result) finalRow=\(row.frame) deltaY=\(finalY - originalY)\n"
        details += "after: rowHittable=\(row.isHittable) tagSheet=\(tagSheetOpen) detailSheet=\(detailSheetOpen)"
        details += " quickEntry=\(quickEntryOpen) balanceSheet=\(balanceSheetOpen)\n"
        print("YOYU-SCROLL-DIAG[\(name)] result=\(result) finalDelta=\(finalY - originalY) samples=\(samples.joined(separator: " ; "))")
        print("YOYU-SCROLL-DIAG[\(name)] after rowHittable=\(row.isHittable) tagSheet=\(tagSheetOpen) detailSheet=\(detailSheetOpen) quickEntry=\(quickEntryOpen) balanceSheet=\(balanceSheetOpen)")
        if result != .completed {
            details += app.debugDescription
            print("YOYU-SCROLL-DIAG[\(name)] tree=\(String(app.debugDescription.prefix(12000)))")
        }
        keepDiagnostic(details, name: name)
        XCTAssertFalse(tagSheetOpen || detailSheetOpen || quickEntryOpen, "拖动过程中不应打开任何弹层")
        XCTAssertEqual(result, .completed, "行内拖动后必须稳定保持超过 20pt 的位移")
        XCTAssertTrue(row.exists, "拖动不能导致目标流水消失")
        if distance < 0 {
            XCTAssertLessThan(finalY, originalY - 20, "从流水行向上拖动应实际滚动页面")
        } else {
            XCTAssertGreaterThan(finalY, originalY + 20, "从流水行向下拖动应实际滚动页面")
        }
    }

    @MainActor
    private func waitForHittable(
        _ element: XCUIElement, timeout: TimeInterval, _ message: String
    ) {
        // 只等 exists 会在弹层入场动画期间就点击，CI 慢速运行器上事件可能被丢弃。
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND isHittable == true"),
            object: element
        )
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: timeout), .completed, message)
    }

    @MainActor
    private func waitForStableFrame(
        _ element: XCUIElement,
        timeout: TimeInterval,
        stableDuration: TimeInterval = 0.8,
        _ message: String
    ) {
        waitForHittable(element, timeout: timeout, message)
        let deadline = Date().addingTimeInterval(timeout)
        var lastFrame = element.frame
        var stableSince = Date()
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 0.15)
            guard element.exists, element.isHittable else {
                stableSince = Date()
                continue
            }
            let current = element.frame
            if abs(current.minY - lastFrame.minY) > 1.0 || abs(current.height - lastFrame.height) > 1.0 {
                lastFrame = current
                stableSince = Date()
            } else if Date().timeIntervalSince(stableSince) >= stableDuration {
                return
            }
        }
        XCTFail(message)
    }

    @MainActor
    private func waitForDisappearance(
        _ element: XCUIElement, timeout: TimeInterval, _ message: String
    ) {
        XCTAssertTrue(
            waitForDisappearanceQuietly(element, timeout: timeout),
            message
        )
    }

    @MainActor
    @discardableResult
    private func waitForDisappearanceQuietly(
        _ element: XCUIElement, timeout: TimeInterval
    ) -> Bool {
        let gone = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: element
        )
        return XCTWaiter.wait(for: [gone], timeout: timeout) == .completed
    }

    @MainActor
    private func waitForSheetDismissal(_ sheetAnchor: XCUIElement, in app: XCUIApplication) {
        let gone = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: sheetAnchor
        )
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 6), .completed)
        let homeReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: app.buttons["home-quick-entry"]
        )
        XCTAssertEqual(XCTWaiter.wait(for: [homeReady], timeout: 6), .completed)
        // 等退场动画结束，避免下一次点击或拖动落在仍在收起的遮罩上。
        Thread.sleep(forTimeInterval: 0.4)
    }

    private func keepDiagnostic(_ text: String, name: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name + "-geometry"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func closeTrend(in app: XCUIApplication) {
        app.buttons["trend-close-button"].tap()
        let button = app.buttons["home-quick-entry"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: button)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 6), .completed)
    }

    @MainActor
    private func saveScreenshot(name: String) throws {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let visualsRoot else { return }
        let bucket: String
        if name.hasPrefix("01") {
            bucket = "onboarding"
        } else if name.hasPrefix("02") {
            bucket = "home"
        } else {
            bucket = "sheets"
        }
        let dir = visualsRoot.appendingPathComponent(bucket, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try shot.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
    }
}
