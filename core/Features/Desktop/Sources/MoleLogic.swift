import ItemDomain

/// 두더지 판단(ADR-0020). 소식을 받아 다음 상태와 플랫폼에 시킬 일을 돌려준다. 시간은 재지 않고, 카드에 닫을 시간을 적는다.
public struct MoleLogic: Sendable {
    /// DSK-002 로그 카드 3초.
    public static let resultCardMs = 3000
    /// COM-003 `담기?` 8초. 단축키 실패 카드도 같은 시간 둔다.
    public static let promptCardMs = 8000
    /// DSK-002 한 번에 놓는 항목 수. 웹 두더지는 `MAX_DROP_ITEMS`(drop-relay.ts)로 같은 값을 쓴다.
    public static let maxDropItems = 20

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
        showWaitingShortcutFailure(&next, after: state.card)
        return (next, effects)
    }

    /// 첫 실행 카드에 밀린 단축키 실패 카드를 앞 카드가 닫히면 보인다(DSK-003 규칙 4).
    /// 숨김 안내가 끝난 때는 두더지가 숨으므로 다음 카드가 닫힐 때까지 더 미룬다.
    private func showWaitingShortcutFailure(_ state: inout MoleState, after closed: MoleCard?) {
        guard state.card == nil, let closed, closed.kind != .hiding, let reason = state.waitingShortcutFailure else { return }
        state.waitingShortcutFailure = nil
        showShortcutFailure(&state, reason)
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
        case .dropFinished(let result, let skipped):
            showResult(&next, result, skipped: skipped)
        case .dropUnavailable:
            show(
                &next, kind: .result, tone: .error, lines: MoleCopy.loginNeeded,
                buttons: [MoleCardButton(label: "로그인", action: .openQuick), MoleCopy.close]
            )
        case .clipboardLink(let link):
            guard !state.askedLinks.contains(link) else { return (state, []) }
            next.askedLinks.insert(link)
            // 이미 저장한 링크인지 서버에 묻지 않는다. `담기` 전에는 복사한 내용을 보내지 않는다(COM-003 규칙 5).
            show(
                &next, kind: .prompt, tone: .info, lines: MoleCopy.clipboardPrompt(link),
                buttons: [
                    MoleCardButton(label: "담기", action: .saveLink(link)),
                    MoleCardButton(label: "무시", action: .close),
                ],
                closeAfterMs: Self.promptCardMs
            )
        case .autostartEnabled:
            show(&next, kind: .autostart, tone: .info, lines: MoleCopy.autostart(platform), buttons: [MoleCopy.close])
        case .hiding:
            show(&next, kind: .hiding, tone: .info, lines: MoleCopy.hiding(platform))
        case .hidingEnded:
            if state.card?.kind == .hiding { next.card = nil }
        case .shortcutFailed(let reason):
            // 첫 실행 카드를 덮지 않는다. 닫힐 때까지 쥐고 있는다(DSK-003 규칙 4).
            if state.card?.kind == .autostart {
                next.waitingShortcutFailure = reason
            } else {
                showShortcutFailure(&next, reason)
            }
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

    private func showShortcutFailure(_ state: inout MoleState, _ reason: String) {
        show(&state, kind: .notice, tone: .error, lines: ["✗ 단축키를 쓰지 못함", reason], closeAfterMs: Self.promptCardMs)
    }

    /// 로그 카드를 닫을 시간. 마우스를 올려 둔 동안은 없다(DSK-002 규칙 7).
    /// core는 지난 시간을 모르므로(ADR-0020) 마우스를 내리면 3초를 처음부터 다시 잰다.
    private func resultCloseMs(_ state: MoleState) -> Int? {
        state.isCardHovered ? nil : Self.resultCardMs
    }

    /// 놓기 결과 카드(DSK-002 사용자 문구). ✗가 있으면 닫기까지 남는다(규칙 8).
    /// 상한을 넘어 저장하지 않은 [skipped]도 ✗다(규칙 13). 파일 이름이 길면 잘리므로 맨 앞에 쓴다.
    private func showResult(_ state: inout MoleState, _ result: MoleDropResult, skipped: Int) {
        let already = result.already > 0 ? [MoleCopy.already(result.alreadyNumbers)] : []
        let inTrash = result.inTrash > 0 ? [MoleCopy.inTrash(result.inTrashNumbers, count: result.inTrash)] : []
        let reviveButtons = result.inTrashNumbers.isEmpty
            ? []
            : [MoleCardButton(label: "되살리기", action: .revive(result.inTrashNumbers))]
        if !result.failures.isEmpty || skipped > 0 {
            let saved = result.saved > 0 ? [MoleCopy.saved(result.saved)] : []
            let tooMany = skipped > 0 ? [MoleCopy.tooMany(skipped: skipped, limit: Self.maxDropItems)] : []
            let failed = result.failures.isEmpty ? [] : [MoleCopy.failureWords(
                result.failures, fileNames: result.failedFileNames, uploadMaxMegabytes: uploadMaxMegabytes
            )]
            let title = "✗ 저장 안 됨: " + (tooMany + failed).joined(separator: " · ")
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
