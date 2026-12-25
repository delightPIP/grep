#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import AuthInfrastructure
import BundleDomain
import ClipboardInfrastructure
import CommonDomain
import ConnectionDomain
import FeatureTerminalInterface
import FileInfrastructure
import HandoffDomain
import HistoryInfrastructure
import ItemDomain
import ItemInfrastructure
import NetworkInfrastructure
import PresentationCommon
import RIBs
import SearchDomain
import TerminalBrowse
import TerminalCollections
import TerminalCommandKit
import TerminalConnections
import TerminalDomain
import TerminalHandoff
import TerminalSave
import TimeInfrastructure

/// 터미널 화면. 입력줄의 명령을 해석한다. 자료 수와 되살릴 줄은 부모가 `TerminalHandle`로 넘긴다.
/// 아는 명령은 `담기`·`최근`·`찾기`·`고르기`·`넘기기`·`도움말`·`설명`·`로그아웃`이다. 붙여 넣기와 끌어다 놓기도 저장한다(#57). 나머지는 없는 명령으로 그린다.
/// 처리 중 자료가 화면에 있으면 2초마다 상태를 묻고(ARC-005 규칙 10), 서버에 닿지 못하면 5초마다 다시 확인한다(COM-010).
final class TerminalInteractor: PresentableInteractor<any TerminalViewContract>, TerminalHandle,
    TerminalContext {

    let authService: any AuthService
    /// ARC-005 규칙 10의 폴링 주기(08 6절 13번).
    private static let pollInterval: Duration = .seconds(2)
    /// 실패했을 때 다시 칠 명령으로 보이는 글(ACC-002 사용자 문구).
    private static let signOutEverywhereCommand = "로그아웃 모든기기"
    /// COM-010의 다시 연결 확인 주기(08 6절 14번).
    private static let healthInterval: Duration = .seconds(5)

    /// `더 보기`가 이어 붙일 목록 줄과 다음 쪽을 받는 값.
    struct ListPage: Equatable {
        typealias Source = TerminalListSource

        let lineIndex: Int
        let cursor: String
        let source: Source
        /// 그 목록을 만든 명령. 다음 쪽이 실패하면 `→ 다시`에 쓴다(COM-010 규칙 7).
        let typed: String

        var command: CommandName {
            switch source {
            case .recent: .recent
            case .search: .seek
            case .gather: .gather
            case .bin: .bin
            case .bundle: .pack
            }
        }
    }

    let connectionRepository: any ConnectionRepository
    let trashRepository: any TrashRepository
    let handoffRepository: any HandoffRepository
    let saveRepository: any SaveRepository
    let sampleRepository: any SampleRepository
    let importRepository: any ImportRepository
    let itemRepository: any ItemRepository
    let savedSearchRepository: any SavedSearchRepository
    let searchRepository: any SearchRepository
    let bundleRepository: any BundleRepository
    /// 조립이 만든 Repository 전송의 도달 신호(COM-010).
    private let reachability: any ReachabilitySource
    let clipboard: any ClipboardPort
    let files: any FilePort
    let historyStore: any HistoryStore
    let sleeper: any Sleeper
    let shareFailures: any ShareFailureInbox
    private weak var listener: (any TerminalListener)?
    private(set) var viewState = TerminalViewState()
    /// 마지막 목록(`최근`·찾기 결과)에 다음 쪽이 있을 때만 있다.
    private var listPage: ListPage?
    /// 다음 쪽을 받고 있는 목록. 그 목록의 `더 보기`만 무시한다.
    private var loadingPage: ListPage?
    /// 명령 모듈. 이 RIB이 쥐고, 모듈은 `TerminalContext`로 이 RIB을 쓴다.
    private(set) lazy var connections = TerminalConnectionCommands(context: self)
    private(set) lazy var collections = TerminalCollectionCommands(context: self)
    private(set) lazy var browse = TerminalBrowseCommands(context: self)
    private(set) lazy var handoff = TerminalHandoffCommands(context: self)
    private(set) lazy var save = TerminalSaveCommands(context: self)
    /// 확인 대기를 가진 명령 모듈. 입력이 오면 차례로 답인지 묻는다.
    private var commands: [any TerminalCommand] { [handoff, browse, collections, connections] }
    /// 오타 제안(#118, commands.md 207줄). 빈 입력 엔터면 이 문자열을 실행하고, 다른 입력이면 지운다.
    var pendingSuggestion: String?
    /// 사용자가 넣은 입력(엔터·붙여 넣기·파일 놓기)의 차례. 늦게 온 응답이 그 뒤의 입력을 답으로 삼지 않게 한다.
    private(set) var inputSequence = 0
    /// `로그아웃`으로 기록을 지웠다. 늦게 끝난 되살리기가 다시 남기지 않게 한다.
    var isHistoryForgotten = false
    /// 기록을 남길 계정(접근 토큰의 `sub`). 알기 전과 로그아웃 뒤에는 nil이라 남기지 않는다(COM-009).
    var historySubject: String?
    /// 남긴 기록을 읽었는지. 읽기 전에는 첫 화면을 정하지 않는다.
    var isHistoryLoaded = false
    /// 마지막으로 남긴 줄과 그 JSON.
    var encodedLines: (lines: [TerminalViewState.Line], json: String)?
    /// 마지막으로 보낸 기록 쓰기(남기기·지우기). 다음 쓰기는 이것이 끝난 뒤에 보낸다.
    var historyWrite: Task<Void, Never>?
    private var isPolling = false
    private var isCheckingHealth = false
    /// 폴링에서 없는 번호(휴지통·삭제)로 온 자료. 더 묻지 않는다.
    private var goneNumbers: Set<Int> = []

    init(
        presenter: any TerminalViewContract,
        authService: any AuthService,
        connectionRepository: any ConnectionRepository,
        trashRepository: any TrashRepository,
        handoffRepository: any HandoffRepository,
        saveRepository: any SaveRepository,
        sampleRepository: any SampleRepository,
        importRepository: any ImportRepository,
        itemRepository: any ItemRepository,
        savedSearchRepository: any SavedSearchRepository,
        searchRepository: any SearchRepository,
        bundleRepository: any BundleRepository,
        reachability: any ReachabilitySource,
        clipboard: any ClipboardPort,
        files: any FilePort,
        historyStore: any HistoryStore,
        sleeper: any Sleeper,
        shareFailures: any ShareFailureInbox = EmptyShareFailureInbox(),
        listener: any TerminalListener
    ) {
        self.authService = authService
        self.connectionRepository = connectionRepository
        self.trashRepository = trashRepository
        self.handoffRepository = handoffRepository
        self.saveRepository = saveRepository
        self.sampleRepository = sampleRepository
        self.importRepository = importRepository
        self.itemRepository = itemRepository
        self.savedSearchRepository = savedSearchRepository
        self.searchRepository = searchRepository
        self.bundleRepository = bundleRepository
        self.reachability = reachability
        self.clipboard = clipboard
        self.files = files
        self.historyStore = historyStore
        self.sleeper = sleeper
        self.shareFailures = shareFailures
        self.listener = listener
        super.init(presenter: presenter)
    }

    override func didBecomeActive() {
        presenter.onAction = { [weak self] in self?.handle($0) }
        reachability.onReachabilityObserved = { [weak self] in self?.observeReachability($0) }
        presenter.render(viewState)
        restoreHistory()
    }

    override func willResignActive() {
        presenter.onAction = nil
        reachability.onReachabilityObserved = nil
        save.forgetSuggestedImport()
    }

    func handle(_ action: TerminalViewAction) {
        switch action {
        case .inputChanged(let text):
            // commands.md 입력 받아 주기: 다른 글자를 치면 제안은 사라진다. 빈 글은 친 것이 아니라서 지우지 않는다.
            if !text.trimmingWhitespace().isEmpty { pendingSuggestion = nil }
            update(viewState.with(input: text))
        case .submitted(let text): submit(text)
        case .submittedPreservingInput(let text): submitPreservingInput(text)
        case .pasted(let text): save.paste(text)
        case .filesDropped(let dropped): save.drop(dropped)
        case .relayedDrop(let id, let dropped): save.drop(dropped, relayID: id)
        case .relayedPaste(let id, let text): save.paste(text, relayID: id)
        case .moreRequested: loadMore()
        case .samplesRequested: save.saveSamples()
        case .reviseSubmitted(let number, let title, let summary):
            collections.submitRevise(number: number, title: title, summary: summary)
        case .reviseCancelled:
            collections.cancelRevise()
        }
    }

    // MARK: TerminalHandle

    var input: String { viewState.input }

    func showItemCount(_ itemCount: Int) {
        update(viewState.with(itemCount: itemCount))
        showWelcomeIfNeeded()
    }

    /// 서버가 세션 만료로 답했거나 토큰을 받지 못했다. 치던 줄을 들려 부모에게 알린다(ACC-001 규칙 7).
    func expire() {
        listener?.didExpire(input: viewState.input)
    }

    /// 친 줄을 찍고 입력줄을 비운 뒤 접근 토큰으로 `request`를 돌린다.
    /// 토큰을 받지 못하면 친 줄을 입력줄에 되돌리고 만료를 알린다.
    func run(typed: String, _ request: @escaping @MainActor (_ accessToken: String) async -> Void) {
        update(viewState.appending(lines: [.prompt(text: typed)]).with(input: ""))
        startTask { [weak self] in
            guard let self else { return }
            let token = try? await authService.accessToken()
            guard !Task.isCancelled else { return }
            guard let token else {
                expire(restoring: typed)
                return
            }
            await request(token)
        }
    }

    func launch(_ operation: @escaping @MainActor () async -> Void) {
        startTask(operation)
    }

    func searchThenHandOff(
        _ query: SearchQuery, period: Period?, typed: String, sequence: Int, accessToken: String
    ) async {
        await handoff.searchAndHandOff(query, period: period, typed: typed, sequence: sequence, accessToken: accessToken)
    }

    func beginUserInput() {
        inputSequence += 1
        // 붙여 넣기·파일 놓기도 다른 입력이다. 남겨 두면 뒤의 빈 엔터가 오래된 제안을 실행한다.
        pendingSuggestion = nil
        cancelPendingConfirmations()
    }

    func requestSignOutEverywhere() {
        forgetHistory()
        listener?.didRequestSignOutEverywhere()
    }

    /// 공유로 끝내 저장하지 못한 것을 한 줄로 알린다(MOB-003 규칙 6). 꺼낸 것은 다시 나오지 않는다.
    /// 꺼내지 못하면 알리지 않고 계속한다.
    func showShareFailures() async {
        // 꺼낸 것은 다시 나오지 않으므로 화면을 뗐으면 꺼내지 않는다.
        guard !Task.isCancelled else { return }
        guard let notices = try? await shareFailures.take(), !Task.isCancelled, !notices.isEmpty else { return }
        update(viewState.appending(lines: [.shareFailed(items: notices)]))
    }

    func showConnectionNotices(_ notices: [ConnectionNotice]) {
        guard !notices.isEmpty else { return }
        update(viewState.appending(lines: notices.map { .connectionEnded(client: $0.client, reason: $0.reason) }))
    }

    func showSignOutEverywhereFailed(_ reason: CommandFailure) {
        update(viewState.appending(lines: [
            .commandFailed(command: .signOut, reason: reason, retry: Self.signOutEverywhereCommand),
        ]))
    }

    /// 자료가 바뀌었다(저장·버리기·되살리기·고치기, 묶음 넣기·빼기·지우기, 찾아두기·그 지우기). 부모가 열린 보관함을 다시 받게 한다.
    func notifyItemsChanged() {
        listener?.didChangeItems()
    }

    /// AI 도구 연결이 바뀌었다(`연결 끊기`). 부모가 열린 설정을 다시 받게 한다.
    func notifyConnectionsChanged() {
        listener?.didChangeConnections()
    }

    func notifyPickFailed(command: String) {
        listener?.didFailPick(command: command)
    }

    func notifyPickSucceeded() {
        listener?.didSucceedPick()
    }

    /// 화면 버튼·칩 실행(U16-A-12). 명령을 실행하되 사용자가 입력줄에 치던 글은 그대로 둔다.
    private func submitPreservingInput(_ text: String) {
        let keptInput = viewState.input
        submit(text)
        if !keptInput.isEmpty && viewState.input != keptInput {
            update(viewState.with(input: keptInput))
        }
    }

    /// 세션이 만료됐다. 친 줄을 입력줄에 되돌리고 부모에게 알린다.
    func expire(restoring typed: String) {
        restoreInput(typed)
        expire()
    }

    private func submit(_ text: String) {
        inputSequence += 1
        save.noteSubmitted(text)
        if text.trimmingWhitespace().isEmpty, let suggested = pendingSuggestion {
            pendingSuggestion = nil
            submit(suggested)
            return
        }
        pendingSuggestion = nil
        if commands.contains(where: { $0.answer(text) }) {
            return
        }
        cancelPendingConfirmations()
        if FolderHint.matches(text) {
            update(viewState.appending(lines: [.prompt(text: text), .folderHint]).with(input: ""))
            return
        }
        guard let command = InputCommand(text) else { return }
        switch command.name {
        case .signOut where command.argument.isEmpty:
            forgetHistory()
            listener?.didRequestSignOut()
        case .signOut where command.argument == "모든기기" || command.argument == "all":
            connections.askSignOutEverywhere(typed: text)
        case .keep where command.argument.isEmpty:
            update(viewState.appending(lines: [.prompt(text: text), .missingArgument(command: .keep)]).with(input: ""))
        case .keep:
            save.keep(command.argument, typed: text)
        case .recent:
            let parsed = RecentCommand.parse(command.argument)
            browse.showRecent(limit: parsed.limit, period: parsed.period, typed: text)
        case .seek where handoff.pipe(seekArgument: command.argument, typed: text):
            break
        case .seek:
            browse.seek(SeekCommand.parse(command.argument), typed: text)
        case .pick:
            handoff.pick(PickCommand.parse(command.argument), typed: text)
        case .drop:
            collections.dropItems(command.argument, typed: text)
        case .revive:
            collections.reviveItems(command.argument, typed: text)
        case .bin:
            collections.handleBin(command.argument, typed: text)
        case .pack:
            collections.handleBundle(command.argument, typed: text)
        case .peek:
            browse.peek(command.argument, typed: text)
        case .gather:
            browse.handleGather(command.argument, typed: text)
        case .plug:
            connections.handleConnections(command.argument, typed: text)
        case .bring where command.argument.isEmpty && save.importSuggested(typed: text):
            break
        case .bring where command.argument.isEmpty:
            save.awaitImport(typed: text)
        case .revise:
            collections.reviseItem(command.argument, typed: text)
        case .guide:
            update(viewState.appending(lines: [.prompt(text: text), .guide]).with(input: ""))
        case .about:
            update(viewState.appending(lines: [.prompt(text: text), aboutLine(for: command.argument)]).with(input: ""))
        case .handoff where command.argument.isEmpty:
            handoff.handOffSelection(typed: text)
        case .handoff:
            handoff.handOffBundle(command.argument, typed: text)
        default:
            let suggestion = CommandSuggester.suggest(word: command.word, argument: command.argument)
            pendingSuggestion = suggestion
            update(viewState.appending(lines: [.prompt(text: text), .unknownCommand(name: command.word, suggestion: suggestion)]).with(input: ""))
        }
    }

    /// `설명 <명령>`(commands 3절). 한글·영문 이름을 모두 받는다.
    private func aboutLine(for argument: String) -> TerminalViewState.Line {
        guard !argument.isEmpty else { return .missingArgument(command: .about) }
        return InputCommand.name(for: argument).map { .about(command: $0) } ?? .unknownCommand(name: argument)
    }

    /// 사용자가 그새 다른 글을 치고 있으면 덮어쓰지 않는다.
    func restoreInput(_ text: String) {
        guard viewState.input.isEmpty else { return }
        update(viewState.with(input: text))
    }

    // MARK: 최근과 더 보기

    func cancelPendingConfirmations() {
        let hadPending = commands.contains(where: \.hasPendingAnswer)
        commands.forEach { $0.cancelPendingAnswer() }
        if hadPending {
            update(viewState.appending(lines: [.cancelled]).with(input: ""))
        }
    }

    /// 목록 줄을 찍는다. `→ 더 보기`는 마지막 목록에만 둔다. 앞 목록의 것은 뺀다.
    func showList(_ line: TerminalViewState.Line, nextCursor: String?, source: ListPage.Source, typed: String) {
        let closed = listPage.map { viewState.closingList(at: $0.lineIndex) } ?? viewState
        update(closed.appending(lines: [line]))
        listPage = nextCursor.map {
            ListPage(lineIndex: viewState.lines.count - 1, cursor: $0, source: source, typed: typed)
        }
    }

    /// 목록 앞에 줄을 끼워 넣었을 때(기록 되살리기) `더 보기`가 같은 목록을 가리키게 한다.
    /// 받던 다음 쪽은 옛 자리를 가리키므로 버려지고, 다시 누르면 새 자리로 받는다.
    func shiftListPage(by offset: Int) {
        guard offset > 0, let page = listPage else { return }
        listPage = ListPage(lineIndex: page.lineIndex + offset, cursor: page.cursor, source: page.source, typed: page.typed)
        loadingPage = nil
    }

    /// 마지막 목록에 다음 쪽을 이어 붙인다. 받는 중에 또 누르면 무시한다.
    private func loadMore() {
        guard let page = listPage, loadingPage != page else { return }
        loadingPage = page
        startTask { [weak self] in
            guard let self else { return }
            defer { if loadingPage == page { loadingPage = nil } }
            let token = try? await authService.accessToken()
            guard !Task.isCancelled else { return }
            guard let token else {
                expire()
                return
            }
            if case .bin = page.source {
                let outcome = await trashRepository.list(
                    limit: TerminalPageSize.bin, cursor: page.cursor, accessToken: token
                )
                guard !Task.isCancelled, listPage == page else { return }
                switch outcome {
                case .page(_, let items, let nextCursor):
                    listPage = nextCursor.map {
                        ListPage(lineIndex: page.lineIndex, cursor: $0, source: page.source, typed: page.typed)
                    }
                    update(viewState.extendingBinList(at: page.lineIndex, with: items, hasMore: nextCursor != nil))
                case .failed(let reason):
                    update(viewState.appending(lines: [
                        .commandFailed(command: .bin, reason: reason, retry: page.typed),
                    ]))
                case .sessionExpired:
                    expire()
                case .cancelled:
                    break
                }
                return
            }
            let outcome = await nextPage(of: page, accessToken: token)
            // 기다리는 동안 다른 목록이 찍혔으면 늦게 온 쪽을 버린다.
            guard !Task.isCancelled, listPage == page else { return }
            switch outcome {
            case .page(let items, _, let nextCursor):
                listPage = nextCursor.map {
                    ListPage(lineIndex: page.lineIndex, cursor: $0, source: page.source, typed: page.typed)
                }
                update(viewState.extendingList(at: page.lineIndex, with: items, hasMore: nextCursor != nil))
            case .failed(let reason):
                update(viewState.appending(lines: [
                    .commandFailed(command: page.command, reason: reason, retry: page.typed),
                ]))
            case .sessionExpired:
                expire()
            case .cancelled:
                break
            }
        }
    }

    private func nextPage(of page: ListPage, accessToken: String) async -> ItemPageOutcome {
        switch page.source {
        case .recent(let limit, let period):
            return await searchRepository.recent(
                limit: limit, cursor: page.cursor, period: period, accessToken: accessToken
            )
        case .search(let query, let period):
            let outcome = await searchRepository.search(
                query, limit: SeekCommand.pageSize, cursor: page.cursor, period: period, accessToken: accessToken
            )
            switch outcome {
            case .page(let items, let total, let nextCursor, _, _): return .page(items: items, total: total, nextCursor: nextCursor)
            case .sessionExpired: return .sessionExpired
            case .failed(let reason): return .failed(reason)
            case .cancelled: return .cancelled
            }
        case .gather(let query):
            let outcome = await searchRepository.search(
                query, limit: SeekCommand.pageSize, cursor: page.cursor, period: nil, accessToken: accessToken
            )
            switch outcome {
            case .page(let items, let total, let nextCursor, _, _): return .page(items: items, total: total, nextCursor: nextCursor)
            case .sessionExpired: return .sessionExpired
            case .failed(let reason): return .failed(reason)
            case .cancelled: return .cancelled
            }
        case .bin:
            return .cancelled
        case .bundle(let name):
            let outcome = await bundleRepository.page(
                name: name, limit: TerminalPageSize.bundle, cursor: page.cursor, accessToken: accessToken
            )
            switch outcome {
            case .success(let page): return .page(items: page.items, total: page.total, nextCursor: page.nextCursor)
            case .rejected: return .failed(.serverError)
            case .sessionExpired: return .sessionExpired
            case .failed(let reason): return .failed(reason)
            case .cancelled: return .cancelled
            }
        }
    }

    // MARK: 찾기

    /// `· 0건` 뒤에 붙일 최근 저장 자료를 받는다. 받지 못해도 찾기는 끝난 것이라 0건 줄은 찍는다.
    func showNoResults(
        for query: SearchQuery,
        period: Period? = nil,
        related: [ItemSummary] = [],
        typed: String,
        accessToken: String
    ) async {
        let outcome = await searchRepository.recent(
            limit: SeekCommand.noResultsRecentCount, cursor: nil, accessToken: accessToken
        )
        guard !Task.isCancelled else { return }
        switch outcome {
        case .page(let items, _, _):
            showList(
                .noResults(query: query, recent: items, period: period, related: related),
                nextCursor: nil, source: .search(query, period: period), typed: typed
            )
        case .failed:
            showList(
                .noResults(query: query, recent: [], period: period, related: related),
                nextCursor: nil, source: .search(query, period: period), typed: typed
            )
        case .sessionExpired:
            restoreInput(typed)
            expire()
        case .cancelled:
            break
        }
    }

    // MARK: 처리 중 자료 폴링(ARC-005 규칙 10)

    /// 처리 중 자료가 화면에 있거나 열어 둔 자세히 보기가 처리 중인 동안만 돈다(ARC-011 규칙 9).
    /// 실패해도 줄을 찍지 않고 다음 주기에 다시 묻는다.
    private func startPollingIfNeeded() {
        guard !isPolling, viewState.processingCount > 0 || viewState.processingDetailNumber != nil else { return }
        isPolling = true
        startTask { [weak self] in
            guard let self else { return }
            defer { isPolling = false }
            while true {
                await sleeper.sleep(for: Self.pollInterval)
                guard !Task.isCancelled else { return }
                let numbers = viewState.processingNumbers(excluding: goneNumbers)
                let detailNumber = viewState.processingDetailNumber
                guard !numbers.isEmpty || detailNumber != nil else { return }
                // 끊겨 있으면 묻지 않는다. 다시 연결됐는지는 `/health`가 본다.
                guard !viewState.isOffline else { continue }
                if !numbers.isEmpty {
                    guard await refreshStatuses(of: numbers) else { return }
                }
                if let detailNumber {
                    guard await browse.refreshOpenedDetail(number: detailNumber) else { return }
                }
            }
        }
    }

    /// 계속 폴링해도 되면 true. 만료·취소·인증 거절이면 false.
    private func refreshStatuses(of numbers: [Int]) async -> Bool {
        let token = try? await authService.accessToken()
        guard !Task.isCancelled else { return false }
        guard let token else {
            expire()
            return false
        }
        let outcome = await searchRepository.statuses(of: numbers, accessToken: token)
        guard !Task.isCancelled else { return false }
        switch outcome {
        case .found(let items, let missing):
            goneNumbers.formUnion(missing)
            update(viewState.replacingItems(with: items))
            return true
        case .failed:
            return true
        case .sessionExpired:
            expire()
            return false
        // 인증이 거절되면 다시 물어도 같다. 화면이 바뀌어 폴링이 새로 시작될 때까지 멈춘다.
        case .unauthorized, .cancelled:
            return false
        }
    }

    // MARK: 연결 끊김과 다시 연결(COM-010)

    /// 네트워크 오류면 `연결 끊김` 칸을 두고, 그 뒤 처음 서버에 닿으면 `✓ 연결됨`을 한 줄 찍는다.
    /// 끊긴 동안 친 명령은 다시 하지 않는다(규칙 5).
    func observeReachability(_ isReachable: Bool) {
        guard isReachable == viewState.isOffline else { return }
        if isReachable {
            update(viewState.with(isOffline: false).appending(lines: [.reconnected]))
        } else {
            update(viewState.with(isOffline: true))
            startHealthCheck()
        }
    }

    /// 끊겨 있는 동안 5초마다 `/health`를 부른다. 답이 오면 `observeReachability`가 끊김을 푼다.
    private func startHealthCheck() {
        guard !isCheckingHealth else { return }
        isCheckingHealth = true
        startTask { [weak self] in
            guard let self else { return }
            defer { isCheckingHealth = false }
            while viewState.isOffline {
                await sleeper.sleep(for: Self.healthInterval)
                guard !Task.isCancelled, viewState.isOffline else { return }
                await reachability.checkReachability()
                guard !Task.isCancelled else { return }
            }
        }
    }

    /// 상태가 바뀌었을 때만 한 번 그린다. 처리 중 건수는 화면 줄에서 다시 센다.
    func update(_ next: TerminalViewState) {
        let counted = next.with(processingCount: next.processingNumbers(excluding: goneNumbers).count)
        guard counted != viewState else { return }
        viewState = counted
        presenter.render(counted)
        saveHistory()
        startPollingIfNeeded()
    }
}
