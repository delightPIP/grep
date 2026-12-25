import AuthInfrastructure
import ClipboardInfrastructure
import FeatureLoggedIn
import FeatureLoggedInInterface
import FeatureLoggedOut
import FeatureLoggedOutInterface
import FeatureTerminal
import FeatureTerminalInterface
import FileInfrastructure
import HistoryInfrastructure
import ItemInfrastructure
import NetworkInfrastructure
import RIBs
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
    /// 보관함 날짜 묶음을 나눌 기기 시간대(ARC-007 값).
    public let deviceTime: DeviceTime
    /// 공유로 끝내 저장하지 못한 것(MOB-003 규칙 6). 공유 시트가 없는 플랫폼은 비워 둔다.
    public let shareFailures: any ShareFailureInbox
    /// `httpTransport`를 감싼 앱 하나의 관찰 전송. 요청이 서버에 닿았는지를 터미널이 연결 끊김 표시에 넣는다(COM-010 규칙 3).
    let observedTransport: ObservedTransport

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
    }
}
