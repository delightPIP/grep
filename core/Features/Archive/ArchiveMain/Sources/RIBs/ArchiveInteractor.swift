import CommonDomain
import FeatureArchiveInterface
import PresentationCommon
import RIBs
import SearchDomain

/// 보관함 탭(#168, ARC-007). 처음 열 때 보던 조건의 첫 쪽, 자동 묶음, 묶음, 찾아둔 검색을 차례로 받아 오는 대로 그린다.
/// 늦게 온 응답은 차례 번호로 버린다. 목록 쪽(`load`)과 옆 목록(`sideLoad`)을 따로 센다.
final class ArchiveInteractor: PresentableInteractor<any ArchiveViewContract>, ArchiveHandle {
    private let fetchPageUseCase: any FetchArchivePageUseCase
    private let fetchAutoGroupsUseCase: any FetchAutoGroupsUseCase
    private let fetchBundlesUseCase: any FetchArchiveBundlesUseCase
    private let fetchSavedSearchesUseCase: any FetchArchiveSavedSearchesUseCase
    private weak var listener: (any ArchiveListener)?
    /// 처음 열기 전이면 nil.
    private var state: ArchiveState?
    /// 다음 쪽 커서. 마지막 쪽이면 nil.
    private var cursor: String?
    /// 새로 받을 때마다 늘린다. 응답이 왔을 때 값이 다르면 그 응답은 늦게 온 것이다.
    private var load = 0
    /// 옆 목록의 차례 번호. 다시 받을 때만 늘려서, 그사이 고른 거르기나 `더 보기`가 옆 목록 응답을 버리지 않게 한다.
    private var sideLoad = 0
    /// 썸네일 만료로 자동 다시 받기를 이미 한 번 했는지(U16-A-14). 조건을 바꾸거나 새로 열면 초기화한다.
    private var didRetryThumbnail = false

    init(
        presenter: any ArchiveViewContract,
        fetchPageUseCase: any FetchArchivePageUseCase,
        fetchAutoGroupsUseCase: any FetchAutoGroupsUseCase,
        fetchBundlesUseCase: any FetchArchiveBundlesUseCase,
        fetchSavedSearchesUseCase: any FetchArchiveSavedSearchesUseCase,
        listener: any ArchiveListener
    ) {
        self.fetchPageUseCase = fetchPageUseCase
        self.fetchAutoGroupsUseCase = fetchAutoGroupsUseCase
        self.fetchBundlesUseCase = fetchBundlesUseCase
        self.fetchSavedSearchesUseCase = fetchSavedSearchesUseCase
        self.listener = listener
        super.init(presenter: presenter)
    }

    override func didBecomeActive() {
        presenter.onAction = { [weak self] in self?.handle($0) }
        presenter.render(ArchiveViewState(archive: state))
    }

    override func willResignActive() {
        presenter.onAction = nil
    }

    // MARK: 뷰 액션

    func handle(_ action: ArchiveViewAction) {
        switch action {
        case .open:
            didRetryThumbnail = false
            reload(filter: state?.filter ?? .all)
        case .select(let filter):
            didRetryThumbnail = false
            select(filter, period: Self.periodKept(state?.period, with: filter))
        case .selectPeriod(let period):
            didRetryThumbnail = false
            select(Self.filterKept(state?.filter ?? .all, with: period), period: period)
        case .more:
            loadMore()
        case .thumbnailFailed:
            retryThumbnailIfNeeded()
        }
    }

    // MARK: ArchiveHandle

    func refreshIfOpened() {
        guard let state else { return }
        didRetryThumbnail = false
        reload(filter: state.filter)
    }

    func showPickError(_ command: String) {
        guard let state else { return }
        update(state.with(pickError: .some(command)))
    }

    func clearPickError() {
        guard let state, state.pickError != nil else { return }
        update(state.with(pickError: .some(nil)))
    }

    /// 썸네일 만료(U16-A-14): 한 번만 목록을 다시 받아 새 서명 주소를 얻는다.
    private func retryThumbnailIfNeeded() {
        guard let state, !didRetryThumbnail, state.status == .idle else { return }
        didRetryThumbnail = true
        reload(filter: state.filter)
    }

    // MARK: 받기

    /// 거를 것을 골랐다. 보던 목록을 비우고 그 조건의 첫 쪽을 받는다. 옆 목록(묶음 등)은 그대로 둔다.
    private func select(_ filter: ArchiveFilter, period: String?) {
        let load = beginLoad()
        update((state ?? ArchiveState()).with(
            filter: filter, period: .some(period), items: [], hasMore: false, total: .some(nil), pickError: .some(nil), status: .loading
        ))
        startTask { [weak self] in
            await self?.fetchPage(filter: filter, period: period, cursor: nil, load: load)
        }
    }

