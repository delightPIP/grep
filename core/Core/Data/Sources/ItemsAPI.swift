#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

import GrepCore
import GrepDomain

/// 자료 API(api/openapi.yaml `saveItem`). 응답 해석까지만 하고 화면은 모른다.
public enum ItemsAPI {
    public typealias SaveRequest = GrepDomain.SaveRequest

    public typealias UploadOutcome = GrepDomain.UploadSlotOutcome

    public typealias SaveOutcome = GrepDomain.SaveOutcome

    /// `GET /items/lookup` 결과(COM-003 규칙 5).
    public enum LinkLookupOutcome: Equatable {
        /// 휴지통 밖에 같은 링크 자료가 있다.
        case found(number: Int)
        /// 없거나 휴지통에만 있다(404).
        case notFound
        case sessionExpired
        /// 응답 없음, 다른 상태 코드, 계약과 다른 본문.
        case failed
        case cancelled
    }

    private struct LinkLookupBody: Decodable {
        let number: Int
    }

    private static let path = "/items"
    private static let lookupPath = "/items/lookup"
    private static let okStatus = 200
    private static let notFoundStatus = 404
    private static let uploadsPath = "/uploads"
    private static let unauthorizedStatus = 401
    private static let tooLargeStatus = 413
    private static let textTooLargeCode = "text_too_large"
    private static let unsupportedFormatStatus = 415
    private static let successStatuses = 200..<300
    private static let sessionExpiredCode = "session_expired"

    private struct SaveBody: Encodable {
        public let kind: String
        public let url: String?
        public let text: String?
        public let uploadId: String?
    }

    private struct CreateUploadBody: Encodable {
        public let fileName: String
        public let size: Int
    }

    private struct UploadBody: Decodable {
        public let uploadId: String
        public let uploadUrl: String
    }

    private struct SaveResultBody: Decodable {
        public enum Result: String, Decodable {
            case saved
            case duplicate
            case inTrash
        }

        public let result: Result
        public let item: ItemSummary
    }

    /// api/openapi.yaml `Error`. 413은 `fileName`·`bytes`, 415는 `fileExtension`을 함께 준다.
    private struct ErrorBody: Decodable {
        public let code: String
        public let fileName: String?
        public let bytes: Int?
        public let fileExtension: String?
    }

    @MainActor
    public static func save(
        _ save: SaveRequest,
        transport: any HTTPTransport,
        accessToken: String,
        idempotencyKey: UUID
    ) async -> SaveOutcome {
        await Self.save(save, transport: transport, accessToken: accessToken, idempotencyKey: idempotencyKey.uuidString)
    }

    /// [idempotencyKey]는 소문자로 바꿔 보낸다.
    @MainActor
    public static func save(
        _ save: SaveRequest,
        transport: any HTTPTransport,
        accessToken: String,
        idempotencyKey: String
    ) async -> SaveOutcome {
        let headers = ["Idempotency-Key": idempotencyKey.lowercased()]
        switch await post(path, body: saveBody(save), headers: headers, transport: transport, accessToken: accessToken) {
        case .success(let response): return outcome(of: response)
        case .failure(.cancelled): return .cancelled
        case .failure(let error): return .failed(failure(of: error))
        }
    }

    /// 이미 저장한 링크인지 찾는다(api/openapi.yaml `lookupLink`). 같은 링크인지는 서버가 COM-001 정규화로 본다.
    @MainActor
    public static func lookupLink(
        _ link: String,
        transport: any HTTPTransport,
        accessToken: String
    ) async -> LinkLookupOutcome {
        let request = HTTPRequest(
            method: .get,
            path: "\(lookupPath)?link=\(BrowseAPI.percentEncoded(link))",
            headers: ["Authorization": "Bearer \(accessToken)"]
        )
        let response: HTTPResponse
        do {
            response = try await transport.send(request)
        } catch {
            return error == .cancelled ? .cancelled : .failed
        }
        if isSessionExpired(response) { return .sessionExpired }
        switch response.status {
        case okStatus:
            guard let body = decode(LinkLookupBody.self, from: response.body) else { return .failed }
            return .found(number: body.number)
        case notFoundStatus:
            return .notFound
        default:
            return .failed
        }
    }

