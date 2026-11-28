import FeatureArchiveInterface
import FeatureSettingsInterface
import FeatureTerminalInterface
import JavaScriptKit

// 터미널·보관함·설정 상태를 `web/support/view-state.ts`의 `LoggedInState` 객체로 만든다.
// 모양은 코어의 화면 계약 JSON(`ViewJSON`, ADR-0018) 하나에서 나온다. 받는 쪽 짝은 `web/support/bridge-state.ts`.

extension TerminalViewState {
    func bridgeValue(archive: ArchiveState?, settings: SettingsState?) -> JSObject {
        guard case .object(var fields) = viewJSON else { preconditionFailure("terminal state should be a JSON object") }
        fields["archive"] = archive?.viewJSON ?? .null
        fields["settings"] = settings?.viewJSON ?? .null
        let parsed = JSObject.global.JSON.parse(ViewJSON.object(fields).text)
        guard let object = parsed.object else { preconditionFailure("state JSON should parse to a JS object") }
        return object
    }
}
