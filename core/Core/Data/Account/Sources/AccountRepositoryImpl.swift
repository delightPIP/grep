import AccountDomain
import CommonData
import CommonDomain

/// `AccountRepository`를 서버 자료로 채운다.
@MainActor
public final class AccountRepositoryImpl: AccountRepository {
    private let remote: any AccountRemoteDataSource

    public init(remote: any AccountRemoteDataSource) {
        self.remote = remote
    }

    public func loadItemCount() async -> FetchOutcome<Int> {
        do {
            return .success(try await remote.me().itemCount)
        } catch {
            return error.fetchOutcome()
        }
    }
}
