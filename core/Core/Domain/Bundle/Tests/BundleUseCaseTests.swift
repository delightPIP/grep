import BundleDomain
import BundleTesting
import Testing

/// 묶음 UseCase(ARC-003).
@MainActor
struct BundleUseCaseTests {
    private let repository = FakeBundleRepository()

    @Test func 묶음이있을때_목록과한쪽을받으면_이름과쪽크기와커서를넘기는지() async {
        // given
        let page = BundlePage(name: "결제", total: 1, items: [], nextCursor: nil)
        repository.listOutcome = .success([BundleEntry(name: "결제", count: 1)])
        repository.pageOutcome = .success(page)

        // when
        let list = await FetchBundlesUseCaseImpl(repository: repository).execute()
        let outcome = await FetchBundlePageUseCaseImpl(repository: repository).execute(name: "결제", limit: 10, cursor: "c1")

        // then
        #expect(list == .success([BundleEntry(name: "결제", count: 1)]))
        #expect(outcome == .success(page))
        #expect(repository.pageRequests == [.init(name: "결제", limit: 10, cursor: "c1")])
    }

    @Test func 자료번호를줄때_넣고빼고묶음을지우면_각각이름과번호를넘기는지() async {
        // given
        let added = BundleAdded(name: "결제", count: 2, alreadyCount: 0)
        repository.addOutcome = .success(added)
        repository.removeOutcome = .success(1)
        repository.deleteOutcome = .rejected(.bundleNotFound)

        // when
        let add = await AddItemsToBundleUseCaseImpl(repository: repository).execute(name: "결제", numbers: [1, 2])
        let remove = await RemoveItemsFromBundleUseCaseImpl(repository: repository).execute(name: "결제", numbers: [2])
        let delete = await DeleteBundleUseCaseImpl(repository: repository).execute(name: "sdk")

        // then
        #expect(add == .success(added))
        #expect(remove == .success(1))
        #expect(delete == .rejected(.bundleNotFound))
        #expect(repository.added.map(\.name) == ["결제"])
        #expect(repository.added.map(\.numbers) == [[1, 2]])
        #expect(repository.removed.map(\.name) == ["결제"])
        #expect(repository.removed.map(\.numbers) == [[2]])
        #expect(repository.deletedNames == ["sdk"])
    }
}
