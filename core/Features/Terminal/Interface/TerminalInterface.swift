import GrepCore
import RIBs
import TerminalDomain

/// 터미널 화면의 자식 자리. 로그인한 화면의 탭(보관함·설정)이 여기에 놓인다.
/// 탭을 어떻게 보여 줄지(옆에 둘지, 바꿔 보일지)는 플랫폼 뷰가 정한다.
public enum TerminalSlot: String, Sendable {
    case archive
    case settings
}

/// 뷰 → 코어.
public enum TerminalViewAction: Equatable, Sendable {
    /// 입력줄이 바뀌었다. 코어가 만료 때 보존할 줄을 알기 위해 받는다.
    case inputChanged(text: String)
    /// 엔터.
    case submitted(text: String)
    /// 화면 버튼·칩 실행(U16-A-12). 명령을 실행하되 사용자가 입력줄에 치던 글은 지우지 않는다.
    case submittedPreservingInput(text: String)
    /// 입력줄에 링크·글을 붙여 넣었다. 붙여 넣기만 해도 저장한다(commands 3절 담기).
    case pasted(text: String)
    /// 파일을 끌어다 놓았다. 바이트는 `FilePort`가 `DroppedFile.id`로 올린다.
    case filesDropped(files: [DroppedFile])
    /// 데스크톱 두더지 창에 놓은 파일을 빠른 창이 넘겼다(ADR-0019). 다 저장하면 결과를 `finishedDrops`에 [id]로 낸다(#336).
    case relayedDrop(id: String, files: [DroppedFile])
    /// 데스크톱 두더지 창에 놓은 링크·글(또는 담을 링크)을 빠른 창이 넘겼다. 결과는 `relayedDrop`과 같다.
    case relayedPaste(id: String, text: String)
    /// 목록 맨 아래 `→ 더 보기`를 눌렀다.
    case moreRequested
    /// 0건 첫 화면의 `→ 샘플 8건으로 해 보기`. 누르면 바로 저장한다(ARC-010 규칙 2).
    case samplesRequested
    /// `고치기` 편집 칸에서 Enter로 저장했다.
    case reviseSubmitted(number: Int, title: String, summary: String)
    /// `고치기` 편집 칸에서 Esc로 취소했다.
    case reviseCancelled
}
