import Foundation
import GrepMacPlatform
import UniformTypeIdentifiers

/// 두더지에 놓은 것을 `DroppedThing`으로 읽는다. 파일 → 링크 → 글 차례로 본다.
@MainActor
enum MoleDrop {
    static let types: [UTType] = [.fileURL, .url, .plainText]

    static func things(from providers: [NSItemProvider]) async -> [DroppedThing] {
        var things: [DroppedThing] = []
        for provider in providers {
            if let thing = await thing(from: provider) { things.append(thing) }
        }
        return things
    }

    private static func thing(from provider: NSItemProvider) async -> DroppedThing? {
        if provider.canLoadObject(ofClass: URL.self), let url = try? await provider.loadURL() {
            return url.isFileURL ? .file(url) : .link(url.absoluteString)
        }
        if provider.canLoadObject(ofClass: String.self), let text = try? await provider.loadString() {
            return .text(text)
        }
        return nil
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
