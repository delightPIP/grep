import AuthInfrastructure
import CommonDomain
import Foundation
import ItemDomain

/// 휴지통 요청 실패 이유(COM-010). 보관함 목록은 core `Archive` RIB이 받으므로 지금은 휴지통만 쓴다.
public enum ArchiveLoadFailure: Equatable, Sendable {
    case disconnected
    case timedOut
    case serverError
}

extension ArchiveLoadFailure {
    /// 코어 명령 실패 이유를 휴지통 실패 이유로. 휴지통에는 클립보드가 없다.
    init(_ reason: CommandFailure) {
        switch reason {
        case .disconnected: self = .disconnected
        case .timedOut: self = .timedOut
        case .serverError, .clipboardDenied: self = .serverError
        }
    }
}

/// 휴지통 한 줄(api `TrashItem`). `daysLeft`는 영구 삭제까지 남은 날(ARC-008 규칙 10).
public struct TrashListEntry: Equatable, Sendable, Decodable {
    public let item: ItemSummary
    public let daysLeft: Int

    public init(item: ItemSummary, daysLeft: Int) {
        self.item = item
        self.daysLeft = daysLeft
    }
}

/// `휴지통` 한 쪽 조회 결과.
public enum TrashPageOutcome: Equatable, Sendable {
    case page(total: Int, entries: [TrashListEntry], nextCursor: String?)
    case sessionExpired
    case failed(ArchiveLoadFailure)
    case cancelled
}

/// `되살리기` 결과. `notFound`는 이미 영구 삭제됐거나 휴지통에 없는 번호다(ARC-001).
public enum TrashRestoreOutcome: Equatable, Sendable {
    case restored(numbers: [Int])
    case notFound(numbers: [Int])
    case sessionExpired
    case failed(ArchiveLoadFailure)
    case cancelled
}

/// `휴지통 비우기` 결과.
public enum TrashEmptyOutcome: Equatable, Sendable {
    case emptied(count: Int)
    case sessionExpired
    case failed(ArchiveLoadFailure)
    case cancelled
}

/// 설정 › 휴지통 화면의 서버 포트(ARC-008 규칙 11). Example 앱과 단위 테스트에서 가짜 구현으로 교체한다.
@MainActor
public protocol TrashClient: AnyObject {
    func loadPage(limit: Int, cursor: String?) async -> TrashPageOutcome
    func restore(numbers: [Int]) async -> TrashRestoreOutcome
    func empty() async -> TrashEmptyOutcome
}

/// 코어 `TrashRepository`로 휴지통을 읽고 고친다. 토큰은 여기서 받는다.
@MainActor
public final class HTTPTrashClient: TrashClient {
    private let authService: any AuthService
    private let trashRepository: any TrashRepository

    public init(authService: any AuthService, trashRepository: any TrashRepository) {
        self.authService = authService
        self.trashRepository = trashRepository
    }

    public func loadPage(limit: Int, cursor: String?) async -> TrashPageOutcome {
        guard let token = try? await authService.accessToken() else { return .sessionExpired }
        switch await trashRepository.list(limit: limit, cursor: cursor, accessToken: token) {
        case .page(let total, let items, let nextCursor):
            let entries = items.map { TrashListEntry(item: $0.item, daysLeft: $0.daysLeft) }
            return .page(total: total, entries: entries, nextCursor: nextCursor)
        case .sessionExpired: return .sessionExpired
        case .failed(let reason): return .failed(ArchiveLoadFailure(reason))
        case .cancelled: return .cancelled
        }
    }

    public func restore(numbers: [Int]) async -> TrashRestoreOutcome {
        guard let token = try? await authService.accessToken() else { return .sessionExpired }
        switch await trashRepository.restore(numbers: numbers, accessToken: token) {
        case .moved(let items): return .restored(numbers: items.map(\.number))
        case .notFound(let missing): return .notFound(numbers: missing)
        case .sessionExpired: return .sessionExpired
        case .failed(let reason): return .failed(ArchiveLoadFailure(reason))
        case .cancelled: return .cancelled
        }
    }

    public func empty() async -> TrashEmptyOutcome {
        guard let token = try? await authService.accessToken() else { return .sessionExpired }
        switch await trashRepository.empty(accessToken: token) {
        case .emptied(let count): return .emptied(count: count)
        case .sessionExpired: return .sessionExpired
        case .failed(let reason): return .failed(ArchiveLoadFailure(reason))
        case .cancelled: return .cancelled
        }
    }
}
