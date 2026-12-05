import Foundation
import UIKit
import YoyuCore
#if canImport(ImagePlayground)
import ImagePlayground
#endif

enum AICoverGenerator {
    static func generateCoverJPEG(
        title: String,
        isEnabled: Bool,
        channels: [AICoverChannelConfig] = AICoverBundledPreset.loadFromBundle()?.channels ?? []
    ) async throws -> Data {
        guard isEnabled else {
            throw AICoverError.disabled
        }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            throw AICoverError.emptyTitle
        }

        let prompt = AICoverPromptBuilder.productCoverPrompt(for: cleanTitle)

        var lastError: Error?
        for channel in channels where !channel.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            do {
                return try await generateWithChannel(channel, prompt: prompt)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
            }
        }

        do {
            return try await generateWithAppleImagePlayground(prompt: prompt)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if let lastError {
                throw lastError
            }
            throw channels.isEmpty ? AICoverError.noAvailableChannel : error
        }
    }

    private static func generateWithChannel(
        _ channel: AICoverChannelConfig,
        prompt: String
    ) async throws -> Data {
        guard let endpoint = AICoverAPIHelper.resolvedGenerationsURL(from: channel.baseURL) else {
            throw AICoverError.invalidEndpoint
        }

        let request = try AICoverAPIHelper.makeOpenAIRequest(
            endpoint: endpoint,
            apiKey: channel.apiKey,
            model: channel.model,
            prompt: prompt,
            size: channel.size
        )

        let (responseData, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AICoverError.invalidResponsePayload
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = AICoverAPIHelper.extractAPIErrorMessage(from: responseData)
            throw AICoverError.httpError(http.statusCode, detail)
        }

        let imageData: Data
        switch try AICoverAPIHelper.extractImagePayload(from: responseData) {
        case .imageData(let raw):
            imageData = raw
        case .remoteURL(let imageURL):
            let downloadReq = URLRequest(url: imageURL, timeoutInterval: 45)
            let (downloaded, downloadResp) = try await URLSession.shared.data(for: downloadReq)
            if let httpDL = downloadResp as? HTTPURLResponse,
               !(200..<300).contains(httpDL.statusCode) {
                throw AICoverError.httpError(httpDL.statusCode, "下载生成图片失败")
            }
            imageData = downloaded
        }

        if let compressed = ImageCompression.compressToJPEG(imageData, maxDimension: 512) {
            return compressed
        }
        guard UIImage(data: imageData) != nil else {
            throw AICoverError.invalidResponsePayload
        }
        return imageData
    }

    private static func generateWithAppleImagePlayground(prompt: String) async throws -> Data {
        #if canImport(ImagePlayground)
        if #available(iOS 18.4, *) {
            let creator: ImageCreator
            do {
                creator = try await ImageCreator()
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                throw AICoverError.appleUnavailable
            }

            let style: ImagePlaygroundStyle = creator.availableStyles.contains(.illustration)
                ? .illustration
                : (creator.availableStyles.first ?? .illustration)

            do {
                for try await created in creator.images(for: [.text(prompt)], style: style, limit: 1) {
                    let uiImage = UIImage(cgImage: created.cgImage)
                    if let png = uiImage.pngData(),
                       let compressed = ImageCompression.compressToJPEG(png, maxDimension: 512) {
                        return compressed
                    }
                    if let rawJPEG = uiImage.jpegData(compressionQuality: 0.85) {
                        return rawJPEG
                    }
                }
                throw AICoverError.invalidResponsePayload
            } catch is CancellationError {
                throw CancellationError()
            } catch let known as AICoverError {
                throw known
            } catch {
                throw AICoverError.appleUnavailable
            }
        }
        #endif
        throw AICoverError.appleUnavailable
    }
}
