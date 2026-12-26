/// UseCase 대역의 공통 부모. 받은 값을 차례대로 남기고, 답할 때와 내용을 테스트가 정한다.
/// `answers`나 `outcome`이 있으면 바로 답하고, 없으면 `respond(_:)`를 기다린다.
@MainActor
open class UseCaseStub<Input, Output: Sendable> {
    private struct Waiter {
        let id: Int
        let continuation: CheckedContinuation<Output, Never>
    }

    /// 받은 값, 차례대로.
    public private(set) var received: [Input] = []
    /// 있으면 기다리지 않고 이 값으로 답한다.
    public var outcome: Output?
    /// 있으면 기다리지 않고 받은 값에 맞춰 답한다. `outcome`보다 먼저 본다. 번호대로 답하는 Example이 쓴다.
    public var answers: ((Input) -> Output)?
    /// 기다리던 작업이 취소되면 돌려줄 값.
    private let cancelled: Output
    private var waiters: [Waiter] = []

    public init(outcome: Output?, cancelled: Output) {
        self.outcome = outcome
        self.cancelled = cancelled
    }

    /// 답을 기다리는 호출 수.
    public var waitingCount: Int { waiters.count }

    /// 가장 먼저 기다리기 시작한 호출에 답한다. 기다리는 호출이 없으면 아무것도 하지 않는다.
    public func respond(_ outcome: Output) {
        guard !waiters.isEmpty else { return }
        waiters.removeFirst().continuation.resume(returning: outcome)
    }

    /// 가장 늦게 기다리기 시작한 호출에 먼저 답한다. 답이 뒤바뀌어 오는 경우를 만든다.
    public func respondToLatest(_ outcome: Output) {
        waiters.popLast()?.continuation.resume(returning: outcome)
    }

    /// 대역의 `execute`가 부른다.
    public func answer(_ input: Input) async -> Output {
        received.append(input)
        if let answers { return answers(input) }
        if let outcome { return outcome }
        let id = received.count
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiters.append(Waiter(id: id, continuation: $0)) }
        } onCancel: {
            Task { @MainActor in self.cancel(id) }
        }
    }

    private func cancel(_ id: Int) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else { return }
        waiters.remove(at: index).continuation.resume(returning: cancelled)
    }
}
