/// 자료를 묶음에 넣는다(ARC-003 규칙 4).
@MainActor
public protocol AddItemsToBundleUseCase {
    func execute(name: String, numbers: [Int]) async -> BundleOutcome<BundleAdded>
}

public struct AddItemsToBundleUseCaseImpl: AddItemsToBundleUseCase {
    private let repository: any BundleRepository

    public init(repository: any BundleRepository) {
        self.repository = repository
    }

    public func execute(name: String, numbers: [Int]) async -> BundleOutcome<BundleAdded> {
        await repository.add(name: name, numbers: numbers)
    }
}
