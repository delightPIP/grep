import BundleDomain
import BundleTesting
import CommonData
import CommonDomain
import Testing

@testable import BundleData

/// 묶음 DataSource → 묶음 결과(ARC-003).
@MainActor
struct BundleRepositoryImplTests {
    private let remote = FakeBundleRemoteDataSource()
    private var repository: BundleRepositoryImpl { BundleRepositoryImpl(remote: remote) }

    @Test(arguments: [
        (RemoteDataSourceError.rejected(.notFound, ErrorDTO()), BundleOutcome<BundleAdded>.rejected(.bundleNotFound)),
        (.rejected(.notFound, ErrorDTO(numbers: [9])), .rejected(.notFound(numbers: [9]))),
        (.rejected(.notFound, ErrorDTO(code: "not_in_bundle", numbers: [9])), .rejected(.notInBundle(numbers: [9]))),
        (.rejected(.badRequest, ErrorDTO(code: "not_in_bundle", numbers: [9])), .rejected(.notInBundle(numbers: [9]))),
        (.rejected(.badRequest, ErrorDTO(code: "not_in_bundle")), .failed(.serverError)),
        (.rejected(.badRequest, ErrorDTO(code: "invalid_bundle_name", reason: "reserved")), .rejected(.invalidName(.reserved))),
        (.rejected(.badRequest, ErrorDTO(code: "invalid_bundle_name", reason: "모르는 이유")), .rejected(.invalidName(.format))),
        (.rejected(.badRequest, ErrorDTO(code: "invalid_bundle_name")), .rejected(.invalidName(.format))),
        (.rejected(.badRequest, ErrorDTO()), .failed(.serverError)),
        (.unreachable, .failed(.disconnected)),
        (.sessionExpired, .sessionExpired),
    ])
    func 서버가거절할때_묶음에담으면_정책의이유로나누는지(error: RemoteDataSourceError, expected: BundleOutcome<BundleAdded>) async {
        // given
        remote.adds.answer = { _ in .failure(error) }

        // when
        let outcome = await repository.add(name: "결제", numbers: [9])

        // then
        #expect(outcome == expected)
    }

    @Test func 묶음이있을때_목록을받고지우고빼면_서버값을그대로돌려주는지() async {
        // given
        remote.lists.answer = { _ in .success(BundleListDTO(bundles: [.init(name: "결제", count: 2)])) }
        remote.deletes.answer = { _ in .success(()) }
        remote.removes.answer = { _ in .success(CountDTO(count: 1)) }

        // when
        let list = await repository.list()
        let deleted = await repository.delete(name: "결제")
        let left = await repository.remove(name: "결제", numbers: [3])

        // then
        #expect(list == .success([BundleEntry(name: "결제", count: 2)]))
        #expect(deleted == .success(true))
        #expect(left == .success(1))
        #expect(remote.removes.received.map(\.numbers) == [NumbersDTO(numbers: [3])])
    }
}
