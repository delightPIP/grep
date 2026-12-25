import AuthDomain
import ConnectionDomain
import FeatureLoggedInUI
import Foundation
import ItemDomain
import Observation

import FeatureArchiveInterface
import FeatureLoggedInUI
import FeatureSettingsInterface
import Foundation
import Observation

/// 하단 탭 3개(터미널·보관함·설정)의 상태를 관리한다(MOB-001).
/// 보관함·설정 내용은 core `Archive`·`Settings` RIB 상태를 받아 그리고, 탭의 동작은 그 RIB에 보낸다(#203, ADR-0017).
@MainActor @Observable
public final class LoggedInTabsModel {
    /// MOB-001 규칙 3: 앱을 열면 늘 터미널 탭에서 시작한다.
    public var selectedTab: LoggedInTab
    /// 보관함에서 연 자세히 보기의 자료 번호(#273). 닫혀 있으면 nil.
    public private(set) var openedItemNumber: Int?
    public private(set) var archivePresentation: ArchivePresentation
    public private(set) var settingsPresentation: SettingsPresentation
    public private(set) var terminalScrollToBottomTrigger = 0
    public private(set) var archiveScrollToTopTrigger = 0
    public private(set) var settingsResetToRootTrigger = 0

    /// MOB-001 규칙 4: 보관함에서 고르기 중이면 탭바를 숨기고 `MPickBar`를 띄운다.
    public var isPickingInArchive: Bool {
        selectedTab == .archive && archivePresentation.pickedCount > 0
    }

    @ObservationIgnored private let onArchiveAction: @MainActor (ArchiveViewAction) -> Void
    @ObservationIgnored private let onSettingsAction: @MainActor (SettingsViewAction) -> Void
    @ObservationIgnored private let onSignOut: @MainActor () -> Void
    @ObservationIgnored private let onSignOutEverywhere: (@MainActor () -> Void)?
    @ObservationIgnored private let onPickItem: (@MainActor (Int) -> Void)?
    @ObservationIgnored private let onUnpickItem: (@MainActor (Int) -> Void)?
    @ObservationIgnored private let onClearPicked: (@MainActor () -> Void)?
    @ObservationIgnored private let onRunCommand: (@MainActor (String) -> Void)?
    /// 자료 수·고른 수가 올 때마다 부른다(맥 두더지 마우스 올림 카드, DSK-001 규칙 9).
    @ObservationIgnored private let onStatus: (@MainActor (_ itemCount: Int, _ selectionCount: Int) -> Void)?

