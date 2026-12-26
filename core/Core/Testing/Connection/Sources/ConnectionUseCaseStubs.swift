import CommonTesting
import ConnectionDomain

// AI 도구 연결 UseCase 대역. 화면 테스트와 Example이 쓴다.

public final class FetchConnectionsUseCaseStub: UseCaseStub<Void, ConnectionOutcome<ConnectionList>>, FetchConnectionsUseCase {
    public init(outcome: ConnectionOutcome<ConnectionList>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute() async -> ConnectionOutcome<ConnectionList> {
        await answer(())
    }
}

public final class EndConnectionUseCaseStub: UseCaseStub<Int, ConnectionOutcome<EndedConnection>>, EndConnectionUseCase {
    public init(outcome: ConnectionOutcome<EndedConnection>? = nil) {
        super.init(outcome: outcome, cancelled: .cancelled)
    }

    public func execute(number: Int) async -> ConnectionOutcome<EndedConnection> {
        await answer(number)
    }
}

public final class TakeConnectionNoticesUseCaseStub: UseCaseStub<Void, [ConnectionNotice]>, TakeConnectionNoticesUseCase {
    public init(outcome: [ConnectionNotice]? = []) {
        super.init(outcome: outcome, cancelled: [])
    }

    public func execute() async -> [ConnectionNotice] {
        await answer(())
    }
}
