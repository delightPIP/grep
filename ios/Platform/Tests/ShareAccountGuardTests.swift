import AuthDomain
import AuthInfrastructure
import Foundation
import GrepCoreTesting
import ItemDomain
import Testing
@testable import GrepPlatform

/// 계정이 바뀌면 공유 대기열을 지운다(#267, MOB-003 규칙 7, COM-006).
@MainActor
struct ShareAccountGuardTests {
    private let queue = FileShareQueue(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))

    private let failure = ShareFailureNotice(name: "https://example.com/a", reason: .serverError)

    private func entry(owner: String?) -> ShareQueueEntry {
        ShareQueueEntry(payload: .link(url: "https://example.com/\(UUID().uuidString)"), ownerSubject: owner)
    }

    @Test func 칸과받아둔파일이있을때_비우면_모두지워지는지() throws {
        // given
        let payload = try queue.storeFile(Data([1, 2]), fileName: "a.png")
        try queue.enqueue(ShareQueueEntry(payload: payload))
        try queue.enqueue(entry(owner: "user-a"))

        // when
        try queue.removeAll()

        // then
        #expect(queue.pending().isEmpty)
        let files = (try? FileManager.default.contentsOfDirectory(atPath: queue.directory.path)) ?? []
        #expect(files.isEmpty)
    }

    @Test func 대기열에칸이있을때_로그아웃하면_대기열을지우는지() async throws {
        // given
        try queue.enqueue(entry(owner: "user-a"))
        let auth = AuthStub(token: fakeAccessToken(subject: "user-a"))
        let guarded = ShareAccountGuard(wrapping: auth, queue: queue)

        // when
        try await guarded.signOut()

        // then
        #expect(queue.pending().isEmpty)
        #expect(auth.signOutCount == 1)
    }

    @Test func 대기열에칸이있을때_모든기기에서로그아웃하면_대기열을지우는지() async throws {
        // given
        try queue.enqueue(entry(owner: "user-a"))
        let guarded = ShareAccountGuard(wrapping: AuthStub(token: nil), queue: queue)

        // when
        try await guarded.signOutEverywhere()

        // then
        #expect(queue.pending().isEmpty)
    }

    @Test func 대기열과실패알림이있을때_세션이만료되면_세션만지우고둘다남기는지() async throws {
        // given: 받아 둔 파일도 대기열 폴더에 있다(MOB-003 규칙 9)
        let payload = try queue.storeFile(Data([1, 2]), fileName: "a.png")
        try queue.enqueue(ShareQueueEntry(payload: payload, ownerSubject: "user-a"))
        let log = FileShareFailureLog(directory: queue.directory)
        try log.record([failure], ownerSubject: "user-a")
        let filesBefore = try FileManager.default.contentsOfDirectory(atPath: queue.directory.path).sorted()
        let auth = AuthStub(token: fakeAccessToken(subject: "user-a"))
        let guarded = ShareAccountGuard(wrapping: auth, queue: queue)

        // when
        try await guarded.clearExpiredSession()

        // then
        #expect(auth.clearExpiredSessionCount == 1)
        #expect(auth.signOutCount == 0)
        #expect(queue.pending().map(\.payload) == [payload])
        #expect(try FileManager.default.contentsOfDirectory(atPath: queue.directory.path).sorted() == filesBefore)
        #expect(log.take(for: "user-a") == [failure])
    }

    @Test func 세션이만료돼공유가남았을때_같은계정으로다시로그인하면_대기열을그대로두는지() async throws {
        // given
        let mine = entry(owner: "user-a")
        try queue.enqueue(mine)
        let guarded = ShareAccountGuard(wrapping: AuthStub(token: fakeAccessToken(subject: "user-a")), queue: queue)
        try await guarded.clearExpiredSession()

        // when
        _ = try await guarded.signIn(.google)

        // then
        #expect(queue.pending().map(\.id) == [mine.id])
    }

    @Test func 실패알림이있을때_로그아웃하면_실패알림도지우는지() async throws {
        // given
        let log = FileShareFailureLog(directory: queue.directory)
        try log.record([failure], ownerSubject: "user-a")
        let guarded = ShareAccountGuard(wrapping: AuthStub(token: nil), queue: queue)

        // when
        try await guarded.signOut()

        // then
        #expect(log.take(for: "user-a").isEmpty)
    }

    @Test func 앞계정칸과새계정칸이있을때_다른계정으로로그인하면_앞계정칸만지우는지() async throws {
        // given
        let mine = entry(owner: "user-b")
        try queue.enqueue(entry(owner: "user-a"))
        try queue.enqueue(entry(owner: nil))
        try queue.enqueue(mine)
        let guarded = ShareAccountGuard(wrapping: AuthStub(token: fakeAccessToken(subject: "user-b")), queue: queue)

        // when
        let result = try await guarded.signIn(.google)

        // then
        #expect(result == .success)
        #expect(queue.pending().map(\.id) == [mine.id])
    }

    @Test func 대기열에칸이있을때_로그인이취소되면_대기열을건드리지않는지() async throws {
        // given
        try queue.enqueue(entry(owner: "user-a"))
        let guarded = ShareAccountGuard(wrapping: AuthStub(token: fakeAccessToken(subject: "user-b"), signInResult: .cancelled), queue: queue)

        // when
        _ = try await guarded.signIn(.google)

        // then
        #expect(queue.pending().count == 1)
    }
}

@MainActor
private final class AuthStub: AuthService {
    private let token: String?
    private let signInResult: SignInResult
    private(set) var signOutCount = 0
    private(set) var clearExpiredSessionCount = 0

    init(token: String?, signInResult: SignInResult = .success) {
        self.token = token
        self.signInResult = signInResult
    }

    func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult { signInResult }
    func signOut() async throws(AuthServiceError) { signOutCount += 1 }
    func clearExpiredSession() async throws(AuthServiceError) { clearExpiredSessionCount += 1 }
    func accessToken() async throws(AuthServiceError) -> String? { token }
}