    /// core가 마지막으로 준 보관함 상태. 처음 열기 전이면 nil.
    @ObservationIgnored private var archive: ArchiveState?
    /// 구역 칸 열쇠 → 거르기 조건.
    @ObservationIgnored private var sectionFilters: [String: ArchiveFilter] = [:]
    @ObservationIgnored private var itemCount: Int?
    /// 지금 받는 중인 것이 `더 보기`인지. core 상태만으로는 다시 받기와 구별되지 않는다.
    @ObservationIgnored private var isLoadingMoreRequested = false
    /// 당겨서 새로 고침이 core의 받기가 끝나길 기다리는 곳.
    @ObservationIgnored private var refreshWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]
    @ObservationIgnored private var pickedNumbers: Set<Int> = []
    /// 고른 자료(고른 차례). 번호만 받았으면 비어 있다.
    @ObservationIgnored private var pickedItems: [ItemRef] = []
    /// 찾기 칸에 넣어 보고 있는 검색어. 구역에서 연 저장한 찾기와 머리줄이 다르다(ARC-012 규칙 10·11).
    @ObservationIgnored private var typedQuery: String?
    /// 터미널 입력줄에 명령을 찍는다(실행하지 않음). 이름처럼 사용자가 이어 칠 명령에 쓴다.
    @ObservationIgnored private let onStageCommand: (@MainActor (String) -> Void)?
    /// 날짜 칩 낱말(`9월` 등)을 만들 때 쓰는 지금 시각. 테스트가 바꿔 넣는다.
    @ObservationIgnored private let now: () -> Date

    public init(
        initialTab: LoggedInTab = .terminal,
        onArchiveAction: @escaping @MainActor (ArchiveViewAction) -> Void = { _ in },
        onSettingsAction: @escaping @MainActor (SettingsViewAction) -> Void = { _ in },
        onSignOut: @escaping @MainActor () -> Void,
        onSignOutEverywhere: (@MainActor () -> Void)? = nil,
        onPickItem: (@MainActor (Int) -> Void)? = nil,
        onUnpickItem: (@MainActor (Int) -> Void)? = nil,
        onClearPicked: (@MainActor () -> Void)? = nil,
        onRunCommand: (@MainActor (String) -> Void)? = nil,
        onStageCommand: (@MainActor (String) -> Void)? = nil,
        onStatus: (@MainActor (_ itemCount: Int, _ selectionCount: Int) -> Void)? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        self.onStatus = onStatus
        self.onStageCommand = onStageCommand
        self.now = now
        self.selectedTab = initialTab
        self.onArchiveAction = onArchiveAction
        self.onSettingsAction = onSettingsAction
        self.onSignOut = onSignOut
        self.onSignOutEverywhere = onSignOutEverywhere
        self.onPickItem = onPickItem
        self.onUnpickItem = onUnpickItem
        self.onClearPicked = onClearPicked
        self.onRunCommand = onRunCommand
        self.archivePresentation = ArchivePresentation()
        self.settingsPresentation = SettingsPresentation(
            canSignOutEverywhere: onSignOutEverywhere != nil,
            canManageConnections: onRunCommand != nil
        )
    }

    /// 번호만 아는 곳(Example)이 쓴다. 선택 바는 지금 목록에 있는 자료만 종류 낱말로 쓴다.
    public func updateTerminalContext(itemCount: Int?, pickedNumbers: Set<Int>) {
        updateTerminalContext(itemCount: itemCount, pickedNumbers: pickedNumbers, pickedItems: [])
    }

    /// 터미널 선택을 고른 차례대로 받는다. 선택 바는 목록에 없는 자료도 이 값으로 쓴다(U12-B-05).
    public func updateTerminalContext(itemCount: Int?, pickedItems: [ItemRef]) {
        updateTerminalContext(itemCount: itemCount, pickedNumbers: Set(pickedItems.map(\.number)), pickedItems: pickedItems)
    }

    private func updateTerminalContext(itemCount: Int?, pickedNumbers: Set<Int>, pickedItems: [ItemRef]) {
        let changed = self.itemCount != itemCount || self.pickedNumbers != pickedNumbers || self.pickedItems != pickedItems
        self.itemCount = itemCount
        self.pickedNumbers = pickedNumbers
        self.pickedItems = pickedItems
        if let itemCount { onStatus?(itemCount, pickedNumbers.count) }
        if changed {
            rebuildArchivePresentation()
        }
    }

    // MARK: core → 탭

    public func showArchive(_ state: ArchiveState?) {
        archive = state
        rebuildArchivePresentation()
        if state?.status != .loading {
            isLoadingMoreRequested = false
            resumeRefreshWaiters()
        }
    }

    public func showSettings(_ state: SettingsState?) {
        var presentation = settingsPresentation
        presentation.accountLabel = state?.account.map { "\(Self.providerLabel($0.authProvider)) 계정" }
        presentation.accountDetail = state?.account.map { "자료 \($0.itemCount)" }
        presentation.connections = (state?.connections ?? []).map(Self.connectionRow)
        presentation.hasLoadedConnections = state != nil
        presentation.isLoadFailed = state?.status == .error
        settingsPresentation = presentation
    }

    // MARK: 탭 → core

    /// 보관함 탭을 열었다. 보던 조건의 첫 쪽을 다시 받는다.
    public func openArchive() {
        isLoadingMoreRequested = false
        onArchiveAction(.open)
    }

    /// 당겨서 새로 고침·`다시 시도`. 보관함을 연 것과 같고, core가 다 받을 때까지 기다린다(당김 표시를 붙들어 둔다).
    public func refreshArchive() async {
        openArchive()
        guard archive?.status == .loading else { return }
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                refreshWaiters[id] = continuation
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.resumeRefreshWaiter(id) }
        }
    }

    /// 목록 맨 아래 `더 보기`.
    public func loadMoreArchive() {
        isLoadingMoreRequested = true
        onArchiveAction(.more)
    }

    /// 거를 것을 골랐다(구역은 #213이 그린다).
    public func selectArchiveFilter(_ filter: ArchiveFilter) {
        select(filter, typedQuery: nil)
    }

    private func select(_ filter: ArchiveFilter, typedQuery: String?) {
        self.typedQuery = typedQuery
        isLoadingMoreRequested = false
        onArchiveAction(.select(filter: filter))
    }

    /// 날짜 칩을 눌렀다(ARC-007 규칙 12). 걸린 날짜를 다시 누르면 푼다.
    public func selectArchivePeriod(_ label: String) {
        isLoadingMoreRequested = false
        onArchiveAction(.selectPeriod(label: archive?.period == label ? nil : label))
    }

    /// 선택 바 `묶음 _`를 둘 수 있는지. 입력줄 찍기가 이어졌을 때만이다.
    public var canStageBundle: Bool { onStageCommand != nil }

    /// 선택 바 `묶음 _`: 터미널 탭으로 옮겨 입력줄에 `묶음 `을 찍는다. 이름은 사용자가 친다(웹 `SelectionBar`와 같음).
    public func stageBundleForPicked() {
        guard let onStageCommand else { return }
        selectedTab = .terminal
        onStageCommand("묶음 ")
    }

    /// `‹ 보관함`: 걸린 날짜와 조건을 모두 풀고 첫 화면으로 돌아간다.
    /// 날짜를 먼저 풀어야 core가 전체로 바꿀 때 날짜를 남기지 않는다(전체는 날짜와 겹쳐 걸린다, 웹과 같음).
    public func goArchiveHome() {
        guard let archive else { return }
        isLoadingMoreRequested = false
        if archive.period != nil { onArchiveAction(.selectPeriod(label: nil)) }
        if archive.filter != .all { onArchiveAction(.select(filter: .all)) }
    }

    /// 첫 화면 찾기 칸. 저장한 찾기와 같은 거르기로 보관함에 띄운다(ARC-012, 웹 `SearchBox`).
    public func searchArchive(_ text: String) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        select(.savedSearch(query: query), typedQuery: query)
    }

    /// 머리줄 `이 찾기 저장`: 터미널로 옮겨 `찾아두기 <검색어>`를 실행한다(ARC-012 규칙 10).
    public func saveShownSearch() {
        guard case .savedSearch(let query)? = archive?.filter else { return }
        runInTerminal("찾아두기 \(query)")
    }

    /// 머리줄 `지우기`: 터미널로 옮겨 `찾아두기 <검색어> 지우기`를 실행한다. 확인은 터미널이 받는다(ARC-012 규칙 11).
    public func deleteShownSearch() {
        guard case .savedSearch(let query)? = archive?.filter else { return }
        runInTerminal("찾아두기 \(query) 지우기")
    }

    /// 첫 화면 `휴지통`: 터미널로 옮겨 `휴지통`을 실행한다(웹과 같음).
    public func openTrashInTerminal() {
        runInTerminal("휴지통")
    }

    /// 구역 칸을 눌렀다(#213). 모르는 칸이면 아무것도 하지 않는다.
    public func selectArchiveSection(_ id: String) {
        guard let filter = sectionFilters[id] else { return }
        selectArchiveFilter(filter)
    }

    /// 연결 `끊기`(#214). 확인 줄이 터미널에 뜨므로 터미널 탭으로 옮겨 같은 명령을 보낸다(웹과 같음).
    public func requestDisconnect(number: Int) {
        runInTerminal("연결 끊기 \(number)")
    }

    /// `연결 주소` 보기. 터미널의 `연결` 안내를 띄운다.
    public func showConnectionAddress() {
        runInTerminal("연결")
    }

    /// 보관함 줄을 눌렀다(#273, ARC-011 규칙 5·8). 탭은 그대로 두고 `열기 <번호>`를 보내 기록에 남기고 새 화면으로 연다.
    public func openItem(number: Int) {
        guard let onRunCommand else { return }
        onRunCommand("열기 \(number)")
        openedItemNumber = number
    }

    /// `닫기`. 화면에서만 닫고 명령은 남기지 않는다(ARC-011 규칙 14).
    public func closeItem() {
        openedItemNumber = nil
    }

    /// 자세히 보기에서 누른 동작. 닫고 터미널 탭 입력줄에 명령을 찍기만 한다(ARC-011 규칙 10).
    /// 다른 칩을 보려다 `버리기 7` 같은 명령이 바로 실행되지 않게 인자가 다 찬 명령도 실행은 사용자가 한다.
    public func stageFromItemDetail(_ command: String) {
        guard let onStageCommand else { return }
        openedItemNumber = nil
        selectedTab = .terminal
        onStageCommand(command)
    }

    // shortcut: 맥 빠른 창(`MacQuickScreens`)이 아직 이 이름을 부른다, 맥 화면을 고칠 때 `stageFromItemDetail`로 바꾸고 지운다.
    public func runFromItemDetail(_ command: String) {
        stageFromItemDetail(command)
    }

    private func runInTerminal(_ command: String) {
        guard let onRunCommand else { return }
        selectedTab = .terminal
        onRunCommand(command)
    }

    /// 설정 탭을 열었다. 계정과 AI 도구 연결을 받는다.
    public func openSettings() {
        onSettingsAction(.open)
    }

    public func requestSignOut() {
        guard !settingsPresentation.isSigningOut else { return }
        settingsPresentation.isSigningOut = true
        onSignOut()
    }

    /// 설정의 확인 시트에서 `로그아웃`을 누른 뒤에 부른다(ACC-002 규칙 4).
    public func requestSignOutEverywhere() {
        guard !settingsPresentation.isSigningOut, let onSignOutEverywhere else { return }
        settingsPresentation.isSigningOut = true
        onSignOutEverywhere()
    }

    /// `✗ 고르기 안 됨 · 다시`의 `다시`. 탭을 옮기지 않고 실패한 고르기를 다시 보낸다(U16-A-11).
    public func retryPick() {
        guard let command = archivePresentation.pickErrorCommand else { return }
        onRunCommand?(command)
    }

    /// 썸네일 주소가 만료돼 못 그렸다. core가 목록을 한 번 다시 받아 새 주소를 얻는다(U16-A-14).
    public func thumbnailFailed() {
        onArchiveAction(.thumbnailFailed)
    }

    /// 고른 자료를 다시 누르면 뺀다(시안 M6 `빼기`). 빼기 콜백이 없으면 고르기 콜백이 스스로 넣고 뺀다(Example).
    public func togglePick(number: Int) {
        if pickedNumbers.contains(number), let onUnpickItem {
            onUnpickItem(number)
        } else {
            onPickItem?(number)
        }
    }

    public func clearPicked() {
        if let onClearPicked {
            onClearPicked()
        } else {
            pickedNumbers = []
            pickedItems = []
            rebuildArchivePresentation()
        }
    }

    public func moveToTerminalForHandoff() {
        selectedTab = .terminal
    }

    /// MOB-001 규칙 8: 보고 있는 탭을 다시 누르면 각 탭의 시작 위치로 돌아간다.
    public func reselect(tab: LoggedInTab) {
        switch tab {
        case .terminal:
            terminalScrollToBottomTrigger += 1
        case .archive:
            archiveScrollToTopTrigger += 1
        case .settings:
            settingsResetToRootTrigger += 1
        }
    }

    private func rebuildArchivePresentation() {
        let items = archive?.items ?? []
        let isLoading = archive?.status == .loading
        let isLoadingMore = isLoading && isLoadingMoreRequested && !items.isEmpty
        let rows = items.map { ArchiveItemMapper.mapRow($0, isPicked: pickedNumbers.contains($0.number)) }
        // ARC-003 규칙 14: `PDF 25 · 글 12 · example.com 3`. 고른 자료를 받았으면 목록에 없어도 모두 쓴다(U12-B-05).
        let picked = pickedItems.isEmpty ? items.filter { pickedNumbers.contains($0.number) }.map(ItemRef.init) : pickedItems
        let pickedSummary = picked.map(ArchiveItemMapper.pickTag).joined(separator: " · ")

        let statusText: String
        if let itemCount {
            statusText = "자료 \(itemCount)"
        } else if let archive, archive.status == .idle || !items.isEmpty {
            statusText = archive.hasMore ? "자료 \(rows.count)+" : "자료 \(rows.count)"
        } else {
            statusText = "자료"
        }

        let mapped = archive.map(ArchiveSectionMapper.sections(for:))
        sectionFilters = mapped?.filters ?? [:]

        archivePresentation = ArchivePresentation(
            statusText: statusText,
            items: rows,
            pickedCount: pickedNumbers.count,
            pickedSummary: pickedSummary.isEmpty ? "\(pickedNumbers.count)건 선택됨" : pickedSummary,
            isLoading: isLoading && !isLoadingMore,
            isLoadingMore: isLoadingMore,
            hasMore: archive?.hasMore ?? false,
            isFailed: archive?.status == .error,
            sections: mapped?.sections ?? [],
            filterTitle: ArchiveSectionMapper.title(for: archive?.filter ?? .all, period: archive?.period),
            periodChips: periodChips(),
            isHome: archive.map(ArchiveSectionMapper.isHome) ?? true,
            // 구역 건수를 모르면(`전체`, 날짜가 걸림) 서버가 준 전체 건수를 쓴다(U5-B-09).
            headCount: archive.flatMap { ArchiveSectionMapper.knownCount($0) ?? $0.total },
            isImageGrid: ArchiveSectionMapper.isImageGrid(archive?.filter ?? .all),
            pickErrorCommand: archive?.pickError,
            savedSearchControl: archive.flatMap { ArchiveSectionMapper.savedSearchControl($0, typedQuery: typedQuery) }
        )
    }

    private func periodChips() -> [ArchivePeriodChip] {
        // 첫 화면에는 두지 않는다(웹과 같음). 구역에 들어가거나 날짜가 걸리면 보인다.
        guard let archive, !ArchiveSectionMapper.isHome(archive), ArchiveSectionMapper.canAddPeriod(archive.filter) else { return [] }
        return ArchiveSectionMapper.periodChoices(now: now()).map {
            ArchivePeriodChip(label: $0, isCurrent: $0 == archive.period)
        }
    }

    private func resumeRefreshWaiters() {
        let waiters = refreshWaiters.values
        refreshWaiters = [:]
        waiters.forEach { $0.resume() }
    }

    private func resumeRefreshWaiter(_ id: UUID) {
        refreshWaiters.removeValue(forKey: id)?.resume()
    }

    /// `연결 MM/DD  읽음 MM/DD`(한국 날짜 두 자리, 웹 `paddedKstMonthDay`). 읽은 적 없으면 읽음 칸을 뺀다.
    private static func connectionRow(_ entry: ConnectionEntry) -> SettingsConnectionRow {
        let read = entry.lastReadAt.map { "  읽음 \(paddedKstMonthDay($0))" } ?? ""
        return SettingsConnectionRow(number: entry.number, client: entry.client, detail: "연결 \(paddedKstMonthDay(entry.connectedAt))\(read)")
    }

    private static func paddedKstMonthDay(_ iso8601: String) -> String {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = ISO8601DateFormatter().date(from: iso8601) ?? withFraction.date(from: iso8601) else { return iso8601 }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        let parts = calendar.dateComponents([.month, .day], from: date)
        return String(format: "%02d/%02d", parts.month ?? 0, parts.day ?? 0)
    }

    /// 계정 줄의 로그인 수단 이름(웹 `PROVIDER_LABEL`과 같음).
    private static func providerLabel(_ provider: AuthProvider) -> String {
        switch provider {
        case .google: "Google"
        case .github: "GitHub"
        }
    }
}
