import FeatureDesktop
import Foundation
import GrepCore
import ItemDomain
import GrepPlatform

/// 두더지에 놓은 것 하나.
public enum DroppedThing: Equatable, Sendable {
    case file(URL)
    case link(String)
    case text(String)
}

/// 놓은 것을 core `SaveRepository` 여러 건 저장으로 하나씩 저장하고 결과를 `MoleDropResult` 하나로 받는다(DSK-002, #336).
/// 요청과 합치기는 core가 한다(#196 규칙). 여기서는 놓은 것을 저장 요청으로 바꾸고 파일 바이트를 올리기만 한다.
@MainActor
public final class MacDropSaver {
    private let saveRepository: any SaveRepository
    private let accessToken: @MainActor () async -> String?
    private let uploader: any ShareFileUploading

    public init(
        saveRepository: any SaveRepository,
        accessToken: @escaping @MainActor () async -> String?,
        uploader: any ShareFileUploading
    ) {
        self.saveRepository = saveRepository
        self.accessToken = accessToken
        self.uploader = uploader
    }

    /// 로그인 전이거나 세션이 끝났으면 nil(→ `dropUnavailable`). 하나가 실패해도 나머지는 저장한다.
    public func save(_ things: [DroppedThing]) async -> MoleDropResult? {
        guard let token = await accessToken() else { return nil }
        let outcome = await saveRepository.save(things.map(item), accessToken: token, each: { _, _ in true })
        switch outcome {
        case .finished(let tally): return tally
        case .sessionExpired, .cancelled: return nil
        }
    }

    private func item(_ thing: DroppedThing) -> SaveBatchItem {
        switch thing {
        case .link(let url):
            return .save(.link(url: url))
        case .text(let text):
            return .save(LinkText.asLink(text).map { .link(url: $0) } ?? .text(text))
        case .file(let url):
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return .file(name: url.lastPathComponent, size: size) { [uploader] uploadURL in
                await uploader.upload(fileAt: url, to: uploadURL) ? .uploaded : .failed(.disconnected)
            }
        }
    }
}
