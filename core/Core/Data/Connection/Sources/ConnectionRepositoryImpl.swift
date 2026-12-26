import CommonData
import ConnectionDomain

/// `ConnectionRepository`를 서버 자료로 채운다.
@MainActor
public final class ConnectionRepositoryImpl: ConnectionRepository {
    private let remote: any ConnectionRemoteDataSource

    public init(remote: any ConnectionRemoteDataSource) {
        self.remote = remote
    }

    public func list() async -> ConnectionOutcome<ConnectionList> {
        do {
            return .success(try await remote.list().toDomain())
        } catch {
            return ConnectionOutcome(error)
        }
    }

    public func end(number: Int) async -> ConnectionOutcome<EndedConnection> {
        do {
            return .success(try await remote.end(number: number).toDomain())
        } catch {
            return ConnectionOutcome(error)
        }
    }

    /// 받거나 읽지 못하면 빈 배열이고, 읽었다고 알리지 않았으므로 다음에 열 때 서버가 다시 준다.
    public func takeNotices() async -> [ConnectionNotice] {
        // 확인은 알림을 받은 계정으로 보내야 하므로 토큰을 한 번만 받는다.
        guard let account = try? await remote.pinnedToCurrentAccount(),
              let notices = try? await account.notices(SeenNoticesDTO(seen: [])),
              // 응답이 온 뒤 취소됐으면 화면에 보이지 못한다. 읽었다고 알리지 않는다.
              !Task.isCancelled else { return [] }
        let numbers = notices.ended.compactMap(\.number)
        if !numbers.isEmpty {
            // 답을 기다리지 않는다. 기다리는 동안 취소되면 알림을 잃고, 확인이 실패하면 다음에 열 때 한 번 더 알릴 뿐이다.
            Task { @MainActor in _ = try? await account.notices(SeenNoticesDTO(seen: numbers)) }
        }
        return notices.toDomain()
    }

    /// 모든 기기 로그아웃의 첫 단계다. 로그인 모듈을 부르지 못한 것은 세션 만료가 아니라 실패로 알려 다시 누를 수 있게 한다.
    public func revokeAll() async -> ConnectionOutcome<Int> {
        do {
            return .success(try await remote.endAll().count)
        } catch {
            return error == .loginUnavailable ? .failed(.disconnected) : ConnectionOutcome(error)
        }
    }
}

private extension ConnectionOutcome {
    init(_ error: RemoteDataSourceError) {
        if case .rejected(.notFound, _) = error {
            self = .notFound
        } else {
            self = error.outcome(expired: .sessionExpired, cancelled: .cancelled) { .failed($0) }
        }
    }
}
