/// 여러 건을 저장한 결과를 합친 것(DSK-002, #336). 두더지 놓기 결과(`MoleDropResult`)와 같은 모양이다.
/// [failures]는 실패한 것마다의 이유다.
public struct SaveTally: Equatable, Sendable {
    public private(set) var saved: Int
    public private(set) var already: Int
    public private(set) var inTrash: Int
    public private(set) var alreadyNumbers: [Int]
    public private(set) var inTrashNumbers: [Int]
    public private(set) var failures: [SaveFailure]
    /// [failures]와 같은 순서의 파일 이름. 링크·글이면 빈 문자열(DSK-002, U5-C-01).
    public private(set) var failedFileNames: [String]

    public init(
        saved: Int = 0,
        already: Int = 0,
        inTrash: Int = 0,
        alreadyNumbers: [Int] = [],
        inTrashNumbers: [Int] = [],
        failures: [SaveFailure] = [],
        failedFileNames: [String] = []
    ) {
        self.saved = saved
        self.already = already
        self.inTrash = inTrash
        self.alreadyNumbers = alreadyNumbers
        self.inTrashNumbers = inTrashNumbers
        self.failures = failures
        self.failedFileNames = failedFileNames
    }

    public mutating func addSaved() {
        saved += 1
    }

    public mutating func addAlready(number: Int) {
        already += 1
        alreadyNumbers.append(number)
    }

    public mutating func addInTrash(number: Int? = nil) {
        inTrash += 1
        if let number { inTrashNumbers.append(number) }
    }

    public mutating func addFailure(_ failure: SaveFailure, fileName: String? = nil) {
        failures.append(failure)
        if let fileName {
            while failedFileNames.count < failures.count - 1 {
                failedFileNames.append("")
            }
            failedFileNames.append(fileName)
        } else if !failedFileNames.isEmpty {
            failedFileNames.append("")
        }
    }
}
