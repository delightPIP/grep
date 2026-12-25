import AuthInfrastructure
import AuthTesting
import BundleDomain
import BundleTesting
import ClipboardInfrastructure
import ClipboardTesting
import ConnectionDomain
import ConnectionTesting
import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import FeatureSettingsInterface
import FeatureTerminal
import FeatureTerminalAdapter
import FeatureTerminalInterface
import FileInfrastructure
import FileTesting
import HandoffDomain
import HandoffTesting
import HistoryInfrastructure
import HistoryTesting
import ItemDomain
import ItemTesting
import NetworkInfrastructure
import Observation
import PresentationCommonTesting
import RIBs
import RIBsSwiftUI
import SearchDomain
import SearchTesting
import SwiftUI
import TimeInfrastructure
import TimeTesting

enum LoggedInDemoScenario: String, CaseIterable, Identifiable {
    case fullTabs = "전체 3탭 · 터미널 시작 (보관함 25건)"
    case archiveWithItems = "보관함 바로 보기 · 자료 있음 (더 보기)"
    case archiveEmpty = "보관함 · 자료 0건"
    case archiveOfflineThenRecover = "보관함 · 연결 끊김 (다시 시도 복구)"
    case settingsSignOut = "설정 바로 보기 · 로그아웃·모든 기기 로그아웃 확인"
    case settingsTrash = "설정 › 휴지통 (3건 · 되살리기 · 비우기)"
    case settingsTrashOffline = "설정 › 휴지통 · 되살리기 실패 (연결 끊김)"

    var id: String { rawValue }
}

/// 하단 탭(터미널·보관함·설정) 단독 Example 앱. 시나리오를 고르면 전체 화면으로 띄운다.
@main
struct LoggedInExampleApp: App {
    @State private var harness = LoggedInExampleHarness()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    Section("시나리오") {
                        ForEach(LoggedInDemoScenario.allCases) { scenario in
                            Button(scenario.rawValue) {
                                harness.launch(scenario)
                            }
                        }
                    }
                    Section("마지막 이벤트") {
                        Text(harness.lastEvent)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("loggedInExampleEvent")
                    }
                }
                .navigationTitle("LoggedIn Tabs")
            }
            .fullScreenCover(item: $harness.activeScenario, onDismiss: { harness.stop() }) { _ in
                ZStack(alignment: .topTrailing) {
                    if let tabsModel = harness.tabsModel {
                        LoggedInTabsView(
                            model: tabsModel,
                            trashModel: harness.trashModel,
                            hidesTabBar: harness.isKeyboardVisible,
                            itemDetailContent: { [harness] number in
                                harness.terminalContext?.itemDetailScreen(
                                    number: number,
                                    onCommand: { tabsModel.stageFromItemDetail($0) },
                                    onClose: { tabsModel.closeItem() }
                                ) ?? AnyView(EmptyView())
                            }
                        ) {
                            RIBSlotView(slot: harness.terminalSlot)
                        }
                    }
                    Button("닫기") {
                        harness.activeScenario = nil
                    }
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.top, 54)
                    .padding(.trailing, 12)
                    .accessibilityIdentifier("closeScenarioButton")
                }
            }
        }
    }
}

@MainActor @Observable
final class LoggedInExampleHarness: TerminalListener, TerminalDependency {
    let terminalSlot = RIBScreenSlot()
    var activeScenario: LoggedInDemoScenario?
    var tabsModel: LoggedInTabsModel?
    var trashModel: TrashScreenModel?
    var isKeyboardVisible = false
    /// #273 보관함 자세히 보기 확인용. 터미널 화면이 그려질 때 받는다.
    @ObservationIgnored var terminalContext: TerminalHostContext?
    private(set) var lastEvent = "이벤트 없음"

    @ObservationIgnored let authService: any AuthService = FakeAuthService(token: fakeAccessToken(subject: "example-user"))
    @ObservationIgnored let httpTransport: any HTTPTransport = ExampleNoopTransport()
    @ObservationIgnored let connectionRepository: any ConnectionRepository = FakeConnectionRepository()
    @ObservationIgnored let trashRepository: any TrashRepository = FakeTrashRepository()
    @ObservationIgnored let handoffRepository: any HandoffRepository = FakeHandoffRepository()
    @ObservationIgnored let saveRepository: any SaveRepository = FakeSaveRepository()
    @ObservationIgnored let sampleRepository: any SampleRepository = FakeSampleRepository()
    @ObservationIgnored let importRepository: any ImportRepository = FakeImportRepository()
    @ObservationIgnored let itemRepository: any ItemRepository = FakeItemRepository()
    @ObservationIgnored let savedSearchRepository: any SavedSearchRepository = FakeSavedSearchRepository()
    @ObservationIgnored let searchRepository: any SearchRepository = FakeSearchRepository()
    @ObservationIgnored let bundleRepository: any BundleRepository = FakeBundleRepository()
    @ObservationIgnored let reachability: any ReachabilitySource = ObservedTransport(base: ExampleNoopTransport())
    @ObservationIgnored let clipboard: any ClipboardPort = FakeClipboard()
    @ObservationIgnored let files: any FilePort = FakeFilePort()
    @ObservationIgnored let historyStore: any HistoryStore = FakeHistoryStore()
    @ObservationIgnored let sleeper: any Sleeper = FakeSleeper()

