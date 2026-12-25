#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import FeatureTerminalInterface
import FileInfrastructure
import ItemDomain
import TerminalCommandKit
import TerminalDomain

/// `담기`·붙여 넣기·끌어다 놓기·`가져오기`·샘플(commands 3·6절, ARC-005, COM-004, ARC-010).
/// 가져오기·샘플은 같은 이름의 확장 파일에 있다.
public final class TerminalSaveCommands: TerminalCommandBase, TerminalCommand {
    /// 실패해 입력줄에 되돌린 저장 줄과 그때의 멱등성 키. 같은 줄을 다시 치면 같은 키로 보낸다.
    /// 응답 없음 뒤 서버가 이미 저장했어도 두 번 만들지 않는다(글은 COM-001 판정이 없다).
    private var retryableSave: (typed: String, key: UUID)?
    /// `가져오기`를 치고 북마크 파일을 기다린다. 다른 입력을 치면 놓는다.
    var isAwaitingImport = false
    /// `가져오기`를 제안한 북마크 파일(#172). 다음 입력이 `가져오기`면 이 파일을 보내고, 다른 입력이면 놓는다.
    var suggestedImport: DroppedFile?
    /// `POST /samples` 중복 실행 방지.
    var isSavingSamples = false

    /// 엔터로 친 줄. 북마크 파일 기다림을 놓고, `가져오기`가 아니면 제안한 파일도 놓는다.
    public func noteSubmitted(_ text: String) {
        isAwaitingImport = false
        if !Self.isBareImport(text) { forgetSuggestedImport() }
    }

    /// 인자 없는 `가져오기`. 북마크 파일을 기다린다.
    public func awaitImport(typed: String) {
        isAwaitingImport = true
        update(viewState.appending(lines: [.prompt(text: typed), .importPrompt]).with(input: ""))
    }

    /// 저장 요청. 친 줄은 바로 찍고 입력줄을 비운다. 실패하면 친 줄을 입력줄에 되돌린다(ARC-005 규칙 2).
    /// `담기 <링크 또는 글>`.
    public func keep(_ argument: String, typed: String) {
        keep(KeepCommand.request(for: argument), typed: typed)
    }

    /// [relayID]가 있으면 두더지 창이 넘긴 것이라 결과를 `finishedDrops`에 낸다(#336).
    private func keep(_ request: SaveRequest, typed: String, relayID: String? = nil) {
        update(viewState.appending(lines: [.prompt(text: typed)]).with(input: ""))
        let key = retryableSave.flatMap { $0.typed == typed ? $0.key : nil } ?? UUID()
        retryableSave = nil
        startTask { [weak self] in
            guard let self else { return }
            let token = try? await authService.accessToken()
            guard !Task.isCancelled else { return }
            guard let token else {
                restoreInput(typed)
                finishRelay(relayID, nil)
                expire()
                return
            }
            let outcome = await saveRepository.save(request, idempotencyKey: key.uuidString, accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .saved, .duplicate, .inTrash, .failed:
                var tally = SaveTally()
                tally.add(outcome)
                finishRelay(relayID, tally)
            case .sessionExpired:
                finishRelay(relayID, nil)
            case .cancelled:
                break
            }
            switch outcome {
            case .saved, .duplicate, .inTrash:
                showStored(outcome)
            case .failed(let reason):
                // 그새 친 글이 있으면 입력줄을 덮지 않고 다시 칠 명령을 보인다(#57 사용자 결정).
                let recovery: SaveRecovery = viewState.input.isEmpty ? .inputKept : .retry(command: typed)
                update(viewState.appending(lines: [.saveFailed(reason: reason, recovery: recovery)]))
                retryableSave = (typed, key)
                restoreInput(typed)
            case .sessionExpired:
                restoreInput(typed)
                expire()
            case .cancelled:
                break
            }
        }
    }

    /// 붙여 넣은 링크·글은 `담기 <붙인 것>`을 친 것과 같다(user-flow 3절 1단계). 줄바꿈은 살린다.
    public func paste(_ text: String, relayID: String? = nil) {
        let content = text.trimmingWhitespace()
        guard !content.isEmpty else {
            finishRelay(relayID, SaveTally())
            return
        }
        // 붙여 넣기도 다른 입력이다. 기다림이 남으면 다음에 놓은 파일을 북마크로 읽는다.
        isAwaitingImport = false
        forgetSuggestedImport()
        context?.beginUserInput()
        keep(KeepCommand.request(for: content), typed: "담기 \(content)", relayID: relayID)
    }

