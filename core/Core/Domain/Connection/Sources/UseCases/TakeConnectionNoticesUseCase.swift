/// 모르는 사이 끊긴 연결을 가져간다(ACC-002 규칙 11). 받지 못하면 빈 배열이고 서버가 다음에 다시 준다.
@MainActor
public protocol TakeConnectionNoticesUseCase {
    func execute() async -> [ConnectionNotice]
}

public struct TakeConnectionNoticesUseCaseImpl: TakeConnectionNoticesUseCase {
    private let repository: any ConnectionRepository

    public init(repository: any ConnectionRepository) {
        self.repository = repository
    }

    public func execute() async -> [ConnectionNotice] {
        await repository.takeNotices()
    }
}
