import BundleData
import BundleDomain
import BundleInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 묶음 API 응답 → 묶음 결과(ARC-003).
@MainActor
struct BundleRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }

    @Test func 넣기응답이200일때_묶음에넣으면_넣은건수를돌려주는지() async {
        // given
        let repository = BundleRepositoryImpl(remote: BundleRemoteDataSourceImpl(api: api))
        let result = AddedBox()

        // when
        let task = Task { result.outcome = await repository.add(name: "읽을거리", numbers: [1, 2]) }
        await runCurrent()
        transport.respond(json: #"{"name":"읽을거리","count":2,"alreadyCount":1}"#)
        await task.value

        // then
        #expect(result.outcome == .success(BundleAdded(name: "읽을거리", count: 2, alreadyCount: 1)))
    }

    @Test func 묶음이없을때_묶음을지우면_묶음없음으로거절하는지() async {
        // given
        let repository = BundleRepositoryImpl(remote: BundleRemoteDataSourceImpl(api: api))
        let result = DeletedBox()

        // when
        let task = Task { result.outcome = await repository.delete(name: "없음") }
        await runCurrent()
        transport.respond(status: 404, json: #"{"code":"not_found"}"#)
        await task.value

        // then
        #expect(result.outcome == .rejected(.bundleNotFound))
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class AddedBox {
    var outcome: BundleOutcome<BundleAdded> = .cancelled
}

@MainActor
private final class DeletedBox {
    var outcome: BundleOutcome<Bool> = .cancelled
}
