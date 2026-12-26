/// 새 저장의 멱등성 키를 만든다. 실패한 저장을 다시 시도할 때는 처음 받은 키를 그대로 쓴다(COM-010).
@MainActor
public protocol IssueSaveKeyUseCase {
    func execute() -> String
}

public struct IssueSaveKeyUseCaseImpl: IssueSaveKeyUseCase {
    private let keys: any SaveKeySource

    public init(keys: any SaveKeySource) {
        self.keys = keys
    }

    public func execute() -> String {
        keys.makeKey()
    }
}
