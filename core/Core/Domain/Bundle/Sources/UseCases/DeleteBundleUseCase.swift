/// 묶음을 지운다(ARC-003 규칙 8). 안의 자료는 남는다.
@MainActor
public protocol DeleteBundleUseCase {
    func execute(name: String) async -> BundleOutcome<Bool>
}

public struct DeleteBundleUseCaseImpl: DeleteBundleUseCase {
    private let repository: any BundleRepository

    public init(repository: any BundleRepository) {
        self.repository = repository
    }

    public func execute(name: String) async -> BundleOutcome<Bool> {
        await repository.delete(name: name)
    }
}
