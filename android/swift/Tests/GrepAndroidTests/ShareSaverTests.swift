import FileTesting
import Foundation
import ItemDomain
import ItemTesting
import Testing
@testable import GrepAndroid

@MainActor
struct ShareSaverTests {
    private let item = ItemSummary(
        number: 7, kind: .link, title: "결제 가이드", source: "a.com", status: .received, tags: [],
        savedAt: "2026-11-27T10:00:00+09:00"
    )
    private let saveItem = SaveItemUseCaseStub()
    private let createUpload = CreateUploadUseCaseStub()
    private let files = FakeFilePort()

    private func saver(isSignedIn: Bool = true) -> ShareSaver {
        let session = ShareSaveSession(subject: "user-a", saveItem: saveItem, createUpload: createUpload)
        return ShareSaver(session: { isSignedIn ? session : nil }, files: files)
    }

    @Test
    func 로그인하지않았을때_공유로받은링크를저장하면_서버를부르지않고로그인안내인지() async {
        // given
        let saver = saver(isSignedIn: false)

        // when
        let outcome = await saver.save(.link("https://a.com"), idempotencyKey: UUID())

        // then
        #expect(outcome == .notSignedIn)
        #expect(saveItem.received.isEmpty)
    }

    @Test
    func 링크를저장할때_서버가저장하면_같은멱등키로보내고저장결과JSON을만드는지() async throws {
        // given
        saveItem.outcome = .saved(item)
        let key = try #require(UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF"))

        // when
        let outcome = await saver().save(.link("https://a.com"), idempotencyKey: key)

        // then
        #expect(saveItem.received == [SaveItemCall(request: .link(url: "https://a.com"), idempotencyKey: key.uuidString)])
        #expect(
            ShareSaveEncoder.encode(outcome)
                == #"{"kind":"link","number":7,"result":"saved","status":"received","title":"결제 가이드"}"#
        )
    }

    @Test
    func 연결이끊겼을때_저장하면_다시시도할결과인지() async {
        // given
        saveItem.outcome = .failed(.disconnected)

        // when
        let outcome = await saver().save(.text("메모"), idempotencyKey: UUID())

        // then
        #expect(outcome == .retryable(.disconnected))
        #expect(ShareSaveEncoder.encode(.retryable(.disconnected)) == #"{"reason":"disconnected","result":"retry"}"#)
    }

    @Test
    func 파일을저장할때_업로드자리를받으면_등록한파일을올리고파일로저장하는지() async {
        // given
        createUpload.outcome = .created(uploadID: "up-1", uploadURL: "https://s/u")
        saveItem.outcome = .saved(item)

        // when
        let outcome = await saver().save(.file(id: "share-1", name: "a.pdf", size: 1024), idempotencyKey: UUID())

        // then
        #expect(createUpload.received == [CreateUploadCall(fileName: "a.pdf", size: 1024)])
        #expect(files.uploads.map(\.fileID) == ["share-1"])
        #expect(files.uploads.map(\.uploadURL) == ["https://s/u"])
        #expect(saveItem.received.map(\.request) == [.file(uploadID: "up-1")])
        #expect(outcome == .saved(item))
    }

    @Test(arguments: [
        (UploadSlotOutcome.sessionExpired, ShareSaveOutcome.sessionExpired),
        (.failed(.timedOut), .retryable(.timedOut)),
        (.cancelled, .cancelled),
    ])
    func 업로드자리를받지못했을때_파일을저장하면_올리지않고이유를돌려주는지(
        slot: UploadSlotOutcome, expected: ShareSaveOutcome
    ) async {
        // given
        createUpload.outcome = slot

        // when
        let outcome = await saver().save(.file(id: "share-1", name: "a.pdf", size: 1024), idempotencyKey: UUID())

        // then
        #expect(outcome == expected)
        #expect(files.uploads.isEmpty)
        #expect(saveItem.received.isEmpty)
    }

    @Test
    func 실패종류마다_결과를나누면_망문제는다시시도이고형식크기는멈추는지() {
        // given & when & then
        #expect(ShareSaver.outcome(of: SaveFailure.timedOut) == .retryable(.timedOut))
        #expect(ShareSaver.outcome(of: SaveFailure.serverError) == .retryable(.serverError))
        #expect(ShareSaver.outcome(of: SaveFailure.unsupportedFormat(fileExtension: "exe")) == .failed(.unsupportedFormat(fileExtension: "exe")))
        #expect(ShareSaveEncoder.encode(.failed(.tooLarge(fileName: "a", bytes: 1))) == #"{"bytes":1,"fileName":"a","reason":"tooLarge","result":"failed"}"#)
        #expect(ShareSaveEncoder.encode(.failed(.unsupportedFormat(fileExtension: "zip"))) == #"{"fileExtension":"zip","reason":"unsupportedFormat","result":"failed"}"#)
    }
}
