public extension String {
    /// RFC 3986 unreserved.
    private static let unreservedBytes = Set(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~".utf8
    )

    /// 경로 조각·쿼리 값용. RFC 3986 unreserved 밖은 모두 %XX로 바꾼다.
    var percentEncoded: String {
        utf8.map { byte in
            Self.unreservedBytes.contains(byte)
                ? String(UnicodeScalar(byte))
                : "%" + (byte < 16 ? "0" : "") + String(byte, radix: 16, uppercase: true)
        }.joined()
    }
}
