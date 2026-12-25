import GrepDomain

/// 두더지 판단(ADR-0020). 소식을 받아 다음 상태와 플랫폼에 시킬 일을 돌려준다. 시간은 재지 않고, 카드에 닫을 시간을 적는다.
public struct MoleLogic: Sendable {
    /// DSK-002 로그 카드 3초.
    public static let resultCardMs = 3000
    /// COM-003 `담기?` 8초. 단축키 실패 카드도 같은 시간 둔다.
    public static let promptCardMs = 8000

    /// COM-004 파일 크기 상한. 문구 `20MB 넘음`에 쓴다.
    private let uploadMaxMegabytes: Int
    /// 카드 문구의 단축키·메뉴 이름을 고른다.
    private let platform: MolePlatform

    public init(uploadMaxMegabytes: Int = 20, platform: MolePlatform = .windows) {
        self.uploadMaxMegabytes = uploadMaxMegabytes
        self.platform = platform
    }

    public func reduce(_ state: MoleState, _ event: MoleEvent) -> (MoleState, [MoleEffect]) {
        var (next, effects) = step(state, event)
        // 카드가 사라지면 화면이 마우스가 나갔다고 알리지 않을 수 있다. 다음 카드가 멈춘 채 뜨지 않게 지운다.
        if next.card == nil { next.isCardHovered = false }
        return (next, effects)
    }

    private func step(_ state: MoleState, _ event: MoleEvent) -> (MoleState, [MoleEffect]) {
        var next = state
        switch event {
        case .hoverChanged(let entering):
            if entering, state.card == nil {
                show(&next, kind: .hover, tone: .info, lines: MoleCopy.hover(state.status, platform))
            } else if !entering, state.card?.kind == .hover {
                next.card = nil
            }
        case .statusChanged(let status):
            next.status = status
        case .dragEntered:
            show(&next, kind: .drag, tone: .info, lines: MoleCopy.drag)
        case .dragLeft:
            if state.card?.kind == .drag { next.card = nil }
        case .dropSaving:
            show(&next, kind: .saving, tone: .info, lines: [MoleCopy.saving])
        case .dropFinished(let result):
            showResult(&next, result)
        case .dropUnavailable:
            show(
                &next, kind: .result, tone: .error, lines: MoleCopy.loginNeeded,
                buttons: [MoleCardButton(label: "로그인", action: .openQuick), MoleCopy.close]
            )
        case .clipboardLink(let link):
            guard !state.askedLinks.contains(link) else { return (state, []) }
            next.askedLinks.insert(link)
            next.latestClipboardLink = link
            return (next, [.lookUpLink(link)])
        case .linkLookedUp(let link, let found):
            // 가장 최근에 복사한 링크의 응답일 때만 카드를 띄운다(U5-A-04, COM-003 규칙 7).
            guard state.latestClipboardLink == link else { return (state, []) }
            // 이미 저장한 링크면 묻지 않는다(COM-003 규칙 5). 확인을 못 하면 묻는다.
            // 묻지 않고 넘어간 링크는 다시 묻지 않을 목록에서 뺀다. 다시 복사하면 그때 다시 확인한다(규칙 6은 무시했거나 사라진 링크만).
            guard found != .saved else {
                next.askedLinks.remove(link)
                return (next, [])
            }
            show(
                &next, kind: .prompt, tone: .info, lines: MoleCopy.clipboardPrompt(link),
                buttons: [
                    MoleCardButton(label: "담기", action: .saveLink(link)),
                    MoleCardButton(label: "무시", action: .close),
                ],
                closeAfterMs: Self.promptCardMs
            )
        case .autostartEnabled:
            show(&next, kind: .notice, tone: .info, lines: MoleCopy.autostart(platform), buttons: [MoleCopy.close])
        case .hiding:
            show(&next, kind: .hiding, tone: .info, lines: MoleCopy.hiding(platform))
        case .hidingEnded:
            if state.card?.kind == .hiding { next.card = nil }
        case .shortcutFailed(let reason):
            show(&next, kind: .notice, tone: .error, lines: ["✗ 단축키를 쓰지 못함", reason], closeAfterMs: Self.promptCardMs)
        case .cardExpired(let id):
            if state.card?.id == id { next.card = nil }
        case .cardButtonPressed(let id, let index):
            guard let card = state.card, card.id == id, card.buttons.indices.contains(index) else { return (state, []) }
            next.card = nil
            return press(&next, card.buttons[index].action)
        case .cardPressed(let id):
            guard let card = state.card, card.id == id, card.pressOpensQuick else { return (state, []) }
            next.card = nil
            return (next, [.openQuick])
        case .cardHoverChanged(let hovering):
            next.isCardHovered = hovering
            // 저절로 닫는 로그 카드만 멈춘다. ✗ 카드는 원래 닫지 않고(DSK-002 규칙 8), `담기?` 카드는 올려 두어도 8초다(COM-003).
            if var card = state.card, card.kind == .result, card.tone != .error {
                card.closeAfterMs = resultCloseMs(next)
                next.card = card
            }
        }
        return (next, [])
    }

