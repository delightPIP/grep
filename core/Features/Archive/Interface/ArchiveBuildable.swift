import RIBs
import SearchDomain

@MainActor
public protocol ArchiveDependency: Dependency {
    /// 목록 한 쪽.
    var fetchArchivePageUseCase: any FetchArchivePageUseCase { get }
    /// 옆 목록: 자동 묶음, 묶음, 찾아둔 검색.
    var fetchAutoGroupsUseCase: any FetchAutoGroupsUseCase { get }
    var fetchArchiveBundlesUseCase: any FetchArchiveBundlesUseCase { get }
    var fetchArchiveSavedSearchesUseCase: any FetchArchiveSavedSearchesUseCase { get }
}

/// 보관함 → 부모(컨테이너).
@MainActor
public protocol ArchiveListener: AnyObject {
    /// 서버가 세션 만료로 답했거나 접근 토큰을 받지 못했다.
    func archiveDidExpire()
}

/// 부모(컨테이너) → 보관함.
@MainActor
public protocol ArchiveHandle: AnyObject {
    /// 자료가 바뀌었다(저장·버리기·되살리기·묶음 넣기). 보관함을 연 적이 있을 때만 다시 받는다.
    func refreshIfOpened()
    /// 고르기 확인이 실패했다(U16-A-11). 보관함이 열려 있으면 실패 줄을 보인다.
    func showPickError(_ command: String)
    /// 고르기 확인이 성공했거나 선택이 바뀌었다. 고르기 실패 줄을 지운다.
    func clearPickError()
}

public extension ArchiveHandle {
    func showPickError(_ command: String) {}
    func clearPickError() {}
}

@MainActor
public struct ArchiveBuild {
    public let router: any ViewableRouting
    public let handle: any ArchiveHandle

    public init(router: any ViewableRouting, handle: any ArchiveHandle) {
        self.router = router
        self.handle = handle
    }
}

@MainActor
public protocol ArchiveBuildable: Buildable {
    func build(listener: any ArchiveListener) -> ArchiveBuild
}
