/// 이 기기의 세션을 끝낸다(ACC-002).
@MainActor
public protocol SignOutUseCase {
    func execute() async
}

public struct SignOutUseCaseImpl: SignOutUseCase {
    private let session: any AuthSession

    public init(session: any AuthSession) {
        self.session = session
    }

    public func execute() async {
        await session.signOut()
    }
}
