import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// 가져오기·샘플 API 응답 → 자료 결과(#127, ARC-010).
@MainActor
struct ImportRepositoryImplTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var api: RemoteAPI { RemoteAPI(httpTransport: transport, tokenProvider: tokens) }

    @Test func 진행응답이끝남일때_물으면_끝난진행으로돌려주는지() async {
        // given
        let repository = ImportRepositoryImpl(remote: ImportRemoteDataSourceImpl(api: api))
        let result = ImportBox()

        // when
        let task = Task { result.outcome = await repository.status(id: "im1") }
        await runCurrent()
        transport.respond(json: #"""
        {"id":"im1","state":"finished","total":3,"done":3,"saved":2,"skipped":1,"failed":0,"overLimit":0,"failedUrls":[]}
        """#)
        await task.value

        // then
        #expect(result.outcome == .status(ImportStatus(
            id: "im1", isFinished: true, total: 3, done: 3,
            saved: 2, skipped: 1, failed: 0, overLimit: 0, failedUrls: []
        )))
        #expect(transport.requests.first?.path == "/imports/im1")
    }

    @Test func 샘플응답이201일때_저장하면_새로만들었다고돌려주는지() async {
        // given
        let repository = SampleRepositoryImpl(remote: SampleRemoteDataSourceImpl(api: api))
        let result = SampleBox()

        // when
        let task = Task { result.outcome = await repository.save() }
        await runCurrent()
        transport.respond(status: 201, json: #"{"firstNumber":1,"lastNumber":8}"#)
        await task.value

        // then
        #expect(result.outcome == .saved(firstNumber: 1, lastNumber: 8, created: true))
        #expect(transport.requests.first?.path == "/samples")
    }
}

/// 결과가 `Sendable`이 아니라 `Task.value`로 꺼낼 수 없어 여기에 받아 둔다.
@MainActor
private final class ImportBox {
    var outcome: ImportOutcome = .cancelled
}

@MainActor
private final class SampleBox {
    var outcome: SampleSaveOutcome = .cancelled
}
