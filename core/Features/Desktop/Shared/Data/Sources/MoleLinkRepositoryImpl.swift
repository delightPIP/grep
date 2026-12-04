import DesktopDomain
import GrepCore
import GrepData

/// 이미 저장한 링크를 서버에 묻는다(api/openapi.yaml `lookupLink`, COM-003 규칙 5).
@MainActor
public final class MoleLinkRepositoryImpl: MoleLinkRepository {
    private let transport: any HTTPTransport
    private let authService: any AuthService

    public init(transport: any HTTPTransport, authService: any AuthService) {
        self.transport = transport
        self.authService = authService
    }

    public func lookUp(_ link: String) async -> MoleLinkLookup {
        guard let token = try? await authService.accessToken() else { return .unknown }
        switch await ItemsAPI.lookupLink(link, transport: transport, accessToken: token) {
        case .found: return .saved
        case .notFound: return .notSaved
        case .sessionExpired, .failed, .cancelled: return .unknown
        }
    }
}
