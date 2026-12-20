import GrepCore
import ItemDomain
import TerminalCommandKit
import TerminalDomain

// MARK: 버리기·되살리기·휴지통(#93, #96, ARC-008)

/// `버리기 2건 이상` 확인 대기(COM-007). 실행 낱말은 `버리기`·`drop` 하나뿐.
struct PendingDrop: Equatable {
    let numbers: [Int]
    let typed: String

    func matches(_ text: String) -> Bool {
        let word = text.trimmingWhitespace()
        return word == "버리기" || word == "drop"
    }
}

/// `휴지통 비우기` 확인 대기(COM-007). 실행 낱말은 `비우기`·`empty` 하나뿐.
struct PendingBinEmpty: Equatable {
    let total: Int
    /// 처음 친 명령. 확인 뒤 실패하면 `→ 다시`에 둔다(COM-010 규칙 1).
    let typed: String

    func matches(_ text: String) -> Bool {
        let word = text.trimmingWhitespace()
        return word == "비우기" || word == "empty"
    }
}

/// `버리기`·`되살리기` 번호 인자 파서. 단일 번호와 `a-b` 범위를 모두 받아 펼친다(ARC-001 비고, ARC-010 규칙 6).
enum TrashNumberParser {
    enum Parsed: Equatable {
        case numbers([Int])
        case missingArgument
        case invalidNumber(String)
        case rangeTooLarge(String)
    }

    private static let maxRangeSpan = 200

    static func parse(_ argument: String) -> Parsed {
        let tokens = argument.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return .missingArgument }
        var numbers: [Int] = []
        for token in tokens {
            switch expand(token) {
            case .numbers(let expanded):
                for number in expanded where !numbers.contains(number) {
                    numbers.append(number)
                }
            case .tooLarge:
                return .rangeTooLarge(token)
            case .invalid:
                return .invalidNumber(token)
            }
        }
        return .numbers(numbers)
    }

    private enum Expanded {
        case numbers([Int])
        case tooLarge
        case invalid
    }

    private static func expand(_ token: String) -> Expanded {
        if let single = positiveInt(token) {
            return .numbers([single])
        }
        let parts = token.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let start = positiveInt(String(parts[0])),
              let end = positiveInt(String(parts[1])),
              start <= end else {
            return .invalid
        }
        guard end - start + 1 <= maxRangeSpan else {
            return .tooLarge
        }
        return .numbers(Array(start...end))
    }

    private static func positiveInt(_ text: String) -> Int? {
        guard !text.isEmpty, text.allSatisfy({ $0.isASCII && $0.isNumber }),
              let value = Int(text), value >= 1 else {
            return nil
        }
        return value
    }
}

extension TerminalCollectionCommands {
    public func dropItems(_ argument: String, typed: String) {
        switch TrashNumberParser.parse(argument) {
        case .missingArgument:
            update(viewState.appending(lines: [.prompt(text: typed), .missingArgument(command: .drop)]).with(input: ""))
        case .invalidNumber(let input):
            update(viewState.appending(lines: [.prompt(text: typed), .invalidNumber(input: input)]).with(input: ""))
        case .rangeTooLarge(let input):
            update(viewState.appending(lines: [.prompt(text: typed), .invalidNumber(input: "\(input) (한 번에 200개까지)")]).with(input: ""))
        case .numbers(let numbers):
            if numbers.count >= 2 {
                pendingDrop = PendingDrop(numbers: numbers, typed: typed)
                update(viewState.appending(lines: [.prompt(text: typed), .dropConfirm(total: numbers.count)]).with(input: ""))
            } else {
                executeDrop(numbers, typed: typed)
            }
        }
    }

    /// `typed`는 확인 답(`버리기`)이다. 실패하면 `→ 다시`에는 처음 친 명령(`버리기 5 6`)을 둔다(COM-010 규칙 1).
    func confirmDrop(_ pending: PendingDrop, typed: String) {
        executeDrop(pending.numbers, typed: typed, retry: pending.typed)
    }

    public func reviveItems(_ argument: String, typed: String) {
        switch TrashNumberParser.parse(argument) {
        case .missingArgument:
            update(viewState.appending(lines: [.prompt(text: typed), .missingArgument(command: .revive)]).with(input: ""))
        case .invalidNumber(let input):
            update(viewState.appending(lines: [.prompt(text: typed), .invalidNumber(input: input)]).with(input: ""))
        case .rangeTooLarge(let input):
            update(viewState.appending(lines: [.prompt(text: typed), .invalidNumber(input: "\(input) (한 번에 200개까지)")]).with(input: ""))
        case .numbers(let numbers):
            executeRevive(numbers, typed: typed)
        }
    }

