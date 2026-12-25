/// 공유로 넘겼지만 끝내 저장하지 못한 것들이 쌓인 곳(MOB-003 규칙 6). `ItemInfrastructure`가 플랫폼 받은 편지함으로 구현한다.
@MainActor
public protocol ShareFailureSource: AnyObject {
    /// 쌓인 실패를 꺼낸다. 꺼낸 것은 다시 나오지 않는다. 꺼내지 못하면 빈 배열이다.
    func take() async -> [ShareFailureNotice]
}
