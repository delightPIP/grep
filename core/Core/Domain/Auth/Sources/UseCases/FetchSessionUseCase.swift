/// 지금 로그인한 세션을 받는다(ACC-001 규칙 6). 없거나 받지 못하면 nil이고, 부른 쪽은 로그인 만료로 본다.
@MainActor
public protocol FetchSessionUseCase {
    func execute() async -> SignedInSession?
}

public struct FetchSessionUseCaseImpl: FetchSessionUseCase {
    private let session: any AuthSession

    public init(session: any AuthSession) {
        self.session = session
    }

    public func execute() async -> SignedInSession? {
        await session.current()
    }
}
