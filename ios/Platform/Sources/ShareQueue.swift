import Foundation
import ItemDomain

// 공유 확장 저장 대기열(#204, ADR-IOS-009 결정 3). 확장은 받은 자료를 넣기만 하고,
// 앱(또는 확장의 백그라운드 전송)이 대기열을 비우며 core `SaveRepository`로 저장한다.
// 같은 링크 판정과 저장은 서버가 한다(COM-001). 다시 보내도 `idempotencyKey`가 같아 두 번 저장되지 않는다.

/// 대기열 한 칸.
public struct ShareQueueEntry: Codable, Equatable, Sendable, Identifiable {
    public enum Payload: Codable, Equatable, Sendable {
        case link(url: String)
        case text(String)
        /// 앱 그룹 폴더에 복사해 둔 파일. `storedFileName`은 대기열 폴더 안 이름이다.
        case file(fileName: String, storedFileName: String, size: Int)
    }

    public let id: UUID
    public let payload: Payload
    /// 저장 요청의 `Idempotency-Key`. 다시 시도해도 바뀌지 않는다.
    public let idempotencyKey: UUID
    public let createdAt: Date
    /// 실패해 다시 시도한 횟수.
    public var attempts: Int
    /// 공유한 계정(접근 토큰 `sub`, #267). 다른 계정으로 저장하지 않는다(COM-006). 예전 칸은 nil.
    public let ownerSubject: String?

    public init(
        payload: Payload,
        ownerSubject: String? = nil,
        createdAt: Date = Date(),
        id: UUID = UUID(),
        idempotencyKey: UUID = UUID(),
        attempts: Int = 0
    ) {
        self.id = id
        self.payload = payload
        self.ownerSubject = ownerSubject
        self.idempotencyKey = idempotencyKey
        self.createdAt = createdAt
        self.attempts = attempts
    }
}

/// 대기열 계약. 기본 구현은 앱 그룹 폴더의 JSON 파일이다.
@MainActor
public protocol ShareQueue: AnyObject {
    func enqueue(_ entry: ShareQueueEntry) throws
    func pending() -> [ShareQueueEntry]
    func remove(id: UUID) throws
    func recordFailure(id: UUID) throws
    /// 칸과 받아 둔 파일을 모두 지운다(로그아웃·계정 바뀜, MOB-003 규칙 7).
    func removeAll() throws
}

/// 폴더 하나에 `queue.json`과 복사한 파일을 두는 대기열. 앱과 확장이 같은 앱 그룹 폴더를 쓴다.
@MainActor
public final class FileShareQueue: ShareQueue {
    public let directory: URL
    private var fileURL: URL { directory.appendingPathComponent("queue.json") }

    public init(directory: URL) {
        self.directory = directory
    }

    /// 앱 그룹 폴더 안 대기열. 앱 그룹을 쓸 수 없으면(권한 없음) nil.
    public static func appGroup(_ identifier: String = SharedContainer.appGroupID) -> FileShareQueue? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else { return nil }
        return FileShareQueue(directory: container.appendingPathComponent("ShareQueue", isDirectory: true))
    }

    public func enqueue(_ entry: ShareQueueEntry) throws {
        try update { $0 + [entry] }
    }

    public func pending() -> [ShareQueueEntry] {
        (try? load()) ?? []
    }

    public func remove(id: UUID) throws {
        try update { entries in
            if case .file(_, let stored, _) = entries.first(where: { $0.id == id })?.payload {
                try? FileManager.default.removeItem(at: directory.appendingPathComponent(stored))
            }
            return entries.filter { $0.id != id }
        }
    }

    public func recordFailure(id: UUID) throws {
        try update { entries in
            entries.map { entry in
                guard entry.id == id else { return entry }
                var next = entry
                next.attempts += 1
                return next
            }
        }
    }

    public func removeAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    /// 복사해 둔 파일을 대기열 폴더로 옮기고 파일 칸을 만든다. 바이트를 메모리에 올리지 않는다.
    public func storeFile(movingFrom source: URL, fileName: String) throws -> ShareQueueEntry.Payload {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let stored = "\(UUID().uuidString)-\(fileName)"
        let target = directory.appendingPathComponent(stored)
        try FileManager.default.moveItem(at: source, to: target)
        let size = (try FileManager.default.attributesOfItem(atPath: target.path)[.size] as? NSNumber)?.intValue ?? 0
        return .file(fileName: fileName, storedFileName: stored, size: size)
    }

    /// 공유 확장이 첨부를 복사해 둘 폴더. 대기열에 넣을 때 여기서 옮긴다.
    public var stagingDirectory: URL {
        directory.appendingPathComponent("Incoming", isDirectory: true)
    }

    /// 받은 파일 바이트를 대기열 폴더에 복사하고 파일 칸을 만든다.
    public func storeFile(_ data: Data, fileName: String) throws -> ShareQueueEntry.Payload {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let stored = "\(UUID().uuidString)-\(fileName)"
        try data.write(to: directory.appendingPathComponent(stored), options: .atomic)
        return .file(fileName: fileName, storedFileName: stored, size: data.count)
    }

    /// 앱과 확장이 같은 파일을 고치므로 읽고 고쳐 쓰는 동안 잠근다(U13-A-09).
    /// 파일을 읽지 못하면 빈 대기열로 덮지 않고 던진다.
    private func update(_ transform: ([ShareQueueEntry]) throws -> [ShareQueueEntry]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try ShareQueueFileLock.withLock(at: directory.appendingPathComponent("queue.lock")) {
            try write(transform(load()))
        }
    }

    /// 파일이 없으면 빈 대기열. 읽기 오류는 던진다. 내용이 깨졌으면 옆에 옮겨 두고 빈 대기열로 시작한다.
    private func load() throws -> [ShareQueueEntry] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        do {
            return try JSONDecoder().decode([ShareQueueEntry].self, from: data)
        } catch {
            let aside = directory.appendingPathComponent("queue-corrupt-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: fileURL, to: aside)
            return []
        }
    }

    private func write(_ entries: [ShareQueueEntry]) throws {
        try JSONEncoder().encode(entries).write(to: fileURL, options: .atomic)
    }
}

