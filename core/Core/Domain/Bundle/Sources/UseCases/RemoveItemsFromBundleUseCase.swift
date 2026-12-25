/// 자료를 묶음에서 빼고 남은 건수를 돌려준다(ARC-003).
@MainActor
public protocol RemoveItemsFromBundleUseCase {
    func execute(name: String, numbers: [Int]) async -> BundleOutcome<Int>
}

public struct RemoveItemsFromBundleUseCaseImpl: RemoveItemsFromBundleUseCase {
    private let repository: any BundleRepository

    public init(repository: any BundleRepository) {
        self.repository = repository
    }

    public func execute(name: String, numbers: [Int]) async -> BundleOutcome<Int> {
        await repository.remove(name: name, numbers: numbers)
    }
}
