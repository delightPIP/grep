import RIBs
import RIBsChannel

/// 루트 화면. 자식 RIB 화면 하나를 채널의 맨 위 화면으로 둔다. 그릴 것이 없어 JS 뷰를 두지 않는다.
/// 화면은 JS가 채널 스토어의 화면 트리로 `#app`에 그린다(라이브러리 ADR-0041).
@MainActor
public final class HostRootScreen: ViewControllable {
    private var current: (any ChannelPlacedScreen)?

    public init() {}

    public func showScreen(_ screen: any ViewControllable) {
        let next = screen.channelPlaced
        if let current, current !== next { current.removeFromParent() }
        current = next
        next.placeAtRoot()
    }

    public func hideScreen(_ screen: any ViewControllable) {
        guard let current, current === screen else { return }
        current.removeFromParent()
        self.current = nil
    }
}

/// 루트 화면을 받는 `ViewHost`. 채널 화면은 DOM에 붙일 것이 없어 루트 화면만 들고 있는다.
@MainActor
public final class HostRootViewHost: ViewHost {
    public private(set) var root: HostRootScreen?

    public init() {}

    public func show(_ view: HostRootScreen) { root = view }

    public func hide(_ view: HostRootScreen) {
        if root === view { root = nil }
    }
}
