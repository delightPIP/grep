import TerminalDomain
import GrepCore
import ItemDomain
import TerminalCommandKit
import TerminalDomain

// MARK: 열기(#131, ARC-011)

extension TerminalBrowseCommands {
    /// `열기 <번호>`. 번호는 하나만 받는다(규칙 2). 선택은 바꾸지 않는다(규칙 12).
    /// 터미널 출력 블록은 연 때 모습 그대로 두므로 폴링으로 고치지 않는다(규칙 9).
    /// 보관함의 자세히 보기 칸과 새 화면이 그리는 `openedDetail`만 처리가 끝날 때까지 새로 받는다.
    public func peek(_ argument: String, typed: String) {
        switch PickCommand.parse(argument) {
        case .numbers(let numbers) where numbers.count == 1:
            openDetail(numbers[0], typed: typed)
        case .numbers, .unpick, .clear, .missingUnpickNumbers:
            update(viewState.appending(lines: [.prompt(text: typed), .oneNumberOnly(command: .peek)]).with(input: ""))
        case .missingArgument:
            update(viewState.appending(lines: [.prompt(text: typed), .missingArgument(command: .peek)]).with(input: ""))
        case .invalidNumber(let input):
            update(viewState.appending(lines: [.prompt(text: typed), .invalidNumber(input: input)]).with(input: ""))
        }
    }

    private func openDetail(_ number: Int, typed: String) {
        run(typed: typed) { [weak self] token in
            guard let self else { return }
            let outcome = await itemRepository.detail(number: number, accessToken: token)
            guard !Task.isCancelled else { return }
            switch outcome {
            case .detail(let detail):
                update(viewState.appending(lines: [.itemDetail(detail: detail)]).with(openedDetail: detail))
            case .notFound(let numbers):
                update(viewState.appending(lines: [.notFound(numbers: numbers)]))
            case .failed(let reason):
                update(viewState.appending(lines: [.commandFailed(command: .peek, reason: reason, retry: typed)]))
            case .sessionExpired:
                expire(restoring: typed)
            case .cancelled:
                break
            }
        }
    }

    /// 열어 둔 자세히 보기를 다시 받아 그 값만 바꾼다. 줄은 찍지 않는다(규칙 9).
    /// 계속 폴링해도 되면 true. 만료·취소면 false.
    public func refreshOpenedDetail(number: Int) async -> Bool {
        let token = try? await authService.accessToken()
        guard !Task.isCancelled else { return false }
        guard let token else {
            expire()
            return false
        }
        let outcome = await itemRepository.detail(number: number, accessToken: token)
        guard !Task.isCancelled else { return false }
        // 기다리는 사이 다른 자료를 열었으면 이 답은 버린다.
        let isStillOpened = viewState.openedDetail?.item.number == number
        switch outcome {
        case .detail(let detail):
            if isStillOpened { update(viewState.with(openedDetail: detail)) }
            return true
        case .notFound:
            if isStillOpened { update(viewState.with(openedDetail: nil)) }
            return true
        case .failed:
            return true
        case .sessionExpired:
            expire()
            return false
        case .cancelled:
            return false
        }
    }
}
