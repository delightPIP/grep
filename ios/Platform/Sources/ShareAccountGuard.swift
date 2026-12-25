import AuthDomain
import AuthInfrastructure
import Foundation

/// 로그인 서비스를 감싸 계정이 바뀌면 공유 대기열을 지운다(#267, MOB-003 규칙 7, COM-006).
/// - 로그아웃(이 기기·모든 기기): 대기열과 받아 둔 파일, 실패 알림을 모두 지운다. 셋은 같은 폴더에 있다.
/// - 세션 만료: 아무것도 지우지 않는다(MOB-003 규칙 9).
/// - 로그인 성공: 새 계정이 아닌 칸(다른 계정·계정을 모르는 예전 칸)을 지운다.
@MainActor
public final class ShareAccountGuard: AuthService {
    private let wrapped: any AuthService
    private let queue: any ShareQueue

    public init(wrapping wrapped: any AuthService, queue: any ShareQueue) {
        self.wrapped = wrapped
        self.queue = queue
    }

    public func signIn(_ provider: AuthProvider) async throws(AuthServiceError) -> SignInResult {
        let result = try await wrapped.signIn(provider)
        guard result == .success else { return result }
        let subject = (try? await wrapped.accessToken()).flatMap(AccessTokenSubject.read(from:))
        for entry in queue.pending() where entry.ownerSubject == nil || entry.ownerSubject != subject {
            try? queue.remove(id: entry.id)
        }
        return result
    }

    public func signOut() async throws(AuthServiceError) {
        try await wrapped.signOut()
        try? queue.removeAll()
    }

    public func signOutEverywhere() async throws(AuthServiceError) {
        try await wrapped.signOutEverywhere()
        try? queue.removeAll()
    }

    /// 사용자가 로그아웃한 것이 아니어서 공유를 지우지 않는다. 같은 계정으로 다시 로그인하면 올린다(규칙 9).
    public func clearExpiredSession() async throws(AuthServiceError) {
        try await wrapped.clearExpiredSession()
    }

    public func accessToken() async throws(AuthServiceError) -> String? {
        try await wrapped.accessToken()
    }
}
