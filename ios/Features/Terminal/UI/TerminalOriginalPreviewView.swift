import ImageIO
import PDFKit
import SwiftUI

#if os(iOS)
import UIKit
typealias PlatformImage = UIImage
private extension Image {
    init(platformImage: PlatformImage) { self.init(uiImage: platformImage) }
}
#else
import AppKit
typealias PlatformImage = NSImage
private extension Image {
    init(platformImage: PlatformImage) { self.init(nsImage: platformImage) }
}
#endif

/// 자세히 보기 원본 미리보기(ARC-011 규칙 9). 이미지는 그림, PDF는 첫 쪽 그림.
/// 받지 못하면 그림 칸을 비우지 않고 `미리보기 못 그림` 한 줄을 보인다. 원본은 아래 `원본 열기`로 연다.
struct TerminalOriginalPreviewView: View {
    let preview: TerminalOriginalPreview
    let title: String
    let palette: TerminalPalette

    private static let maxHeight: CGFloat = 240

    var body: some View {
        Group {
            switch preview {
            case .image(let url):
                thumbnail(url: url, kind: .image)
            case .pdfFirstPage(let url):
                thumbnail(url: url, kind: .pdfFirstPage)
            }
        }
        .accessibilityLabel("\(title) 미리보기")
    }

    private func thumbnail(url: String, kind: TerminalPreviewDecoder.Kind) -> some View {
        TerminalRemoteThumbnailView(url: terminalWebURL(url), kind: kind, maxHeight: Self.maxHeight) { image in
            framed(Image(platformImage: image).resizable())
        } failed: {
            failedLine
        } loading: {
            loading
        }
    }

    private func framed(_ image: Image) -> some View {
        image
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: Self.maxHeight, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var loading: some View {
        ProgressView()
            .tint(palette.inkMuted)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }

    private var failedLine: some View {
        Text("미리보기 못 그림")
            .font(.system(size: 13, design: .monospaced))
            .foregroundStyle(palette.inkMuted)
    }
}

/// 원본을 받아 미리보기 크기로만 줄여 그린다. 이미지·PDF 모두 원본 크기로 풀지 않는다(U10-A-08).
/// PDF는 서버에 첫 쪽 그림이 없어 받아서 그린다(api `previewUrl` 설명).
private struct TerminalRemoteThumbnailView<Content: View, Failed: View, Loading: View>: View {
    let url: URL?
    let kind: TerminalPreviewDecoder.Kind
    let maxHeight: CGFloat
    @ViewBuilder let content: (PlatformImage) -> Content
    @ViewBuilder let failed: () -> Failed
    @ViewBuilder let loading: () -> Loading

    private enum Phase {
        case loading
        case loaded(PlatformImage)
        case failed
    }

    @State private var phase = Phase.loading

    var body: some View {
        Group {
            switch phase {
            case .loading: loading()
            case .loaded(let image): content(image)
            case .failed: failed()
            }
        }
        .task(id: url) { await load() }
    }

    private func load() async {
        phase = .loading
        guard let url else {
            phase = .failed
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let maxPixel = Int(maxHeight * TerminalPreviewDecoder.pixelsPerPoint)
            let kind = kind
            // 풀기는 메인 액터 밖에서 한다.
            let image = await Task.detached(priority: .userInitiated) {
                TerminalPreviewDecoder.decode(data, kind: kind, maxPixel: maxPixel)
            }.value
            guard !Task.isCancelled else { return }
            phase = image.map(Phase.loaded) ?? .failed
        } catch {
            phase = .failed
        }
    }
}

/// 받은 원본을 긴 변 `maxPixel` 이하 그림으로 푼다. 읽지 못하면 nil.
enum TerminalPreviewDecoder {
    enum Kind: Sendable {
        case image
        case pdfFirstPage
    }

    /// 미리보기 높이(pt)에 곱하는 픽셀 배율. 3배 화면에서도 흐리지 않을 만큼.
    static let pixelsPerPoint: CGFloat = 3

    static func decode(_ data: Data, kind: Kind, maxPixel: Int) -> PlatformImage? {
        switch kind {
        case .image: decodeImage(data, maxPixel: maxPixel)
        case .pdfFirstPage: decodePDFFirstPage(data, maxPixel: maxPixel)
        }
    }

    private static func decodeImage(_ data: Data, maxPixel: Int) -> PlatformImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        #if os(iOS)
        return UIImage(cgImage: cgImage)
        #else
        return NSImage(cgImage: cgImage, size: CGSize(width: cgImage.width, height: cgImage.height))
        #endif
    }

    private static func decodePDFFirstPage(_ data: Data, maxPixel: Int) -> PlatformImage? {
        guard let page = PDFDocument(data: data)?.page(at: 0) else { return nil }
        let side = CGFloat(maxPixel)
        return page.thumbnail(of: CGSize(width: side, height: side), for: .mediaBox)
    }
}
