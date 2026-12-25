@_exported import ItemDomain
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

/// 놓은 것(또는 복사한 링크 담기)을 저장한 결과(DSK-002). core 저장 묶음 결과(`SaveTally`)와 같은 것이다(#336).
public typealias MoleDropResult = SaveTally

/// 카드 버튼을 누르면 할 일.
public enum MoleCardAction: Equatable, Sendable {
    case close
    case saveLink(String)
    case openQuick
    case revive([Int])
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
/// 같은 카드의 [closeAfterMs]가 바뀌면 화면은 재던 시간을 버리고 새 값으로 다시 잰다.
public struct MoleCard: Equatable, Sendable {
    public enum Tone: String, Equatable, Sendable {
        case info, ok, error
    }

    /// 카드가 무엇 때문에 떴는지. 마우스를 내리거나 끌기를 그만두거나 숨김 안내가 끝날 때 그 카드만 닫으려고 둔다.
    public enum Kind: Equatable, Sendable {
        case hover, drag, saving, result, prompt, notice, hiding
    }

    public let id: Int
    public let kind: Kind
    public let tone: Tone
    public let title: String
    public let detail: [String]
    public let buttons: [MoleCardButton]
    /// 카드를 누르면 빠른 창을 연다(`→ 누르면 그렙 열기`).
    public let pressOpensQuick: Bool
    /// 없으면 닫기를 누르거나 다른 카드가 올 때까지 둔다. 같은 카드라도 마우스를 올리고 내리면 바뀐다(DSK-002 규칙 7).
    public internal(set) var closeAfterMs: Int?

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
    /// 숨김 안내를 다 보였거나(창을 숨기기 직전) 숨김을 풀었다.
    case hidingEnded
    case shortcutFailed(String)
    case cardExpired(id: Int)
    case cardButtonPressed(id: Int, index: Int)
    case cardPressed(id: Int)
    /// 카드 위에 마우스를 올렸다·내렸다. 두더지 위([hoverChanged])와 다르다.
    case cardHoverChanged(Bool)
}

/// 두더지 판단이 플랫폼에 시키는 일.
public enum MoleEffect: Equatable, Sendable {
    case lookUpLink(String)
    case saveText(String)
    case openQuick
    case revive([Int])
}

public struct MoleState: Equatable, Sendable {
    public var card: MoleCard?
    /// 마우스가 카드 위에 있는가. 카드가 그 자리에서 바뀌면 이어지고, 사라지면 지운다.
    public var isCardHovered: Bool
    public var status: MoleStatus?
    /// 이번 실행에서 이미 물은 링크(COM-003 규칙 6). 메모리에만 둔다.
    public var askedLinks: Set<String>
    /// 가장 최근에 복사한 링크. 늦게 온 옛 링크의 확인 응답을 버리는 데 쓴다(U5-A-04).
    public var latestClipboardLink: String?
    public var nextCardId: Int

    public init(
        card: MoleCard? = nil,
        isCardHovered: Bool = false,
        status: MoleStatus? = nil,
        askedLinks: Set<String> = [],
        latestClipboardLink: String? = nil,
        nextCardId: Int = 1
    ) {
        self.card = card
        self.isCardHovered = isCardHovered
        self.status = status
        self.askedLinks = askedLinks
        self.latestClipboardLink = latestClipboardLink
        self.nextCardId = nextCardId
    }
}
