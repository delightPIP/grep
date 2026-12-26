/// 저장마다 붙일 멱등성 키를 만드는 곳. 같은 키로 다시 보내면 서버가 두 번 만들지 않는다.
@MainActor
public protocol SaveKeySource {
    /// 부를 때마다 다른 UUID.
    func makeKey() -> String
}
