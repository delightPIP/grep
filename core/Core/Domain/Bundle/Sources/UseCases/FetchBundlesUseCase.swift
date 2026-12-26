/// 묶음을 모두 받는다(ARC-003).
@MainActor
public protocol FetchBundlesUseCase {
    func execute() async -> BundleOutcome<[BundleEntry]>
}

public struct FetchBundlesUseCaseImpl: FetchBundlesUseCase {
    private let repository: any BundleRepository

    public init(repository: any BundleRepository) {
        self.repository = repository
    }

    public func execute() async -> BundleOutcome<[BundleEntry]> {
        await repository.list()
    }
}
