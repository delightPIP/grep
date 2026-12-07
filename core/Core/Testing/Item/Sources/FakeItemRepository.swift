import GrepDomain
import ItemDomain

/// `ItemRepository` 대역. 정해 둔 결과를 돌려주고 받은 호출을 남긴다.
@MainActor
public final class FakeItemRepository: ItemRepository {
    public struct Revision: Equatable {
        public let number: Int
        public let title: String?
        public let summary: String?
        public let removeTags: [String]?

        public init(number: Int, title: String?, summary: String?, removeTags: [String]?) {
            self.number = number
            self.title = title
            self.summary = summary
            self.removeTags = removeTags
        }
    }

    public var detailOutcome: ItemDetailOutcome
    public var reviseOutcome: ItemReviseOutcome
    public private(set) var detailNumbers: [Int] = []
    public private(set) var revisions: [Revision] = []

    public init(detailOutcome: ItemDetailOutcome = .cancelled, reviseOutcome: ItemReviseOutcome = .cancelled) {
        self.detailOutcome = detailOutcome
        self.reviseOutcome = reviseOutcome
    }

    public func detail(number: Int, accessToken: String) async -> ItemDetailOutcome {
        detailNumbers.append(number)
        return detailOutcome
    }

    public func revise(
        number: Int, title: String?, summary: String?, removeTags: [String]?, accessToken: String
    ) async -> ItemReviseOutcome {
        revisions.append(Revision(number: number, title: title, summary: summary, removeTags: removeTags))
        return reviseOutcome
    }
}
