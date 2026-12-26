import ItemData
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import NetworkTesting
import Testing
import TimeTesting

/// #336 2부: 여러 건 저장 → 건별 결과와 합친 결과(DSK-002, COM-004 규칙 3·8).
@MainActor
struct SaveBatchTests {
    private let transport = FakeHTTPTransport()
    private let tokens = FakeAccessTokenProvider(token: "tok")
    private var repository: SaveRepositoryImpl {
        let api = RemoteAPI(httpTransport: transport, tokenProvider: tokens)
        return SaveRepositoryImpl(remote: SaveRemoteDataSourceImpl(api: api), keys: SaveKeySourceImpl())
    }

    private static func item(_ number: Int) -> String {
        #"{"number":\#(number),"kind":"link","title":"t","source":"example.com","status":"ready","tags":[],"savedAt":"2026-11-26T05:03:00Z"}"#
    }

    private func respondSaved(_ result: String, number: Int) async {
        await runCurrent()
        transport.respond(status: 200, json: #"{"result":"\#(result)","item":\#(Self.item(number))}"#)
    }

    @Test func 섞인결과를저장하면_건별결과를차례로주고합친결과를돌려주는지() async {
        // given
        var seen: [Int] = []
        let task = Task {
            await repository.save(
                [.save(.link(url: "https://a.test/1")), .save(.text("메모")), .save(.link(url: "https://a.test/3")), .save(.link(url: "https://a.test/4"))]
            ) { index, _ in
                seen.append(index)
                return true
            }
        }

        // when
        await respondSaved("saved", number: 1)
        await respondSaved("duplicate", number: 2)
        await respondSaved("inTrash", number: 3)
        await runCurrent()
        transport.respond(status: 413, json: #"{"code":"too_large","fileName":"a.mp4","bytes":30000000}"#)

        // then
        let outcome = await task.value
        #expect(seen == [0, 1, 2, 3])
        #expect(outcome == .finished(SaveTally(
            saved: 1, already: 1, inTrash: 1, alreadyNumbers: [2], inTrashNumbers: [3],
            failures: [.tooLarge(fileName: "a.mp4", bytes: 30_000_000)]
        )))
    }

    @Test func 세션이끝나면_남은것을저장하지않고sessionExpired인지() async {
        // given
        let task = Task {
            await repository.save([.save(.text("a")), .save(.text("b"))]) { _, _ in true }
        }

        // when
        await runCurrent()
        transport.respond(status: 401, json: #"{"code":"session_expired"}"#)

        // then
        #expect(await task.value == .sessionExpired)
        #expect(transport.requests.count == 1)
    }

    @Test func 파일이면_업로드자리를받아올린뒤그자리로저장하는지() async {
        // given
        var uploadedTo: [String] = []
        let task = Task {
            await repository.save(
                [.file(name: "a.pdf", size: 10) { url in
                    uploadedTo.append(url)
                    return .uploaded
                }]
            ) { _, _ in true }
        }

        // when
        await runCurrent()
        transport.respond(status: 201, json: #"{"uploadId":"up-1","uploadUrl":"https://storage.test/up-1"}"#)
        await respondSaved("saved", number: 5)

        // then
        #expect(await task.value == .finished(SaveTally(saved: 1, already: 0, inTrash: 0, alreadyNumbers: [], failures: [])))
        #expect(uploadedTo == ["https://storage.test/up-1"])
        #expect(transport.requests.last?.body?.contains(#""uploadId":"up-1""#) == true)
    }

    @Test func 파일을올리지못하면_실패로세고나머지를저장하는지() async {
        // given
        let task = Task {
            await repository.save(
                [.file(name: "a.pdf", size: 10) { _ in .failed(.disconnected) }, .save(.text("b"))]
            ) { _, _ in true }
        }

        // when
        await runCurrent()
        transport.respond(status: 201, json: #"{"uploadId":"up-1","uploadUrl":"https://storage.test/up-1"}"#)
        await respondSaved("saved", number: 6)

        // then
        #expect(await task.value == .finished(SaveTally(
            saved: 1, already: 0, inTrash: 0, alreadyNumbers: [], failures: [.disconnected], failedFileNames: ["a.pdf"]
        )))
    }

    @Test func 건별결과를받는쪽이멈추라하면_남은것을저장하지않고cancelled인지() async {
        // given
        let task = Task {
            await repository.save([.save(.text("a")), .save(.text("b"))]) { _, _ in false }
        }

        // when
        await respondSaved("saved", number: 1)

        // then
        #expect(await task.value == .cancelled)
        #expect(transport.requests.count == 1)
    }

    @Test func 서버가취소로답하면_서버오류실패로세는지() {
        // given
        var tally = SaveTally()

        // when
        tally.add(.cancelled)

        // then
        #expect(tally.failures == [.serverError])
    }
}
