/// 끌어다 놓은 파일 하나. 바이트는 플랫폼이 들고 있고 코어는 `id`로만 가리킨다.
public struct DroppedFile: Equatable, Sendable {
    /// 플랫폼이 붙인 이 드롭 안에서의 이름표.
    public let id: String
    public let name: String
    /// 바이트.
    public let size: Int

    public init(id: String, name: String, size: Int) {
        self.id = id
        self.name = name
        self.size = size
    }
}
