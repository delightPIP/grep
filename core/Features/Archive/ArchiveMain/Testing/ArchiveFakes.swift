import FeatureArchiveInterface
import PresentationCommonTesting
import RIBs

@MainActor
public final class FakeArchiveView: StateViewContract {
    public var onAction: (@MainActor (ArchiveViewAction) -> Void)?
    /// 그려진 상태를 순서대로 모은다.
    public private(set) var states: [ArchiveState?] = []
    public var state: ArchiveState? { states.last ?? nil }

    public init() {}

    public func render(_ state: ArchiveViewState) { states.append(state.archive) }
}

@MainActor
public final class FakeArchiveViewFactory: ArchiveViewFactory {
    public private(set) var views: [FakeArchiveView] = []

    public init() {}

    public func makeArchiveView() -> any ArchiveViewContract {
        let view = FakeArchiveView()
        views.append(view)
        return view
    }
}

@MainActor
public final class FakeArchiveListener: ArchiveListener {
    public private(set) var expiredCount = 0

    public init() {}

    public func archiveDidExpire() { expiredCount += 1 }
}

/// 부모가 보관함에 넘긴 일을 남긴다.
@MainActor
public final class ArchiveHandleSpy: ArchiveHandle {
    public private(set) var refreshCount = 0
    public private(set) var pickErrors: [String] = []
    public private(set) var clearPickErrorCount = 0

    public init() {}

    public func refreshIfOpened() { refreshCount += 1 }
    public func showPickError(_ command: String) { pickErrors.append(command) }
    public func clearPickError() { clearPickErrorCount += 1 }
}

/// 빈 화면과 `ArchiveHandleSpy`를 주는 `ArchiveBuildable`. 부모 화면 테스트가 보관함 화면 대신 붙인다.
@MainActor
public final class ArchiveBuildableSpy: ArchiveBuildable {
    public let handle = ArchiveHandleSpy()
    /// 만든 화면의 부모. 자식이 올리는 일은 이것으로 부른다.
    public private(set) weak var listener: (any ArchiveListener)?

    public init() {}

    public func build(listener: any ArchiveListener) -> ArchiveBuild {
        self.listener = listener
        return ArchiveBuild(
            router: StubRouter(interactor: Interactor(), viewController: FakeArchiveView()), handle: handle
        )
    }
}
