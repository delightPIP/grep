import AccountDomain
import CommonDomain

/// 정한 자료 수를 돌려주는 `AccountRepository`.
@MainActor
public final class FakeAccountRepository: AccountRepository {
    public var itemCountOutcome: FetchOutcome<Int>

    public init(itemCountOutcome: FetchOutcome<Int> = .failed) {
        self.itemCountOutcome = itemCountOutcome
    }

    public func loadItemCount() async -> FetchOutcome<Int> { itemCountOutcome }
}
