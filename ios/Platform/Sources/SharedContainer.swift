import Foundation

/// 앱과 공유 확장이 함께 쓰는 자리(#204, ADR-IOS-009 결정 3).
public enum SharedContainer {
    /// 앱 그룹. 대기열 파일과 받은 파일을 둔다. `ios/Project.swift` 권한과 같은 값이다.
    public static let appGroupID = "group.com.unwrap.grep"
    /// 앱의 백그라운드 전송 세션 이름. 한 세션 이름은 한 프로세스만 쓴다(U13-A-07).
    public static let backgroundSessionID = "com.unwrap.grep.share-upload"
    /// 공유 확장 세션 이름 앞부분. 확장은 실행마다 새 이름을 쓰고, 끝난 전송의 이벤트는 앱이 받는다.
    public static let extensionSessionPrefix = "com.unwrap.grep.share-upload.ext."
    /// 연결이 돌아오면 앱을 열지 않아도 대기열을 비우는 백그라운드 작업 이름(U13-A-06). Info.plist에 같은 값을 둔다.
    public static let drainTaskID = "com.unwrap.grep.share-drain"

    /// 공유 확장 한 번이 쓸 세션 이름.
    public static func makeExtensionSessionID() -> String {
        extensionSessionPrefix + UUID().uuidString
    }

    /// 앱이나 확장의 공유 전송 세션인지.
    public static func isShareSession(_ identifier: String) -> Bool {
        identifier == backgroundSessionID || identifier.hasPrefix(extensionSessionPrefix)
    }
    /// Info.plist에서 공용 키체인 그룹을 읽는 키. 값은 `$(AppIdentifierPrefix)com.unwrap.grep.shared`.
    public static let keychainGroupInfoKey = "GrepKeychainAccessGroup"

    /// 이 번들의 공용 키체인 그룹. 서명 팀이 없어 팀 접두가 비면 nil(이 기기 키체인만 쓴다).
    public static var keychainAccessGroup: String? {
        keychainAccessGroup(fromInfoValue: Bundle.main.object(forInfoDictionaryKey: keychainGroupInfoKey) as? String ?? "")
    }

    static func keychainAccessGroup(fromInfoValue value: String) -> String? {
        guard !value.isEmpty, !value.hasPrefix(".") else { return nil }
        return value
    }
}
