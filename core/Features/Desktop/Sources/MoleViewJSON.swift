import GrepDomain

// 두더지 소식·상태의 화면 JSON(ADR-0020). 웹 두더지 화면이 보내는 소식을 읽고, 카드와 할 일을 써 돌려준다.
// 받는 쪽 짝은 `web/features/desktop-mole/mole-brain.ts`.

/// 소식 하나를 처리한 결과. 화면은 [card]를 그리고(없으면 지움) [effects]를 한다.
public struct MoleOutput: Equatable, Sendable {
    public let card: MoleCard?
    public let effects: [MoleEffect]

    public init(card: MoleCard?, effects: [MoleEffect]) {
        self.card = card
        self.effects = effects
    }

    public var viewJSON: ViewJSON {
        .object(["card": card?.viewJSON ?? .null, "effects": .array(effects.map(\.viewJSON))])
    }
}

extension MoleCard {
    /// 버튼은 이름만 쓴다. 누르면 화면이 몇 번째 버튼인지(`cardButtonPressed`)를 돌려보낸다.
    var viewJSON: ViewJSON {
        .object([
            "id": .int(id),
            "tone": .string(tone.rawValue),
            "title": .string(title),
            "detail": .strings(detail),
            "buttons": .strings(buttons.map(\.label)),
            "pressOpensQuick": .bool(pressOpensQuick),
            "closeAfterMs": .optional(closeAfterMs),
        ])
    }
}

extension MoleEffect {
    var viewJSON: ViewJSON {
        switch self {
        case .lookUpLink(let link): .kind("lookUpLink", ["link": .string(link)])
        case .saveText(let text): .kind("saveText", ["text": .string(text)])
        case .openQuick: .kind("openQuick")
        case .revive(let numbers): .kind("revive", ["numbers": .array(numbers.map(ViewJSON.int))])
        }
    }
}

extension MoleEvent {
    /// 모르는 소식이거나 필드 모양이 틀리면 nil.
    public init?(viewJSON json: ViewJSON) {
        guard let type = json["type"]?.string else { return nil }
        switch type {
        case "hover":
            guard let entering = json["entering"]?.bool else { return nil }
            self = .hoverChanged(entering)
        case "status":
            guard let items = json.optionalInt("itemCount"), let selection = json.optionalInt("selectionCount") else { return nil }
            self = .statusChanged(items.flatMap { count in selection.map { MoleStatus(itemCount: count, selectionCount: $0) } })
        case "dragEntered": self = .dragEntered
        case "dragLeft": self = .dragLeft
        case "dropSaving": self = .dropSaving
        case "dropUnavailable": self = .dropUnavailable
        case "dropFinished":
            guard let result = MoleDropResult(viewJSON: json) else { return nil }
            self = .dropFinished(result)
        case "clipboardLink":
            guard let link = json["link"]?.string else { return nil }
            self = .clipboardLink(link)
        case "linkLookedUp":
            guard let link = json["link"]?.string, let found = MoleLinkLookup(json["result"]?.string) else { return nil }
            self = .linkLookedUp(link: link, found)
        case "autostartEnabled": self = .autostartEnabled
        case "hiding": self = .hiding
        case "hidingEnded": self = .hidingEnded
        case "shortcutFailed":
            guard let reason = json["reason"]?.string else { return nil }
            self = .shortcutFailed(reason)
        case "cardExpired":
            guard let id = json["id"]?.int else { return nil }
            self = .cardExpired(id: id)
        case "cardButtonPressed":
            guard let id = json["id"]?.int, let index = json["index"]?.int else { return nil }
            self = .cardButtonPressed(id: id, index: index)
        case "cardPressed":
            guard let id = json["id"]?.int else { return nil }
            self = .cardPressed(id: id)
        case "cardHover":
            guard let entering = json["entering"]?.bool else { return nil }
            self = .cardHoverChanged(entering)
        default:
            return nil
        }
    }
}

private extension MoleLinkLookup {
    init?(_ value: String?) {
        switch value {
        case "saved": self = .saved
        case "notSaved": self = .notSaved
        case "unknown": self = .unknown
        default: return nil
        }
    }
}

private extension MoleDropResult {
    init?(viewJSON json: ViewJSON) {
        guard let saved = json["saved"]?.int, let already = json["already"]?.int, let inTrash = json["inTrash"]?.int,
              let numbers = json.ints("alreadyNumbers"), let rawFailures = json["failures"]?.array else { return nil }
        let inTrashNumbers = json.ints("inTrashNumbers") ?? []
        let failedFileNames = json["failedFileNames"]?.array?.compactMap(\.string) ?? []
        let failures = rawFailures.compactMap(SaveFailure.init(moleJSON:))
        guard failures.count == rawFailures.count else { return nil }
        self.init(
            saved: saved,
            already: already,
            inTrash: inTrash,
            alreadyNumbers: numbers,
            inTrashNumbers: inTrashNumbers,
            failures: failures,
            failedFileNames: failedFileNames
        )
    }
}

private extension SaveFailure {
    /// 웹 `SaveFailure`(view-state.ts)와 같은 모양.
    init?(moleJSON json: ViewJSON) {
        switch json["kind"]?.string {
        case "disconnected": self = .disconnected
        case "timedOut": self = .timedOut
        case "serverError": self = .serverError
        case "unsupportedFormat":
            guard let fileExtension = json["fileExtension"]?.string else { return nil }
            self = .unsupportedFormat(fileExtension: fileExtension)
        case "tooLarge":
            guard let name = json["fileName"]?.string, let bytes = json["bytes"]?.int else { return nil }
            self = .tooLarge(fileName: name, bytes: bytes)
        case "textTooLarge":
            guard let bytes = json["bytes"]?.int, let limit = json["limitMegabytes"]?.int else { return nil }
            self = .textTooLarge(bytes: bytes, limitMegabytes: limit)
        case "unreadable": self = .unreadable
        default:
            return nil
        }
    }
}
