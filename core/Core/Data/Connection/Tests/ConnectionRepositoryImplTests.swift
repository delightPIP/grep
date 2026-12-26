import CommonData
import CommonDomain
import ConnectionDomain
import ConnectionTesting
import Testing
import TimeTesting

@testable import ConnectionData

/// 연결 DataSource → 연결 결과와 끊김 알림(ACC-002, ADR-0030).
@MainActor
struct ConnectionRepositoryImplTests {
    private let remote = FakeConnectionRemoteDataSource()
    /// 알림 받기와 확인이 함께 쓰는, 계정에 고정한 DataSource.
    private let account = FakeConnectionRemoteDataSource()
    private var repository: ConnectionRepositoryImpl { ConnectionRepositoryImpl(remote: remote) }

    init() {
        let account = account
        remote.pins.answer = { _ in .success(account) }
    }

    @Test(arguments: [
        (RemoteDataSourceError.loginUnavailable, ConnectionOutcome<Int>.failed(.disconnected)),
        (.sessionExpired, .sessionExpired),
        (.unreachable, .failed(.disconnected)),
        (.invalidResponse, .failed(.serverError)),
    ])
    func 모두끊지못할때_모든기기에서로그아웃하면_로그인모듈오류를만료로보지않는지(
        error: RemoteDataSourceError, expected: ConnectionOutcome<Int>
    ) async {
        // given
        remote.endAlls.answer = { _ in .failure(error) }

        // when
        let outcome = await repository.revokeAll()

        // then
        #expect(outcome == expected)
    }

    @Test(arguments: [("alreadyEnded", true), ("ended", false)])
    func 연결이있을때_끊으면_이미끊겼는지를나누는지(result: String, already: Bool) async {
        // given
        remote.ends.answer = { _ in .success(ConnectionEndDTO(result: result, client: "Claude")) }

        // when
        let outcome = await repository.end(number: 3)

        // then
        #expect(outcome == .success(EndedConnection(client: "Claude", already: already)))
        #expect(remote.ends.received == [3])
    }

    @Test func 번호없는알림이섞였을때_알림을받으면_고정한계정으로번호있는것만읽었다고알리는지() async {
        // given
        account.noticeRequests.answer = { _ in
            .success(ConnectionNoticesDTO(ended: [
                .init(number: 2, client: "Claude", reason: .expired), .init(number: nil, client: "Cursor", reason: .revoked),
            ]))
        }

        // when
        let notices = await repository.takeNotices()
        await runCurrent()

        // then
        #expect(notices == [ConnectionNotice(client: "Claude", reason: .expired), ConnectionNotice(client: "Cursor", reason: .revoked)])
        #expect(account.noticeRequests.received == [SeenNoticesDTO(seen: []), SeenNoticesDTO(seen: [2])])
        #expect(remote.pins.received.count == 1)
        #expect(remote.noticeRequests.received.isEmpty)
    }
}
