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

        let app = XCUIApplication(bundleIdentifier: "cn.bobochang.yoyu")
        app.terminate()
        app.launchArguments = ["--uitest-reset", "--uitest-skip-welcome"]
        app.launch()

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
        app.buttons["edit-tag-save-button"].tap()
        XCTAssertTrue(app.staticTexts["咖啡"].waitForExistence(timeout: 6))

        // Verify long-press delete for both custom and preset tags in QuickEntrySheetView (no extra manage button)
        app.buttons["home-quick-entry"].tap()
        let coffeeTagBtn = app.buttons["quick-add-tag-咖啡"]
        XCTAssertTrue(coffeeTagBtn.waitForExistence(timeout: 6))
        coffeeTagBtn.press(forDuration: 0.7)
        let confirmDeleteTagBtn = app.buttons["delete-tag-confirm-button"]
        XCTAssertTrue(confirmDeleteTagBtn.waitForExistence(timeout: 4))
        try saveScreenshot(name: "03c-longpress-delete-tag")
        confirmDeleteTagBtn.tap()
        let coffeeGone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: coffeeTagBtn)
        XCTAssertEqual(XCTWaiter.wait(for: [coffeeGone], timeout: 4), .completed)

        // Preset tag can also be deleted via long press
        let dailyPresetBtn = app.buttons["quick-add-tag-日用"]
        XCTAssertTrue(dailyPresetBtn.waitForExistence(timeout: 4))
        dailyPresetBtn.press(forDuration: 0.7)
        XCTAssertTrue(app.buttons["delete-tag-confirm-button"].waitForExistence(timeout: 4))
        app.buttons["delete-tag-confirm-button"].tap()
        let dailyGone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: dailyPresetBtn)
        XCTAssertEqual(XCTWaiter.wait(for: [dailyGone], timeout: 4), .completed)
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
        app.buttons["+ 许愿"].tap()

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

        app.buttons["top-checklist-button"].tap()
        XCTAssertTrue(app.staticTexts["降噪头戴耳机"].waitForExistence(timeout: 6))
        let plusWishBtn = app.buttons["+ 许愿"]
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
        app.buttons["+ 添物"].tap()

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

        app.buttons["top-checklist-button"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '旧物'")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Babolat 网球拍"].waitForExistence(timeout: 6))
        try saveScreenshot(name: "07-checklist-items-waterfall")

        app.buttons["checklist-layout-list"].tap()
        XCTAssertTrue(app.staticTexts["Babolat 网球拍"].waitForExistence(timeout: 4))
        try saveScreenshot(name: "08-checklist-items-list")
        app.buttons["关闭"].tap()

        // 5. Balance calibration sheet (verify privacy blur toggle was removed from settings)
        app.buttons["top-balance-button"].tap()
        XCTAssertTrue(app.staticTexts["周期余额与设置"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.switches["隐私模糊数字"].exists)
        try saveScreenshot(name: "09-balance-settings")
        app.buttons["取消"].tap()

        // 6. 等待设置页关闭后，从流水行左侧验证上下滚动，避开悬浮记账按钮。
        let homeReady = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: app.buttons["home-quick-entry"]
        )
        XCTAssertEqual(XCTWaiter.wait(for: [homeReady], timeout: 6), .completed)
        let recordToSwipe = app.buttons["timeline-record-0"]
        XCTAssertTrue(recordToSwipe.waitForExistence(timeout: 6))
        XCTAssertTrue(recordToSwipe.isHittable)
        let originalRowY = recordToSwipe.frame.minY
        let scrollUpStart = recordToSwipe.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let scrollUpEnd = scrollUpStart.withOffset(CGVector(dx: 0, dy: -200))
        scrollUpStart.press(forDuration: 0.05, thenDragTo: scrollUpEnd)
        let scrolledRowY = recordToSwipe.frame.minY
        XCTAssertLessThan(scrolledRowY, originalRowY - 20, "从流水行向上拖动应实际滚动页面")

        XCTAssertTrue(recordToSwipe.isHittable)
        let scrollBackStart = recordToSwipe.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let scrollBackDistance = min(240, app.frame.maxY - 30 - scrollBackStart.screenPoint.y)
        XCTAssertGreaterThan(scrollBackDistance, 60, "向下拖动需要足够的屏内距离")
        let scrollBackEnd = scrollBackStart.withOffset(CGVector(dx: 0, dy: scrollBackDistance))
        scrollBackStart.press(forDuration: 0.05, thenDragTo: scrollBackEnd)
        XCTAssertGreaterThan(recordToSwipe.frame.minY, scrolledRowY + 20, "从流水行向下拖动应实际滚动页面")
        XCTAssertTrue(app.buttons["top-checklist-button"].isHittable)

        if !recordToSwipe.isHittable {
            app.swipeUp()
        }
        let swipeStart = recordToSwipe.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        let swipeEnd = recordToSwipe.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5))
        swipeStart.press(forDuration: 0.05, thenDragTo: swipeEnd)
        let swipeDeleteBtn = app.buttons["timeline-delete-0"]
        XCTAssertTrue(swipeDeleteBtn.waitForExistence(timeout: 4))
        try saveScreenshot(name: "02b-timeline-swipe-delete")
        swipeDeleteBtn.tap()
        let recordDeleted = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: recordToSwipe)
        XCTAssertEqual(XCTWaiter.wait(for: [recordDeleted], timeout: 6), .completed)
    }

    @MainActor
    func testSpendingTrendRangesRefundAndPrivacy() throws {
        continueAfterFailure = false
        try prepareVisualsDirectoryIfNeeded()

        let app = XCUIApplication(bundleIdentifier: "cn.bobochang.yoyu")
        app.launchArguments = ["--uitest-reset", "--uitest-skip-welcome"]
        app.launch()

        let balance = app.textFields["setup-balance-field"]
        XCTAssertTrue(balance.waitForExistence(timeout: 12))
        balance.tap()
        balance.typeText("3000")
        app.buttons["setup-start-button"].tap()

        let trendButton = app.buttons["top-trend-button"]
        XCTAssertTrue(trendButton.waitForExistence(timeout: 8))
        trendButton.tap()
        XCTAssertTrue(app.staticTexts["支出趋势"].waitForExistence(timeout: 6))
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
