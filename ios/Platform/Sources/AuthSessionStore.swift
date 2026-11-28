import Foundation
import Security

/// 이 기기에 보관하는 로그인 세션.
public struct AuthSession: Codable, Equatable, Sendable {
    public let accessToken: String
    public let refreshToken: String?
    public let expiresAt: Date

    public init(accessToken: String, refreshToken: String?, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }
}

/// 세션 저장소 계약. 기본 구현은 키체인이다.
@MainActor
public protocol AuthSessionStore: AnyObject {
    func load() -> AuthSession?
    func save(_ session: AuthSession)
    func clear()
}

/// 키체인에 세션을 저장한다.
@MainActor
public final class KeychainSessionStore: AuthSessionStore {
    private let service: String
    private let account: String
    /// 공용 키체인 그룹(#204). 있으면 공유 확장도 같은 세션을 읽는다. nil이면 이 앱만 쓴다.
    private let accessGroup: String?

    public init(
        service: String = "com.unwrap.grep.auth",
        account: String = "session",
        accessGroup: String? = SharedContainer.keychainAccessGroup
    ) {
        self.service = service
        self.account = account
        self.accessGroup = accessGroup
    }

    /// 서비스·계정(·공용 그룹)으로 세션 한 칸을 가리키는 질의.
    static func baseQuery(service: String, account: String, accessGroup: String?) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }

    private var baseQuery: [String: Any] {
        Self.baseQuery(service: service, account: account, accessGroup: accessGroup)
    }

    public func load() -> AuthSession? {
        if let session = read(baseQuery) { return session }
        // #204 전에는 공용 그룹 없이 저장했다. 그 세션이 있으면 공용 그룹으로 옮겨 확장도 읽게 한다(다시 로그인하지 않게).
        guard accessGroup != nil else { return nil }
        let legacyQuery = Self.baseQuery(service: service, account: account, accessGroup: nil)
        guard let legacy = read(legacyQuery) else { return nil }
        // 그룹 없는 질의는 접근할 수 있는 모든 그룹을 뒤지므로, 옮긴 뒤에 지우면 새 세션까지 지운다. 먼저 지운다.
        SecItemDelete(legacyQuery as CFDictionary)
        save(legacy)
        return legacy
    }

    private func read(_ base: [String: Any]) -> AuthSession? {
        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }

    public func save(_ session: AuthSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        let query = baseQuery
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery.merge(attributes) { _, new in new }
            SecItemAdd(addQuery as CFDictionary, nil)
        }
    }

    public func clear() {
        let query = baseQuery
        SecItemDelete(query as CFDictionary)
    }
}
