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
    /// 기기에서 읽기에 실패한 것. 이름을 모르면 빈 문자열(U9-A-04).
    case unreadable(name: String)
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
    /// 폴더·권한 없는 파일·읽지 못한 것은 저장하지 않고 `읽지 못함`으로 결과에 더한다(DSK-002, U9-A-03·04).
    public func save(_ things: [DroppedThing]) async -> MoleDropResult? {
        let readable = things.compactMap(item)
        let unreadableNames = things.compactMap(unreadableName)
        var tally = MoleDropResult()
        if !readable.isEmpty {
            guard let token = await accessToken() else { return nil }
            switch await saveRepository.save(readable, accessToken: token, each: { _, _ in true }) {
            case .finished(let saved): tally = saved
            case .sessionExpired, .cancelled: return nil
            }
        }
        for name in unreadableNames {
            tally.addFailure(.unreadable, fileName: name)
        }
        return tally
    }

    private func item(_ thing: DroppedThing) -> SaveBatchItem? {
        switch thing {
        case .link(let url):
            return .save(.link(url: url))
        case .text(let text):
            return .save(LinkText.asLink(text).map { .link(url: $0) } ?? .text(text))
        case .file(let url):
            guard let size = Self.readableFileSize(url) else { return nil }
            return .file(name: url.lastPathComponent, size: size) { [uploader] uploadURL in
                await uploader.upload(fileAt: url, to: uploadURL) ? .uploaded : .failed(.disconnected)
            }
        case .unreadable:
            return nil
        }
    }

    private func unreadableName(_ thing: DroppedThing) -> String? {
        switch thing {
        case .unreadable(let name): name
        case .file(let url): Self.readableFileSize(url) == nil ? url.lastPathComponent : nil
        case .link, .text: nil
        }
    }

    /// 읽을 수 있는 보통 파일이면 크기. 폴더, 권한 없는 파일, 크기를 못 읽는 파일은 nil이다.
    /// 크기를 0으로 두면 크기 사전 검사를 그냥 통과해 버린다(U9-A-03).
    static func readableFileSize(_ url: URL) -> Int? {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isReadableKey, .fileSizeKey]
        guard let values = try? url.resourceValues(forKeys: keys),
              values.isRegularFile == true, values.isReadable == true
        else { return nil }
        return values.fileSize
    }
}
