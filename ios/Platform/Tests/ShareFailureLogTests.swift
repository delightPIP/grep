import Foundation
import GrepCoreTesting
import ItemDomain
import Testing
@testable import GrepPlatform

/// 공유로 끝내 저장하지 못한 것을 쌓아 두고 터미널이 꺼내 가게 한다(#269, MOB-003 규칙 6).
@MainActor
struct ShareFailureLogTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var queue: FileShareQueue { FileShareQueue(directory: directory) }
    private var log: FileShareFailureLog { FileShareFailureLog(directory: directory) }

    @Test func 쌓은실패를_다른인스턴스에서꺼내면_한번만나오는지() throws {
        // given
        let notice = ShareFailureNotice(name: "a.zip", reason: .unsupportedFormat(fileExtension: "zip"))
        try log.record([notice], ownerSubject: "user-a")

        // when
        let first = log.take(for: "user-a")
        let second = log.take(for: "user-a")

        // then
        #expect(first == [notice])
        #expect(second.isEmpty)
    }

    @Test func 두계정의실패가쌓였을때_한계정으로꺼내면_그계정것만나오고나머지는지워지는지() throws {
        // given: 주소·글 앞부분·파일 이름은 다른 계정에 보이면 안 된다(MOB-003 규칙 7, COM-006)
        let mine = ShareFailureNotice(name: "https://example.com/b", reason: .serverError)
        try log.record([ShareFailureNotice(name: "앞 계정 메모", reason: .serverError)], ownerSubject: "user-a")
        try log.record([mine], ownerSubject: "user-b")

        // when
        let taken = log.take(for: "user-b")

        // then
        #expect(taken == [mine])
        #expect(log.take(for: "user-a").isEmpty)
    }

    @Test func 계정을적지않은예전파일이있을때_꺼내면_보이지않고파일을지우는지() throws {
        // given: 앞 버전은 알림 목록만 썼다. 누구 것인지 알 수 없다
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("failures.json")
        try Data(#"[{"name":"https://example.com/a","reason":{"kind":"serverError"}}]"#.utf8).write(to: file)

        // when
        let taken = log.take(for: "user-a")

        // then
        #expect(taken.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test func 앞계정의실패가남았을때_다른계정으로로그인해터미널이꺼내면_보이지않는지() async throws {
        // given
        try log.record([ShareFailureNotice(name: "앞 계정 메모", reason: .serverError)], ownerSubject: "user-a")
        let inbox = AccountShareFailureInbox(log: log, authService: FakeAuthService(token: fakeAccessToken(subject: "user-b")))

        // when
        let taken = try await inbox.take()

        // then
        #expect(taken.isEmpty)
    }

    @Test func 세션이만료됐다같은계정으로로그인했을때_터미널이꺼내면_남은실패가나오는지() async throws {
        // given
        let notice = ShareFailureNotice(name: "https://example.com/a", reason: .serverError)
        try log.record([notice], ownerSubject: "user-a")
        let auth = FakeAuthService(token: nil)
        let inbox = AccountShareFailureInbox(log: log, authService: auth)
        let takenWithoutSession = try await inbox.take()

        // when
        auth.token = fakeAccessToken(subject: "user-a")
        let taken = try await inbox.take()

        // then
        #expect(takenWithoutSession.isEmpty)
        #expect(taken == [notice])
    }

    @Test func 서버가거절할때_대기열을비우면_대기열에서빼고이름과이유를쌓는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .file(fileName: "a.zip", storedFileName: "x-a.zip", size: 1), ownerSubject: "user-a"))
        let saver = ReasonSaverStub(result: .rejected, reason: .unsupportedFormat(fileExtension: "zip"))
        let drainer = ShareQueueDrainer(queue: queue, saver: saver, failureLog: log)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().isEmpty)
        #expect(log.take(for: "user-a") == [ShareFailureNotice(name: "a.zip", reason: .unsupportedFormat(fileExtension: "zip"))])
    }

    @Test func 이유없이거절될때_대기열을비우면_알리지않고빼기만하는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .link(url: "https://example.com/a"), ownerSubject: "user-a"))
        let drainer = ShareQueueDrainer(queue: queue, saver: ReasonSaverStub(result: .rejected, reason: nil), failureLog: log)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().isEmpty)
        #expect(log.take(for: "user-a").isEmpty)
    }

    @Test func 다시시도가상한에닿았을때_대기열을비우면_대기열에서빼고실패로쌓는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .link(url: "https://example.com/a"), ownerSubject: "user-a", attempts: 2))
        let saver = ReasonSaverStub(result: .retryLater, reason: .serverError)
        let drainer = ShareQueueDrainer(queue: queue, saver: saver, failureLog: log, maxAttempts: 3)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().isEmpty)
        #expect(log.take(for: "user-a") == [ShareFailureNotice(name: "https://example.com/a", reason: .serverError)])
    }

    @Test func 다시시도가상한전일때_대기열을비우면_남겨두고알리지않는지() async throws {
        // given
        let queue = queue
        try queue.enqueue(ShareQueueEntry(payload: .text("짧은 메모"), ownerSubject: "user-a", attempts: 0))
        let drainer = ShareQueueDrainer(queue: queue, saver: ReasonSaverStub(result: .retryLater, reason: .disconnected), failureLog: log, maxAttempts: 3)

        // when
        await drainer.drain()

        // then
        #expect(queue.pending().map(\.attempts) == [1])
        #expect(log.take(for: "user-a").isEmpty)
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
