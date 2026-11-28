import GrepDomain

/// 화면 문구에 들어가는 정책 숫자. 뷰는 이 값을 받아 쓰고 직접 적지 않는다.
public struct TerminalLimits: Equatable, Sendable {
    /// 이어 쓰기 결과가 이 건수 이하면 묻지 않고 복사한다(COM-008 값).
    public let handoffInstant: Int
    /// `앞10`의 10. 찾기 한 쪽 크기와 같다(COM-008).
    public let handoffFirstPage: Int
    /// 북마크 가져오기 한 번의 상한(commands 6절 가져오기).
    public let importMax: Int
    /// 파일 크기 상한, MB(COM-004 규칙 8).
    public let uploadMaxMegabytes: Int

    public static let current = TerminalLimits(
        handoffInstant: PendingHandoff.instantLimit,
        handoffFirstPage: SeekCommand.pageSize,
        importMax: 200,
        uploadMaxMegabytes: 20
    )

    public init(handoffInstant: Int, handoffFirstPage: Int, importMax: Int, uploadMaxMegabytes: Int) {
        self.handoffInstant = handoffInstant
        self.handoffFirstPage = handoffFirstPage
        self.importMax = importMax
        self.uploadMaxMegabytes = uploadMaxMegabytes
    }

    public var viewJSON: ViewJSON {
        .object([
            "handoffInstant": .int(handoffInstant),
            "handoffFirstPage": .int(handoffFirstPage),
            "importMax": .int(importMax),
            "uploadMaxMegabytes": .int(uploadMaxMegabytes),
        ])
    }
}
