import FeatureTerminalInterface
import GrepCore

/// `TerminalViewState`를 Android Kotlin 어댑터가 읽는 JSON 문자열로 넘긴다.
/// 모양은 코어의 화면 계약 JSON(`ViewJSON`, ADR-0018)이고 웹 브리지와 같다. 받는 쪽은 `:feature:terminal:adapter` 디코더.
public enum TerminalStateEncoder {
    public static func encode(_ state: TerminalViewState) -> String {
        state.viewJSON.text
    }
}