    /// 날짜와 함께 걸 수 있는 것은 전체와 형식·출처·태그다(#278). 묶음·저장한 찾기·옛 날짜 묶음을 고르면 날짜를 푼다.
    private static func canCombine(_ filter: ArchiveFilter) -> Bool {
        switch filter {
        case .all: true
        case .auto(let group, _): group != .date
        case .bundle, .savedSearch: false
        }
    }

    private static func periodKept(_ period: String?, with filter: ArchiveFilter) -> String? {
        canCombine(filter) ? period : nil
    }

    /// 날짜를 고를 때 함께 걸 수 없는 것을 보던 중이면 전체로 돌아간다.
    private static func filterKept(_ filter: ArchiveFilter, with period: String?) -> ArchiveFilter {
        period == nil || canCombine(filter) ? filter : .all
    }

    /// `더 보기`. 실패하면 보던 목록을 두고 오류로 둔다. 다시 누르면 같은 커서로 다시 묻는다.
    private func loadMore() {
        guard let state, state.status != .loading, state.hasMore, let cursor else { return }
        let load = beginLoad()
        update(state.with(status: .loading))
        startTask { [weak self] in
            await self?.fetchPage(filter: state.filter, period: state.period, cursor: cursor, load: load)
        }
    }

    private func reload(filter: ArchiveFilter) {
        let load = beginLoad()
        sideLoad += 1
        let sideLoad = sideLoad
        update((state ?? ArchiveState()).with(filter: filter, pickError: .some(nil), status: .loading))
        startTask { [weak self] in
            guard let self else { return }
            guard await fetchPage(filter: filter, period: self.state?.period, cursor: nil, load: load) else { return }
            await fetchSides(sideLoad: sideLoad)
        }
    }

    private func beginLoad() -> Int {
        load += 1
        return load
    }

    /// 한 쪽을 받아 그리고, 받았으면 true를 돌려준다. 늦게 온 쪽은 그리지 않지만 받은 것으로 본다. 실패·만료·취소면 false.
    @discardableResult
    private func fetchPage(filter: ArchiveFilter, period: String?, cursor: String?, load: Int) async -> Bool {
        let outcome = await fetchPageUseCase.execute(filter: filter, period: period, cursor: cursor)
        guard !Task.isCancelled, let state else { return false }
        guard load == self.load else {
            if case .success = outcome { return true }
            return false
        }
        switch outcome {
        case .success(let page):
            self.cursor = page.nextCursor
            let items = cursor == nil ? page.items : state.items + page.items
            update(state.with(items: items, hasMore: page.nextCursor != nil, total: .some(page.total ?? state.total), status: .idle))
            return true
        case .failed:
            showError(load: load)
            return false
        case .sessionExpired:
            listener?.archiveDidExpire()
            return false
        case .cancelled:
            return false
        }
    }

    /// 자동 묶음·묶음·찾아둔 검색. 하나가 실패해도 받은 값은 그리고, 못 받은 목록은 전에 받은 값을 둔다.
    private func fetchSides(sideLoad: Int) async {
        guard sideLoad == self.sideLoad else { return }
        guard apply(await fetchAutoGroupsUseCase.execute(), sideLoad: sideLoad, { $0.with(groups: $1) }) else { return }
        guard apply(await fetchBundlesUseCase.execute(), sideLoad: sideLoad, { $0.with(bundles: $1) }) else { return }
        apply(await fetchSavedSearchesUseCase.execute(), sideLoad: sideLoad) { $0.with(savedSearches: $1) }
    }

    /// 받은 값을 넣는다. 늦게 왔거나 만료·취소면 false(뒤 요청을 멈춘다).
    @discardableResult
    private func apply<Value>(
        _ outcome: FetchOutcome<Value>,
        sideLoad: Int,
        _ change: (ArchiveState, Value) -> ArchiveState
    ) -> Bool {
        guard !Task.isCancelled, sideLoad == self.sideLoad, let state else { return false }
        switch outcome {
        case .success(let value):
            update(change(state, value))
            return true
        case .failed:
            return true
        case .sessionExpired:
            listener?.archiveDidExpire()
            return false
        case .cancelled:
            return false
        }
    }

    private func showError(load: Int) {
        guard load == self.load, let state else { return }
        update(state.with(status: .error))
    }

    private func update(_ next: ArchiveState) {
        guard next != state else { return }
        state = next
        presenter.render(ArchiveViewState(archive: next))
    }
}
