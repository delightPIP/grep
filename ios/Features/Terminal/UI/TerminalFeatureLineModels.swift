import Foundation

// 피처 줄(묶음·찾아두기·연결·자세히 보기·가져오기)이 함께 쓰는 순수 뷰 모델(#202, ADR-0015).
// Android `TerminalChipUi`·`TerminalDetailRowUi`·`TerminalEntryUi.ItemDetail`과 같은 모양이다.

/// 누르는 명령 칩. 빈칸으로 끝나는 명령(`묶음 `)은 입력줄에 찍고, 아니면 바로 실행한다(MOB-002 규칙 2).
public struct TerminalChip: Equatable, Sendable {
    public let label: String
    public let command: String

    public init(label: String, command: String) {
        self.label = label
        self.command = command
    }

    public var submitsImmediately: Bool { !command.hasSuffix(" ") }
}

/// 자세히 보기 한 줄: 이름표 칸과 값 칸(ARC-011 규칙 6). 값 대신 칩이나 링크를 둘 수 있다.
public struct TerminalDetailRow: Equatable, Sendable {
    public let label: String
    public let value: String
    public let isWarning: Bool
    public let isMuted: Bool
    public let chips: [TerminalChip]
    public let linkUrl: String?

    public init(
        label: String,
        value: String,
        isWarning: Bool = false,
        isMuted: Bool = false,
        chips: [TerminalChip] = [],
        linkUrl: String? = nil
    ) {
        self.label = label
        self.value = value
        self.isWarning = isWarning
        self.isMuted = isMuted
        self.chips = chips
        self.linkUrl = linkUrl
    }
}

/// 자세히 보기 원본 미리보기(ARC-011 규칙 9). 링크·글에는 두지 않는다.
public enum TerminalOriginalPreview: Equatable, Sendable {
    /// 서버가 준 이미지 미리보기 서명 URL.
    case image(url: String)
    /// 서버에 PDF 첫 쪽 그림이 없어, 원본 서명 URL을 받아 앱이 첫 쪽을 그린다.
    case pdfFirstPage(url: String)
}

/// `열기 <번호>` 자세히 보기(ARC-011 규칙 6). 문구는 매퍼가 채운다.
public struct TerminalItemDetailPresentation: Equatable, Sendable {
    public let number: Int
    public let title: String
    public let isPicked: Bool
    /// 출처·저장 시각·요약 이름표·태그 전부·묶음 같은 이름표 줄.
    public let rows: [TerminalDetailRow]
    /// 본문 머리(`(이미지에서 읽음) 1,234자`). 본문이 없으면 nil.
    public let bodyHead: String?
    public let body: String?
    /// 글 자료는 본문이 곧 원본이라 펼쳐 둔다.
    public let bodyExpandedInitially: Bool
    /// `· 본문 없음: <이유>`의 이유. 본문이 있거나 이유가 없으면 nil.
    public let noBodyReason: String?
    public let originalUrl: String?
    public let preview: TerminalOriginalPreview?
    public let actions: [TerminalChip]

    public init(
        number: Int,
        title: String,
        isPicked: Bool,
        rows: [TerminalDetailRow],
        bodyHead: String?,
        body: String?,
        bodyExpandedInitially: Bool,
        noBodyReason: String?,
        originalUrl: String?,
        preview: TerminalOriginalPreview? = nil,
        actions: [TerminalChip]
    ) {
        self.number = number
        self.title = title
        self.isPicked = isPicked
        self.rows = rows
        self.bodyHead = bodyHead
        self.body = body
        self.bodyExpandedInitially = bodyExpandedInitially
        self.noBodyReason = noBodyReason
        self.originalUrl = originalUrl
        self.preview = preview
        self.actions = actions
    }
}
