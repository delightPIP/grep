import Foundation

/// `고르기 <번호>` 뒤에 이어 보낼 명령(MOB-002 규칙 7 `이것만 넘기기`). Android `PickFollowUp`과 같다.
/// core의 `고르기`는 서버에 번호를 확인한 뒤 선택에 더하므로, 선택에 들어온 것을 본 뒤에 보낸다.
struct TerminalPickFollowUp: Equatable, Sendable {
    enum Next: Equatable, Sendable {
        case send(String)
        case wait
        /// 고르기가 끝났는데 선택에 없다(없는 번호 등). 이어 보내지 않는다.
        case drop
    }

    let number: Int
    let command: String

    func next(selection: [TerminalItemRef], blocks: [TerminalOutputBlock]) -> Next {
        if selection.contains(where: { $0.number == number }) { return .send(command) }
        guard let last = blocks.last,
              case .prompt(let typed, _) = last.lines.first,
              typed == "고르기 \(number)",
              last.lines.count > 1
        else { return .wait }
        return .drop
    }
}
