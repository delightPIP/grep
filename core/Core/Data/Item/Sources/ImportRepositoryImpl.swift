import CommonData
import ItemDomain

/// `ImportRepository`를 서버 자료로 채운다.
@MainActor
public final class ImportRepositoryImpl: ImportRepository {
    private let remote: any ImportRemoteDataSource

    public init(remote: any ImportRemoteDataSource) {
        self.remote = remote
    }

    public func start(html: String) async -> ImportOutcome {
        do {
            return .status(try await remote.start(ImportStartDTO(html: html)).toDomain())
        } catch {
            return ImportOutcome(error)
        }
    }

    public func status(id: String) async -> ImportOutcome {
        do {
            return .status(try await remote.status(id: id).toDomain())
        } catch {
            return ImportOutcome(error)
        }
    }
}

private extension ImportOutcome {
    static let tooLargeCode = "import_too_large"

    init(_ error: RemoteDataSourceError) {
        switch error {
        case .rejected(.notFound, _):
            self = .notFound
        case .rejected(.tooLarge, let body):
            if body.code == Self.tooLargeCode, let bytes = body.bytes {
                self = .tooLarge(bytes: bytes)
            } else {
                self = .failed(.serverError)
            }
        default:
            self = error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