    public func handleBin(_ argument: String, typed: String) {
        if argument.isEmpty {
            showBin(typed: typed)
        } else if argument == "비우기" || argument == "empty" {
            requestEmptyBin(typed: typed)
        } else {
            update(viewState.appending(lines: [.prompt(text: typed), .unknownCommand(name: typed.trimmingWhitespace())]).with(input: ""))
        }
    }

    func confirmBinEmpty(_ pending: PendingBinEmpty, typed: String) {
        run(typed: typed) { [weak self] token in
            guard let self else { return }
            let outcome = await trashRepository.empty(accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .emptied(let count):
                update(viewState.appending(lines: [.binEmptied(count: count)]))
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .bin, reason: reason, retry: pending.typed)]))
            case .sessionExpired:
                expire(restoring: pending.typed)
            case .cancelled:
                break
            }
        }
    }

    private func showBin(typed: String) {
        run(typed: typed) { [weak self] token in
            guard let self else { return }
            let outcome = await trashRepository.list(limit: TerminalPageSize.bin, cursor: nil, accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .page(let total, let items, let nextCursor):
                showList(
                    .binList(total: total, items: items, hasMore: nextCursor != nil),
                    nextCursor: nextCursor, source: .bin, typed: typed
                )
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .bin, reason: reason, retry: typed)]))
            case .sessionExpired:
                expire(restoring: typed)
            case .cancelled:
                break
            }
        }
    }

    private func requestEmptyBin(typed: String) {
        let sequence = inputSequence
        run(typed: typed) { [weak self] token in
            guard let self else { return }
            let outcome = await trashRepository.list(limit: 1, cursor: nil, accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .page(let total, _, _) where total == 0:
                update(viewState.appending(lines: [.binEmptied(count: 0)]))
            case .page(let total, _, _) where inputSequence != sequence:
                update(viewState.appending(lines: [.binEmptyConfirm(total: total), .cancelled]))
            case .page(let total, _, _):
                pendingBinEmpty = PendingBinEmpty(total: total, typed: typed)
                update(viewState.appending(lines: [.binEmptyConfirm(total: total)]))
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .bin, reason: reason, retry: typed)]))
            case .sessionExpired:
                expire(restoring: typed)
            case .cancelled:
                break
            }
        }
    }

    /// `retry`가 있으면 실패·만료 때 `typed` 대신 그 명령을 되돌려 준다(확인 답으로 실행할 때).
    private func executeDrop(_ numbers: [Int], typed: String, retry: String? = nil) {
        let retry = retry ?? typed
        run(typed: typed) { [weak self] token in
            guard let self else { return }
            let outcome = await trashRepository.trash(numbers: numbers, accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .moved(let items):
                let droppedNumbers = Set(items.map(\.number))
                let remainingSelection = viewState.selection.filter { !droppedNumbers.contains($0.number) }
                let nextCount = viewState.itemCount.map { max(0, $0 - items.count) }
                update(
                    viewState
                        .with(itemCount: nextCount)
                        .with(selection: remainingSelection)
                        .appending(lines: [.dropped(items: items)])
                )
                notifyItemsChanged()
            case .notFound(let missing):
                update(viewState.appending(lines: [.notFound(numbers: missing)]))
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .drop, reason: reason, retry: retry)]))
            case .sessionExpired:
                expire(restoring: retry)
            case .cancelled:
                break
            }
        }
    }

    private func executeRevive(_ numbers: [Int], typed: String) {
        run(typed: typed) { [weak self] token in
            guard let self else { return }
            let outcome = await trashRepository.restore(numbers: numbers, accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .moved(let items):
                let nextCount = viewState.itemCount.map { $0 + items.count }
                update(
                    viewState
                        .with(itemCount: nextCount)
                        .appending(lines: [.revived(items: items)])
                )
                notifyItemsChanged()
            case .notFound(let missing):
                update(viewState.appending(lines: [.notFound(numbers: missing)]))
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .revive, reason: reason, retry: typed)]))
            case .sessionExpired:
                expire(restoring: typed)
            case .cancelled:
                break
            }
        }
    }
}
