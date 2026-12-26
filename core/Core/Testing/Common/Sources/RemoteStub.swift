import CommonData

/// 원격 DataSource 대역의 요청 하나. 받은 값을 차례대로 남기고 정해 둔 답을 준다.
@MainActor
public final class RemoteStub<Input, Output> {
    /// 받은 값, 차례대로.
    public private(set) var received: [Input] = []
    /// 받은 값에 맞춰 답한다. 정하지 않으면 취소로 답한다.
    public var answer: (Input) -> Result<Output, RemoteDataSourceError> = { _ in .failure(.cancelled) }

    public init() {}

    /// 대역의 요청 메서드가 부른다.
    public func reply(to input: Input) throws(RemoteDataSourceError) -> Output {
        received.append(input)
        return try answer(input).get()
    }
}
