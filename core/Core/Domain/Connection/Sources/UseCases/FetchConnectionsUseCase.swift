/// 지금 이어진 AI 도구를 받는다(ACC-002).
@MainActor
public protocol FetchConnectionsUseCase {
    func execute() async -> ConnectionOutcome<ConnectionList>
}

public struct FetchConnectionsUseCaseImpl: FetchConnectionsUseCase {
    private let repository: any ConnectionRepository

    public init(repository: any ConnectionRepository) {
        self.repository = repository
    }

    public func execute() async -> ConnectionOutcome<ConnectionList> {
        await repository.list()
    }
}