/// 프로세스 사이 배타 잠금(`flock`). 잠근 구간은 짧은 동기 파일 작업뿐이다.
enum ShareQueueFileLock {
    struct LockError: Error {
        let code: Int32
    }

    static func withLock<T>(at url: URL, _ body: () throws -> T) throws -> T {
        let descriptor = open(url.path, O_CREAT | O_RDWR, 0o600)
        guard descriptor >= 0 else { throw LockError(code: errno) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else { throw LockError(code: errno) }
        defer { flock(descriptor, LOCK_UN) }
        return try body()
    }
}

// MARK: - 비우기

/// 한 칸을 저장한 결과.
public enum ShareSaveResult: Equatable, Sendable {
    /// 저장됨·이미 저장됨·휴지통에 있음. 대기열에서 뺀다.
    case done
    /// 로그인이 끝났다. 여기서 멈추고 다음에 다시 한다.
    case sessionExpired
    /// 연결 끊김·응답 없음·서버 오류. 남겨 두고 다음에 다시 한다.
    case retryLater
    /// 받지 않는 형식·크기 초과처럼 다시 보내도 안 되는 거절. 대기열에서 빼고 저장 건수에는 세지 않는다.
    case rejected
}

@MainActor
public protocol ShareSaving: AnyObject {
    func save(_ entry: ShareQueueEntry) async -> ShareSaveResult
    /// 이 칸이 실패한 이유(#269 알림 문구). 모르면 nil. 이유 없는 거절(다른 계정 칸)은 알리지 않는다.
    func failureReason(for id: UUID) -> SaveFailure?
}

public extension ShareSaving {
    func failureReason(for id: UUID) -> SaveFailure? { nil }
}

public struct ShareDrainResult: Equatable, Sendable {
    public let doneCount: Int
    public let remainingCount: Int
    public let isSessionExpired: Bool
}

/// 대기열을 앞에서부터 비운다. 세션이 끝나면 멈춘다.
/// 거절되거나 다시 시도가 `maxAttempts`에 닿으면 끝내 실패로 보고 빼며, `failureLog`에 남긴다(#269).
@MainActor
public final class ShareQueueDrainer {
    /// 다시 시도 상한(MOB-003 값, core `ShareQueueRules`). 앱을 열 때마다 비우므로 다섯 번 열 동안 못 올리면 알린다.
    public static let defaultMaxAttempts = ShareQueueRules.maxAttempts

    private let queue: any ShareQueue
    private let saver: any ShareSaving
    private let failureLog: FileShareFailureLog?
    private let maxAttempts: Int

    public init(
        queue: any ShareQueue,
        saver: any ShareSaving,
        failureLog: FileShareFailureLog? = nil,
        maxAttempts: Int = ShareQueueDrainer.defaultMaxAttempts
    ) {
        self.queue = queue
        self.saver = saver
        self.failureLog = failureLog
        self.maxAttempts = maxAttempts
    }

    @discardableResult
    public func drain() async -> ShareDrainResult {
        var done = 0
        for entry in queue.pending() {
            switch await saver.save(entry) {
            case .done:
                try? queue.remove(id: entry.id)
                done += 1
            case .retryLater where entry.attempts + 1 >= maxAttempts:
                giveUp(entry, reason: saver.failureReason(for: entry.id) ?? .disconnected)
            case .retryLater:
                try? queue.recordFailure(id: entry.id)
            case .rejected:
                giveUp(entry, reason: saver.failureReason(for: entry.id))
            case .sessionExpired:
                return ShareDrainResult(doneCount: done, remainingCount: queue.pending().count, isSessionExpired: true)
            }
        }
        return ShareDrainResult(doneCount: done, remainingCount: queue.pending().count, isSessionExpired: false)
    }

    /// 끝내 실패한 칸을 빼고, 이유가 있으면 알림으로 남긴다.
    private func giveUp(_ entry: ShareQueueEntry, reason: SaveFailure?) {
        try? queue.remove(id: entry.id)
        guard let reason else { return }
        try? failureLog?.record([ShareFailureNotice(name: entry.payload.displayName, reason: reason)], ownerSubject: entry.ownerSubject)
    }
}

extension ShareQueueEntry.Payload {
    private static let textPreviewLength = 24

    /// 알림에 보일 이름. 링크는 주소, 글은 앞 24자, 파일은 파일 이름.
    var displayName: String {
        switch self {
        case .link(let url): url
        case .text(let text): String(text.prefix(Self.textPreviewLength))
        case .file(let fileName, _, _): fileName
        }
    }
}
