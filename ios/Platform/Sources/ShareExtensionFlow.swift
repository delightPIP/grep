import Foundation

// 공유 확장 한 번의 흐름(#216). 받은 것을 #204 대기열에 넣고 바로 비워 본다.
// 저장은 대기열로만 한다. 확장이 끝나 결과를 못 받으면 칸이 남아 앱이 다음에 비운다.

/// 다른 앱이 공유한 것 하나.
public enum ShareInput: Equatable, Sendable {
    case link(URL)
    case text(String)
    case file(Data, fileName: String)
}

/// 서버가 돌려준 저장 결과 하나(시트에 보일 것).
public enum ShareSavedItem: Equatable, Sendable {
    case saved(number: Int, title: String, source: String?)
    case duplicate(number: Int)
    case inTrash(number: Int)
}

/// 공유 시트에 보일 끝 상태.
public enum ShareFlowOutcome: Equatable, Sendable {
    /// 이 기기에 로그인 세션이 없다. 대기열에 넣지 않는다.
    case loginRequired
    /// 저장을 마쳤다. 받은 순서대로 한 칸씩이고, 거절된 칸은 nil이다(MOB-003 규칙 5).
    case done([ShareSavedItem?])
    /// 아직 올리지 못해 대기열에 남은 칸 수.
    case queued(count: Int)
    /// 받지 않는 형식·크기 초과로 거절됐다.
    case rejected
    /// 공유한 것을 읽지 못했거나 대기열에 넣지 못했다.
    case unreadable
}

@MainActor
public final class ShareExtensionFlow {
    private let queue: FileShareQueue
    private let hasSession: @MainActor () -> Bool
    private let ownerSubject: String?
    private let saver: any ShareSaving
    private let detail: @MainActor (UUID) -> ShareSavedItem?
    private let waitLimit: Duration
    private let failureLog: FileShareFailureLog?

    /// - Parameter waitLimit: 시트가 결과를 기다리는 최대 시간. 백그라운드 전송은 연결이 없으면
    ///   실패하지 않고 기다리므로, 넘기면 남은 칸을 대기로 보이고 전송은 시스템에 맡긴다.
    public init(
        queue: FileShareQueue,
        hasSession: @escaping @MainActor () -> Bool,
        ownerSubject: String? = nil,
        saver: any ShareSaving,
        detail: @escaping @MainActor (UUID) -> ShareSavedItem?,
        waitLimit: Duration = .seconds(5),
        failureLog: FileShareFailureLog? = nil
    ) {
        self.queue = queue
        self.hasSession = hasSession
        self.ownerSubject = ownerSubject
        self.saver = saver
        self.detail = detail
        self.waitLimit = waitLimit
        self.failureLog = failureLog
    }

    public func run(_ inputs: [ShareInput]) async -> ShareFlowOutcome {
        guard hasSession() else { return .loginRequired }
        guard !inputs.isEmpty, let ids = try? enqueue(inputs) else { return .unreadable }

        await drainWithinLimit()

        let remaining = queue.pending().filter { ids.contains($0.id) }.count
        if remaining > 0 { return .queued(count: remaining) }
        let results = ids.map(detail)
        return results.allSatisfy { $0 == nil } ? .rejected : .done(results)
    }

    /// 비우기가 끝나거나 `waitLimit`이 지나면 돌아온다. 비우기는 멈추지 않고 이어 간다.
    private func drainWithinLimit() async {
        let drainer = ShareQueueDrainer(queue: queue, saver: saver, failureLog: failureLog)
        let limit = waitLimit
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let gate = ResumeOnce(continuation)
            Task { @MainActor in
                await drainer.drain()
                gate.resume()
            }
            Task { @MainActor in
                try? await Task.sleep(for: limit)
                gate.resume()
            }
        }
    }

    private func enqueue(_ inputs: [ShareInput]) throws -> [UUID] {
        try inputs.map { input in
            let entry = ShareQueueEntry(payload: try payload(of: input), ownerSubject: ownerSubject)
            try queue.enqueue(entry)
            return entry.id
        }
    }

    private func payload(of input: ShareInput) throws -> ShareQueueEntry.Payload {
        switch input {
        case .link(let url): .link(url: url.absoluteString)
        case .text(let text): .text(text)
        case .file(let data, let fileName): try queue.storeFile(data, fileName: fileName)
        }
    }
}

/// 먼저 끝난 쪽만 이어 가게 한다.
@MainActor
private final class ResumeOnce {
    private var continuation: CheckedContinuation<Void, Never>?

    init(_ continuation: CheckedContinuation<Void, Never>) {
        self.continuation = continuation
    }

    func resume() {
        continuation?.resume()
        continuation = nil
    }
}
