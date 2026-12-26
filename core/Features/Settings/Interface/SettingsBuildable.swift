import AccountDomain
import RIBs

@MainActor
public protocol SettingsDependency: Dependency {
    /// 계정 칸.
    var fetchSettingsAccountUseCase: any FetchSettingsAccountUseCase { get }
    /// AI 도구 연결(ACC-002).
    var fetchSettingsConnectionsUseCase: any FetchSettingsConnectionsUseCase { get }
}

/// 설정 → 부모(컨테이너).
@MainActor
public protocol SettingsListener: AnyObject {
    /// 서버가 세션 만료로 답했거나 접근 토큰을 받지 못했다.
    func settingsDidExpire()
    /// 설정 › 휴지통에서 자료를 되살렸다. 터미널 `자료 N`을 다시 받아야 한다.
    func settingsDidRestoreItems()
}

/// 부모(컨테이너) → 설정.
@MainActor
public protocol SettingsHandle: AnyObject {
    /// AI 도구 연결이 바뀌었다(`연결 끊기`). 설정을 연 적이 있을 때만 연결을 다시 받는다.
    func refreshConnectionsIfOpened()
}

@MainActor
public struct SettingsBuild {
    public let router: any ViewableRouting
    public let handle: any SettingsHandle

    public init(router: any ViewableRouting, handle: any SettingsHandle) {
        self.router = router
        self.handle = handle
    }
}

@MainActor
public protocol SettingsBuildable: Buildable {
    func build(listener: any SettingsListener) -> SettingsBuild
}
