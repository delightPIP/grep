import AuthInfrastructure
import AuthTesting
import BundleDomain
import BundleTesting
import ClipboardInfrastructure
import ClipboardTesting
import ConnectionDomain
import ConnectionTesting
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

enum TerminalDemoScenario: String, CaseIterable, Identifiable {
    case welcome = "첫 화면 (자료 0건 · 샘플 8건으로 해 보기)"
    case saved = "저장 완료 (링크)"
    case connections = "연결 목록·끊기 확인·연결 끝남 (#208)"
    case alreadySaved = "이미 저장됨 (중복)"
    case processing = "처리 중 (요약 생성 중)"
    case recentAndSearch = "최근·찾기 결과 (더 보기)"
    case noResults = "검색 0건 (최근 저장 안내)"
    case picked = "고르기 완료 (선택 2건)"
    case handedOff = "넘기기 완료 (미리보기 · 공유)"
    case handoffConfirm = "넘기기 5건 초과 확인 (23건)"
    case imports = "가져오기 안내·진행·결과·제안 (#210)"
    case handoffDenied = "넘기기 실패 (클립보드 거부)"
    case guide = "도움말 (명령 16줄)"
    case typo = "없는 명령·오타 제안 (#211)"
    case droppedAndRevived = "버리기 1건 · 되살리기 결과"
    case dropConfirm = "버리기 2건 확인 시트 (실제 입력)"
    case binList = "휴지통 목록 (남은 날 · 다음 명령)"
    case periodSearch = "찾기 … 지난달 (머리 줄 · 주 구분선 · 0건)"
    case related = "찾기 0건 뒤 뜻이 가까운 자료 (#212)"
    case pickThenUnpick = "고르기 3건 → 칩 빼기·모두 해제 (실제 입력)"
    case revise = "고치기 131 편집 칸 (실제 입력)"
    case removeTags = "고치기 131 -#가이드 태그 지우기 (실제 입력)"
    case bundles = "묶음 목록·넣기·안 자료·지우기 확인 (#206)"
    case gather = "찾아두기·찾아둔 목록·시점 오류·지우기 확인 (#207)"
    case mole = "땅굴 두더지 찾기→저장→넘기기→틀림 (#233, 3초마다)"
    case detail = "열기 131 자세히 보기·본문 못 가져옴·번호 하나만 (#209)"
    case expired = "로그인 만료 이벤트"

    var id: String { rawValue }
}

