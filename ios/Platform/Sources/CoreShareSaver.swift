import Foundation
import GrepCore
import GrepData

/// 서명 URL에 파일을 올리는 포트. 기본 구현은 백그라운드 `URLSession`(`BackgroundShareTransfer`)이다.
@MainActor
public protocol ShareFileUploading: AnyObject {
    /// 올렸으면 true. 실패하면 false(다음에 다시 시도).
    func upload(fileAt url: URL, to uploadURL: String) async -> Bool
}

/// 대기열 한 칸을 core `ItemsAPI`로 저장한다(#204). HTTP 요청은 core가 만든다(#196 규칙).
/// 링크·글은 `POST /items`, 파일은 `POST /uploads` → 서명 URL에 올리기 → `POST /items`(kind file).
@MainActor
public final class CoreShareSaver: ShareSaving {
    private let transport: any HTTPTransport
    private let accessToken: @MainActor () async -> String?
    private let fileDirectory: URL
    private let uploader: any ShareFileUploading
    /// 칸별로 서버가 돌려준 결과(#216 공유 시트가 보인다).
    private var details: [UUID: ShareSavedItem] = [:]
    /// 칸별로 마지막에 실패한 이유(#269 알림).
    private var failures: [UUID: SaveFailure] = [:]

    public init(
        transport: any HTTPTransport,
        accessToken: @escaping @MainActor () async -> String?,
        fileDirectory: URL,
        uploader: any ShareFileUploading
    ) {
        self.transport = transport
        self.accessToken = accessToken
        self.fileDirectory = fileDirectory
        self.uploader = uploader
    }

    /// 이 칸을 저장했을 때 서버가 돌려준 결과. 저장하지 못했으면 nil.
    public func detail(for id: UUID) -> ShareSavedItem? {
        details[id]
    }

    public func failureReason(for id: UUID) -> SaveFailure? {
        failures[id]
    }

    public func save(_ entry: ShareQueueEntry) async -> ShareSaveResult {
        guard let token = await accessToken() else { return .sessionExpired }
        // #267: 다른 계정이 넣은 칸은 이 계정으로 저장하지 않는다(COM-006).
        if let owner = entry.ownerSubject, AccessTokenSubject.read(from: token) != owner { return .rejected }
        switch entry.payload {
        case .link(let url):
            return await save(.link(url: url), entry: entry, token: token)
        case .text(let text):
            return await save(.text(text), entry: entry, token: token)
        case .file(let fileName, let storedFileName, let size):
            return await saveFile(fileName: fileName, storedFileName: storedFileName, size: size, entry: entry, token: token)
        }
    }

    private func saveFile(fileName: String, storedFileName: String, size: Int, entry: ShareQueueEntry, token: String) async -> ShareSaveResult {
        switch await ItemsAPI.createUpload(fileName: fileName, size: size, transport: transport, accessToken: token) {
        case .created(let uploadID, let uploadURL):
            let fileURL = fileDirectory.appendingPathComponent(storedFileName)
            guard await uploader.upload(fileAt: fileURL, to: uploadURL) else { return .retryLater }
            return await save(.file(uploadID: uploadID), entry: entry, token: token)
        case .sessionExpired:
            return .sessionExpired
        case .failed(let failure):
            return record(failure, for: entry)
        case .cancelled:
            return .retryLater
        }
    }

    private func save(_ request: ItemsAPI.SaveRequest, entry: ShareQueueEntry, token: String) async -> ShareSaveResult {
        switch await ItemsAPI.save(request, transport: transport, accessToken: token, idempotencyKey: entry.idempotencyKey) {
        case .saved(let item):
            details[entry.id] = .saved(number: item.number, title: item.title, source: item.source)
            return .done
        case .duplicate(let item):
            details[entry.id] = .duplicate(number: item.number)
            return .done
        case .inTrash(let item):
            details[entry.id] = .inTrash(number: item.number)
            return .done
        case .sessionExpired:
            return .sessionExpired
        case .failed(let failure):
            return record(failure, for: entry)
        case .cancelled:
            return .retryLater
        }
    }

    private func record(_ failure: SaveFailure, for entry: ShareQueueEntry) -> ShareSaveResult {
        failures[entry.id] = failure
        return Self.result(of: failure)
    }

    /// 크기 초과·받지 않는 형식은 다시 보내도 안 되므로 거절로, 나머지는 다시 시도로 둔다.
    private static func result(of failure: SaveFailure) -> ShareSaveResult {
        switch failure {
        case .disconnected, .timedOut, .serverError: .retryLater
        case .unsupportedFormat, .tooLarge: .rejected
        }
    }
}
