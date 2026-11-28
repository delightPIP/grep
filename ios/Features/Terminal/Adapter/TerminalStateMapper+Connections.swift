import FeatureTerminalInterface
import FeatureTerminalUI
import Foundation
import GrepCore

// AI 도구 연결 줄(ACC-002).
// #202에서 만든 빈 자리다. 줄 문구는 #208에서 채운다.
extension TerminalStateMapper {
    static func mapConnectionLine(_ line: TerminalViewState.Line) -> [TerminalOutputBlockLine] {
        []
    }

    /// 연결 끊기 확인 시트 문구. 지금은 빈 자리(nil)다.
    static func connectionConfirmPrompt(for line: TerminalViewState.Line) -> TerminalConfirmPrompt? {
        nil
    }
}
