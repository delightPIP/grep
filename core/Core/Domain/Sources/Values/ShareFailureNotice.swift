/// 공유로 넘긴 것을 끝내 저장하지 못한 한 건(MOB-003 규칙 6). 다음에 앱을 열 때 터미널에 알린다.
public struct ShareFailureNotice: Equatable, Sendable {
    /// 사용자가 알아볼 이름. 파일은 파일 이름, 링크는 주소, 글은 앞부분.
    public let name: String
    public let reason: SaveFailure

    public init(name: String, reason: SaveFailure) {
        self.name = name
        self.reason = reason
    }
}

extension ShareFailureNotice: ViewJSONConvertible {
    public var viewJSON: ViewJSON {
        .object(["name": .string(name), "reason": reason.viewJSON])
    }

    public init?(viewJSON json: ViewJSON) {
        guard let name = json["name"]?.string,
              let reason = json["reason"].flatMap(SaveFailure.init(viewJSON:)) else { return nil }
        self.init(name: name, reason: reason)
    }
}
