/// 자료의 제목·요약·태그를 고친다(ARC-002·004). 비운 칸(`nil`)은 바꾸지 않는다.
@MainActor
public protocol ReviseItemUseCase {
    func execute(number: Int, title: String?, summary: String?, removeTags: [String]?) async -> ItemReviseOutcome
}

public struct ReviseItemUseCaseImpl: ReviseItemUseCase {
    private let repository: any ItemRepository

    public init(repository: any ItemRepository) {
        self.repository = repository
    }

    public func execute(number: Int, title: String?, summary: String?, removeTags: [String]?) async -> ItemReviseOutcome {
        await repository.revise(number: number, title: title, summary: summary, removeTags: removeTags)
    }
}