    @ObservationIgnored private let parent = TestParentRouter()
    @ObservationIgnored private var currentRouter: (any ViewableRouting)?
    @ObservationIgnored private var pickedNumbers: Set<Int> = []

    func launch(_ scenario: LoggedInDemoScenario) {
        stop()
        pickedNumbers = []
        isKeyboardVisible = false

        let initialTab: LoggedInTab
        let feed: ExampleArchiveFeed
        let initialItemCount: Int?

        switch scenario {
        case .fullTabs:
            initialTab = .terminal
            feed = ExampleArchiveFeed(mode: .paginated(Self.sampleItems(count: 25)))
            initialItemCount = 25
        case .archiveWithItems:
            initialTab = .archive
            feed = ExampleArchiveFeed(mode: .paginated(Self.sampleItems(count: 25)))
            initialItemCount = 25
        case .archiveEmpty:
            initialTab = .archive
            feed = ExampleArchiveFeed(mode: .empty)
            initialItemCount = 0
        case .archiveOfflineThenRecover:
            initialTab = .archive
            feed = ExampleArchiveFeed(mode: .failOnceThenPaginated(Self.sampleItems(count: 6)))
            initialItemCount = nil
        case .settingsSignOut, .settingsTrash, .settingsTrashOffline:
            initialTab = .settings
            feed = ExampleArchiveFeed(mode: .paginated(Self.sampleItems(count: 6)))
            initialItemCount = 6
        }
        let trashClient = ExampleTrashClient(
            entries: Self.sampleTrash(),
            restoreFailure: scenario == .settingsTrashOffline ? .disconnected : nil
        )
        trashModel = TrashScreenModel(client: trashClient, onSessionExpired: { [weak self] in
            self?.didExpire(input: "")
        })

        let model = LoggedInTabsModel(
            initialTab: initialTab,
            onArchiveAction: { action in feed.handle(action) },
            onSignOut: { [weak self] in
                self?.didRequestSignOut()
            },
            onSignOutEverywhere: { [weak self] in
                self?.lastEvent = "모든 기기 로그아웃 요청 (로그아웃 모든기기 → 로그아웃)"
                self?.activeScenario = nil
            },
            onPickItem: { [weak self] number in
                guard let self else { return }
                if pickedNumbers.contains(number) {
                    pickedNumbers.remove(number)
                } else {
                    pickedNumbers.insert(number)
                }
                tabsModel?.updateTerminalContext(itemCount: initialItemCount, pickedNumbers: pickedNumbers)
                lastEvent = "보관함 선택 토글: \(number)번 (선택 \(pickedNumbers.count)건)"
            },
            onClearPicked: { [weak self] in
                guard let self else { return }
                pickedNumbers.removeAll()
                tabsModel?.updateTerminalContext(itemCount: initialItemCount, pickedNumbers: [])
                lastEvent = "보관함 선택 모두 해제"
            },
            onRunCommand: { [weak self] command in
                self?.lastEvent = "터미널 명령: \(command)"
            },
            onStageCommand: { [weak self] text in
                self?.lastEvent = "입력줄에 찍기: \(text)"
            }
        )
        feed.model = model
        // 설정 탭 연결 목록(#214). 가짜 값이라 끊기·연결 주소는 이벤트로만 알린다.
        model.showSettings(SettingsState(
            account: SettingsAccount(authProvider: .github, itemCount: initialItemCount ?? 0),
            connections: [
                ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-25T16:30:00Z", lastReadAt: "2026-11-27T01:00:00Z"),
                ConnectionEntry(number: 2, client: "ChatGPT", connectedAt: "2026-11-28T03:00:00Z", lastReadAt: nil),
            ]
        ))
        model.updateTerminalContext(itemCount: initialItemCount, pickedNumbers: [])
        self.tabsModel = model

        let factory = TerminalScreenFactory { [weak self] terminalView, context in
            self?.terminalContext = context
            return AnyView(
                terminalView
                    .onChange(of: context.isKeyboardVisible.wrappedValue) { _, visible in
                        self?.isKeyboardVisible = visible
                    }
                    .onChange(of: model.terminalScrollToBottomTrigger) { _, newValue in
                        context.scrollToBottomTrigger.wrappedValue = newValue
                    }
            )
        }
        let build = TerminalBuilder(dependency: self, viewFactory: factory).build(listener: self)
        parent.attach(build.router)
        terminalSlot.show(build.router.viewControllable)
        currentRouter = build.router

        activeScenario = scenario
    }

