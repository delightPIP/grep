import CommonDomain
import ConnectionDomain

/// 설정의 AI 도구 연결을 받는다(#168, ACC-002).
@MainActor
public protocol FetchSettingsConnectionsUseCase {
    func execute() async -> FetchOutcome<[ConnectionEntry]>
}

public struct FetchSettingsConnectionsUseCaseImpl: FetchSettingsConnectionsUseCase {
    private let repository: any SettingsRepository

    public init(repository: any SettingsRepository) {
        self.repository = repository
    }

    public func execute() async -> FetchOutcome<[ConnectionEntry]> {
        await repository.connections()
    }
}
