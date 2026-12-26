/// AI 도구 연결 하나를 끊는다(ACC-002 규칙 8).
@MainActor
public protocol EndConnectionUseCase {
    func execute(number: Int) async -> ConnectionOutcome<EndedConnection>
}

public struct EndConnectionUseCaseImpl: EndConnectionUseCase {
    private let repository: any ConnectionRepository

    public init(repository: any ConnectionRepository) {
        self.repository = repository
    }

    public func execute(number: Int) async -> ConnectionOutcome<EndedConnection> {
        await repository.end(number: number)
    }
}
