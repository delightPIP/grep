import Foundation
import ItemDomain
import UniformTypeIdentifiers

// 공유 확장 한 번의 흐름(#216). 받은 것을 #204 대기열에 넣고 바로 비워 본다.
// 저장은 대기열로만 한다. 확장이 끝나 결과를 못 받으면 칸이 남아 앱이 다음에 비운다.

/// 다른 앱이 공유한 것 하나.
public enum ShareInput: Equatable, Sendable {
    case link(URL)
    case text(String)
    /// 공유 시트가 넘긴 파일을 복사해 둔 곳. 메모리에 올리지 않고 대기열에 넣을 때 옮긴다(U13-A-03).
    case file(URL, fileName: String)
}

extension ShareInput {
    /// 여러 건 결과에서 종류별로 세는 낱말(MOB-003 규칙 5). Android `shareKindWord`와 같다.
    public var kindWord: String {
        switch self {
        case .link: return "링크"
        case .text: return "글"
        case .file(_, let fileName):
            // 확장자가 없거나 모르는 파일은 형식을 밝히지 않은 이미지뿐이다(`ShareInputReader`).
            guard let type = UTType(filenameExtension: (fileName as NSString).pathExtension), type.isDeclared,
                  !type.conforms(to: .image)
            else { return "이미지" }
            return type.conforms(to: .pdf) ? "PDF" : "파일"
        }
    }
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
    /// 모두 거절됐는데 이유를 모른다.
    case rejected
    /// 모두 거절됐고 이유를 안다. 받은 순서대로 한 건에 하나씩이다(COM-004).
    case rejectedBecause([SaveFailure])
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
        guard !inputs.isEmpty, let ids = try? enqueue(inputs) else {
            discardStagedFiles(inputs)
            return .unreadable
        }

        let drained = await drainWithinLimit()
        // MOB-003 규칙 2: 갱신 토큰이 거절되면 규칙 1처럼 저장하지 않고 대기열에도 두지 않는다(U13-A-05).
        if drained?.isSessionExpired == true {
            ids.forEach { try? queue.remove(id: $0) }
            return .loginRequired
        }

        let remaining = queue.pending().filter { ids.contains($0.id) }.count
        if remaining > 0 { return .queued(count: remaining) }
        let results = ids.map(detail)
        guard results.allSatisfy({ $0 == nil }) else { return .done(results) }
        let reasons = ids.compactMap { saver.failureReason(for: $0) }
        return reasons.isEmpty ? .rejected : .rejectedBecause(reasons)
    }

    /// 비우기가 끝나거나 `waitLimit`이 지나면 돌아온다. 비우기는 멈추지 않고 이어 간다.
    /// 시간 안에 끝났으면 그 결과, 아니면 nil.
    private func drainWithinLimit() async -> ShareDrainResult? {
        let drainer = ShareQueueDrainer(queue: queue, saver: saver, failureLog: failureLog)
        let limit = waitLimit
        return await withCheckedContinuation { (continuation: CheckedContinuation<ShareDrainResult?, Never>) in
            let gate = ResumeOnce(continuation)
            Task { @MainActor in
                gate.resume(returning: await drainer.drain())
            }
            Task { @MainActor in
                try? await Task.sleep(for: limit)
                gate.resume(returning: nil)
            }
        }
    }

    /// 하나라도 넣지 못하면 앞서 넣은 칸도 빼고 던진다. 일부만 올라간 채 `읽지 못함`을 보이지 않는다(U13-A-10).
    private func enqueue(_ inputs: [ShareInput]) throws -> [UUID] {
        var added: [ShareQueueEntry] = []
        do {
            for input in inputs {
                let entry = ShareQueueEntry(payload: try payload(of: input), ownerSubject: ownerSubject)
                try queue.enqueue(entry)
                added.append(entry)
            }
        } catch {
            added.forEach { try? queue.remove(id: $0.id) }
            throw error
        }
        return added.map(\.id)
    }

    private func payload(of input: ShareInput) throws -> ShareQueueEntry.Payload {
        switch input {
        case .link(let url): .link(url: url.absoluteString)
        case .text(let text): .text(text)
        case .file(let url, let fileName): try queue.storeFile(movingFrom: url, fileName: fileName)
        }
    }

    /// 대기열에 넣지 못한 파일의 복사본을 지운다. 이미 옮긴 것은 없어서 지울 것이 없다.
    private func discardStagedFiles(_ inputs: [ShareInput]) {
        for case .file(let url, _) in inputs {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

/// 먼저 끝난 쪽만 이어 가게 한다.
@MainActor
private final class ResumeOnce<Value: Sendable> {
    private var continuation: CheckedContinuation<Value, Never>?

    init(_ continuation: CheckedContinuation<Value, Never>) {
        self.continuation = continuation
    }

    func resume(returning value: Value) {
        continuation?.resume(returning: value)
        continuation = nil
    }
}
