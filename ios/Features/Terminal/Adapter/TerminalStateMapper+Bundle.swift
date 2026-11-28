import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import GrepCore

// 묶음 줄(ARC-003)과 폴더 안내(folderHint).
// #202에서 만든 빈 자리다. 줄 문구는 #206에서 채운다.
extension TerminalStateMapper {
    static func mapBundleLine(_ line: TerminalViewState.Line, pickedNumbers: Set<Int>) -> [TerminalOutputBlockLine] {
        []
    }

    /// 묶음 지우기 확인 시트 문구. 지금은 빈 자리(nil)다.
    static func bundleConfirmPrompt(for line: TerminalViewState.Line) -> TerminalConfirmPrompt? {
        nil
    }
}
