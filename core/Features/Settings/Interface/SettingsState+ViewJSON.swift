import AccountDomain
import PresentationCommon

// 설정 칸의 화면 계약 JSON. 원본은 `web/support/view-state.ts`의 `SettingsState`다.

extension SettingsState {
    public var viewJSON: ViewJSON {
        .object([
            "account": account.map {
                .object(["authProvider": .string($0.authProvider.rawValue), "itemCount": .int($0.itemCount)])
            } ?? .null,
            "connections": connections.viewJSON,
            "status": .string(status.rawValue),
        ])
    }
}
