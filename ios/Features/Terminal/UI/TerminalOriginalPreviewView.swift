import PDFKit
import SwiftUI

#if os(iOS)
import UIKit
private typealias PlatformImage = UIImage
private extension Image {
    init(platformImage: PlatformImage) { self.init(uiImage: platformImage) }
}
#else
import AppKit
private typealias PlatformImage = NSImage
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
                AsyncImage(url: terminalWebURL(url)) { phase in
                    switch phase {
                    case .success(let image): framed(image.resizable())
                    case .failure: failedLine
                    case .empty: loading
                    @unknown default: failedLine
                    }
                }
            case .pdfFirstPage(let url):
                TerminalPDFFirstPageView(url: terminalWebURL(url), maxHeight: Self.maxHeight) { image in
                    framed(Image(platformImage: image).resizable())
                } failed: {
                    failedLine
                } loading: {
                    loading
                }
            }
        }
        .accessibilityLabel("\(title) 미리보기")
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

/// 원본 PDF를 받아 첫 쪽을 그림으로 그린다. 서버에 PDF 첫 쪽 그림이 없어서다(api `previewUrl` 설명).
private struct TerminalPDFFirstPageView<Content: View, Failed: View, Loading: View>: View {
    let url: URL?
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
        guard let url else {
            phase = .failed
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let side = maxHeight * 2
            guard let page = PDFDocument(data: data)?.page(at: 0) else {
                phase = .failed
                return
            }
            phase = .loaded(page.thumbnail(of: CGSize(width: side, height: side), for: .mediaBox))
        } catch {
            phase = .failed
        }
    }
}
