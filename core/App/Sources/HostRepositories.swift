import ItemData
import ItemDomain
import NetworkInfrastructure

// 앱 트리 밖에서 Repository가 필요한 플랫폼 코드의 조립 함수(ADR-0029 결정 9).
// 플랫폼은 `*RepositoryImpl`을 만들지 않고 여기서 Domain 계약으로 받는다.

/// 앱 트리를 띄운 플랫폼이 트리 밖 화면에 준다. 앱 트리와 같은 전송을 지나므로 서버에 닿지 못하면
/// 터미널 상태줄의 `연결 끊김`(COM-010 규칙 3)에 잡힌다.
public extension PlatformServices {
    /// 설정 › 휴지통 화면(iOS·맥).
    func makeTrashRepository() -> any TrashRepository {
        TrashRepositoryImpl(httpTransport: observedTransport)
    }

    /// 맥 두더지에 놓은 것 저장.
    func makeSaveRepository() -> any SaveRepository {
        SaveRepositoryImpl(httpTransport: observedTransport)
    }
}

/// 앱 트리를 띄우지 않고 저장만 하는 진입점의 조립: iOS 공유 확장·공유 대기열, Android 공유 세션.
/// 연결 끊김을 보일 터미널이 없으니 받은 전송을 그대로 쓴다.
@MainActor
public enum ShareSaveAssembly {
    public static func makeSaveRepository(httpTransport: any HTTPTransport) -> any SaveRepository {
        SaveRepositoryImpl(httpTransport: httpTransport)
    }
}
