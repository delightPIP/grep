import Foundation

/// 서버 시각 문자열(ISO 8601, 소수 초 있거나 없음)을 읽는다.
/// 형식 값은 Sendable 값 타입이라 한 번 만들어 두고 함께 쓴다. 행마다 형식기를 새로 만들지 않는다(U11-A-05).
enum ISO8601Date {
    private static let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
    private static let plain = Date.ISO8601FormatStyle()

    static func parse(_ text: String) -> Date? {
        (try? withFraction.parse(text)) ?? (try? plain.parse(text))
    }
}
