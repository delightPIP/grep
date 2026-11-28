import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import GrepCore

// 자세히 보기 줄(ARC-011): itemDetail·oneNumberOnly.
// #202에서 만든 빈 자리다. 줄 문구는 #209에서 채운다.
extension TerminalStateMapper {
    static func mapDetailLine(_ line: TerminalViewState.Line, pickedNumbers: Set<Int>) -> [TerminalOutputBlockLine] {
        []
    }
}