    func stop() {
        if let router = currentRouter {
            parent.detach(router)
            terminalSlot.hide(router.viewControllable)
            currentRouter = nil
        }
        tabsModel = nil
        trashModel = nil
        isKeyboardVisible = false
    }

    /// 시안 M11 ①의 휴지통 3건(지운 날 최신순).
    private static func sampleTrash() -> [TrashListEntry] {
        let rows: [(Int, ItemKind, String, String?, Int)] = [
            (29, .file, "주간 업무 메모.md", "md", 30),
            (21, .file, "사무실 비품 주문 목록.txt", "txt", 12),
            (31, .text, "겨울 카피 아이디어", nil, 2),
        ]
        return rows.map { number, kind, title, source, daysLeft in
            TrashListEntry(
                item: ItemSummary(
                    number: number,
                    kind: kind,
                    title: title,
                    source: source,
                    status: .ready,
                    tags: [],
                    savedAt: "2026-11-20T01:00:00Z"
                ),
                daysLeft: daysLeft
            )
        }
    }

    func didRequestSignOut() {
        lastEvent = "로그아웃 완료 (didRequestSignOut 수신)"
        activeScenario = nil
    }

    func didExpire(input: String) {
        lastEvent = "로그인 만료 (didExpire 수신)"
        activeScenario = nil
    }

    private static func sampleItems(count: Int) -> [ItemSummary] {
        let base: [ItemSummary] = [
            ItemSummary(
                number: 132,
                kind: .link,
                title: "Swift 6 동시성 마이그레이션 노트",
                source: "swift.org",
                status: .processing,
                tags: [],
                savedAt: "2026-11-27T06:00:00Z"
            ),
            ItemSummary(
                number: 131,
                kind: .link,
                title: "결제위젯 연동 가이드",
                source: "tosspayments",
                status: .ready,
                listSummary: "웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리",
                summarySource: .ai,
                tags: ["결제", "sdk", "가이드", "초과태그"],
                savedAt: "2026-11-26T05:03:00Z"
            ),
            ItemSummary(
                number: 118,
                kind: .file,
                title: "결제 실패 화면 모음.png",
                source: "이미지",
                status: .ready,
                listSummary: "카드 한도 초과·네트워크 오류 토스트 비교",
                summarySource: .ai,
                tags: ["결제", "에러"],
                savedAt: "2026-11-25T09:20:00Z"
            ),
            ItemSummary(
                number: 99,
                kind: .text,
                title: "발표 데모에서 보여 줄 핵심 시나리오 메모 한 줄 요약 정리",
                source: nil,
                status: .ready,
                listSummary: "담기 → 찾기 → 고르기 → 넘기기 흐름 점검",
                summarySource: .user,
                tags: ["발표", "메모"],
                savedAt: "2026-11-24T12:15:00Z"
            ),
            ItemSummary(
                number: 64,
                kind: .link,
                title: "결제 UX 스레드 모음",
                source: "threads.net",
                status: .blocked,
                blockedReason: .loginRequired,
                tags: ["결제"],
                savedAt: "2026-11-20T01:10:00Z"
            ),
            ItemSummary(
                number: 42,
                kind: .file,
                title: "2026-아키텍처-회고.pdf",
                source: "PDF",
                status: .failed,
                tags: ["아키텍처"],
                savedAt: "2026-11-18T08:00:00Z"
            ),
        ]

        guard count > base.count else {
            return Array(base.prefix(count))
        }

        var result = base
        for offset in base.count..<count {
            let number = 40 - (offset - base.count)
            result.append(
                ItemSummary(
                    number: max(1, number),
                    kind: .link,
                    title: "참고 자료 #\(max(1, number))",
                    source: "docs.example.com",
                    status: .ready,
                    listSummary: "보관함 페이지네이션 확인용 샘플 요약입니다.",
                    summarySource: .ai,
                    tags: ["샘플", "보관함"],
                    savedAt: "2026-11-10T03:00:00Z"
                )
            )
        }
        return result
    }
}

/// core `Archive` RIB 대신 `.open`·`.more`에 `ArchiveState`로 답하는 가짜(#203). 한 쪽은 20건.
@MainActor
final class ExampleArchiveFeed {
    enum Mode {
        case empty
        case paginated([ItemSummary])
        case failOnceThenPaginated([ItemSummary])
    }

