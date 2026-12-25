import Foundation

/// 보관함 목록의 자료 한 행(시안 `MList.dc.html`).
public struct ArchiveItemRow: Identifiable, Equatable, Sendable {
    public var id: Int { number }
    public let number: Int
    public let title: String
    public let meta: String
    public let summary: String?
    public let summaryIsWarning: Bool
    public let tags: [String]
    public let isPicked: Bool
    /// 이미지 미리보기 서명 URL(10분, #305). 격자 칸에 그린다. 없으면 자리표시.
    public let previewUrl: String?
    /// 이미지 격자 칸의 처리 상태(`· 요약 생성 중`·`! 본문 못 가져옴`·`! 요약 못 만듦`). 준비됐으면 nil(U8-B2-05).
    public let statusLabel: String?

    public init(
        number: Int,
        title: String,
        meta: String,
        summary: String?,
        summaryIsWarning: Bool,
        tags: [String],
        isPicked: Bool,
        previewUrl: String? = nil,
        statusLabel: String? = nil
    ) {
        self.number = number
        self.title = title
        self.meta = meta
        self.summary = summary
        self.summaryIsWarning = summaryIsWarning
        self.tags = tags
        self.isPicked = isPicked
        self.previewUrl = previewUrl
        self.statusLabel = statusLabel
    }
}

/// 보관함 순수 뷰가 그리는 값 전체.
public struct ArchivePresentation: Equatable, Sendable {
    public var statusText: String
    public var items: [ArchiveItemRow]
    public var pickedCount: Int
    public var pickedSummary: String
    public var isLoading: Bool
    public var isLoadingMore: Bool
    public var hasMore: Bool
    /// core 보관함 상태가 오류다. core는 이유를 주지 않는다.
    public var isFailed: Bool
    /// 목록 위 구역(ARC-007 차례). 처음 열기 전이면 비어 있다.
    public var sections: [ArchiveSection]
    /// 지금 거른 조건의 이름(`전체`, `묶음 겨울캠페인`, `형식 · 이미지 · 이번주` 등).
    public var filterTitle: String
    /// 날짜 더하기 칩 줄(ARC-007 규칙 12). 날짜를 겹쳐 걸 수 없는 조건이면 비어 있다.
    public var periodChips: [ArchivePeriodChip]
    /// 첫 화면(아무 조건도 날짜도 없음). 첫 화면은 찾기 칸·구역 버튼·휴지통을, 들어간 화면은 `‹ 보관함` 머리를 그린다.
    public var isHome: Bool
    /// 들어간 화면 머리의 `N건`. 날짜가 겹쳐 걸려 건수를 모르면 nil.
    public var headCount: Int?
    /// 형식 이미지를 볼 때는 목록 대신 격자로 그린다.
    public var isImageGrid: Bool
    /// 보관함에서 고르기 확인에 실패한 명령. 있으면 `✗ 고르기 안 됨 · 다시`를 보인다(MOB-002 규칙 9, U16-A-11).
    public var pickErrorCommand: String?
    /// 들어간 화면 머리줄 끝의 저장한 찾기 칸(ARC-012 규칙 10·11). 찾기 결과가 아니면 nil.
    public var savedSearchControl: ArchiveSavedSearchControl?

    public init(
        statusText: String = "자료",
        items: [ArchiveItemRow] = [],
        pickedCount: Int = 0,
        pickedSummary: String = "",
        isLoading: Bool = false,
        isLoadingMore: Bool = false,
        hasMore: Bool = false,
        isFailed: Bool = false,
        sections: [ArchiveSection] = [],
        filterTitle: String = "전체",
        periodChips: [ArchivePeriodChip] = [],
        isHome: Bool = true,
        headCount: Int? = nil,
        isImageGrid: Bool = false,
        pickErrorCommand: String? = nil,
        savedSearchControl: ArchiveSavedSearchControl? = nil
    ) {
        self.statusText = statusText
        self.items = items
        self.pickedCount = pickedCount
        self.pickedSummary = pickedSummary
        self.isLoading = isLoading
        self.isLoadingMore = isLoadingMore
        self.hasMore = hasMore
        self.isFailed = isFailed
        self.sections = sections
        self.filterTitle = filterTitle
        self.periodChips = periodChips
        self.isHome = isHome
        self.headCount = headCount
        self.isImageGrid = isImageGrid
        self.pickErrorCommand = pickErrorCommand
        self.savedSearchControl = savedSearchControl
    }
}

/// 찾기 결과 머리줄 끝에 두는 것(ARC-012 규칙 10·11).
public enum ArchiveSavedSearchControl: Equatable, Sendable {
    /// `이 찾기 저장` 버튼.
    case save
    /// 찾기 칸으로 찾은 검색어가 이미 저장돼 있다. 버튼 자리에 `저장한 찾기`라고만 쓴다.
    case saved
    /// 저장한 찾기를 열었다. `지우기` 버튼.
    case delete
}

/// 보관함 구역 하나(묶음·저장한 찾기·형식·출처·날짜·태그). 맨 앞 `전체` 구역은 제목이 없다.
public struct ArchiveSection: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String?
    public let entries: [ArchiveSectionEntry]

    public init(id: String, title: String?, entries: [ArchiveSectionEntry]) {
        self.id = id
        self.title = title
        self.entries = entries
    }
}

/// 구역 안 한 칸. `id`는 어댑터가 거르기 조건으로 되돌리는 열쇠이고 뷰는 그대로 돌려준다.
public struct ArchiveSectionEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    /// 건수. `전체`처럼 건수를 보이지 않는 칸은 nil.
    public let count: Int?
    public let isCurrent: Bool

    public init(id: String, label: String, count: Int?, isCurrent: Bool) {
        self.id = id
        self.label = label
        self.count = count
        self.isCurrent = isCurrent
    }
}

/// 날짜 더하기 칩 하나. 낱말은 터미널 시점(F22)과 같다(`오늘`·`지난주`·`9월`).
public struct ArchivePeriodChip: Identifiable, Equatable, Sendable {
    public var id: String { label }
    public let label: String
    public let isCurrent: Bool

    public init(label: String, isCurrent: Bool) {
        self.label = label
        self.isCurrent = isCurrent
    }
}
