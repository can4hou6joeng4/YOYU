import Foundation
import Testing
@testable import YoyuCore

@Suite("AI 封面生成配置、API 解析与异步补全规则")
struct AICoverConfigTests {
    private let calendar = BudgetCalendar()
    private let resolver = BudgetResolver()

    @Test("仅当心愿或已有物品尚未设置封面时才允许异步补全 AI 缩略图")
    func attachThumbnailRespectsExistingCover() {
        let day = Date(timeIntervalSince1970: 1_764_660_000)
        let seed = YoyuSeedData.makeEmpty(now: day, calendar: calendar)

        let planID = UUID()
        let createdPlan = resolver.createPlan(
            seed,
            id: planID,
            title: "索尼降噪耳机",
            targetCents: 199_900,
            plannedDays: 10,
            thumbnailFileName: nil,
            now: day
        )

        let attachedPlan = resolver.attachPlanThumbnail(
            createdPlan.state,
            planId: planID,
            thumbnailFileName: "ai-plan.jpg",
            now: day
        )
        #expect(attachedPlan?.state.plans.first?.thumbnailFileName == "ai-plan.jpg")

        let rejectedOverwrite = resolver.attachPlanThumbnail(
            attachedPlan!.state,
            planId: planID,
            thumbnailFileName: "should-not-replace.jpg",
            now: day
        )
        #expect(rejectedOverwrite == nil)

        let createdItem = resolver.saveOwnedItem(
            attachedPlan!.state,
            id: nil,
            title: "机械键盘",
            priceCents: 69_900,
            purchaseDate: day,
            thumbnailFileName: nil,
            now: day
        )
        let itemID = createdItem.state.ownedItems.first!.id
        let attachedItem = resolver.attachOwnedItemThumbnail(
            createdItem.state,
            itemId: itemID,
            thumbnailFileName: "ai-item.jpg",
            now: day
        )
        #expect(attachedItem?.state.ownedItems.first?.thumbnailFileName == "ai-item.jpg")
        #expect(resolver.attachOwnedItemThumbnail(attachedItem!.state, itemId: itemID, thumbnailFileName: "other.jpg", now: day) == nil)
    }

    @Test("OpenAI 兼容接口地址规范化、可选尺寸与响应解析")
    func apiEndpointNormalizationAndPayloadExtraction() throws {
        #expect(
            AICoverAPIHelper.resolvedGenerationsURL(from: "https://api.openai.com")?.absoluteString
            == "https://api.openai.com/v1/images/generations"
        )
        #expect(
            AICoverAPIHelper.resolvedGenerationsURL(from: "https://chatgpt.rainflow.foo/studio/v1")?.absoluteString
            == "https://chatgpt.rainflow.foo/studio/v1/images/generations"
        )
        #expect(
            AICoverAPIHelper.resolvedGenerationsURL(from: "https://www.nexavlinks.com/v1")?.absoluteString
            == "https://www.nexavlinks.com/v1/images/generations"
        )
        #expect(AICoverAPIHelper.resolvedGenerationsURL(from: "ftp://invalid.host") == nil)

        let url = URL(string: "https://www.nexavlinks.com/v1/images/generations")!
        let reqWithoutSize = try AICoverAPIHelper.makeOpenAIRequest(
            endpoint: url,
            apiKey: "sk-test",
            model: "gpt-image-2.6-sunburst",
            prompt: "test",
            size: nil
        )
        let bodyNoSize = String(data: reqWithoutSize.httpBody!, encoding: .utf8)!
        #expect(!bodyNoSize.contains("\"size\""))

        let reqWithSize = try AICoverAPIHelper.makeOpenAIRequest(
            endpoint: url,
            apiKey: "sk-test",
            model: "gpt-image-2.6",
            prompt: "test",
            size: "1024x1024"
        )
        let bodyWithSize = String(data: reqWithSize.httpBody!, encoding: .utf8)!
        #expect(bodyWithSize.contains("\"1024x1024\""))

        let samplePNGBytes = Data([0x89, 0x50, 0x4E, 0x47])
        let b64JSON = #"{"data":[{"b64_json":"\#(samplePNGBytes.base64EncodedString())"}]}"#.data(using: .utf8)!
        #expect(try AICoverAPIHelper.extractImagePayload(from: b64JSON) == .imageData(samplePNGBytes))

        let dataURIJSON = #"{"data":[{"b64_json":"data:image/png;base64,\#(samplePNGBytes.base64EncodedString())"}]}"#.data(using: .utf8)!
        #expect(try AICoverAPIHelper.extractImagePayload(from: dataURIJSON) == .imageData(samplePNGBytes))

        let urlJSON = #"{"data":[{"url":"https://cdn.example.com/cover.png"}]}"#.data(using: .utf8)!
        #expect(try AICoverAPIHelper.extractImagePayload(from: urlJSON) == .remoteURL(URL(string: "https://cdn.example.com/cover.png")!))
    }

    @Test("AI 生图开关在无预设时默认关闭、有预设时默认开启并持久化")
    func aiToggleDefaultAndPersists() {
        let suiteName = "YoyuTests.AICover.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(AICoverSettingsStore.isEnabled(defaults: defaults, hasBundledPreset: false) == false)
        #expect(AICoverSettingsStore.isEnabled(defaults: defaults, hasBundledPreset: true) == true)

        AICoverSettingsStore.setEnabled(false, defaults: defaults)
        #expect(AICoverSettingsStore.isEnabled(defaults: defaults, hasBundledPreset: true) == false)

        AICoverSettingsStore.setEnabled(true, defaults: defaults)
        #expect(AICoverSettingsStore.isEnabled(defaults: defaults, hasBundledPreset: false) == true)
    }
}
