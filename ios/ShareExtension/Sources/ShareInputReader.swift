import Foundation
import GrepPlatform
import UniformTypeIdentifiers

/// 공유 시트가 넘긴 첨부를 `ShareInput`으로 읽는다(#216: 링크·글·이미지·PDF).
@MainActor
enum ShareInputReader {
    static func read(_ items: [NSExtensionItem]) async -> [ShareInput] {
        var inputs: [ShareInput] = []
        for provider in items.flatMap({ $0.attachments ?? [] }) {
            if let input = await read(provider) { inputs.append(input) }
        }
        return inputs
    }

    private static func read(_ provider: NSItemProvider) async -> ShareInput? {
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            return await file(provider, type: .image, fallbackName: "image")
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
            return await file(provider, type: .pdf, fallbackName: "document.pdf")
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
           let url = await item(provider, type: .url, as: URL.self),
           ["http", "https"].contains(url.scheme?.lowercased())
        {
            return .link(url)
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
           let text = await item(provider, type: .plainText, as: String.self)
        {
            return textInput(text)
        }
        return nil
    }

    /// 완료 처리기 판을 쓴다. async 판 `loadItem`은 확장에서 돌아오지 않았다(시뮬레이터 Safari 공유).
    private static func item<Value: Sendable>(_ provider: NSItemProvider, type: UTType, as _: Value.Type) async -> Value? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
                continuation.resume(returning: item as? Value)
            }
        }
    }

    /// 글 전체가 웹 주소 하나면 링크로 본다.
    private static func textInput(_ raw: String) -> ShareInput? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let url = URL(string: trimmed), ["http", "https"].contains(url.scheme?.lowercased()), url.host != nil {
            return .link(url)
        }
        return .text(trimmed)
    }

    private static func file(_ provider: NSItemProvider, type: UTType, fallbackName: String) async -> ShareInput? {
        let name = provider.suggestedName.map { name in
            name.contains(".") ? name : "\(name).\(type.preferredFilenameExtension ?? "bin")"
        } ?? fallbackName
        let data: Data? = await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
        return data.map { .file($0, fileName: name) }
    }
}
