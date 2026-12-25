/// 서버가 거부해 끝난 세션을 이 기기에서 지운다(ACC-001 규칙 7). 사용자가 로그아웃한 것이 아니다.
@MainActor
public protocol ClearExpiredSessionUseCase {
    func execute() async
}

public struct ClearExpiredSessionUseCaseImpl: ClearExpiredSessionUseCase {
    private let session: any AuthSession

    public init(session: any AuthSession) {
        self.session = session
    }

    public func execute() async {
        await session.clearExpiredSession()
    }
}
