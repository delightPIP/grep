/// 공유로 끝내 저장하지 못한 것을 가져간다(MOB-003 규칙 6). 가져간 것은 다시 나오지 않는다.
@MainActor
public protocol TakeShareFailuresUseCase {
    func execute() async -> [ShareFailureNotice]
}

public struct TakeShareFailuresUseCaseImpl: TakeShareFailuresUseCase {
    private let source: any ShareFailureSource

    public init(source: any ShareFailureSource) {
        self.source = source
    }

    public func execute() async -> [ShareFailureNotice] {
        await source.take()
    }
}
