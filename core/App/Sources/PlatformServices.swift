import AuthInfrastructure
import ClipboardInfrastructure
import FileInfrastructure
import HistoryInfrastructure
import ItemInfrastructure
import NetworkInfrastructure
import TimeInfrastructure

/// 플랫폼이 구현해 넘기는 것 전부.
@MainActor
public struct PlatformServices {
    public let authService: any AuthService
    public let httpTransport: any HTTPTransport
    public let clipboard: any ClipboardPort
    public let files: any FilePort
    public let historyStore: any HistoryStore
    public let sleeper: any Sleeper
    /// 보관함 날짜 묶음(ARC-007 값)과 시점 낱말(F22)을 나눌 기기 시간대.
    public let deviceTime: DeviceTime
    /// 공유로 끝내 저장하지 못한 것(MOB-003 규칙 6). 공유 시트가 없는 플랫폼은 비워 둔다.
    public let shareFailures: any ShareFailureInbox
    /// `httpTransport`를 감싼 앱 하나의 관찰 전송. 요청이 서버에 닿았는지를 터미널이 연결 끊김 표시에 넣는다(COM-010 규칙 3).
    let observedTransport: ObservedTransport
    /// `authService`로 만든 앱 하나의 로그인 세션. 화면의 로그인 UseCase와 `RemoteAPI`의 토큰 공급이 함께 쓴다.
    let session: AuthSessionImpl

    public init(
        authService: any AuthService,
        httpTransport: any HTTPTransport,
        clipboard: any ClipboardPort,
        files: any FilePort,
        historyStore: any HistoryStore,
        sleeper: any Sleeper = TaskSleeper(),
        deviceTime: DeviceTime = .system,
        shareFailures: any ShareFailureInbox = EmptyShareFailureInbox()
    ) {
        self.authService = authService
        self.httpTransport = httpTransport
        self.clipboard = clipboard
        self.files = files
        self.historyStore = historyStore
        self.sleeper = sleeper
        self.deviceTime = deviceTime
        self.shareFailures = shareFailures
        observedTransport = ObservedTransport(base: httpTransport)
        session = AuthSessionImpl(authService: authService)
    }

    /// 로그인한 계정으로 서버를 부른다. 서버에 닿았는지가 터미널의 연결 끊김 표시에 잡힌다.
    var api: RemoteAPI { RemoteAPI(httpTransport: observedTransport, tokenProvider: session) }

    /// 결과를 연결 끊김 표시에 넣지 않는 요청용(보관함·설정·측정 이벤트).
    var unobservedAPI: RemoteAPI { RemoteAPI(httpTransport: httpTransport, tokenProvider: session) }
}
