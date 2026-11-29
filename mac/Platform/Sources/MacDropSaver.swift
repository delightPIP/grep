import DesktopDomain
import Foundation
import GrepCore
import GrepData
import GrepPlatform

/// 두더지에 놓은 것 하나.
public enum DroppedThing: Equatable, Sendable {
    case file(URL)
    case link(String)
    case text(String)
}

/// 놓은 것을 core `ItemsAPI`로 하나씩 저장하고 결과를 `MoleDropResult` 하나로 합친다(DSK-002).
/// 요청은 core가 만든다(#196 규칙). 파일은 업로드 자리를 받아 올린 뒤 그 자리로 저장한다.
@MainActor
public final class MacDropSaver {
    private let transport: any HTTPTransport
    private let accessToken: @MainActor () async -> String?
    private let uploader: any ShareFileUploading

    public init(
        transport: any HTTPTransport,
        accessToken: @escaping @MainActor () async -> String?,
        uploader: any ShareFileUploading
    ) {
        self.transport = transport
        self.accessToken = accessToken
        self.uploader = uploader
    }

    /// 로그인 전이거나 세션이 끝났으면 nil(→ `dropUnavailable`). 하나가 실패해도 나머지는 저장한다.
    public func save(_ things: [DroppedThing]) async -> MoleDropResult? {
        guard let token = await accessToken() else { return nil }
        var tally = Tally()
        for thing in things {
            guard let outcome = await save(thing, token: token) else { return nil }
            tally.add(outcome)
        }
        return tally.result
    }

    /// nil이면 세션이 끝났다.
    private func save(_ thing: DroppedThing, token: String) async -> ItemsAPI.SaveOutcome? {
        let request: ItemsAPI.SaveRequest
        switch thing {
        case .link(let url):
            request = .link(url: url)
        case .text(let text):
            request = LinkText.asLink(text).map { .link(url: $0) } ?? .text(text)
        case .file(let url):
            switch await upload(url, token: token) {
            case .uploaded(let uploadID): request = .file(uploadID: uploadID)
            case .failed(let failure): return .failed(failure)
            case .sessionExpired: return nil
            }
        }
        let outcome = await ItemsAPI.save(request, transport: transport, accessToken: token, idempotencyKey: UUID())
        if case .sessionExpired = outcome { return nil }
        return outcome
    }

    private enum Upload {
        case uploaded(String)
        case failed(SaveFailure)
        case sessionExpired
    }

    private func upload(_ url: URL, token: String) async -> Upload {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        switch await ItemsAPI.createUpload(fileName: url.lastPathComponent, size: size, transport: transport, accessToken: token) {
        case .created(let uploadID, let uploadURL):
            return await uploader.upload(fileAt: url, to: uploadURL) ? .uploaded(uploadID) : .failed(.disconnected)
        case .sessionExpired:
            return .sessionExpired
        case .failed(let failure):
            return .failed(failure)
        case .cancelled:
            return .failed(.serverError)
        }
    }
}

/// 저장 결과 세기.
private struct Tally {
    private var saved = 0
    private var already = 0
    private var inTrash = 0
    private var alreadyNumbers: [Int] = []
    private var failures: [SaveFailure] = []

    mutating func add(_ outcome: ItemsAPI.SaveOutcome) {
        switch outcome {
        case .saved: saved += 1
        case .duplicate(let item):
            already += 1
            alreadyNumbers.append(item.number)
        case .inTrash: inTrash += 1
        case .failed(let failure): failures.append(failure)
        case .cancelled: failures.append(.serverError)
        case .sessionExpired: break
        }
    }

    var result: MoleDropResult {
        MoleDropResult(saved: saved, already: already, inTrash: inTrash, alreadyNumbers: alreadyNumbers, failures: failures)
    }
}
