/// 서버 오류 본문(api/openapi.yaml `Error`). 본문을 읽지 못해도 거절로 다루도록 모두 비울 수 있다.
public struct ErrorDTO: Decodable, Equatable, Sendable {
    public let code: String?
    public let reason: String?
    public let numbers: [Int]?
    public let fileName: String?
    public let bytes: Int?
    public let fileExtension: String?

    public init(
        code: String? = nil,
        reason: String? = nil,
        numbers: [Int]? = nil,
        fileName: String? = nil,
        bytes: Int? = nil,
        fileExtension: String? = nil
    ) {
        self.code = code
        self.reason = reason
        self.numbers = numbers
        self.fileName = fileName
        self.bytes = bytes
        self.fileExtension = fileExtension
    }
}
