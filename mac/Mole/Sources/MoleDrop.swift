import FeatureDesktop
import Foundation
import GrepMacPlatform
import UniformTypeIdentifiers

/// 두더지에 놓은 것을 `DroppedThing`으로 읽어 저장에 넘긴다. 파일 → 링크 → 글 차례로 본다.
@MainActor
enum MoleDrop {
    static let types: [UTType] = [.fileURL, .url, .plainText]

    /// 놓은 것을 저장하고 두더지에 알릴 소식으로 바꾼다. 앞 20개만 읽어 넘기고 나머지는 수만 센다(DSK-002 규칙 13).
    static func save(_ providers: [NSItemProvider], with saveDropped: ([DroppedThing]) async -> MoleDropResult?) async -> MoleEvent {
        let kept = Array(providers.prefix(MoleLogic.maxDropItems))
        let things = await things(from: kept)
        // 놓은 것을 하나도 받지 못하면 `읽지 못함`(DSK-002 규칙 12).
        guard !things.isEmpty else { return .dropFinished(MoleDropResult(failures: [.unreadable])) }
        guard let result = await saveDropped(things) else { return .dropUnavailable }
        return .dropFinished(result, skipped: providers.count - kept.count)
    }

    /// 놓은 것마다 하나씩 돌려준다. 읽지 못한 것도 빼지 않고 `.unreadable`로 남겨 결과에 실패 줄로 보인다(U9-A-04).
    private static func things(from providers: [NSItemProvider]) async -> [DroppedThing] {
        var things: [DroppedThing] = []
        for provider in providers {
            things.append(await thing(from: provider))
        }
        return things
    }

    private static func thing(from provider: NSItemProvider) async -> DroppedThing {
        if provider.canLoadObject(ofClass: URL.self), let url = try? await provider.loadURL() {
            return url.isFileURL ? .file(url) : .link(url.absoluteString)
        }
        if provider.canLoadObject(ofClass: String.self), let text = try? await provider.loadString() {
            return .text(text)
        }
        return .unreadable(name: provider.suggestedName ?? "")
    }
}

@MainActor
private extension NSItemProvider {
    func loadURL() async throws -> URL? {
        try await withCheckedThrowingContinuation { continuation in
            _ = loadObject(ofClass: URL.self) { url, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: url) }
            }
        }
    }

    func loadString() async throws -> String? {
        try await withCheckedThrowingContinuation { continuation in
            _ = loadObject(ofClass: String.self) { text, error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume(returning: text) }
            }
        }
    }
}
