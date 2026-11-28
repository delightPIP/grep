import Foundation

/// 앱과 공유 확장이 함께 쓰는 자리(#204, ADR-IOS-009 결정 3).
public enum SharedContainer {
    /// 앱 그룹. 대기열 파일과 받은 파일을 둔다. `ios/Project.swift` 권한과 같은 값이다.
    public static let appGroupID = "group.com.unwrap.grep"
    /// 백그라운드 전송 세션 이름. 앱과 확장이 같은 앱 그룹 컨테이너를 쓴다.
    public static let backgroundSessionID = "com.unwrap.grep.share-upload"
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
