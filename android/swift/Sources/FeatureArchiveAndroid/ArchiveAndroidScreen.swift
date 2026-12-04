import FeatureArchiveInterface
import GrepAndroidSupport
import GrepCore
import RIBs

/// 보관함 피처의 Android 화면을 만든다.
@MainActor
public final class ArchiveAndroidViewFactory: ArchiveViewFactory {
    nonisolated public static let kind = "archive"
    private let context: ScreenContext

    public init(context: ScreenContext) {
        self.context = context
    }

    public func makeArchiveView() -> any ArchiveViewContract {
        ArchiveAndroidScreen(context: context)
    }
}

/// 보관함 탭 화면. core `LoggedInRouter`는 이 화면을 화면 트리에 올리지 않으므로(탭 위치는 플랫폼이 정한다)
/// Kotlin은 `ScreenRegistry.latest`로 찾아 붙는다. 처음 열기 전 상태는 nil이다.
@MainActor
public final class ArchiveAndroidScreen: BridgedScreen<ArchiveState?>, ArchiveViewContract {
    public weak var listener: (any ArchivePresentableListener)?

    init(context: ScreenContext) {
        super.init(kind: ArchiveAndroidViewFactory.kind, context: context, initialState: nil)
    }

    public func render(_ state: ArchiveViewState) { setViewState(state.archive) }

    public func send(_ action: ArchiveViewAction) { listener?.handle(action) }
}

/// `ArchiveState`를 Kotlin 어댑터가 읽는 JSON으로 넘긴다. 모양은 core 화면 계약 JSON(ADR-0018)이고 웹과 같다.
/// 처음 열기 전이면 `null`.
public enum ArchiveStateEncoder {
    public static func encode(_ state: ArchiveState?) -> String {
        state?.viewJSON.text ?? "null"
    }
}

extension ArchiveFilter {
    /// Kotlin이 보낸 거르기. `group`은 auto일 때만, `value`는 auto 값·묶음 이름·찾아둔 검색어. 계약에 없으면 nil.
    public init?(bridgeKind kind: String, group: String?, value: String?) {
        switch (kind, group.flatMap(AutoGroup.init(rawValue:)), value) {
        case ("all", _, _): self = .all
        case ("auto", let group?, let value?): self = .auto(group: group, value: value)
        case ("bundle", _, let name?): self = .bundle(name: name)
        case ("savedSearch", _, let query?): self = .savedSearch(query: query)
        default: return nil
        }
    }
}
