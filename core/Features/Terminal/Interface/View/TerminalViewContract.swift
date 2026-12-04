import GrepCore
import RIBs
import TerminalDomain

/// 코어 ↔ 뷰 계약(라이브러리 ADR-0048). 뷰 → 코어는 `onAction`, 코어 → 뷰는 `render`. 플랫폼이 구현한다.
public typealias TerminalViewContract = StateViewContract<TerminalViewState, TerminalViewAction>

@MainActor
public protocol TerminalViewFactory: AnyObject {
    func makeTerminalView() -> any TerminalViewContract
}
