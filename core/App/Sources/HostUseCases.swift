import AuthDomain
import AuthInfrastructure
import ItemData
import ItemDomain
import NetworkInfrastructure

// 앱 트리 밖에서 UseCase가 필요한 플랫폼 코드의 조립 함수(ADR-0029 결정 9).
// 플랫폼은 `*Impl`을 만들지 않고 여기서 Domain 계약으로 받는다. 토큰은 조립이 붙인다.

/// 앱 트리를 띄운 플랫폼이 트리 밖 화면에 준다. 앱 트리와 같은 전송을 지나므로 서버에 닿지 못하면
/// 터미널 상태줄의 `연결 끊김`(COM-010 규칙 3)에 잡힌다.
public extension PlatformServices {
    /// 설정 › 휴지통 화면(iOS·맥)의 목록.
    func makeFetchTrashUseCase() -> any FetchTrashUseCase {
        FetchTrashUseCaseImpl(repository: trashRepository)
    }

    /// 설정 › 휴지통 화면(iOS·맥)의 `되살리기`.
    func makeRestoreItemsUseCase() -> any RestoreItemsUseCase {
        RestoreItemsUseCaseImpl(repository: trashRepository)
    }

    /// 설정 › 휴지통 화면(iOS·맥)의 `휴지통 비우기`.
    func makeEmptyTrashUseCase() -> any EmptyTrashUseCase {
        EmptyTrashUseCaseImpl(repository: trashRepository)
    }

    /// 맥 두더지에 놓은 것 저장.
    func makeSaveItemsUseCase() -> any SaveItemsUseCase {
        SaveItemsUseCaseImpl(repository: SaveRepositoryImpl(httpTransport: observedTransport, tokenProvider: session))
    }

    private var trashRepository: any TrashRepository {
        TrashRepositoryImpl(httpTransport: observedTransport, tokenProvider: session)
    }
}

/// 앱 트리를 띄우지 않고 저장만 하는 진입점의 조립: iOS 공유 확장·공유 대기열, Android 공유 세션.
/// 연결 끊김을 보일 터미널이 없으니 받은 전송을 그대로 쓴다.
@MainActor
public enum ShareSaveAssembly {
    /// 로그인에서 토큰을 한 번 받아 묶는다. 로그인하지 않았거나 받지 못하면 nil.
    public static func makeSession(
        authService: any AuthService, httpTransport: any HTTPTransport
    ) async -> ShareSaveSession? {
        guard let token = try? await authService.accessToken() else { return nil }
        return makeSession(accessToken: token, httpTransport: httpTransport)
    }

    /// 이미 받은 토큰 하나로 묶는다. 확인한 계정과 저장하는 계정이 갈리지 않게 토큰을 다시 받지 않는다(COM-006).
    public static func makeSession(accessToken: String, httpTransport: any HTTPTransport) -> ShareSaveSession {
        let repository = SaveRepositoryImpl(
            httpTransport: httpTransport, tokenProvider: FixedAccessToken(accessToken)
        )
        return ShareSaveSession(
            subject: AccessTokenSubject.read(from: accessToken),
            saveItem: SaveItemUseCaseImpl(repository: repository),
            createUpload: CreateUploadUseCaseImpl(repository: repository)
        )
    }
}

/// 받아 둔 토큰 하나만 주는 토큰 공급.
@MainActor
private final class FixedAccessToken: AccessTokenProvider {
    private let token: String

    init(_ token: String) {
        self.token = token
    }

    func accessToken() -> String? { token }
}
