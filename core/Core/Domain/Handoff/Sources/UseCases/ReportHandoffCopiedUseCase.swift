/// 복사한 뒤 측정 이벤트를 보고한다(#105). 결과는 없고 실패해도 알리지 않는다.
@MainActor
public protocol ReportHandoffCopiedUseCase {
    func execute(numbers: [Int], method: HandoffMethod) async
}

public struct ReportHandoffCopiedUseCaseImpl: ReportHandoffCopiedUseCase {
    private let repository: any HandoffRepository

    public init(repository: any HandoffRepository) {
        self.repository = repository
    }

    public func execute(numbers: [Int], method: HandoffMethod) async {
        await repository.reportCopied(numbers: numbers, method: method)
    }
}
