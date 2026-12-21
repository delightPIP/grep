@testable import FeatureTerminalUI
import Testing
import UIKit

/// 원본 미리보기는 원본 크기로 풀지 않고 긴 변을 상한까지만 줄여 푼다(U10-A-08).
struct TerminalPreviewDecoderTests {
    private static func pngData(width: Int, height: Int) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        return renderer.pngData { context in
            UIColor.gray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    @Test func 큰이미지가있을때_미리보기로풀면_긴변이상한을넘지않는지() throws {
        // given
        let data = Self.pngData(width: 3000, height: 1500)

        // when
        let image = try #require(TerminalPreviewDecoder.decode(data, kind: .image, maxPixel: 300))

        // then
        let cgImage = try #require(image.cgImage)
        #expect(max(cgImage.width, cgImage.height) <= 300)
    }

    @Test func 그림이아닌자료일때_미리보기로풀면_nil인지() {
        // when / then
        #expect(TerminalPreviewDecoder.decode(Data("not an image".utf8), kind: .image, maxPixel: 300) == nil)
    }
}
