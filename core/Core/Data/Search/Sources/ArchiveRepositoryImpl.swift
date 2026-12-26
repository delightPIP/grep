import BundleDomain
import CommonDomain
import GrepData
import NetworkInfrastructure
import SearchDomain
import TimeInfrastructure

/// `ArchiveRepository`를 서버 API로 채운다. 날짜 묶음 경계는 기기 시간대로 나눈다(ARC-007 값).
@MainActor
public final class ArchiveRepositoryImpl: ArchiveRepository {
    private let httpTransport: any HTTPTransport
    private let tokenProvider: any AccessTokenProvider
    private let deviceTime: DeviceTime

    public init(httpTransport: any HTTPTransport, tokenProvider: any AccessTokenProvider, deviceTime: DeviceTime) {
        self.httpTransport = httpTransport
        self.tokenProvider = tokenProvider
        self.deviceTime = deviceTime
    }

    public func page(filter: ArchiveFilter, period: String?, cursor: String?) async -> FetchOutcome<ArchivePage> {
        guard let request = ArchiveQuery.request(
            for: filter, period: period, now: deviceTime.now(), timeZone: deviceTime.timeZone
        ) else {
            return .failed
        }
        return await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ArchiveAPI.page(request, cursor: cursor, transport: httpTransport, accessToken: token)
                .map { ArchivePage(items: $0.items, nextCursor: $0.nextCursor, total: $0.total) }
        }
    }

    public func autoGroups() async -> FetchOutcome<[AutoGroupEntry]> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await ArchiveAPI.groups(timeZone: deviceTime.timeZoneID, transport: httpTransport, accessToken: token)
        }
    }

    public func bundles() async -> FetchOutcome<[BundleEntry]> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await BundleAPI.list(transport: httpTransport, accessToken: token).fetchOutcome
        }
    }

    public func savedSearches() async -> FetchOutcome<[SavedSearchEntry]> {
        await tokenProvider.withToken(expired: .sessionExpired, cancelled: .cancelled) { token in
            await SavedSearchAPI.list(transport: httpTransport, accessToken: token).fetchOutcome
                .map { $0.filter { $0.count > 0 } }
        }
    }
}
