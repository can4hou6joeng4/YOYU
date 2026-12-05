import SwiftUI
import UIKit
import YoyuCore

private final class ThumbnailImageCache: @unchecked Sendable {
    static let shared = ThumbnailImageCache()
    private let cache = NSCache<NSString, UIImage>()

    func image(forFileName fileName: String) -> UIImage? {
        let key = fileName as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let data = LocalThumbnailStore.loadImageData(fileName: fileName),
              let image = UIImage(data: data) else {
            return nil
        }
        cache.setObject(image, forKey: key)
        return image
    }

}

/// 显示用户本地缩略图；未设置图片时使用代码绘制的语义占位封面。
struct ThumbnailCoverView: View {
    let theme: CoverTheme
    let thumbnailFileName: String?
    let tall: Bool
    var isGenerating: Bool = false

    private var aspectRatio: CGFloat {
        tall ? (4.0 / 4.4) : (4.0 / 3.4)
    }

    var body: some View {
        YoyuColor.coverPlaceholder
            .frame(maxWidth: .infinity)
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay {
                if let fileName = thumbnailFileName,
                   let uiImage = ThumbnailImageCache.shared.image(forFileName: fileName) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    semanticIllustration
                }
            }
            .overlay(alignment: .bottomLeading) {
                if isGenerating && thumbnailFileName == nil {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(.white)
                        Text("AI 绘图中…")
                            .yoyuFont(size: 10.5, weight: .semibold, relativeTo: .caption2)
                            .foregroundStyle(.white.opacity(0.94))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color(hex: 0x23211F).opacity(0.84)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
                    .padding(8)
                }
            }
            .clipped()
    }

    @ViewBuilder
    private var semanticIllustration: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minDim = min(w, h)

            switch theme {
            case .mountain:
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x3D3935), Color(hex: 0x7A7066), Color(hex: 0xD8CFC2)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    Circle()
                        .fill(Color(hex: 0xFAF3E6).opacity(0.92))
                        .frame(width: w * 0.16, height: w * 0.16)
                        .position(x: w * 0.76, y: h * 0.22)
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: h))
                        p.addLine(to: CGPoint(x: w * 0.36, y: h * 0.38))
                        p.addLine(to: CGPoint(x: w * 0.74, y: h))
                        p.closeSubpath()
                    }
                    .fill(Color(hex: 0xEFECE6))
                    Path { p in
                        p.move(to: CGPoint(x: w * 0.40, y: h))
                        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.52))
                        p.addLine(to: CGPoint(x: w, y: h))
                        p.closeSubpath()
                    }
                    .fill(Color(hex: 0xF7F5F0))
                }
            case .headphones:
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x383430), Color(hex: 0x22201E)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Circle()
                        .fill(Color.white.opacity(0.07))
                        .frame(width: minDim * 0.56, height: minDim * 0.56)
                    Image(systemName: "headphones")
                        .font(.system(size: minDim * 0.32, weight: .regular))
                        .foregroundStyle(Color(hex: 0xF2EFE9))
                        .accessibilityHidden(true)
                }
            case .camera:
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x3B3632), Color(hex: 0x201E1C)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    let bodyW = minDim * 0.58
                    let bodyH = bodyW * 0.60
                    let bodyRadius = bodyW * 0.12
                    RoundedRectangle(cornerRadius: bodyRadius, style: .continuous)
                        .fill(Color(hex: 0xECE8E0))
                        .frame(width: bodyW, height: bodyH)
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(Color(hex: 0x242220))
                                .frame(height: bodyH * 0.68)
                                .overlay {
                                    let lensSize = bodyH * 0.52
                                    Circle()
                                        .fill(Color(hex: 0x3D3935))
                                        .frame(width: lensSize, height: lensSize)
                                        .overlay(Circle().strokeBorder(Color(hex: 0xECE8E0), lineWidth: max(1.5, lensSize * 0.09)))
                                }
                        }
                        .overlay(alignment: .topTrailing) {
                            Circle()
                                .fill(YoyuColor.violetControl)
                                .frame(width: max(4, bodyW * 0.06), height: max(4, bodyW * 0.06))
                                .padding(max(4, bodyW * 0.07))
                        }
                        .clipShape(RoundedRectangle(cornerRadius: bodyRadius, style: .continuous))
                }
            case .keyboard:
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x3A3530), Color(hex: 0x211F1D)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    let kbW = minDim * 0.68
                    let kbH = kbW * 0.44
                    let pad = max(4, kbW * 0.06)
                    let keySpacing = max(2, kbW * 0.04)
                    RoundedRectangle(cornerRadius: kbH * 0.22, style: .continuous)
                        .fill(Color(hex: 0x2C2926))
                        .frame(width: kbW, height: kbH)
                        .overlay {
                            VStack(spacing: keySpacing) {
                                HStack(spacing: keySpacing) {
                                    ForEach(0..<4, id: \.self) { _ in
                                        RoundedRectangle(cornerRadius: 2.5)
                                            .fill(Color(hex: 0xF0ECE4).opacity(0.88))
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    }
                                }
                                HStack(spacing: keySpacing) {
                                    RoundedRectangle(cornerRadius: 2.5)
                                        .fill(YoyuColor.violetControl)
                                        .frame(width: kbW * 0.16)
                                    RoundedRectangle(cornerRadius: 2.5)
                                        .fill(Color(hex: 0xF0ECE4).opacity(0.78))
                                        .frame(maxWidth: .infinity)
                                    RoundedRectangle(cornerRadius: 2.5)
                                        .fill(Color(hex: 0xF0ECE4).opacity(0.88))
                                        .frame(width: kbW * 0.16)
                                }
                            }
                            .padding(pad)
                        }
                }
            case .racket, .generic:
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x4A433C), Color(hex: 0x7E6B5E)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Circle()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: minDim * 0.50, height: minDim * 0.50)
                    Image(systemName: theme == .racket ? "figure.tennis" : "sparkles")
                        .font(.system(size: minDim * 0.28, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.92))
                        .accessibilityHidden(true)
                }
            }
        }
    }
}