    /// 파일 업로드 자리를 받는다. 여기서는 크기만 거른다(형식은 저장 때 판정).
    @MainActor
    public static func createUpload(
        fileName: String,
        size: Int,
        transport: any HTTPTransport,
        accessToken: String
    ) async -> UploadOutcome {
        let body = CreateUploadBody(fileName: fileName, size: size)
        let response: HTTPResponse
        switch await post(uploadsPath, body: body, headers: [:], transport: transport, accessToken: accessToken) {
        case .success(let received): response = received
        case .failure(.cancelled): return .cancelled
        case .failure(let error): return .failed(failure(of: error))
        }
        if isSessionExpired(response) { return .sessionExpired }
        guard successStatuses.contains(response.status),
              let upload = decode(UploadBody.self, from: response.body) else {
            return .failed(rejection(of: response))
        }
        return .created(uploadID: upload.uploadId, uploadURL: upload.uploadUrl)
    }

    @MainActor
    public static func post(
        _ path: String,
        body: some Encodable,
        headers: [String: String],
        transport: any HTTPTransport,
        accessToken: String
    ) async -> Result<HTTPResponse, HTTPTransportError> {
        let request = HTTPRequest(
            method: .post,
            path: path,
            headers: headers.merging([
                "Authorization": "Bearer \(accessToken)",
                "Content-Type": "application/json",
            ]) { own, _ in own },
            body: encode(body)
        )
        do {
            return .success(try await transport.send(request))
        } catch {
            return .failure(error)
        }
    }

    private static func failure(of error: HTTPTransportError) -> SaveFailure {
        switch error {
        case .unreachable: .disconnected
        case .timedOut: .timedOut
        // 취소는 부르는 쪽이 먼저 거른다.
        case .cancelled: .serverError
        }
    }

    private static func outcome(of response: HTTPResponse) -> SaveOutcome {
        if isSessionExpired(response) { return .sessionExpired }
        guard successStatuses.contains(response.status),
              let body = decode(SaveResultBody.self, from: response.body) else {
            return .failed(rejection(of: response))
        }
        switch body.result {
        case .saved: return .saved(body.item)
        case .duplicate: return .duplicate(body.item)
        case .inTrash: return .inTrash(body.item)
        }
    }

    public static func isSessionExpired(_ response: HTTPResponse) -> Bool {
        response.status == unauthorizedStatus
            && decode(ErrorBody.self, from: response.body)?.code == sessionExpiredCode
    }

    /// 2xx 밖의 응답. 파일 크기·형식 거절(COM-004)과 글 크기 거절(COM-005)만 이유를 살리고 나머지는 `서버 오류`다.
    private static func rejection(of response: HTTPResponse) -> SaveFailure {
        let error = decode(ErrorBody.self, from: response.body)
        switch response.status {
        case tooLargeStatus:
            if error?.code == textTooLargeCode, let bytes = error?.bytes {
                return .textTooLarge(bytes: bytes, limitMegabytes: ContentLimits.textMegabytes)
            }
            if let fileName = error?.fileName, let bytes = error?.bytes {
                return .tooLarge(fileName: fileName, bytes: bytes)
            }
        case unsupportedFormatStatus:
            if let fileExtension = error?.fileExtension {
                return .unsupportedFormat(fileExtension: fileExtension)
            }
        default:
            break
        }
        return .serverError
    }

    private static func saveBody(_ save: SaveRequest) -> SaveBody {
        switch save {
        case .link(let url): SaveBody(kind: "link", url: url, text: nil, uploadId: nil)
        case .text(let text): SaveBody(kind: "text", url: nil, text: text, uploadId: nil)
        case .file(let uploadID): SaveBody(kind: "file", url: nil, text: nil, uploadId: uploadID)
        }
    }

    private static func encode(_ body: some Encodable) -> String {
        // 고정 모양의 구조체라 인코딩은 실패하지 않는다.
        let data = (try? JSONEncoder().encode(body)) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    public static func decode<T: Decodable>(_ type: T.Type, from body: [UInt8]) -> T? {
        try? JSONDecoder().decode(type, from: Data(body))
    }
}
