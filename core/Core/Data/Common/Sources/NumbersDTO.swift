/// 자료 번호 목록 본문(`{"numbers":[…]}`).
public struct NumbersDTO: Encodable, Equatable, Sendable {
    public let numbers: [Int]

    public init(numbers: [Int]) {
        self.numbers = numbers
    }
}

/// 건수 응답(`{"count":3}`).
public struct CountDTO: Decodable, Equatable, Sendable {
    public let count: Int

    public init(count: Int) {
        self.count = count
    }
}
