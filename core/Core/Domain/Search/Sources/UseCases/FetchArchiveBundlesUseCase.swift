import BundleDomain
import CommonDomain

/// 보관함의 묶음을 받는다(ARC-003 규칙 18). 0건도 있다.
@MainActor
public protocol FetchArchiveBundlesUseCase {
    func execute() async -> FetchOutcome<[BundleEntry]>
}

public struct FetchArchiveBundlesUseCaseImpl: FetchArchiveBundlesUseCase {
    private let repository: any ArchiveRepository

    public init(repository: any ArchiveRepository) {
        self.repository = repository
    }

    public func execute() async -> FetchOutcome<[BundleEntry]> {
        await repository.bundles()
    }
}
