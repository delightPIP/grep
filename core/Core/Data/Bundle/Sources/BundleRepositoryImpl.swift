import BundleDomain
import CommonData

/// `BundleRepository`를 서버 자료로 채운다.
@MainActor
public final class BundleRepositoryImpl: BundleRepository {
    private let remote: any BundleRemoteDataSource

    public init(remote: any BundleRemoteDataSource) {
        self.remote = remote
    }

    public func list() async -> BundleOutcome<[BundleEntry]> {
        do {
            return .success(try await remote.list().toDomain())
        } catch {
            return BundleOutcome(error)
        }
    }

    public func page(name: String, limit: Int, cursor: String?) async -> BundleOutcome<BundlePage> {
        do {
            return .success(try await remote.page(name: name, limit: limit, cursor: cursor).toDomain())
        } catch {
            return BundleOutcome(error)
        }
    }

    public func delete(name: String) async -> BundleOutcome<Bool> {
        do {
            try await remote.delete(name: name)
            return .success(true)
        } catch {
            return BundleOutcome(error)
        }
    }

    public func add(name: String, numbers: [Int]) async -> BundleOutcome<BundleAdded> {
        do {
            return .success(try await remote.add(name: name, NumbersDTO(numbers: numbers)).toDomain())
        } catch {
            return BundleOutcome(error)
        }
    }

    public func remove(name: String, numbers: [Int]) async -> BundleOutcome<Int> {
        do {
            return .success(try await remote.remove(name: name, NumbersDTO(numbers: numbers)).count)
        } catch {
            return BundleOutcome(error)
        }
    }
}

private extension BundleOutcome {
    init(_ error: RemoteDataSourceError) {
        if case .rejected(let kind, let body) = error, let rejection = BundleRejection(kind, body) {
            self = .rejected(rejection)
        } else {
            self = error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}

private extension BundleRejection {
    static let notInBundleCode = "not_in_bundle"
    static let invalidNameCode = "invalid_bundle_name"

    /// 묶음에서만 뜻이 있는 거절(ARC-003). 나머지는 nil이다.
    init?(_ kind: RemoteRejection, _ body: ErrorDTO) {
        switch kind {
        case .notFound:
            guard let numbers = body.numbers, !numbers.isEmpty else {
                self = .bundleNotFound
                return
            }
            // 서버와 계약(openapi)은 `not_in_bundle`을 404로 준다. 번호만 보면 `없는 번호`와 섞인다.
            self = body.code == Self.notInBundleCode ? .notInBundle(numbers: numbers) : .notFound(numbers: numbers)
        case .badRequest where body.code == Self.invalidNameCode:
            self = .invalidName(BundleNameProblem(reason: body.reason))
        case .badRequest where body.code == Self.notInBundleCode:
            guard let numbers = body.numbers else { return nil }
            self = .notInBundle(numbers: numbers)
        case .badRequest, .unauthorized, .tooLarge, .unsupportedFormat, .other:
            return nil
        }
    }
}

private extension BundleNameProblem {
    /// 모르는 이유는 형식 문제로 본다.
    init(reason: String?) {
        self = reason == "reserved" ? .reserved : .format
    }
}
