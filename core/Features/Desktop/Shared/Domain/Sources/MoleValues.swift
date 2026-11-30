import GrepDomain

/// 두더지가 뜬 데스크톱. 카드 문구만 다르다(DSK-001 맥 문구).
public enum MolePlatform: Equatable, Sendable {
    case windows
    case mac
}

/// 빠른 창이 알려 주는 자료 수·선택 수(DSK-001 규칙 9). 로그인 전이면 없다.
public struct MoleStatus: Equatable, Sendable {
    public let itemCount: Int
    public let selectionCount: Int

    public init(itemCount: Int, selectionCount: Int) {
        self.itemCount = itemCount
        self.selectionCount = selectionCount
    }
}

/// 놓은 것(또는 복사한 링크 담기)을 저장한 결과(DSK-002). [failures]는 실패한 것마다의 이유.
public struct MoleDropResult: Equatable, Sendable {
    public let saved: Int
    public let already: Int
    public let inTrash: Int
    public let alreadyNumbers: [Int]
    public let failures: [SaveFailure]

    public init(saved: Int, already: Int, inTrash: Int, alreadyNumbers: [Int], failures: [SaveFailure]) {
        self.saved = saved
        self.already = already
        self.inTrash = inTrash
        self.alreadyNumbers = alreadyNumbers
        self.failures = failures
    }
}

/// 이미 저장한 링크 찾기 결과(COM-003 규칙 5). 확인을 못 하면 `unknown`이고 그래도 묻는다.
public enum MoleLinkLookup: Equatable, Sendable {
    case saved
    case notSaved
    case unknown
}

/// 카드 버튼을 누르면 할 일.
public enum MoleCardAction: Equatable, Sendable {
    case close
    case saveLink(String)
    case openQuick
}

public struct MoleCardButton: Equatable, Sendable {
    public let label: String
    public let action: MoleCardAction

    public init(label: String, action: MoleCardAction) {
        self.label = label
        self.action = action
    }
}

/// 두더지 옆 카드. 화면은 [title]·[detail] 줄과 버튼을 그리고, [closeAfterMs]가 있으면 그 뒤 `cardExpired`를 보낸다.
public struct MoleCard: Equatable, Sendable {
    public enum Tone: String, Equatable, Sendable {
        case info, ok, error
    }

    /// 카드가 무엇 때문에 떴는지. 마우스를 내리거나 끌기를 그만둘 때 그 카드만 닫으려고 둔다.
    public enum Kind: Equatable, Sendable {
        case hover, drag, saving, result, prompt, notice
    }

    public let id: Int
    public let kind: Kind
    public let tone: Tone
    public let title: String
    public let detail: [String]
    public let buttons: [MoleCardButton]
    /// 카드를 누르면 빠른 창을 연다(`→ 누르면 그렙 열기`).
    public let pressOpensQuick: Bool
    /// 없으면 닫기를 누르거나 다른 카드가 올 때까지 둔다.
    public let closeAfterMs: Int?

    public init(
        id: Int, kind: Kind, tone: Tone, title: String, detail: [String], buttons: [MoleCardButton],
        pressOpensQuick: Bool, closeAfterMs: Int?
    ) {
        self.id = id
        self.kind = kind
        self.tone = tone
        self.title = title
        self.detail = detail
        self.buttons = buttons
        self.pressOpensQuick = pressOpensQuick
        self.closeAfterMs = closeAfterMs
    }
}

/// 두더지 화면·앱이 보내는 소식.
public enum MoleEvent: Equatable, Sendable {
    case hoverChanged(Bool)
    case statusChanged(MoleStatus?)
    case dragEntered
    case dragLeft
    case dropSaving
    case dropFinished(MoleDropResult)
    /// 받는 쪽(로그인한 빠른 창)이 없다.
    case dropUnavailable
    case clipboardLink(String)
    case linkLookedUp(link: String, MoleLinkLookup)
    case autostartEnabled
    case hiding
    case shortcutFailed(String)
    case cardExpired(id: Int)
    case cardButtonPressed(id: Int, index: Int)
    case cardPressed(id: Int)
}

/// 두더지 판단이 플랫폼에 시키는 일.
public enum MoleEffect: Equatable, Sendable {
    case lookUpLink(String)
    case saveText(String)
    case openQuick
}

public struct MoleState: Equatable, Sendable {
    public var card: MoleCard?
    public var status: MoleStatus?
    /// 이번 실행에서 이미 물은 링크(COM-003 규칙 6). 메모리에만 둔다.
    public var askedLinks: Set<String>
    public var nextCardId: Int

    public init(card: MoleCard? = nil, status: MoleStatus? = nil, askedLinks: Set<String> = [], nextCardId: Int = 1) {
        self.card = card
        self.status = status
        self.askedLinks = askedLinks
        self.nextCardId = nextCardId
    }
}
