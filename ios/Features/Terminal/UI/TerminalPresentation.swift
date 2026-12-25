import Foundation

// 순수 뷰 모델(ADR-0015). `FeatureTerminalUI`는 SwiftUI와 Foundation에만 의존하고 `GrepCore`·`RIBs`를 모른다.
// 화면 전체 값과 그 안의 확인 질문·편집 칸.

public struct TerminalPresentation: Equatable, Sendable {
    public let title: String
    public let statusText: String
    public let blocks: [TerminalOutputBlock]
    public let selection: [TerminalItemRef]
    public let input: String
    public let isOffline: Bool
    public let pendingConfirm: TerminalConfirmPrompt?
    public let revising: TerminalRevisePresentation?
    /// 0건 첫 화면의 `→ 샘플 8건으로 해 보기`를 보일지(ARC-010 규칙 1). 자료가 0건일 때만 true.
    public let offersSamples: Bool
    /// 터미널 머리 아래 `자료 N건`(COM-009 규칙 5). 건수를 아직 받지 못했으면 nil이고 그 줄을 뺀다.
    public let itemCountLine: String?
    /// 땅굴 두더지에 틀 동작(#233). core가 아직 정하지 않았으면 nil.
    public let mole: TerminalMoleCue?
    /// core가 마지막으로 연 자료의 자세히 보기. 처리 중이면 끝날 때까지 새로 온다(ARC-011 규칙 9).
    /// 출력 블록의 자세히 보기는 연 때 모습 그대로라, 보관함의 자세히 보기 화면은 이 값을 먼저 본다.
    public let openedDetail: TerminalItemDetailPresentation?
    /// 마지막 `열기 <번호>`가 실패로 끝난 번호와 그 실패 줄(U12-A-02).
    public let openFailures: [Int: [TerminalOutputBlockLine]]

    public init(
        title: String = "처음",
        statusText: String = "자료 0 · 선택 0",
        blocks: [TerminalOutputBlock] = [],
        selection: [TerminalItemRef] = [],
        input: String = "",
        isOffline: Bool = false,
        pendingConfirm: TerminalConfirmPrompt? = nil,
        revising: TerminalRevisePresentation? = nil,
        offersSamples: Bool = false,
        itemCountLine: String? = nil,
        mole: TerminalMoleCue? = nil,
        openedDetail: TerminalItemDetailPresentation? = nil,
        openFailures: [Int: [TerminalOutputBlockLine]] = [:]
    ) {
        self.title = title
        self.statusText = statusText
        self.blocks = blocks
        self.selection = selection
        self.input = input
        self.isOffline = isOffline
        self.pendingConfirm = pendingConfirm
        self.revising = revising
        self.offersSamples = offersSamples
        self.itemCountLine = itemCountLine
        self.mole = mole
        self.openedDetail = openedDetail
        self.openFailures = openFailures
    }

    /// 출력 맨 위에 터미널 머리를 둘지(COM-009 규칙 5, 웹 `TerminalIntro`). 0건 첫 화면(`welcome` 줄)일 때만 뺀다.
    public var showsIntro: Bool {
        blocks.first?.lines.first != .welcome
    }

    /// 출력 줄 수의 합. 새 블록이 생길 때뿐 아니라 네트워크 결과가 기존 블록에 붙을 때도 늘어서
    /// 화면이 이 값이 바뀔 때 맨 아래로 내린다(U10-A-01).
    public var outputLineCount: Int {
        blocks.reduce(0) { $0 + $1.lines.count }
    }
}

/// core `Mole`과 같은 모양의 두더지 동작(#233). `seq`가 바뀌면 같은 동작도 다시 튼다.
public struct TerminalMoleCue: Equatable, Sendable {
    public enum Action: Hashable, Sendable {
        /// 찾기 결과가 찍혔다.
        case seek
        /// 저장 결과가 찍혔다.
        case save
        /// 복사에 성공했다.
        case handoff
        /// `✗` 줄이 찍혔다.
        case error
    }

    public let action: Action
    public let seq: Int

    public init(action: Action, seq: Int) {
        self.action = action
        self.seq = seq
    }
}

/// 답을 기다리는 확인 질문(시안 M9 확인 시트). `answer`는 COM-007 실행 낱말이고 버튼 이름도 같다(MOB-002 규칙 4).
public struct TerminalConfirmPrompt: Equatable, Sendable {
    public let question: String
    public let answer: String

    public init(question: String, answer: String) {
        self.question = question
        self.answer = answer
    }
}

/// `고치기 <번호>` 편집 칸에 넣는 지금 값(시안 20 Edit ①).
public struct TerminalRevisePresentation: Equatable, Sendable {
    public let number: Int
    public let title: String
    public let summary: String

    public init(number: Int, title: String, summary: String) {
        self.number = number
        self.title = title
        self.summary = summary
    }
}

/// 보관함 자세히 보기 화면이 그릴 것(U12-A-02).
public enum TerminalItemDetailContent: Equatable, Sendable {
    /// `열기`의 답을 기다린다.
    case loading
    case detail(TerminalItemDetailPresentation)
    /// `열기`가 실패로 끝났다. 터미널에 찍힌 것과 같은 실패 줄(`✗ 없는 번호` 등).
    case failed([TerminalOutputBlockLine])
}

public extension TerminalPresentation {
    /// 그 번호의 자세히 보기 화면에 그릴 것. 받은 자세히 보기가 있으면 실패보다 먼저다(웹·Android와 같음).
    func itemDetailContent(number: Int) -> TerminalItemDetailContent {
        if let detail = latestItemDetail(number: number) { return .detail(detail) }
        if let lines = openFailures[number] { return .failed(lines) }
        return .loading
    }

    /// 그 번호를 마지막으로 연 자세히 보기(#273). 보관함 자세히 보기 화면이 다시 그린다.
    /// core가 열어 둔 자세히 보기가 그 번호면 그것을 준다. 처리가 끝나면 새로 오는 값이다(ARC-011 규칙 9).
    func latestItemDetail(number: Int) -> TerminalItemDetailPresentation? {
        if let openedDetail, openedDetail.number == number { return openedDetail }
        for block in blocks.reversed() {
            for line in block.lines.reversed() {
                if case .itemDetail(let detail) = line, detail.number == number { return detail }
            }
        }
        return nil
    }
}
