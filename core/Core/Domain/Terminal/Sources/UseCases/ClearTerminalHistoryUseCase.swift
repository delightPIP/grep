/// 이 기기의 터미널 기록을 지운다(COM-009 규칙 2·3).
@MainActor
public protocol ClearTerminalHistoryUseCase {
    func execute() async
}

public struct ClearTerminalHistoryUseCaseImpl: ClearTerminalHistoryUseCase {
    private let storage: any TerminalHistoryStorage

    public init(storage: any TerminalHistoryStorage) {
        self.storage = storage
    }

    public func execute() async {
        await storage.clear()
    }
}
