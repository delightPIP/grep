import GrepDomain

/// 이미 저장한 링크 찾기(COM-003 규칙 5). 데스크톱 두더지가 복사한 링크를 담을지 물을 때 쓴다. 구현은 `ItemData`가 서버에 묻는다.
@MainActor
public protocol MoleLinkRepository: AnyObject {
    /// 확인을 못 하면(로그인 전, 서버 실패) `unknown`이다.
    func lookUp(_ link: String) async -> MoleLinkLookup
}

/// 이미 저장한 링크 찾기 결과(COM-003 규칙 5). 확인을 못 하면 `unknown`이고 그래도 묻는다.
public enum MoleLinkLookup: Equatable, Sendable {
    case saved
    case notSaved
    case unknown
}