    /// 끌어다 놓은 파일을 하나씩 저장한다. 한 파일이 실패해도 나머지는 저장한다(COM-004 규칙 3·8).
    /// 원본은 사용자 기기에 있으니 입력줄에 되돌릴 것은 없다. 다 쓴 파일은 바로 놓는다.
    /// shortcut: `GET /uploads/limits`로 보내기 전에 거르지 않고 서버 판정(413·415)만 쓴다. 큰 파일을 올리기 전에 막아야 할 때 더한다.
    public func drop(_ dropped: [DroppedFile], relayID: String? = nil) {
        guard !dropped.isEmpty else {
            finishRelay(relayID, SaveTally())
            return
        }
        forgetSuggestedImport()
        // 두더지가 넘긴 놓기(relayID != nil)는 가져오기 대기 중이어도 일반 자료 저장으로 보내 두더지에 결과를 돌려준다(U7-C-01).
        if isAwaitingImport && relayID == nil {
            isAwaitingImport = false
            importBookmarks(dropped)
            return
        }
        context?.beginUserInput()
        update(viewState.appending(lines: [.prompt(text: (["담기"] + dropped.map(\.name)).joined(separator: " "))]))
        startTask { [weak self] in
            guard let self else { return }
            // 결과를 받은 파일은 그때 놓고, 받지 못한 파일(세션 만료·취소)은 끝날 때 놓는다.
            var handled = 0
            defer { dropped[handled...].forEach { self.files.releaseLater($0.id) } }
            let token = try? await authService.accessToken()
            guard !Task.isCancelled else { return }
            guard let token else {
                finishRelay(relayID, nil)
                expire()
                return
            }
            let items = dropped.map { file in
                SaveBatchItem.file(name: file.name, size: file.size) { [files] url in
                    await Self.upload(file.id, to: url, files: files)
                }
            }
            let outcome = await saveRepository.save(items, accessToken: token) { index, outcome in
                handled = index + 1
                return showDropped(dropped[index], outcome)
            }
            guard !Task.isCancelled else { return }
            switch outcome {
            case .finished(let tally):
                finishRelay(relayID, tally)
            case .sessionExpired:
                finishRelay(relayID, nil)
                expire()
            case .cancelled:
                break
            }
        }
    }

    /// 두더지 창이 넘긴 것이면 합친 결과를 낸다. nil이면 로그인이 없거나 끝났다.
    private func finishRelay(_ relayID: String?, _ result: SaveTally?) {
        guard let relayID else { return }
        update(viewState.finishing(FinishedDrop(id: relayID, result: result)))
    }

    /// 놓은 파일 하나의 결과를 줄로 찍는다. false면 남은 파일을 저장하지 않는다.
    private func showDropped(_ file: DroppedFile, _ outcome: SaveOutcome) -> Bool {
        // 북마크 파일이면 `가져오기`에 쓰려고 놓지 않는다(#172).
        let suggestsImport = !Task.isCancelled && Self.suggestsImport(outcome)
        if !suggestsImport { files.releaseLater(file.id) }
        guard !Task.isCancelled else { return false }
        switch outcome {
        case .failed(let reason) where suggestsImport:
            suggestImport(of: file, reason: reason)
        case .saved, .duplicate, .inTrash:
            showStored(outcome)
        case .failed(let reason):
            update(viewState.appending(lines: [.saveFailed(reason: reason, recovery: .file(name: file.name))]))
        case .sessionExpired, .cancelled:
            return false
        }
        return true
    }

    /// 놓은 파일 바이트를 서명 URL에 올린다.
    private static func upload(_ fileID: String, to url: String, files: any FilePort) async -> SaveUploadResult {
        do {
            try await files.upload(fileID, to: url)
            return .uploaded
        } catch {
            switch error {
            case .cancelled: return .cancelled
            case .unreachable: return .failed(.disconnected)
            case .timedOut: return .failed(.timedOut)
            case .rejected, .missingFile: return .failed(.serverError)
            }
        }
    }

    /// 서버가 자료를 가진 결과(새로 저장, 이미 있음, 휴지통에 있음)를 줄로 찍는다.
    private func showStored(_ outcome: SaveOutcome) {
        switch outcome {
        case .saved(let item):
            // shortcut: /me 응답과 순서가 엇갈리면 한 건 어긋날 수 있다. 상태줄 갱신을 정하는 #60에서 맞춘다.
            update(viewState.appending(lines: [.saved(item: item)]).with(itemCount: viewState.itemCount.map { $0 + 1 }))
            notifyItemsChanged()
        case .duplicate(let item):
            update(viewState.appending(lines: [.alreadySaved(item: item)]))
        case .inTrash(let item):
            update(viewState.appending(lines: [.inTrash(number: item.number)]))
        case .failed, .sessionExpired, .cancelled:
            break
        }
    }
}
