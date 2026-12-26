#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

import CommonData

/// 서버 API 요청 하나를 보낸다. 토큰을 붙이고, JSON으로 바꾸고, 실패를 `RemoteDataSourceError`로 나눈다.
/// 영역마다의 `<이름>RemoteDataSourceImpl`이 경로와 DTO만 정해 부른다(ADR-0036).
@MainActor
public struct RemoteAPI {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    /// 지금 토큰을 받아 그 토큰만 쓰는 API. 여러 요청을 보내는 사이 계정이 바뀌어도 처음 계정으로 보낸다.
    public func pinnedToCurrentAccount() async throws(RemoteDataSourceError) -> RemoteAPI {
        let token = try await currentToken()
        return RemoteAPI(httpTransport: httpTransport, tokenProvider: FixedAccessTokenProvider(token: token))
    }

    /// `GET`으로 받아 읽는다.
    public func fetch<Body: Decodable>(_ path: String) async throws(RemoteDataSourceError) -> Body {
        try await send(.get, path).decoded()
    }

    /// 본문 없이 보낸다.
    public func send(_ method: HTTPRequest.Method, _ path: String) async throws(RemoteDataSourceError) -> RemoteResponse {
        try await send(method, path, headers: [:], json: nil)
    }

    /// `body`를 JSON으로 보낸다. nil인 칸은 넣지 않는다.
    public func send(
        _ method: HTTPRequest.Method,
        _ path: String,
        body: some Encodable,
        headers: [String: String] = [:]
    ) async throws(RemoteDataSourceError) -> RemoteResponse {
        // 고정 모양의 구조체라 인코딩은 실패하지 않는다.
        let data = (try? JSONEncoder().encode(body)) ?? Data()
        let headers = headers.merging(["Content-Type": "application/json"]) { own, _ in own }
        return try await send(method, path, headers: headers, json: String(decoding: data, as: UTF8.self))
    }

    private func send(
        _ method: HTTPRequest.Method,
        _ path: String,
        headers: [String: String],
        json: String?
    ) async throws(RemoteDataSourceError) -> RemoteResponse {
        let authorization = ["Authorization": "Bearer \(try await currentToken())"]
        let request = HTTPRequest(
            method: method, path: path, headers: headers.merging(authorization) { own, _ in own }, body: json
        )
        let response: HTTPResponse
        do {
            response = try await httpTransport.send(request)
        } catch {
            throw RemoteDataSourceError(error)
        }
        if let error = RemoteDataSourceError(rejection: response) { throw error }
        return RemoteResponse(response)
    }

    /// 토큰을 받는 사이 부른 쪽이 취소했으면 결과와 상관없이 취소다. 뗀 화면에 만료를 알리지 않는다.
    private func currentToken() async throws(RemoteDataSourceError) -> String {
        let token: Result<String?, AccessTokenError>
        do {
            token = .success(try await tokenProvider.accessToken())
        } catch {
            token = .failure(error)
        }
        guard !Task.isCancelled else { throw .cancelled }
        switch token {
        case .success(let token?): return token
        case .success(nil): throw .sessionExpired
        case .failure(.unavailable): throw .loginUnavailable
        }
    }
}

/// 2xx 응답.
public struct RemoteResponse: Sendable {
    private static let createdStatus = 201

    private let response: HTTPResponse

    init(_ response: HTTPResponse) {
        self.response = response
    }

    /// 201. 새로 만들었다.
    public var isCreated: Bool { response.status == Self.createdStatus }

    public func decoded<Body: Decodable>() throws(RemoteDataSourceError) -> Body {
        guard let body = JSONText.decode(Body.self, from: response.body) else { throw .invalidResponse }
        return body
    }
}

private enum JSONText {
    static func decode<Body: Decodable>(_ type: Body.Type, from bytes: [UInt8]) -> Body? {
        try? JSONDecoder().decode(type, from: Data(bytes))
    }
}

private extension RemoteDataSourceError {
    static let successStatuses = 200..<300
    static let sessionExpiredCode = "session_expired"

    init(_ error: HTTPTransportError) {
        switch error {
        case .cancelled: self = .cancelled
        case .unreachable: self = .unreachable
        case .timedOut: self = .timedOut
        }
    }

    /// 2xx면 nil이다.
    init?(rejection response: HTTPResponse) {
        guard !Self.successStatuses.contains(response.status) else { return nil }
        let error = JSONText.decode(ErrorDTO.self, from: response.body) ?? ErrorDTO()
        let rejection = RemoteRejection(status: response.status)
        let isSessionExpired = rejection == .unauthorized && error.code == Self.sessionExpiredCode
        self = isSessionExpired ? .sessionExpired : .rejected(rejection, error)
    }
}

private extension RemoteRejection {
    init(status: Int) {
        switch status {
        case 400: self = .badRequest
        case 401: self = .unauthorized
        case 404: self = .notFound
        case 413: self = .tooLarge
        case 415: self = .unsupportedFormat
        default: self = .other
        }
    }
}
