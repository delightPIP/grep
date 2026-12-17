import GrepDomain

/// AI 도구 연결(ACC-002).
@MainActor
public protocol ConnectionRepository: AnyObject {
    /// 지금 이어진 AI 도구 목록.
    func list(accessToken: String) async -> ConnectionOutcome<ConnectionList>
    /// 연결 하나를 끊는다(규칙 8).
    func end(number: Int, accessToken: String) async -> ConnectionOutcome<EndedConnection>
    /// 모르는 사이 끊긴 연결. 받지 못하면 빈 배열(다음에 열 때 서버가 다시 준다, 규칙 11).
    func takeNotices(accessToken: String) async -> [ConnectionNotice]
    /// 모든 연결을 끊고 끊은 수를 돌려준다(규칙 4). 끊지 못하면 부른 쪽이 모든 기기 로그아웃을 멈춘다.
    func revokeAll(accessToken: String) async -> ConnectionOutcome<Int>
}