    private func press(_ state: inout MoleState, _ action: MoleCardAction) -> (MoleState, [MoleEffect]) {
        switch action {
        case .close:
            return (state, [])
        case .openQuick:
            return (state, [.openQuick])
        case .saveLink(let link):
            show(&state, kind: .saving, tone: .info, lines: [MoleCopy.saving])
            return (state, [.saveText(link)])
        case .revive(let numbers):
            return (state, [.revive(numbers)])
        }
    }

    /// 로그 카드를 닫을 시간. 마우스를 올려 둔 동안은 없다(DSK-002 규칙 7).
    /// core는 지난 시간을 모르므로(ADR-0020) 마우스를 내리면 3초를 처음부터 다시 잰다.
    private func resultCloseMs(_ state: MoleState) -> Int? {
        state.isCardHovered ? nil : Self.resultCardMs
    }

    /// 놓기 결과 카드(DSK-002 사용자 문구). ✗가 있으면 닫기까지 남는다(규칙 8).
    private func showResult(_ state: inout MoleState, _ result: MoleDropResult) {
        let already = result.already > 0 ? [MoleCopy.already(result.alreadyNumbers)] : []
        let inTrash = result.inTrash > 0 ? [MoleCopy.inTrash(result.inTrashNumbers, count: result.inTrash)] : []
        let reviveButtons = result.inTrashNumbers.isEmpty
            ? []
            : [MoleCardButton(label: "되살리기", action: .revive(result.inTrashNumbers))]
        if !result.failures.isEmpty {
            let saved = result.saved > 0 ? [MoleCopy.saved(result.saved)] : []
            let title = "✗ 저장 안 됨: " + MoleCopy.failureWords(
                result.failures, fileNames: result.failedFileNames, uploadMaxMegabytes: uploadMaxMegabytes
            )
            show(&state, kind: .result, tone: .error, lines: [title] + saved + already + inTrash, buttons: reviveButtons + [MoleCopy.close])
            return
        }
        if result.saved > 0 {
            show(
                &state, kind: .result, tone: .ok,
                lines: [MoleCopy.saved(result.saved), "  요약 생성 중"] + already + inTrash + ["→ 누르면 그렙 열기 · 3초 뒤 닫힘"],
                buttons: reviveButtons,
                pressOpensQuick: true, closeAfterMs: resultCloseMs(state)
            )
        } else if result.already > 0 {
            show(&state, kind: .result, tone: .info, lines: already + inTrash, buttons: reviveButtons, closeAfterMs: resultCloseMs(state))
        } else {
            show(&state, kind: .result, tone: .info, lines: inTrash, buttons: reviveButtons, closeAfterMs: resultCloseMs(state))
        }
    }

    private func show(
        _ state: inout MoleState,
        kind: MoleCard.Kind,
        tone: MoleCard.Tone,
        lines: [String],
        buttons: [MoleCardButton] = [],
        pressOpensQuick: Bool = false,
        closeAfterMs: Int? = nil
    ) {
        state.card = MoleCard(
            id: state.nextCardId, kind: kind, tone: tone, title: lines.first ?? "", detail: Array(lines.dropFirst()),
            buttons: buttons, pressOpensQuick: pressOpensQuick, closeAfterMs: closeAfterMs
        )
        state.nextCardId += 1
    }
}

private extension SaveFailure {
    var isUnsupportedFormat: Bool {
        if case .unsupportedFormat = self { return true }
        return false
    }
}
