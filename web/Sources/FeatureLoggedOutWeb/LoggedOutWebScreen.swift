import FeatureLoggedOutInterface
import RIBs
import RIBsChannel

/// 로그인 화면의 웹 화면을 만든다. 상태와 액션은 앱 채널로 오간다(라이브러리 ADR-0037).
/// 채널 화면의 코덱(bridge-gen 생성물)은 조립 쪽에 있어 `makeChannelScreen`으로 받는다.
@MainActor
public final class LoggedOutWebViewFactory: LoggedOutViewFactory {
    public typealias ChannelScreenMaker = @MainActor () -> ChannelScreen<LoggedOutViewState, LoggedOutViewAction>

    private let makeChannelScreen: ChannelScreenMaker
    private let didMake: @MainActor (LoggedOutWebScreen) -> Void

    /// [didMake]는 화면을 만든 직후 불린다. 조립 쪽이 화면을 부모 자리에 둘 때 쓴다.
    public init(makeChannelScreen: @escaping ChannelScreenMaker, didMake: @escaping @MainActor (LoggedOutWebScreen) -> Void = { _ in }) {
        self.makeChannelScreen = makeChannelScreen
        self.didMake = didMake
    }

    public func makeLoggedOutView() -> any LoggedOutViewContract {
        let screen = LoggedOutWebScreen(channelScreen: makeChannelScreen())
        didMake(screen)
        return screen
    }
}

@MainActor
public final class LoggedOutWebScreen: ChannelViewControllable<LoggedOutViewState, LoggedOutViewAction>, LoggedOutViewContract {
    public weak var listener: (any LoggedOutPresentableListener)? {
        didSet { setActive(listener != nil) }
    }

    override public func handle(_ action: LoggedOutViewAction) { listener?.handle(action) }
}
