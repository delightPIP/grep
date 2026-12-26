import Foundation
import ItemDomain
import ItemTesting
import Testing
@testable import GrepPlatform

/// 대기열 한 칸을 저장 UseCase로 저장하는 `CoreShareSaver`(#204). 같은 링크 판정은 서버가 한다(COM-001).
@MainActor
struct CoreShareSaverTests {
    private nonisolated static let item = ItemSummary(
        number: 30, kind: .link, title: "제목", source: "example.com", status: .ready, tags: [],
        savedAt: "2026-11-26T05:03:00Z"
    )
    private let saveItem = SaveItemUseCaseStub()
    private let createUpload = CreateUploadUseCaseStub()
    private let uploader = UploaderStub()

    /// `subject`는 지금 로그인한 계정이다. `isSignedIn`이 false면 세션이 없다.
    private func makeSaver(subject: String? = "user-a", isSignedIn: Bool = true) -> CoreShareSaver {
        let session = ShareSaveSession(subject: subject, saveItem: saveItem, createUpload: createUpload)
        return CoreShareSaver(
            session: { isSignedIn ? session : nil },
            fileDirectory: FileManager.default.temporaryDirectory,
            uploader: uploader
        )
    }

    @Test(arguments: [
        (SaveOutcome.saved(CoreShareSaverTests.item), ShareSavedItem.saved(number: 30, title: "제목", source: "example.com")),
        (.duplicate(CoreShareSaverTests.item), .duplicate(number: 30)),
        (.inTrash(CoreShareSaverTests.item), .inTrash(number: 30)),
    ])
    func 서버가저장했거나이미있다고답할때_저장하면_대기열에서빼고결과를칸별로기억하는지(
        saved: SaveOutcome, expected: ShareSavedItem
    ) async {
        // given
        saveItem.outcome = saved
        let saver = makeSaver()
        let entry = ShareQueueEntry(payload: .link(url: "https://example.com/a"))

        // when
        let outcome = await saver.save(entry)

        // then
        #expect(outcome == .done)
        #expect(saver.detail(for: entry.id) == expected)
        #expect(saveItem.received == [
            SaveItemCall(request: .link(url: "https://example.com/a"), idempotencyKey: entry.idempotencyKey.uuidString),
        ])
    }

    @Test func 서버가세션만료로답할때_저장하면_세션만료로멈추는지() async {
        // given
        saveItem.outcome = .sessionExpired

        // when
        let outcome = await makeSaver().save(ShareQueueEntry(payload: .text("글")))

        // then
        #expect(outcome == .sessionExpired)
    }

    @Test func 로그인하지않았을때_저장하면_보내지않고세션만료로멈추는지() async {
        // given
        saveItem.outcome = .saved(Self.item)
        let saver = makeSaver(isSignedIn: false)

        // when
        let outcome = await saver.save(ShareQueueEntry(payload: .text("글")))

        // then
        #expect(outcome == .sessionExpired)
        #expect(saveItem.received.isEmpty)
    }

    @Test func 연결이끊겼을때_저장하면_다시시도로남기고칸별로실패이유를기억하는지() async {
        // given
        saveItem.outcome = .failed(.disconnected)
        let saver = makeSaver()
        let entry = ShareQueueEntry(payload: .link(url: "https://example.com/a"))

        // when
        let outcome = await saver.save(entry)

        // then
        #expect(outcome == .retryLater)
        #expect(saver.failureReason(for: entry.id) == .disconnected)
    }

    @Test func 파일을받았을때_저장하면_업로드자리를받아올린뒤그자리로저장하는지() async {
        // given
        createUpload.outcome = .created(uploadID: "up-1", uploadURL: "https://upload.example/up-1")
        saveItem.outcome = .saved(Self.item)
        let entry = ShareQueueEntry(payload: .file(fileName: "캡처.png", storedFileName: "abc-캡처.png", size: 10))

        // when
        let outcome = await makeSaver().save(entry)

        // then
        #expect(outcome == .done)
        #expect(createUpload.received == [CreateUploadCall(fileName: "캡처.png", size: 10)])
        #expect(uploader.uploads.map(\.1) == ["https://upload.example/up-1"])
        #expect(uploader.uploads.first?.0.lastPathComponent == "abc-캡처.png")
        #expect(saveItem.received.map(\.request) == [.file(uploadID: "up-1")])
    }

    @Test func 파일올리기가실패할때_저장하면_서버에저장하지않고다시시도로남기는지() async {
        // given
        createUpload.outcome = .created(uploadID: "up-1", uploadURL: "https://upload.example/up-1")
        uploader.fails = true
        let entry = ShareQueueEntry(payload: .file(fileName: "a.pdf", storedFileName: "x-a.pdf", size: 10))

        // when
        let outcome = await makeSaver().save(entry)

        // then
        #expect(outcome == .retryLater)
        #expect(saveItem.received.isEmpty)
    }

    @Test(arguments: ["user-b", nil])
    func 다른계정이넣은칸일때_저장하면_보내지않고거절하는지(subject: String?) async {
        // given
        saveItem.outcome = .saved(Self.item)
        let saver = makeSaver(subject: subject)
        let entry = ShareQueueEntry(payload: .link(url: "https://example.com/a"), ownerSubject: "user-a")

        // when
        let outcome = await saver.save(entry)

        // then
        #expect(outcome == .rejected)
        #expect(saveItem.received.isEmpty)
    }
}

@MainActor
private final class UploaderStub: ShareFileUploading {
    var fails = false
    private(set) var uploads: [(URL, String)] = []

    func upload(fileAt url: URL, to uploadURL: String) async -> Bool {
        uploads.append((url, uploadURL))
        return !fails
    }
}
