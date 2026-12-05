import Foundation

public struct AICoverChannelConfig: Codable, Equatable, Sendable {
    public var name: String
    public var baseURL: String
    public var apiKey: String
    public var model: String
    public var size: String?

    public init(
        name: String,
        baseURL: String,
        apiKey: String,
        model: String,
        size: String? = nil
    ) {
        self.name = name
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.size = size
    }
}

public struct AICoverBundledPreset: Codable, Equatable, Sendable {
    public var channels: [AICoverChannelConfig]

    public init(channels: [AICoverChannelConfig]) {
        self.channels = channels
    }

    public static func loadFromBundle(_ bundle: Bundle = .main) -> AICoverBundledPreset? {
        guard let url = bundle.url(forResource: "LocalAIConfig", withExtension: "plist"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? PropertyListDecoder().decode(AICoverBundledPreset.self, from: data)
    }
}

public enum AICoverError: LocalizedError, Equatable, Sendable {
    case disabled
    case emptyTitle
    case noAvailableChannel
    case appleUnavailable
    case invalidEndpoint
    case httpError(Int, String?)
    case invalidResponsePayload

    public var errorDescription: String? {
        switch self {
        case .disabled:
            return "请先在「周期余额与设置」中开启 AI 生成商品封面"
        case .emptyTitle:
            return "请先输入物品或心愿名称"
        case .noAvailableChannel:
            return "当前包未内置生图渠道且设备不支持 Apple 生图"
        case .appleUnavailable:
            return "当前设备或系统地区暂不支持 Apple ImagePlayground"
        case .invalidEndpoint:
            return "生图接口地址格式无效"
        case .httpError(let code, let detail):
            if let detail, !detail.isEmpty {
                return "生图失败（HTTP \(code)）：\(detail)"
            }
            return "生图失败（HTTP \(code)）"
        case .invalidResponsePayload:
            return "未能解析出有效的生成图片"
        }
    }
}

public enum AICoverPromptBuilder {
    public static func productCoverPrompt(for title: String) -> String {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return "Minimalist studio product photography of \(cleanTitle), clean single object centered, soft diffused lighting, subtle matte dark charcoal backdrop, crisp silhouette, high detail, no text, no watermark"
    }
}

public enum OpenAIImageResult: Equatable, Sendable {
    case imageData(Data)
    case remoteURL(URL)
}

public enum AICoverAPIHelper {
    public static func resolvedGenerationsURL(from rawBaseURL: String) -> URL? {
        var trimmed = rawBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              url.host != nil else {
            return nil
        }

        let lower = trimmed.lowercased()
        if lower.hasSuffix("/images/generations") {
            return url
        }
        if lower.hasSuffix("/v1") {
            return url.appendingPathComponent("images").appendingPathComponent("generations")
        }
        return url
            .appendingPathComponent("v1")
            .appendingPathComponent("images")
            .appendingPathComponent("generations")
    }

    public static func makeOpenAIRequest(
        endpoint: URL,
        apiKey: String,
        model: String,
        prompt: String,
        size: String? = nil,
        timeoutInterval: TimeInterval = 50
    ) throws -> URLRequest {
        var request = URLRequest(url: endpoint, timeoutInterval: timeoutInterval)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")

        let cleanSize = size?.trimmingCharacters(in: .whitespacesAndNewlines)
        let payload = OpenAIImageRequest(
            model: model,
            prompt: prompt,
            n: 1,
            size: cleanSize?.isEmpty == false ? cleanSize : nil
        )
        request.httpBody = try JSONEncoder().encode(payload)
        return request
    }

    public static func extractImagePayload(from data: Data) throws -> OpenAIImageResult {
        let decoded = try JSONDecoder().decode(OpenAIImageResponse.self, from: data)
        guard let first = decoded.data.first else {
            throw AICoverError.invalidResponsePayload
        }
        if let rawB64 = first.b64_json {
            let cleanedB64: String
            if let commaRange = rawB64.range(of: ";base64,", options: .caseInsensitive) {
                cleanedB64 = String(rawB64[commaRange.upperBound...])
            } else {
                cleanedB64 = rawB64
            }
            if let raw = Data(base64Encoded: cleanedB64, options: .ignoreUnknownCharacters),
               !raw.isEmpty {
                return .imageData(raw)
            }
        }
        if let urlString = first.url,
           let url = URL(string: urlString) {
            return .remoteURL(url)
        }
        throw AICoverError.invalidResponsePayload
    }

    public static func extractAPIErrorMessage(from data: Data) -> String? {
        struct ErrorEnvelope: Decodable {
            struct Inner: Decodable {
                let message: String?
            }
            let error: Inner?
            let message: String?
        }
        guard let decoded = try? JSONDecoder().decode(ErrorEnvelope.self, from: data) else {
            return nil
        }
        let msg = decoded.error?.message ?? decoded.message
        return msg?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct OpenAIImageRequest: Encodable {
        let model: String
        let prompt: String
        let n: Int
        let size: String?
    }

    private struct OpenAIImageResponse: Decodable {
        struct Item: Decodable {
            let b64_json: String?
            let url: String?
        }
        let data: [Item]
    }
}

public enum AICoverSettingsStore {
    private static let enabledKey = "yoyu.aiCover.enabled"

    public static func isEnabled(
        defaults: UserDefaults = .standard,
        hasBundledPreset: Bool = AICoverBundledPreset.loadFromBundle() != nil
    ) -> Bool {
        if defaults.object(forKey: enabledKey) != nil {
            return defaults.bool(forKey: enabledKey)
        }
        return hasBundledPreset
    }

    public static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: enabledKey)
    }

    public static func reset(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: enabledKey)
    }
}
