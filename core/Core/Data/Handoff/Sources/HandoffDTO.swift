import HandoffDomain
import ItemDomain

/// 넘길 글 요청(api/openapi.yaml `createHandoff`). 둘 중 하나만 채우고, nil인 칸은 보내지 않는다.
public struct HandoffRequestDTO: Encodable, Equatable, Sendable {
    let numbers: [Int]?
    let bundle: String?

    init(numbers: [Int]) {
        self.numbers = numbers
        bundle = nil
    }

    init(bundle: String) {
        numbers = nil
        self.bundle = bundle
    }
}

/// 넘길 글. 글과 글자 수는 서버가 준 그대로 쓴다(AC-13).
public struct HandoffDTO: Decodable, Equatable, Sendable {
    struct Item: Decodable, Equatable, Sendable {
        let number: Int
        let title: String
    }

    let text: String
    let charCount: Int
    let items: [Item]
    let missingSummaryCount: Int
    let bundle: String?
    let removedCount: Int?

    func toDomain() -> HandoffResult {
        HandoffResult(
            items: items.map { ItemRef(number: $0.number, title: $0.title) }, bundle: bundle,
            removedCount: removedCount ?? 0, charCount: charCount, missingSummaryCount: missingSummaryCount, text: text
        )
    }
}

/// 복사 측정 이벤트(api/openapi.yaml `recordEvent`).
public struct HandoffCopiedDTO: Encodable, Equatable, Sendable {
    enum Method: String, Encodable, Sendable {
        case pick
        case pipe
        case bundle
    }

    private(set) var name = "handoff_copied"
    let numbers: [Int]
    let method: Method
}

extension HandoffCopiedDTO.Method {
    init(_ method: HandoffMethod) {
        switch method {
        case .pick: self = .pick
        case .pipe: self = .pipe
        case .bundle: self = .bundle
        }
    }
}