/// 터미널 피처 단독 Example 앱. 시나리오 목록에서 항목을 고르면 전체 화면으로 피처를 띄운다.
@main
struct TerminalExampleApp: App {
    @State private var harness = TerminalExampleHarness()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    Section("시나리오") {
                        ForEach(TerminalDemoScenario.allCases) { scenario in
                            Button(scenario.rawValue) {
                                harness.launch(scenario)
                            }
                        }
                    }
                    Section("마지막 부모 이벤트") {
                        Text(harness.lastEvent)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("terminalExampleEvent")
                    }
                }
                .navigationTitle("Terminal Scenarios")
            }
            .fullScreenCover(item: $harness.activeScenario, onDismiss: { harness.stop() }) { _ in
                ZStack(alignment: .topTrailing) {
                    RIBSlotView(slot: harness.slot)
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
final class TerminalExampleHarness: TerminalListener, TerminalDependency {
    let slot = RIBScreenSlot()
    var activeScenario: TerminalDemoScenario?
    private(set) var lastEvent = "부모 이벤트 없음"

    @ObservationIgnored let authService: any AuthService = FakeAuthService(token: fakeAccessToken(subject: "example-user"))
    @ObservationIgnored let httpTransport: any HTTPTransport = ExampleTerminalTransport()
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
    @ObservationIgnored let reachability: any ReachabilitySource = ObservedTransport(base: ExampleTerminalTransport())
    @ObservationIgnored let clipboard: any ClipboardPort = FakeClipboard()
    @ObservationIgnored let files: any FilePort = FakeFilePort()
    @ObservationIgnored let historyStore: any HistoryStore = FakeHistoryStore()
    @ObservationIgnored let sleeper: any Sleeper = FakeSleeper()

    @ObservationIgnored private let parent = TestParentRouter()
    @ObservationIgnored private var currentRouter: (any ViewableRouting)?
    @ObservationIgnored private var currentScreen: (any TerminalViewContract)?
    @ObservationIgnored private var moleTask: Task<Void, Never>?

    func launch(_ scenario: TerminalDemoScenario) {
        stop()
        let factory = CapturingTerminalFactory { [weak self] screen in
            self?.currentScreen = screen
        }
        let build = TerminalBuilder(dependency: self, viewFactory: factory).build(listener: self)
        parent.attach(build.router)
        slot.show(build.router.viewControllable)
        currentRouter = build.router
        apply(scenario)
        activeScenario = scenario
    }

    func stop() {
        moleTask?.cancel()
        moleTask = nil
        if let router = currentRouter {
            parent.detach(router)
            slot.hide(router.viewControllable)
            currentRouter = nil
        }
        currentScreen = nil
    }

    /// core가 두더지 동작을 정하는 줄 넷을 3초마다 차례로 그린다(#233). 줄과 같은 동작을 `mole`에 넣는다.
    private func playMoleTour(items: [ItemSummary]) {
        let tour: [(TerminalViewState.Line, String, Mole.Action)] = [
            (.searchResult(query: SearchQuery(text: "결제", words: "결제", tags: []), total: 2, items: items, hasMore: false), "찾기 결제", .seek),
            (.saved(item: items[0]), "담기 https://docs.tosspayments.com", .save),
            (.handedOff(result: HandoffResult(items: items.map { ItemRef(number: $0.number, title: $0.title) }, charCount: 980, missingSummaryCount: 0, text: "[그렙 넘기기 · 2건]")), "넘기기", .handoff),
            (.unknownCommand(name: "찻기", suggestion: "찾기"), "찻기 결제", .error),
        ]
        moleTask = Task { @MainActor [weak self] in
            var lines: [TerminalViewState.Line] = []
            for (seq, entry) in tour.enumerated() {
                lines += [.prompt(text: entry.1), entry.0]
                self?.currentScreen?.render(TerminalViewState(itemCount: 131, lines: lines, mole: Mole(action: entry.2, seq: seq + 1)))
                try? await Task.sleep(for: .seconds(3))
                if Task.isCancelled { return }
            }
        }
    }

    private func apply(_ scenario: TerminalDemoScenario) {
        let readyItem = ItemSummary(
            number: 131,
            kind: .link,
            title: "결제위젯 연동 가이드",
            source: "tosspayments",
            status: .ready,
            listSummary: "웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리",
            summarySource: .ai,
            tags: ["결제", "sdk", "가이드"],
            savedAt: "2026-11-26T05:03:00Z"
        )
        let imageItem = ItemSummary(
            number: 118,
            kind: .file,
            title: "결제 실패 화면 모음.png",
            source: "이미지",
            status: .ready,
            listSummary: "카드 한도 초과·네트워크 오류 토스트 비교",
            summarySource: .ai,
            tags: ["결제", "에러"],
            matchedIn: .imageText,
            savedAt: "2026-11-25T09:20:00Z"
        )
        let processingItem = ItemSummary(
            number: 132,
            kind: .link,
            title: "Swift 6 동시성 마이그레이션 노트",
            source: "swift.org",
            status: .processing,
            tags: [],
            savedAt: "2026-11-27T06:00:00Z"
        )
        let blockedItem = ItemSummary(
            number: 64,
            kind: .link,
            title: "결제 UX 스레드 모음",
            source: "threads.net",
            status: .blocked,
            blockedReason: .loginRequired,
            tags: ["결제"],
            savedAt: "2026-11-20T01:10:00Z"
        )

        switch scenario {
        case .welcome:
            currentScreen?.render(TerminalViewState(itemCount: 0, lines: [.welcome]))
        case .saved:
            currentScreen?.render(TerminalViewState(
                itemCount: 132,
                lines: [.prompt(text: "담기 https://docs.tosspayments.com"), .saved(item: readyItem)]
            ))
        case .connections:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "연결"),
                    .connectionList(mcpUrl: "https://grep-l7kv.onrender.com/mcp", connections: [
                        ConnectionEntry(number: 1, client: "Claude", connectedAt: "2026-11-25T16:30:00Z", lastReadAt: "2026-11-27T01:00:00Z"),
                        ConnectionEntry(number: 2, client: "ChatGPT", connectedAt: "2026-11-28T03:00:00Z", lastReadAt: nil),
                    ]),
                    .connectionEnded(client: "ChatGPT", reason: .expired),
                    .prompt(text: "연결 끊기 1"),
                    .disconnectConfirm(number: 1, client: "Claude"),
                ]
            ))
        case .alreadySaved:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [.prompt(text: "담기 https://docs.tosspayments.com"), .alreadySaved(item: readyItem)]
            ))
        case .processing:
            currentScreen?.render(TerminalViewState(
                itemCount: 132,
                lines: [.prompt(text: "담기 https://swift.org"), .saved(item: processingItem)],
                processingCount: 1
            ))
        case .recentAndSearch:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "찾기 결제"),
                    .searchResult(
                        query: SearchQuery(text: "결제", words: "결제", tags: []),
                        total: 23,
                        items: [readyItem, imageItem, blockedItem],
                        hasMore: true
                    ),
                ]
            ))
        case .noResults:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "찾기 없는키워드"),
                    .noResults(
                        query: SearchQuery(text: "없는키워드", words: "없는키워드", tags: []),
                        recent: [readyItem, imageItem]
                    ),
                ]
            ))
        case .picked:
            let refs = [
                ItemRef(number: 131, title: "결제위젯 연동 가이드"),
                ItemRef(number: 118, title: "결제 실패 화면 모음.png"),
            ]
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "찾기 결제"),
                    .searchResult(
                        query: SearchQuery(text: "결제", words: "결제", tags: []),
                        total: 3,
                        items: [readyItem, imageItem, blockedItem],
                        hasMore: false
                    ),
                    .prompt(text: "고르기 131 118"),
                    .picked(items: refs),
                ],
                selection: refs
            ))
        case .handedOff:
            let refs = [
                ItemRef(number: 131, title: "결제위젯 연동 가이드"),
                ItemRef(number: 64, title: "결제 UX 스레드 모음"),
            ]
            let previewText = """
            [그렙 넘기기 · 2건]

            1. 결제위젯 연동 가이드 (tosspayments · 2026-11-26 14:03)
            요약: 웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리

            2. 결제 UX 스레드 모음 (threads.net · 2026-11-20 10:10)
            요약: 없음 (본문 못 가져옴)
            """
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "넘기기"),
                    .handedOff(result: HandoffResult(
                        items: refs,
                        charCount: 1240,
                        missingSummaryCount: 1,
                        text: previewText
                    )),
                ]
            ))
        case .handoffConfirm:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "찾기 디자인 | 넘기기"),
                    .handoffConfirm(total: 23),
                ]
            ))
        case .imports:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "가져오기"),
                    .importPrompt,
                    .importProgress(done: 40, total: 230),
                    .importFinished(saved: 180, skipped: 15, failed: 2, overLimit: 30, failedUrls: ["https://old.example/a", "https://old.example/b"]),
                    .importSuggest(fileName: "bookmarks.html"),
                ]
            ))
        case .handoffDenied:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "넘기기"),
                    .handoffFailed(
                        reason: .clipboardDenied,
                        preview: "1. 결제위젯 연동 가이드 (tosspayments)\n요약: 웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리"
                    ),
                ],
                selection: [ItemRef(number: 131, title: "결제위젯 연동 가이드")]
            ))
        case .guide:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "도움말"),
                    .guide,
                ]
            ))
        case .typo:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "찻기 결제"),
                    .unknownCommand(name: "찻기", suggestion: "찾기 결제"),
                    .prompt(text: "뭐야"),
                    .unknownCommand(name: "뭐야", suggestion: nil),
                ]
            ))
        case .droppedAndRevived:
            currentScreen?.render(TerminalViewState(
                itemCount: 130,
                lines: [
                    .prompt(text: "버리기 131"),
                    .dropped(items: [ItemRef(number: 131, title: "결제위젯 연동 가이드")]),
                    .prompt(text: "되살리기 131"),
                    .revived(items: [ItemRef(number: 131, title: "결제위젯 연동 가이드")]),
                ]
            ))
        case .dropConfirm:
            // 코어가 확인 대기를 잡도록 실제 입력으로 보낸다. 시트의 `버리기`는 가짜 서버가 받는다.
            currentScreen?.onAction?(.submitted(text: "버리기 131 118"))
        case .pickThenUnpick:
            // 선택 줄의 `×` 칩은 `고르기 빼기 <번호>`, `모두 해제`는 `고르기 비우기`를 친 것과 같다.
            currentScreen?.onAction?(.submitted(text: "고르기 131 118 64"))
        case .revise:
            // 코어가 `/items/status`로 지금 값을 받아 편집 칸을 연다. 저장하면 가짜 서버가 `PATCH /items/131`을 받는다.
            currentScreen?.onAction?(.submitted(text: "고치기 131"))
        case .removeTags:
            currentScreen?.onAction?(.submitted(text: "고치기 131 -#가이드"))
        case .periodSearch:
            let lastMonth = Period(label: "지난달", from: "2026-09-30T15:00:00Z", to: "2026-10-31T15:00:00Z")
            let rows = [(30, "카페 텀블러 할인, 올겨울 캠페인 늘었다", "2026-10-28T01:00:00Z"),
                        (29, "주간 업무 메모.md", "2026-10-26T00:30:00Z"),
                        (21, "사무실 비품 주문 목록.txt", "2026-10-20T01:00:00Z")]
            currentScreen?.render(TerminalViewState(
                itemCount: 34,
                lines: [
                    .prompt(text: "찾기 텀블러 지난달"),
                    .searchResult(
                        query: SearchQuery(text: "텀블러 지난달", words: "텀블러", tags: []),
                        total: 3,
                        items: rows.map { ItemSummary(number: $0.0, kind: .text, title: $0.1, source: nil, status: .ready, tags: [], savedAt: $0.2) },
                        hasMore: false,
                        period: lastMonth
                    ),
                    .prompt(text: "찾기 결제 지난달"),
                    .noResults(query: SearchQuery(text: "결제 지난달", words: "결제", tags: []), recent: [], period: lastMonth),
                ]
            ))
        case .related:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "찾기 환불 규정"),
                    .noResults(
                        query: SearchQuery(text: "환불 규정", words: "환불 규정", tags: []),
                        recent: [processingItem],
                        related: [readyItem, imageItem]
                    ),
                ]
            ))
        case .binList:
            let trashed = [(29, "주간 업무 메모.md", "md", 30), (21, "사무실 비품 주문 목록.txt", "txt", 12)]
            currentScreen?.render(TerminalViewState(
                itemCount: 129,
                lines: [
                    .prompt(text: "휴지통"),
                    .binList(
                        total: 12,
                        items: trashed.map { number, title, source, daysLeft in
                            TrashEntry(
                                item: ItemSummary(
                                    number: number,
                                    kind: .file,
                                    title: title,
                                    source: source,
                                    status: .ready,
                                    tags: [],
                                    savedAt: "2026-11-20T01:00:00Z"
                                ),
                                trashedAt: "2026-11-27T01:00:00Z",
                                daysLeft: daysLeft
                            )
                        },
                        hasMore: true
                    ),
                ]
            ))
        case .bundles:
            currentScreen?.render(TerminalViewState(
                itemCount: 129,
                lines: [
                    .prompt(text: "묶음"),
                    .bundleList(bundles: [BundleEntry(name: "결제", count: 3), BundleEntry(name: "디자인", count: 12)]),
                    .prompt(text: "폴더 결제"),
                    .folderHint,
                    .prompt(text: "묶음 결제"),
                    .bundleAdded(name: "결제", count: 5, alreadyCount: 2),
                    .prompt(text: "묶음 보기 결제"),
                    .bundleView(name: "결제", total: 5, items: [readyItem, imageItem], hasMore: true),
                    .prompt(text: "묶음 결제!"),
                    .bundleNameInvalid(reason: .format),
                    .prompt(text: "묶음 지우기 결제"),
                    .bundleDeleteConfirm(name: "결제", itemCount: 5),
                ]
            ))
        case .gather:
            currentScreen?.render(TerminalViewState(
                itemCount: 129,
                lines: [
                    .prompt(text: "찾아두기 결제"),
                    .searchSaved(query: "결제", total: 4, already: false),
                    .prompt(text: "찾아두기 환불"),
                    .searchSaved(query: "환불", total: 0, already: false),
                    .prompt(text: "찾아두기"),
                    .savedSearchList(searches: [SavedSearchEntry(query: "결제", count: 4), SavedSearchEntry(query: "환불", count: 0)]),
                    .prompt(text: "찾아두기 결제 지난달"),
                    .savedSearchPeriod(period: "지난달", suggestion: "찾아두기 결제"),
                    .prompt(text: "찾아두기 지우기 환불"),
                    .savedSearchDeleteConfirm(query: "환불"),
                ]
            ))
        case .mole:
            playMoleTour(items: [readyItem, imageItem])
        case .detail:
            currentScreen?.render(TerminalViewState(
                itemCount: 131,
                lines: [
                    .prompt(text: "열기 131"),
                    .itemDetail(detail: ItemDetail(
                        item: readyItem,
                        url: "https://docs.tosspayments.com/guides/payment-widget",
                        handoffSummary: "웹·모바일 결제위젯 SDK 설치와 승인 흐름 정리",
                        allTags: ["결제", "sdk", "가이드"],
                        bundles: ["결제"],
                        bodyLength: 3420,
                        body: "결제위젯은 클라이언트 키로 초기화한 뒤 결제 수단 영역을 렌더링한다. 승인 요청은 서버에서 시크릿 키로 보낸다.",
                        bodyFromImage: false,
                        originalUrl: nil,
                        previewUrl: nil
                    )),
                    .prompt(text: "열기 64"),
                    .itemDetail(detail: ItemDetail(
                        item: blockedItem,
                        url: "https://www.threads.net/@pay/post/1",
                        handoffSummary: nil,
                        allTags: ["결제"],
                        bundles: [],
                        bodyLength: nil,
                        body: nil,
                        bodyFromImage: false,
                        originalUrl: nil,
                        previewUrl: nil
                    )),
                    .prompt(text: "열기 131 64"),
                    .oneNumberOnly(command: .peek),
                ]
            ))
        case .expired:
            didExpire(input: "찾기 결제")
        }
    }

    func didRequestSignOut() {
        lastEvent = "didRequestSignOut() 수신"
        activeScenario = nil
    }

    func didExpire(input: String) {
        lastEvent = "didExpire(input: \"\(input)\") 수신"
        activeScenario = nil
    }
}

@MainActor
private final class CapturingTerminalFactory: TerminalViewFactory {
    private let base = TerminalScreenFactory()
    private let onCreated: @MainActor (any TerminalViewContract) -> Void

    init(onCreated: @escaping @MainActor (any TerminalViewContract) -> Void) {
        self.onCreated = onCreated
    }

    func makeTerminalView() -> any TerminalViewContract {
        let screen = base.makeTerminalView()
        onCreated(screen)
        return screen
    }
}
