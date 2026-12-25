import FeatureTerminalInterface
import GrepCore
import ItemDomain
import SearchDomain
import TerminalCommandKit
import TerminalDomain
import TerminalDomain

// MARK: 고치기(#99, ARC-002·004)

enum ReviseCommand {
    enum Parsed: Equatable {
        case openEditor(number: Int)
        case removeTags(number: Int, tags: [String])
        case missingArgument
        case invalidNumber(String)
    }

    static func parse(_ argument: String) -> Parsed {
        let tokens = argument.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let first = tokens.first else { return .missingArgument }
        guard first.allSatisfy({ $0.isASCII && $0.isNumber }), let number = Int(first), number >= 1 else {
            return .invalidNumber(first)
        }
        let rest = tokens.dropFirst()
        guard !rest.isEmpty else { return .openEditor(number: number) }
        var tags: [String] = []
        for token in rest {
            guard token.hasPrefix("-#"), token.count > 2 else {
                return .invalidNumber(token)
            }
            let tag = String(token.dropFirst(2))
            if !tags.contains(tag) { tags.append(tag) }
        }
        return .removeTags(number: number, tags: tags)
    }
}

extension TerminalCollectionCommands {
    public func reviseItem(_ argument: String, typed: String) {
        switch ReviseCommand.parse(argument) {
        case .missingArgument:
            update(viewState.appending(lines: [.prompt(text: typed), .missingArgument(command: .revise)]).with(input: ""))
        case .invalidNumber(let token):
            update(viewState.appending(lines: [.prompt(text: typed), .invalidNumber(input: token)]).with(input: ""))
        case .openEditor(let number):
            openReviseEditor(number: number, typed: typed)
        case .removeTags(let number, let tags):
            removeTags(number: number, tags: tags, typed: typed)
        }
    }

    public func submitRevise(number: Int, title: String, summary: String) {
        let opened = viewState.revising.flatMap { $0.number == number ? $0 : nil }
        let changedTitle = Self.changed(title, from: opened?.title)
        let changedSummary = Self.changed(summary, from: opened?.summary)
        guard changedTitle != nil || changedSummary != nil else {
            cancelRevise()
            return
        }
        let retry = "고치기 \(number)"
        update(viewState.with(revising: nil))
        startTask { [weak self] in
            guard let self else { return }
            let token = try? await authService.accessToken()
            guard !Task.isCancelled else { return }
            guard let token else {
                expire(restoring: retry)
                return
            }
            let outcome = await itemRepository.revise(
                number: number,
                title: changedTitle,
                summary: changedSummary,
                removeTags: nil,
                accessToken: token
            )
            guard !Task.isCancelled else { return }
            switch outcome {
            case .revised(let item):
                let nextSelection = viewState.selection.map {
                    $0.number == item.number ? ItemRef(item) : $0
                }
                update(
                    viewState
                        .replacingItems(with: [item])
                        .with(selection: nextSelection)
                        .appending(lines: [.revised(item: item)])
                )
                notifyItemsChanged()
            case .notFound:
                update(viewState.appending(lines: [.notFound(numbers: [number])]))
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .revise, reason: reason, retry: retry)]))
            case .sessionExpired:
                expire(restoring: retry)
            case .cancelled:
                break
            }
        }
    }

    /// 편집 칸을 열 때 값과 달라진 칸만 보낸다. 안 바꾼 칸을 보내면 서버가 그 값을 사용자가 고친 것으로 굳힌다(ARC-004).
    private static func changed(_ value: String, from opened: String?) -> String? {
        let trimmed = value.trimmingWhitespace()
        guard !trimmed.isEmpty, trimmed != opened?.trimmingWhitespace() else { return nil }
        return trimmed
    }

    public func cancelRevise() {
        guard viewState.revising != nil else { return }
        update(viewState.with(revising: nil).appending(lines: [.cancelled]))
    }

    private func openReviseEditor(number: Int, typed: String) {
        run(typed: typed) { [weak self] token in
            guard let self, let item = await lookUpItem(number, typed: typed, accessToken: token) else { return }
            update(viewState.with(revising: Revising(
                number: item.number,
                title: item.title,
                summary: item.listSummary ?? ""
            )))
        }
    }

    /// 자료에 있는 태그만 보내고, 없는 태그는 `✗ <번호>번에 없는 태그`로 알린다(commands 6절).
    /// 서버는 없는 태그를 무시하고 성공으로 답하므로 보내기 전에 그 자료의 태그를 확인한다.
    private func removeTags(number: Int, tags: [String], typed: String) {
        run(typed: typed) { [weak self] token in
            guard let self, let current = await lookUpItem(number, typed: typed, accessToken: token) else { return }
            // 서버도 대소문자를 가리지 않고 지운다(ARC-002 규칙 5와 같은 기준).
            let attached = Set(current.tags.map { $0.lowercased() })
            let present = tags.filter { attached.contains($0.lowercased()) }
            let missing = tags.filter { !attached.contains($0.lowercased()) }
            let missingLines: [TerminalViewState.Line] = missing.isEmpty ? [] : [.tagsNotFound(number: number, tags: missing)]
            guard !present.isEmpty else {
                update(viewState.appending(lines: missingLines))
                return
            }
            let outcome = await itemRepository.revise(
                number: number, title: nil, summary: nil, removeTags: present, accessToken: token
            )
            guard !Task.isCancelled else { return }
            switch outcome {
            case .revised(let item):
                update(
                    viewState
                        .replacingItems(with: [item])
                        .appending(lines: [.tagsRemoved(item: item, tags: present)] + missingLines)
                )
                notifyItemsChanged()
            case .notFound:
                update(viewState.appending(lines: [.notFound(numbers: [number])]))
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .revise, reason: reason, retry: typed)]))
            case .sessionExpired:
                expire(restoring: typed)
            case .cancelled:
                break
            }
        }
    }

    /// 고칠 자료의 지금 값을 받는다. 없는 번호이거나 받지 못하면 그 줄을 찍고 nil을 돌려준다.
    private func lookUpItem(_ number: Int, typed: String, accessToken: String) async -> ItemSummary? {
        let outcome = await searchRepository.statuses(of: [number], accessToken: accessToken)
        guard !Task.isCancelled else { return nil }
        switch outcome {
        case .found(let items, _):
            if let item = items.first(where: { $0.number == number }) { return item }
            update(viewState.appending(lines: [.notFound(numbers: [number])]))
        case .failed(let reason):
            update(viewState.appending(lines: [.commandFailed(command: .revise, reason: reason, retry: typed)]))
        case .unauthorized:
            update(viewState.appending(lines: [.commandFailed(command: .revise, reason: .serverError, retry: typed)]))
        case .sessionExpired:
            expire(restoring: typed)
        case .cancelled:
            break
        }
        return nil
    }
}
