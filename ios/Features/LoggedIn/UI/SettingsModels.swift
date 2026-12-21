import Foundation

/// 설정 탭 순수 뷰가 그리는 값 전체(시안 `MobileSettings.dc.html` M10).
public struct SettingsPresentation: Equatable, Sendable {
    public var accountLabel: String?
    public var accountDetail: String?
    public var isSigningOut: Bool
    /// 설정의 `모든 기기 로그아웃`을 쓸 수 있는지(ACC-002 규칙 4). 앱이 이어 주지 않으면 `준비 중`으로 막는다.
    public var canSignOutEverywhere: Bool
    public var appVersionLabel: String
    /// AI 도구 연결 목록(ACC-002). 설정을 처음 받기 전이면 비어 있고 `hasLoadedConnections`가 false다.
    public var connections: [SettingsConnectionRow]
    public var hasLoadedConnections: Bool
    /// 끊기·연결 주소를 터미널 명령으로 보낼 수 있는지. 앱이 이어 주지 않으면 버튼을 막는다.
    public var canManageConnections: Bool
    /// 계정·연결을 받지 못했다(core `SettingsStatus.error`). `✗ 불러오지 못함 · 다시`를 보인다(U16-A-13).
    public var isLoadFailed = false

    public init(
        accountLabel: String? = nil,
        accountDetail: String? = nil,
        isSigningOut: Bool = false,
        canSignOutEverywhere: Bool = false,
        appVersionLabel: String = "그렙 0.1",
        connections: [SettingsConnectionRow] = [],
        hasLoadedConnections: Bool = false,
        canManageConnections: Bool = false
    ) {
        self.accountLabel = accountLabel
        self.accountDetail = accountDetail
        self.isSigningOut = isSigningOut
        self.canSignOutEverywhere = canSignOutEverywhere
        self.appVersionLabel = appVersionLabel
        self.connections = connections
        self.hasLoadedConnections = hasLoadedConnections
        self.canManageConnections = canManageConnections
    }
}

/// 설정 탭 연결 한 줄: 도구 이름과 `연결 MM/DD  읽음 MM/DD`(시안 26).
public struct SettingsConnectionRow: Identifiable, Equatable, Sendable {
    public var id: Int { number }
    public let number: Int
    public let client: String
    public let detail: String

    public init(number: Int, client: String, detail: String) {
        self.number = number
        self.client = client
        self.detail = detail
    }
}
