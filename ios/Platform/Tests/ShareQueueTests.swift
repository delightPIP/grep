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

    @Test func 대기열파일이깨졌을때_넣으면_깨진파일을옆에두고새칸만남는지() throws {
        // given
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: directory.appendingPathComponent("queue.json"))
        let queue = FileShareQueue(directory: directory)
        let added = entry(.text("새 글"))

        // when
        try queue.enqueue(added)

        // then
        #expect(queue.pending().map(\.id) == [added.id])
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(names.contains { $0.hasPrefix("queue-corrupt-") })
    }

    @Test func 대기열파일을읽을수없을때_넣으면_빈대기열로덮지않고던지는지() throws {
        // given
        let directory = makeDirectory()
        // queue.json 자리에 폴더를 두면 읽기가 실패한다.
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("queue.json"), withIntermediateDirectories: true)
        let queue = FileShareQueue(directory: directory)

        // when / then
        #expect(throws: (any Error).self) { try queue.enqueue(entry(.text("새 글"))) }
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent("queue.json").path, isDirectory: &isDirectory))
        #expect(isDirectory.boolValue)
    }

    @Test func 복사해둔첨부가있을때_대기열로옮기면_크기를적고원래자리는비우는지() throws {
        // given
        let queue = FileShareQueue(directory: makeDirectory())
        let source = FileManager.default.temporaryDirectory.appendingPathComponent("staged-\(UUID().uuidString)")
        try Data([1, 2, 3]).write(to: source)

        // when
        let payload = try queue.storeFile(movingFrom: source, fileName: "a.png")

        // then
        guard case .file(let fileName, let stored, let size) = payload else {
            Issue.record("파일 칸이 아님: \(payload)")
            return
        }
        #expect(fileName == "a.png")
        #expect(size == 3)
        #expect(!FileManager.default.fileExists(atPath: source.path))
        #expect(FileManager.default.fileExists(atPath: queue.directory.appendingPathComponent(stored).path))
    }

    @Test func 오래된본문파일과새본문파일이있을때_치우면_오래된것만지우는지() throws {
        // given
        let directory = makeDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let now = Date(timeIntervalSince1970: 1_000_000)
        let old = directory.appendingPathComponent("body-old.json")
        let fresh = directory.appendingPathComponent("body-fresh.json")
        let other = directory.appendingPathComponent("keep.json")
        for file in [old, fresh, other] { try Data("{}".utf8).write(to: file) }
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-3_000)], ofItemAtPath: old.path)
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-10)], ofItemAtPath: fresh.path)
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-3_000)], ofItemAtPath: other.path)

        // when
        BackgroundShareTransfer.removeStaleBodies(in: directory, olderThan: 1_000, now: now)

        // then
        #expect(!FileManager.default.fileExists(atPath: old.path))
        #expect(FileManager.default.fileExists(atPath: fresh.path))
        #expect(FileManager.default.fileExists(atPath: other.path))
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
