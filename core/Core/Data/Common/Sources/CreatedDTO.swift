/// 만들었거나 이미 있던 것을 함께 주는 응답(201이면 새로 만들었다).
public struct CreatedDTO<Body> {
    public let body: Body
    /// 이미 있었으면 false다.
    public let isNew: Bool

    public init(body: Body, isNew: Bool) {
        self.body = body
        self.isNew = isNew
    }
}

extension CreatedDTO: Sendable where Body: Sendable {}
extension CreatedDTO: Equatable where Body: Equatable {}
