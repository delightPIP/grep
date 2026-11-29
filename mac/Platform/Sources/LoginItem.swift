import Foundation
import ServiceManagement

/// 컴퓨터 켤 때 시작(로그인 항목).
public protocol LoginItemControlling: AnyObject {
    var isEnabled: Bool { get }
    func setEnabled(_ on: Bool) throws
}

/// `SMAppService.mainApp`으로 이 앱을 로그인 항목에 넣고 뺀다.
public final class MainAppLoginItem: LoginItemControlling {
    public init() {}

    public var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    public func setEnabled(_ on: Bool) throws {
        if on {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

/// 켤 때 시작은 기본 켬이다(DSK-001 규칙 8). 처음 실행에서 한 번 켜고, 그 뒤로는 사용자가 메뉴에서 바꾼 대로 둔다
/// (Windows `enable_autostart_once`).
@MainActor
public enum Autostart {
    /// 이번에 처음 켰으면 true(두더지가 `autostartEnabled` 카드를 띄운다). 켜기에 실패하면 다음 실행에 다시 해 본다.
    public static func enableOnce(settings: MoleSettings, loginItem: any LoginItemControlling) -> Bool {
        guard !settings.autostartInitialized else { return false }
        do {
            try loginItem.setEnabled(true)
        } catch {
            NSLog("컴퓨터 켤 때 시작을 켜지 못함: %@", String(describing: error))
            return false
        }
        settings.autostartInitialized = true
        return true
    }
}
