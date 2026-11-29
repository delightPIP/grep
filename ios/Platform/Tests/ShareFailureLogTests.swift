import Foundation
import GrepCore
@testable import GrepPlatform
import Testing

/// 공유로 끝내 저장하지 못한 것을 쌓아 두고 터미널이 꺼내 가게 한다(#269, MOB-003 규칙 6).
@MainActor
struct ShareFailureLogTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var queue: FileShareQueue { FileShareQueue(directory: directory) }
    private var log: FileShareFailureLog { FileShareFailureLog(directory: directory) }

    @Test func 쌓은실패를_다른인스턴스에서꺼내면_한번만나오는지() throws {
        // given
        let notice = ShareFailureNotice(name: "a.zip", reason: .unsupportedFormat(fileExtension: "zip"))
        try log.record([notice])

        // when
        let first = log.take()
        let second = log.take()

        // then
        #expect(first == [notice])
        #expect(second.isEmpty)
    }

    @Test func 서버가거절할때_대기열을비우면_대기열에서빼고이름과이유를쌓는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .file(fileName: "a.zip", storedFileName: "x-a.zip", size: 1)))
        let saver = ReasonSaverStub(result: .rejected, reason: .unsupportedFormat(fileExtension: "zip"))
        let drainer = ShareQueueDrainer(queue: queue, saver: saver, failureLog: log)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().isEmpty)
        #expect(log.take() == [ShareFailureNotice(name: "a.zip", reason: .unsupportedFormat(fileExtension: "zip"))])
    }

    @Test func 이유없이거절될때_대기열을비우면_알리지않고빼기만하는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .link(url: "https://example.com/a")))
        let drainer = ShareQueueDrainer(queue: queue, saver: ReasonSaverStub(result: .rejected, reason: nil), failureLog: log)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().isEmpty)
        #expect(log.take().isEmpty)
    }

    @Test func 다시시도가상한에닿았을때_대기열을비우면_대기열에서빼고실패로쌓는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .link(url: "https://example.com/a"), attempts: 2))
        let saver = ReasonSaverStub(result: .retryLater, reason: .serverError)
        let drainer = ShareQueueDrainer(queue: queue, saver: saver, failureLog: log, maxAttempts: 3)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().isEmpty)
        #expect(log.take() == [ShareFailureNotice(name: "https://example.com/a", reason: .serverError)])
    }

    @Test func 다시시도가상한전일때_대기열을비우면_남겨두고알리지않는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .text("짧은 메모"), attempts: 0))
        let drainer = ShareQueueDrainer(queue: queue, saver: ReasonSaverStub(result: .retryLater, reason: .disconnected), failureLog: log, maxAttempts: 3)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().map(\.attempts) == [1])
        #expect(log.take().isEmpty)
    }
}

@MainActor
private final class ReasonSaverStub: ShareSaving {
    private let result: ShareSaveResult
    private let reason: SaveFailure?

    init(result: ShareSaveResult, reason: SaveFailure?) {
        self.result = result
        self.reason = reason
    }

    func save(_ entry: ShareQueueEntry) async -> ShareSaveResult { result }
    func failureReason(for id: UUID) -> SaveFailure? { reason }
}
