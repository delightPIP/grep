import GrepCore
import RIBs

/// 뷰 → 코어.
public enum ArchiveViewAction: Equatable, Sendable {
    /// 보관함 탭을 열었다. 보던 조건의 첫 쪽, 자동 묶음, 묶음, 찾아둔 검색을 받는다.
    case open
    /// 거를 것을 골랐다. 묶음·저장한 찾기를 고르면 날짜는 풀린다(#278).
    case select(filter: ArchiveFilter)
    /// 날짜를 골랐다(터미널 시점 F22와 같은 낱말: `오늘`·`지난주`·`10월` 등). nil이면 날짜를 푼다.
    /// 형식·출처·태그와 함께 걸린다(#278). 묶음·저장한 찾기를 보던 중이면 전체로 돌아가 날짜만 건다.
    case selectPeriod(label: String?)
    /// 목록 맨 아래 `더 보기`.
    case more
}

/// 탭에 그릴 값. 처음 열기 전이면 [archive]가 nil이다.
public struct ArchiveViewState: Equatable, Sendable {
    public var archive: ArchiveState?

    public init(archive: ArchiveState? = nil) {
        self.archive = archive
    }
}

@MainActor
public protocol ArchivePresentableListener: AnyObject {
    func handle(_ action: ArchiveViewAction)
}

/// 코어 → 뷰.
@MainActor
public protocol ArchivePresentable: Presentable {
    var listener: (any ArchivePresentableListener)? { get set }
    func render(_ state: ArchiveViewState)
}

@MainActor
public protocol ArchiveViewControllable: ViewControllable {}

@MainActor
public protocol ArchiveViewContract: ArchivePresentable, ArchiveViewControllable {}

@MainActor
public protocol ArchiveViewFactory: AnyObject {
    func makeArchiveView() -> any ArchiveViewContract
}

/// 보관함 화면을 아직 그리지 않는 플랫폼이 쓰는 빈 뷰. 받은 상태를 버린다.
@MainActor
public final class HeadlessArchiveView: ArchiveViewContract {
    public weak var listener: (any ArchivePresentableListener)?

    public init() {}

    public func render(_ state: ArchiveViewState) {}
}
