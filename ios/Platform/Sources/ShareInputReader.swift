import Foundation
import UniformTypeIdentifiers

/// 공유 시트가 넘긴 첨부를 읽은 결과.
public struct ShareReadResult: Equatable, Sendable {
    public let inputs: [ShareInput]
    /// 받지 않는 형식이거나 읽다가 실패해 빠진 첨부가 있는지(MOB-003 규칙 10).
    public let hasUnreadable: Bool

    public init(inputs: [ShareInput], hasUnreadable: Bool) {
        self.inputs = inputs
        self.hasUnreadable = hasUnreadable
    }
}

/// 공유 시트가 넘긴 첨부를 `ShareInput`으로 읽는다(#216). 링크·글과 COM-004의 파일 8종을 받는다.
@MainActor
public enum ShareInputReader {
    private enum Attachment {
        case input(ShareInput)
        /// 빈 글. 저장할 것이 없을 뿐 읽지 못한 것은 아니다.
        case empty
        case unreadable
    }

    /// - Parameter staging: 파일 첨부를 복사해 둘 폴더(앱 그룹 안). 파일은 메모리에 올리지 않는다(U13-A-03).
    public static func read(_ items: [NSExtensionItem], staging: URL) async -> ShareReadResult {
        var inputs: [ShareInput] = []
        var hasUnreadable = false
        for provider in items.flatMap({ $0.attachments ?? [] }) {
            switch await read(provider, staging: staging) {
            case .input(let input): inputs.append(input)
            case .empty: break
            case .unreadable: hasUnreadable = true
            }
        }
        return ShareReadResult(inputs: inputs, hasUnreadable: hasUnreadable)
    }

    private static func read(_ provider: NSItemProvider, staging: URL) async -> Attachment {
        let registered = provider.registeredTypeIdentifiers.compactMap { UTType($0) }
        if let type = ShareFileFormat.binaryType(in: registered) {
            return await file(provider, type: type, staging: staging)
        }
        // 디스크의 파일은 `public.url`도 함께 알리므로 파일이 아닐 때만 웹 주소로 본다.
        let isFile = registered.contains(.fileURL)
        if !isFile, registered.contains(where: { $0.conforms(to: .url) }), let url = await webURL(provider) {
            return .input(.link(url))
        }
        guard let type = ShareFileFormat.textType(in: registered) else { return .unreadable }
        // md는 파일 이름으로 구분하므로 글로 풀지 않는다(COM-004 규칙 2).
        if !isFile, type != ShareFileFormat.markdown, let text = await string(provider, type: type) {
            return textInput(text)
        }
        return await file(provider, type: type, staging: staging)
    }

    private static func webURL(_ provider: NSItemProvider) async -> URL? {
        await url(provider, type: .url).flatMap { isWeb($0) ? $0 : nil }
    }

    private static func url(_ provider: NSItemProvider, type: UTType) async -> URL? {
        if let url = await item(provider, type: type, convert: { $0 as? URL }) { return url }
        // 앱에 따라 주소를 `URL`이 아닌 바이트로 넘긴다.
        return await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }

    private static func string(_ provider: NSItemProvider, type: UTType) async -> String? {
        await item(provider, type: type) { item in
            (item as? String) ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
        }
    }

    /// 완료 처리기 판을 쓴다. async 판 `loadItem`은 확장에서 돌아오지 않았다(시뮬레이터 Safari 공유).
    private static func item<Value: Sendable>(
        _ provider: NSItemProvider, type: UTType, convert: @escaping @Sendable (Any?) -> Value?
    ) async -> Value? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
                continuation.resume(returning: convert(item))
            }
        }
    }

    /// 글 전체가 웹 주소 하나면 링크로 본다.
    private static func textInput(_ raw: String) -> Attachment {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        if let url = URL(string: trimmed), isWeb(url), url.host != nil { return .input(.link(url)) }
        return .input(.text(trimmed))
    }

    private static func isWeb(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased())
    }

    private static func file(_ provider: NSItemProvider, type: UTType, staging: URL) async -> Attachment {
        // 넘겨받은 임시 파일은 처리기가 끝나면 지워지므로 그 안에서 복사한다.
        let staged: URL? = await withCheckedContinuation { continuation in
            _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
                continuation.resume(returning: url.flatMap { copy($0, into: staging) })
            }
        }
        guard let staged else { return .unreadable }
        return .input(.file(staged, fileName: fileName(await originalName(provider), type: type)))
    }

    /// 임시 파일 이름은 `PNG image.png` 같은 형식 설명이라 쓰지 않는다. 이름을 안 알려 주면 원래 파일 주소에서 얻는다.
    private static func originalName(_ provider: NSItemProvider) async -> String? {
        if let name = provider.suggestedName { return name }
        guard provider.registeredTypeIdentifiers.contains(UTType.fileURL.identifier) else { return nil }
        return await url(provider, type: .fileURL)?.lastPathComponent
    }

    /// 서버가 md·txt를 이름으로 가르므로, 이름에 아는 확장자가 없으면 형식의 확장자를 붙인다.
    static func fileName(_ suggested: String?, type: UTType) -> String {
        let base = suggested ?? (type.conforms(to: .image) ? "image" : "document")
        let isKnown = UTType(filenameExtension: (base as NSString).pathExtension)?.isDeclared ?? false
        guard !isKnown, let fileExtension = type.preferredFilenameExtension else { return base }
        return "\(base).\(fileExtension)"
    }

    private nonisolated static func copy(_ source: URL, into staging: URL) -> URL? {
        let target = staging.appendingPathComponent(UUID().uuidString)
        do {
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: source, to: target)
            return target
        } catch {
            return nil
        }
    }
}
