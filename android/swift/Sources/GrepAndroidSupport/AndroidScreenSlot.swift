import RIBs
import RIBsAndroid

// shortcut: carti-RIBs-Swift 0.3.0이 지운 `RIBsAndroid.AndroidScreenSlot`(ADR-0046)을 옮겨 둔다.
// Android를 앱 채널(`RIBsChannel`)로 옮기면 지운다(#364 3단계).

/// 자식 RIB 화면 하나를 담는 자리. `RIBScreenSlot`(SwiftUI)과 같은 규칙: `hide`는 지금 보이는 화면일 때만 비운다.
@MainActor
public final class AndroidScreenSlot {
    public private(set) var current: AndroidScreen?
    private unowned let owner: AndroidScreen

    /// `owner`는 슬롯을 가진 화면이다. 내용이 바뀌면 owner가 다시 그려진다.
    public init(owner: AndroidScreen) {
        self.owner = owner
    }

    public func show(_ screen: any ViewControllable) {
        current = Self.androidScreen(screen)
        owner.setNeedsRender()
    }

    public func hide(_ screen: any ViewControllable) {
        guard current === Self.androidScreen(screen) else { return }
        current = nil
        owner.setNeedsRender()
    }

    /// 상태에 넣을 값. 비어 있으면 `.null`.
    public var renderedValue: RibValue {
        current.map { .state(Self.tree(of: $0)) } ?? .null
    }

    /// `AndroidScreen.renderTree()`가 라이브러리 밖에서 보이지 않아 같은 모양을 공개 멤버로 만든다.
    private static func tree(of screen: AndroidScreen) -> RibState {
        var values = screen.state()
        precondition(values["id"] == nil && values["kind"] == nil, "\(type(of: screen)).state() must not use reserved keys id/kind")
        values["id"] = .int(screen.id)
        values["kind"] = .string(screen.kind)
        return RibState(values)
    }

    private static func androidScreen(_ screen: any ViewControllable) -> AndroidScreen {
        guard let androidScreen = screen as? AndroidScreen else {
            preconditionFailure("\(type(of: screen)) should inherit \(AndroidScreen.self)")
        }
        return androidScreen
    }
}
