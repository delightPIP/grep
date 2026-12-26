import CommonData
import ItemDomain

/// `SaveRepository`를 서버 자료로 채운다.
@MainActor
public final class SaveRepositoryImpl: SaveRepository {
    private let remote: any SaveRemoteDataSource
    private let keys: any SaveKeySource

    /// [keys]는 여러 건 저장에서 건마다 붙일 키를 만든다.
    public init(remote: any SaveRemoteDataSource, keys: any SaveKeySource) {
        self.remote = remote
        self.keys = keys
    }

    public func save(_ request: SaveRequest, idempotencyKey: String) async -> SaveOutcome {
        await Self.save(request, idempotencyKey: idempotencyKey, to: remote)
    }

    public func createUpload(fileName: String, size: Int) async -> UploadSlotOutcome {
        await Self.createUpload(fileName: fileName, size: size, to: remote)
    }

    /// 토큰은 한 번만 받아 묶음 전체에 쓴다. 건마다 받으면 보내는 사이 바뀐 계정에 나머지를 저장할 수 있다.
    /// 터미널 놓기와 맥 두더지 놓기가 함께 쓴다. 파일을 올리는 방법만 플랫폼마다 다르다(#336).
    public func save(
        _ items: [SaveBatchItem],
        each: @MainActor (_ index: Int, _ outcome: SaveOutcome) -> Bool
    ) async -> SaveBatchOutcome {
        let account: any SaveRemoteDataSource
        do {
            account = try await remote.pinnedToCurrentAccount()
        } catch {
            return error == .cancelled ? .cancelled : .sessionExpired
        }
        var tally = SaveTally()
        for (index, item) in items.enumerated() {
            let outcome = await save(item, to: account)
            if case .sessionExpired = outcome { return .sessionExpired }
            guard each(index, outcome), !Task.isCancelled else { return .cancelled }
            let fileName: String? = if case .file(let name, _, _) = item { name } else { nil }
            tally.add(outcome, fileName: fileName)
        }
        return .finished(tally)
    }

    private func save(_ item: SaveBatchItem, to account: any SaveRemoteDataSource) async -> SaveOutcome {
        switch item {
        case .save(let request):
            await Self.save(request, idempotencyKey: keys.makeKey(), to: account)
        case .file(let name, let size, let upload):
            await saveFile(name: name, size: size, upload: upload, to: account)
        }
    }

    /// 업로드 자리 받기 → 서명 URL로 올리기 → `file`로 저장(COM-004).
    private func saveFile(
        name: String, size: Int, upload: SaveBatchItem.Upload, to account: any SaveRemoteDataSource
    ) async -> SaveOutcome {
        let uploadID: String
        switch await Self.createUpload(fileName: name, size: size, to: account) {
        case .created(let id, let url):
            switch await upload(url) {
            case .uploaded: uploadID = id
            case .failed(let reason): return .failed(reason)
            case .cancelled: return .cancelled
            }
        case .sessionExpired: return .sessionExpired
        case .failed(let reason): return .failed(reason)
        case .cancelled: return .cancelled
        }
        guard !Task.isCancelled else { return .cancelled }
        return await Self.save(.file(uploadID: uploadID), idempotencyKey: keys.makeKey(), to: account)
    }

    private static func save(
        _ request: SaveRequest, idempotencyKey: String, to remote: any SaveRemoteDataSource
    ) async -> SaveOutcome {
        do {
            return try await remote.save(SaveRequestDTO(request), idempotencyKey: idempotencyKey).toDomain()
        } catch {
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { _ in .failed(SaveFailure(error)) }
        }
    }

    private static func createUpload(
        fileName: String, size: Int, to remote: any SaveRemoteDataSource
    ) async -> UploadSlotOutcome {
        do {
            let slot = try await remote.createUpload(UploadRequestDTO(fileName: fileName, size: size))
            return .created(uploadID: slot.uploadId, uploadURL: slot.uploadUrl)
        } catch {
            return error.outcome(expired: .sessionExpired, cancelled: .cancelled) { _ in .failed(SaveFailure(error)) }
        }
    }
}

private extension SaveFailure {
    static let textTooLargeCode = "text_too_large"

    /// 파일 크기·형식 거절(COM-004)과 글 크기 거절(COM-005)만 이유를 살리고 나머지 거절은 `서버 오류`다.
    init(_ error: RemoteDataSourceError) {
        switch error {
        case .unreachable:
            self = .disconnected
        case .timedOut:
            self = .timedOut
        case .rejected(.tooLarge, let body):
            self = Self.tooLarge(body) ?? .serverError
        case .rejected(.unsupportedFormat, let body):
            self = body.fileExtension.map { .unsupportedFormat(fileExtension: $0) } ?? .serverError
        case .cancelled, .loginUnavailable, .sessionExpired, .rejected, .invalidResponse:
            self = .serverError
        }
    }

    private static func tooLarge(_ body: ErrorDTO) -> SaveFailure? {
        guard let bytes = body.bytes else { return nil }
        if body.code == textTooLargeCode {
            return .textTooLarge(bytes: bytes, limitMegabytes: ContentLimits.textMegabytes)
        }
        return body.fileName.map { .tooLarge(fileName: $0, bytes: bytes) }
    }
}
