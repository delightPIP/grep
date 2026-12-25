/// 이 기기에 남긴 기록을 읽는다(COM-009 규칙 3·4). 다른 계정의 기록은 내용을 돌려주지 않는다.
@MainActor
public protocol LoadTerminalHistoryUseCase {
    func execute(subject: String) async -> TerminalHistoryLoad
}

public enum TerminalHistoryLoad: Equatable, Sendable {
    /// 남긴 기록이 없거나 읽지 못했다.
    case empty
    case saved(payload: String)
    /// 다른 계정의 기록이 남아 있다. 부른 쪽이 지운다.
    case otherAccount
}

public struct LoadTerminalHistoryUseCaseImpl: LoadTerminalHistoryUseCase {
    private let storage: any TerminalHistoryStorage

    public init(storage: any TerminalHistoryStorage) {
        self.storage = storage
    }

    public func execute(subject: String) async -> TerminalHistoryLoad {
        guard let record = await storage.load() else { return .empty }
        return record.subject == subject ? .saved(payload: record.payload) : .otherAccount
    }
}
