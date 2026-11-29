import Foundation

/// 복사하거나 끌어 온 글이 링크인지(COM-003 규칙 3, Windows `clipboard.rs` `as_link`와 같은 규칙).
public enum LinkText {
    /// 글 전체가 http(s) 링크 하나일 때만 앞뒤 공백을 뺀 링크를 준다. 글 속에 링크가 섞여 있으면 nil.
    public static func asLink(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace),
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host(), !host.isEmpty
        else { return nil }
        return trimmed
    }
}
