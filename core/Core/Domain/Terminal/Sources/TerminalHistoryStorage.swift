/// 이 기기의 터미널 기록 저장소(COM-009). `TerminalInfrastructure`가 플랫폼 저장소로 구현한다.
/// 읽고 쓰지 못하면 기록 없이 계속하므로 오류를 알리지 않는다.
@MainActor
public protocol TerminalHistoryStorage: AnyObject {
    func load() async -> TerminalHistoryRecord?
    func save(_ record: TerminalHistoryRecord) async
    func clear() async
}
