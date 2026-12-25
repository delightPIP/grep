/// 묶음 안 자료 한 쪽을 받는다(ARC-003). `cursor`는 앞 응답의 `nextCursor`다.
@MainActor
public protocol FetchBundlePageUseCase {
    func execute(name: String, limit: Int, cursor: String?) async -> BundleOutcome<BundlePage>
}

public struct FetchBundlePageUseCaseImpl: FetchBundlePageUseCase {
    private let repository: any BundleRepository

    public init(repository: any BundleRepository) {
        self.repository = repository
    }

    public func execute(name: String, limit: Int, cursor: String?) async -> BundleOutcome<BundlePage> {
        await repository.page(name: name, limit: limit, cursor: cursor)
    }
}
