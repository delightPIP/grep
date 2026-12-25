import UniformTypeIdentifiers

/// 공유로 받는 파일 형식. COM-004 값 표의 8종을 시스템 타입으로 옮긴 것이다(ADR-0031).
/// 공유 시트에 그렙이 보이는 조건(`Project.swift`의 `NSExtensionActivationRule`)도 같은 8종을 쓴다.
enum ShareFileFormat {
    /// 내용이 글이 아닌 형식. 여러 타입을 함께 알리는 앱이 있어 글보다 먼저 본다.
    private static let binary = [
        UTType.png.identifier,
        UTType.jpeg.identifier,
        UTType.webP.identifier,
        UTType.heic.identifier,
        UTType.pdf.identifier,
        "org.openxmlformats.wordprocessingml.document",
    ].compactMap { UTType($0) }

    static let markdown = UTType("net.daringfireball.markdown")

    /// 이미지 4종·PDF·docx로 읽을 등록 타입. 등록한 순서가 원본에 가까운 순서라 앞의 것을 쓴다.
    static func binaryType(in registered: [UTType]) -> UTType? {
        if let known = registered.first(where: { type in binary.contains { type.conforms(to: $0) } }) { return known }
        // 화면 캡처 편집처럼 형식을 밝히지 않은 이미지는 받아서 서버 판정에 맡긴다(COM-004 규칙 2).
        return registered.first { $0 == .image }
    }

    /// md·txt로 읽을 등록 타입.
    static func textType(in registered: [UTType]) -> UTType? {
        registered.first { $0.conforms(to: .plainText) }
    }
}
