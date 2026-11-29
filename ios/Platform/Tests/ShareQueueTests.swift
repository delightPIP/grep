import Foundation
@testable import GrepPlatform
import Testing

/// 공유 확장 기반(#204, ADR-IOS-009 결정 3): 앱 그룹 대기열, 대기열 비우기, 공용 키체인 질의.
@MainActor
struct ShareQueueTests {
    private func makeDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("share-queue-\(UUID().uuidString)", isDirectory: true)
    }

    private func entry(_ payload: ShareQueueEntry.Payload) -> ShareQueueEntry {
        ShareQueueEntry(payload: payload, createdAt: Date(timeIntervalSince1970: 1_000))
    }

    // MARK: 대기열

    @Test func 넣은항목을_다른인스턴스에서읽으면_넣은차례대로남아있는지() throws {
        // given
        let directory = makeDirectory()
        let first = entry(.link(url: "https://example.com/a"))
        let second = entry(.text("붙여 넣은 글"))
        try FileShareQueue(directory: directory).enqueue(first)
        try FileShareQueue(directory: directory).enqueue(second)

        // when
        let pending = FileShareQueue(directory: directory).pending()

        // then
        #expect(pending.map(\.id) == [first.id, second.id])
        #expect(pending.map(\.payload) == [first.payload, second.payload])
    }

    @Test func 항목이둘있을때_하나를빼면_남은것만읽히는지() throws {
        // given
        let queue = FileShareQueue(directory: makeDirectory())
        let first = entry(.link(url: "https://example.com/a"))
        let second = entry(.link(url: "https://example.com/b"))
        try queue.enqueue(first)
        try queue.enqueue(second)

        // when
        try queue.remove(id: first.id)

        // then
        #expect(queue.pending().map(\.id) == [second.id])
    }

    @Test func 칸이있을때_실패를적으면_시도횟수가늘고키는그대로인지() throws {
        // given
        let queue = FileShareQueue(directory: makeDirectory())
        let item = entry(.link(url: "https://example.com/a"))
        try queue.enqueue(item)

        // when
        try queue.recordFailure(id: item.id)
        try queue.recordFailure(id: item.id)

        // then
        let stored = try #require(queue.pending().first)
        #expect(stored.attempts == 2)
        #expect(stored.idempotencyKey == item.idempotencyKey)
    }

    @Test func 대기열파일이없으면_빈목록인지() {
        // given / when / then
        #expect(FileShareQueue(directory: makeDirectory()).pending().isEmpty)
    }

    // MARK: 비우기

    @Test func 저장됨과이미있음과실패가섞였을때_대기열을비우면_저장되거나이미있는것은빼고실패한것은남기는지() async throws {
        // given
        let queue = FileShareQueue(directory: makeDirectory())
        let saved = entry(.link(url: "https://example.com/saved"))
        let failing = entry(.link(url: "https://example.com/offline"))
        let duplicate = entry(.text("이미 있는 글"))
        for item in [saved, failing, duplicate] { try queue.enqueue(item) }
        let saver = SaverStub(results: [saved.id: .done, failing.id: .retryLater, duplicate.id: .done])

        // when
        let result = await ShareQueueDrainer(queue: queue, saver: saver).drain()

        // then
        #expect(result == ShareDrainResult(doneCount: 2, remainingCount: 1, isSessionExpired: false))
        #expect(queue.pending().map(\.id) == [failing.id])
        #expect(queue.pending().first?.attempts == 1)
        #expect(saver.savedIDs == [saved.id, failing.id, duplicate.id])
    }

    @Test func 세션이끝났을때_대기열을비우면_그자리에서멈추고뒤항목은건드리지않는지() async throws {
        // given
        let queue = FileShareQueue(directory: makeDirectory())
        let first = entry(.link(url: "https://example.com/1"))
        let second = entry(.link(url: "https://example.com/2"))
        try queue.enqueue(first)
        try queue.enqueue(second)
        let saver = SaverStub(results: [first.id: .sessionExpired, second.id: .done])

        // when
        let result = await ShareQueueDrainer(queue: queue, saver: saver).drain()

        // then
        #expect(result == ShareDrainResult(doneCount: 0, remainingCount: 2, isSessionExpired: true))
        #expect(saver.savedIDs == [first.id])
        #expect(queue.pending().first?.attempts == 0)
    }

    // MARK: 공용 키체인

    @Test func 접근그룹이있으면_키체인질의에그룹을넣는지() {
        // given / when
        let query = KeychainSessionStore.baseQuery(service: "s", account: "a", accessGroup: "TEAM.com.unwrap.grep.shared")

        // then
        #expect(query[kSecAttrAccessGroup as String] as? String == "TEAM.com.unwrap.grep.shared")
        #expect(query[kSecAttrService as String] as? String == "s")
    }

    @Test func 접근그룹이없으면_질의에그룹을넣지않는지() {
        // given / when
        let query = KeychainSessionStore.baseQuery(service: "s", account: "a", accessGroup: nil)

        // then
        #expect(query[kSecAttrAccessGroup as String] == nil)
    }

    @Test(arguments: [("ABCDE12345.com.unwrap.grep.shared", "ABCDE12345.com.unwrap.grep.shared"), (".com.unwrap.grep.shared", nil), ("", nil)] as [(String, String?)])
    func 서명팀접두가비면_공용키체인을쓰지않는지(raw: String, expected: String?) {
        // given / when / then
        #expect(SharedContainer.keychainAccessGroup(fromInfoValue: raw) == expected)
    }
}

@MainActor
private final class SaverStub: ShareSaving {
    private let results: [UUID: ShareSaveResult]
    private(set) var savedIDs: [UUID] = []

    init(results: [UUID: ShareSaveResult]) {
        self.results = results
    }

    func save(_ entry: ShareQueueEntry) async -> ShareSaveResult {
        savedIDs.append(entry.id)
        return results[entry.id] ?? .retryLater
    }
}
