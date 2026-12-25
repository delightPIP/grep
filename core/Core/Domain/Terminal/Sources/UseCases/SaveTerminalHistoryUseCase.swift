/// 이 기기에 터미널 기록을 남긴다(COM-009). 남기지 못해도 알리지 않는다.
@MainActor
public protocol SaveTerminalHistoryUseCase {
    func execute(_ record: TerminalHistoryRecord) async
}

public struct SaveTerminalHistoryUseCaseImpl: SaveTerminalHistoryUseCase {
    private let storage: any TerminalHistoryStorage

    public init(storage: any TerminalHistoryStorage) {
        self.storage = storage
    }

    public func execute(_ record: TerminalHistoryRecord) async {
        await storage.save(record)
    }
}
