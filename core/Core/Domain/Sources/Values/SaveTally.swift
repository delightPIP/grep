/// 여러 건을 저장한 결과를 합친 것(DSK-002, #336). 두더지 놓기 결과(`MoleDropResult`)와 같은 모양이다.
/// [failures]는 실패한 것마다의 이유다.
public struct SaveTally: Equatable, Sendable {
    public private(set) var saved: Int
    public private(set) var already: Int
    public private(set) var inTrash: Int
    public private(set) var alreadyNumbers: [Int]
    public private(set) var failures: [SaveFailure]

    public init(saved: Int = 0, already: Int = 0, inTrash: Int = 0, alreadyNumbers: [Int] = [], failures: [SaveFailure] = []) {
        self.saved = saved
        self.already = already
        self.inTrash = inTrash
        self.alreadyNumbers = alreadyNumbers
        self.failures = failures
    }

    public mutating func addSaved() {
        saved += 1
    }

    public mutating func addAlready(number: Int) {
        already += 1
        alreadyNumbers.append(number)
    }

    public mutating func addInTrash() {
        inTrash += 1
    }

    public mutating func addFailure(_ failure: SaveFailure) {
        failures.append(failure)
    }
}