    private static let pageSize = 20
    weak var model: LoggedInTabsModel?
    private let mode: Mode
    private var attempt = 0
    private var shown: [ItemSummary] = []
    /// 지금 거른 조건. 가짜라 목록은 거르지 않고 구역 표시만 바꾼다.
    private var filter: ArchiveFilter = .all
    private var period: String?
    private static let groups = [
        AutoGroupEntry(group: .format, value: "link", count: 7),
        AutoGroupEntry(group: .format, value: "image", count: 9),
        AutoGroupEntry(group: .source, value: "direct", count: 27),
        AutoGroupEntry(group: .date, value: "today", count: 1),
        AutoGroupEntry(group: .date, value: "week", count: 5),
        AutoGroupEntry(group: .tag, value: "겨울", count: 12),
        AutoGroupEntry(group: .tag, value: "텀블러", count: 8),
    ]
    private static let bundles = [BundleEntry(name: "겨울캠페인", count: 2)]
    private static let savedSearches = [SavedSearchEntry(query: "텀블러 캠페인", count: 4)]
    /// 늦게 온 응답을 버리는 차례 번호(core `ArchiveInteractor`의 `load`와 같다).
    private var load = 0

    init(mode: Mode) {
        self.mode = mode
    }

    func handle(_ action: ArchiveViewAction) {
        switch action {
        case .select(let next):
            filter = next
            // core처럼 묶음·저장한 찾기를 고르면 날짜를 푼다(#278).
            if case .bundle = next { period = nil }
            if case .savedSearch = next { period = nil }
            respond(loading: state(status: .loading), reset: true)
        case .open:
            // core처럼 보던 목록은 두고 첫 쪽을 다시 받는다.
            respond(loading: state(status: .loading), reset: true)
        case .more:
            respond(loading: state(hasMore: true, status: .loading), reset: false)
        case .selectPeriod(let next):
            // 예제는 날짜로 자료를 거르지 않고 걸린 날짜만 보인다(#278). 묶음·저장한 찾기를 보던 중이면 전체로 돌아간다.
            period = next
            if case .bundle = filter, next != nil { filter = .all }
            if case .savedSearch = filter, next != nil { filter = .all }
            respond(loading: state(status: .loading), reset: true)
        case .thumbnailFailed:
            break
        }
    }

    private func respond(loading: ArchiveState, reset: Bool) {
        load += 1
        let current = load
        model?.showArchive(loading)
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self, current == load else { return }
            if reset { shown = [] }
            finish()
        }
    }

    /// core처럼 구역 값은 받는 중에도 그대로 둔다.
    private func state(hasMore: Bool = false, status: ArchiveStatus = .idle) -> ArchiveState {
        ArchiveState(
            groups: Self.groups,
            bundles: Self.bundles,
            savedSearches: Self.savedSearches,
            filter: filter,
            period: period,
            items: shown,
            hasMore: hasMore,
            status: status
        )
    }

    private func finish() {
        attempt += 1
        let all: [ItemSummary]
        switch mode {
        case .empty:
            all = []
        case .paginated(let items):
            all = items
        case .failOnceThenPaginated(let items):
            if attempt == 1 {
                model?.showArchive(ArchiveState(status: .error))
                return
            }
            all = items
        }
        shown = Array(all.prefix(shown.count + Self.pageSize))
        model?.showArchive(state(hasMore: shown.count < all.count))
    }
}

@MainActor
private final class ExampleNoopTransport: HTTPTransport {
    func send(_ request: HTTPRequest) async throws(HTTPTransportError) -> HTTPResponse {
        HTTPResponse(status: 200, body: Array(#"{"items":[],"total":0,"nextCursor":null}"#.utf8))
    }
}

/// 메모리 휴지통. 되살리거나 비우면 목록에서 실제로 뺀다.
@MainActor
private final class ExampleTrashClient: TrashClient {
    private var entries: [TrashListEntry]
    private let restoreFailure: ArchiveLoadFailure?

    init(entries: [TrashListEntry], restoreFailure: ArchiveLoadFailure?) {
        self.entries = entries
        self.restoreFailure = restoreFailure
    }

    func loadPage(limit: Int, cursor: String?) async -> FeatureLoggedInAdapter.TrashPageOutcome {
        .page(total: entries.count, entries: Array(entries.prefix(limit)), nextCursor: nil)
    }

    func restore(numbers: [Int]) async -> TrashRestoreOutcome {
        if let restoreFailure { return .failed(restoreFailure) }
        entries.removeAll { numbers.contains($0.item.number) }
        return .restored(numbers: numbers)
    }

    func empty() async -> FeatureLoggedInAdapter.TrashEmptyOutcome {
        let count = entries.count
        entries = []
        return .emptied(count: count)
    }
}
