/// 넘길 글을 넣을 클립보드(COM-008). `HandoffInfrastructure`가 플랫폼 클립보드로 구현한다.
@MainActor
public protocol HandoffClipboard: AnyObject {
    /// 브라우저·OS가 막아 넣지 못하면 false다(COM-008 `클립보드 거부`).
    func copy(_ text: String) async -> Bool
}
