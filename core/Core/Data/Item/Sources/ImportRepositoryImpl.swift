import GrepData
import ItemDomain
import NetworkInfrastructure

/// `ImportRepository`를 서버 API로 채운다.
@MainActor
public final class ImportRepositoryImpl: ImportRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
    }

    public func start(html: String) async -> ImportOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ImportAPI.start(html: html, transport: httpTransport, accessToken: token).domain
        }
    }

    public func status(id: String) async -> ImportOutcome {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ImportAPI.status(id: id, transport: httpTransport, accessToken: token).domain
        }
    }
}

private extension ImportAPI.Outcome {
    var domain: ImportOutcome {
        switch self {
        case .status(let status):
            .status(ImportStatus(
                id: status.id, isFinished: status.isFinished, total: status.total, done: status.done,
                saved: status.saved, skipped: status.skipped, failed: status.failed,
                overLimit: status.overLimit, failedUrls: status.failedUrls
            ))
        case .notFound: .notFound
        case .sessionExpired: .sessionExpired
        case .failed(let reason): .failed(reason)
        case .tooLarge(let bytes): .tooLarge(bytes: bytes)
        case .cancelled: .cancelled
        }
    }
}
