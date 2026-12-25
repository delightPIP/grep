import AuthInfrastructure
import FileInfrastructure
import Foundation
import ItemDomain

// 다른 앱의 공유로 받은 자료 저장(#220, ADR-AND-001). WorkManager 작업자가 한 건씩 부른다.
// 요청과 응답 해석은 core `SaveRepository`가 하고, 같은 링크 판정(COM-001)·형식 판정(COM-004)은 서버가 한다.

/// 공유로 받은 것 한 건. 파일은 작업자가 앱 캐시에 복사해 `FilePort`에 등록한 이름표(`id`)로 넘긴다.
public enum ShareSaveRequest: Equatable, Sendable {
    case link(String)
    case text(String)
    case file(id: String, name: String, size: Int)
}

public enum ShareSaveOutcome: Equatable, Sendable {
    case saved(ItemSummary)
    case duplicate(ItemSummary)
    case inTrash(ItemSummary)
    /// 앱에 로그인하지 않았다. 저장하지 않고 앱 로그인으로 안내한다(ADR-AND-001 결정 3).
    case notSignedIn
    case sessionExpired
    /// 연결 끊김·응답 없음·서버 오류. 대기열이 망이 붙은 뒤 다시 올린다.
    case retryable(SaveFailure)
    /// 다시 올려도 같은 실패(받지 않는 형식, 크기 넘음, 파일 없음).
    case failed(SaveFailure)
    case cancelled
}

@MainActor
public final class ShareSaver {
    private let authService: any AuthService
    private let saveRepository: any SaveRepository
    private let files: any FilePort

    public init(authService: any AuthService, saveRepository: any SaveRepository, files: any FilePort) {
        self.authService = authService
        self.saveRepository = saveRepository
        self.files = files
    }

    /// `idempotencyKey`는 대기열에 넣을 때 한 번 만든 값이다. 다시 올려도 같은 키라 서버가 두 번 저장하지 않는다.
    public func save(_ request: ShareSaveRequest, idempotencyKey: UUID) async -> ShareSaveOutcome {
        guard let token = try? await authService.accessToken() else { return .notSignedIn }
        let save: SaveRequest
        switch request {
        case .link(let url):
            save = .link(url: url)
        case .text(let text):
            save = .text(text)
        case .file(let id, let name, let size):
            switch await upload(fileID: id, name: name, size: size, accessToken: token) {
            case .uploaded(let uploadID): save = .file(uploadID: uploadID)
            case .stopped(let outcome): return outcome
            }
        }
        let outcome = await saveRepository.save(save, idempotencyKey: idempotencyKey.uuidString, accessToken: token)
        return Self.outcome(of: outcome)
    }

    private enum UploadStep {
        case uploaded(String)
        case stopped(ShareSaveOutcome)
    }

    /// 업로드 자리 받기 → 서명 URL로 올리기(터미널 파일 저장과 같은 차례).
    private func upload(fileID: String, name: String, size: Int, accessToken: String) async -> UploadStep {
        switch await saveRepository.createUpload(fileName: name, size: size, accessToken: accessToken) {
        case .created(let uploadID, let uploadURL):
            do {
                try await files.upload(fileID, to: uploadURL)
            } catch {
                return .stopped(Self.outcome(of: error))
            }
            return .uploaded(uploadID)
        case .sessionExpired: return .stopped(.sessionExpired)
        case .failed(let reason): return .stopped(Self.outcome(of: reason))
        case .cancelled: return .stopped(.cancelled)
        }
    }

    static func outcome(of save: SaveOutcome) -> ShareSaveOutcome {
        switch save {
        case .saved(let item): .saved(item)
        case .duplicate(let item): .duplicate(item)
        case .inTrash(let item): .inTrash(item)
        case .sessionExpired: .sessionExpired
        case .failed(let reason): outcome(of: reason)
        case .cancelled: .cancelled
        }
    }

    /// 다시 올리면 될 실패인지는 core `ShareQueueRules`가 정한다(MOB-003 규칙 3·6).
    static func outcome(of reason: SaveFailure) -> ShareSaveOutcome {
        ShareQueueRules.isRetryable(reason) ? .retryable(reason) : .failed(reason)
    }

    static func outcome(of error: FileUploadError) -> ShareSaveOutcome {
        switch error {
        case .cancelled: .cancelled
        case .unreachable: .retryable(.disconnected)
        case .timedOut: .retryable(.timedOut)
        case .rejected: .retryable(.serverError)
        case .missingFile: .failed(.serverError)
        }
    }
}

/// 결과를 Kotlin 작업자가 읽는 JSON으로 바꾼다.
/// `{"result":"saved"|"duplicate"|"inTrash"|"notSignedIn"|"sessionExpired"|"retry"|"failed"|"cancelled", ...}`
/// 자료가 있으면 `number`·`title`·`kind`·`status`, 실패면 `reason`(`disconnected`·`timedOut`·`serverError`·`unsupportedFormat`·`tooLarge`·`textTooLarge`·`unreadable`).
public enum ShareSaveEncoder {
    public static func encode(_ outcome: ShareSaveOutcome) -> String {
        let object: [String: Any]
        switch outcome {
        case .saved(let item): object = itemFields("saved", item)
        case .duplicate(let item): object = itemFields("duplicate", item)
        case .inTrash(let item): object = itemFields("inTrash", item)
        case .notSignedIn: object = ["result": "notSignedIn"]
        case .sessionExpired: object = ["result": "sessionExpired"]
        case .retryable(let reason): object = failureFields("retry", reason)
        case .failed(let reason): object = failureFields("failed", reason)
        case .cancelled: object = ["result": "cancelled"]
        }
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return #"{"reason":"serverError","result":"retry"}"#
        }
        return json
    }

    private static func itemFields(_ result: String, _ item: ItemSummary) -> [String: Any] {
        ["result": result, "number": item.number, "title": item.title, "kind": item.kind.rawValue, "status": item.status.rawValue]
    }

    /// 실패 이유와 COM-004 문구에 쓰는 값(`20MB 넘음 (<파일 이름> · <크기>)`, `받지 않는 형식 (.<확장자>)`).
    private static func failureFields(_ result: String, _ reason: SaveFailure) -> [String: Any] {
        var fields: [String: Any] = ["result": result, "reason": name(of: reason)]
        switch reason {
        case .tooLarge(let fileName, let bytes):
            fields["fileName"] = fileName
            fields["bytes"] = bytes
        case .unsupportedFormat(let fileExtension):
            fields["fileExtension"] = fileExtension
        case .textTooLarge(let bytes, _):
            fields["bytes"] = bytes
        case .disconnected, .timedOut, .serverError, .unreadable:
            break
        }
        return fields
    }

    private static func name(of reason: SaveFailure) -> String {
        switch reason {
        case .disconnected: "disconnected"
        case .timedOut: "timedOut"
        case .serverError: "serverError"
        case .unsupportedFormat: "unsupportedFormat"
        case .tooLarge: "tooLarge"
        case .textTooLarge: "textTooLarge"
        case .unreadable: "unreadable"
        }
    }
}
