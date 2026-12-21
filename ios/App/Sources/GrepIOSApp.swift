import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import FeatureLoggedOutAdapter
import FeatureLoggedOutInterface
import FeatureSettingsInterface
import FeatureTerminalAdapter
import FeatureTerminalInterface
import Foundation
import GrepAppRoot
import GrepCore
import ItemData
import GrepPlatform
import Observation
import RIBs
import RIBsSwiftUI
import SwiftUI

@main
struct GrepIOSApp: App {
    @State private var launcher = AppLauncher()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RIBSlotView(slot: launcher.host.slot)
                .onAppear { launcher.start() }
        }
        .onChange(of: scenePhase) { _, phase in
            // #204: 공유 확장이 넣어 둔 대기열을 앱이 앞으로 나올 때 비운다.
            if phase == .active { launcher.drainShareQueue() }
        }
    }
}

/// 루트 RIB의 뷰. 자식 RIB 화면(로그인 또는 터미널) 하나를 보여 준다.
@MainActor
final class RootScreen: RootViewControllable, SwiftUIRenderable {
    private let slot = RIBScreenSlot()

    func showScreen(_ screen: any ViewControllable) { slot.show(screen) }
    func hideScreen(_ screen: any ViewControllable) { slot.hide(screen) }

    func makeView() -> AnyView {
        AnyView(
            RIBSlotView(slot: slot)
                .animation(.default, value: slot.current.map(ObjectIdentifier.init))
        )
    }
}

/// 피처 어댑터 모듈의 팩토리를 모아 `GrepAppViewFactory`를 채운다.
/// 보관함·설정 RIB의 뷰는 `LoggedInTabsComposer`가 만들어 하단 탭에 잇는다(#203).
@MainActor
final class AppViewFactory: GrepAppViewFactory {
    private let loggedOut = LoggedOutScreenFactory()
    private let tabs = LoggedInTabsComposer()
    private let terminal: TerminalScreenFactory

    init(authService: any AuthService, httpTransport: any HTTPTransport) {
        let tabs = tabs
        self.terminal = TerminalScreenFactory { terminalView, context in
            AnyView(
                LoggedInTabWrapper(
                    authService: authService,
                    httpTransport: httpTransport,
                    tabs: tabs,
                    context: context,
                    terminalView: terminalView
                )
            )
        }
    }

    func makeRootView() -> RootScreen { RootScreen() }
    func makeLoggedOutView() -> any LoggedOutViewContract { loggedOut.makeLoggedOutView() }
    func makeTerminalView() -> any TerminalViewContract { terminal.makeTerminalView() }
    func makeArchiveView() -> any ArchiveViewContract { tabs.makeArchiveView() }
    func makeSettingsView() -> any SettingsViewContract { tabs.makeSettingsView() }
}

/// 터미널 화면을 하단 탭 컨테이너(MOB-001)로 감싸고 보관함·설정 탭을 연결한다.
private struct LoggedInTabWrapper: View {
    let tabs: LoggedInTabsComposer
    let context: TerminalHostContext
    let terminalView: AnyView
    @State private var model: LoggedInTabsModel
    @State private var trashModel: TrashScreenModel

    init(
        authService: any AuthService,
        httpTransport: any HTTPTransport,
        tabs: LoggedInTabsComposer,
        context: TerminalHostContext,
        terminalView: AnyView
    ) {
        self.tabs = tabs
        self.context = context
        self.terminalView = terminalView
        let sendCommand = context.sendCommand
        let stageInput = context.stageInput
        let model = LoggedInTabsModel(
            onArchiveAction: { [weak tabs] action in tabs?.sendArchive(action) },
            onSettingsAction: { [weak tabs] action in tabs?.sendSettings(action) },
            onSignOut: { sendCommand("로그아웃") },
            // 설정 시트에서 이미 확인했으므로 코어 확인(`로그아웃 모든기기`)에 실행 낱말로 바로 답한다(COM-007).
            onSignOutEverywhere: {
                sendCommand("로그아웃 모든기기")
                sendCommand("로그아웃")
            },
            onPickItem: { number in sendCommand("고르기 \(number)") },
            // 보관함의 빼기·해제도 터미널 선택을 바꾸는 명령으로 기록한다(commands 3절 고르기).
            onUnpickItem: { number in sendCommand("고르기 빼기 \(number)") },
            onClearPicked: { sendCommand("고르기 비우기") },
            // 설정의 연결 끊기·연결 주소는 터미널 명령으로 보낸다(#214).
            onRunCommand: { command in sendCommand(command) },
            // 선택 바 `묶음 _`: 이름은 사용자가 입력줄에서 친다(웹과 같음).
            onStageCommand: { text in stageInput(text) }
        )
        self._model = State(initialValue: model)
        self._trashModel = State(
            initialValue: TrashScreenModel(
                client: HTTPTrashClient(
                    authService: authService, trashRepository: TrashRepositoryImpl(httpTransport: httpTransport)
                ),
                // 휴지통이 만료를 받으면 core 설정을 다시 열어 core의 만료 처리(로그인 화면)로 넘긴다(U12-A-01).
                onSessionExpired: { [weak tabs] in tabs?.sendSettings(.open) },
                // 휴지통 화면은 core를 거치지 않으니 되살린 뒤 터미널 `자료 N`을 다시 받게 한다(U12-B-06).
                onRestored: { [weak tabs] in tabs?.sendSettings(.itemsRestored) }
            )
        )
    }

    var body: some View {
        LoggedInTabsView(
            model: model,
            trashModel: trashModel,
            hidesTabBar: context.isKeyboardVisible.wrappedValue || !context.pickedNumbers.isEmpty,
            // #273 보관함 줄을 누르면 터미널의 `열기` 결과를 새 화면으로 연다.
            itemDetailContent: { [model, context] number in
                context.itemDetailScreen(
                    number: number,
                    onCommand: { model.runFromItemDetail($0) },
                    onClose: { model.closeItem() }
                )
            }
        ) {
            terminalView
        }
        .onAppear {
            // init은 여러 번 불릴 수 있어 @State가 쥔 모델을 여기서 붙인다.
            tabs.attach(model)
            model.updateTerminalContext(itemCount: context.itemCount, pickedNumbers: context.pickedNumbers)
        }
        .onChange(of: context.itemCount) { _, newValue in
            model.updateTerminalContext(itemCount: newValue, pickedNumbers: context.pickedNumbers)
        }
        .onChange(of: context.pickedNumbers) { _, newValue in
            model.updateTerminalContext(itemCount: context.itemCount, pickedNumbers: newValue)
        }
        .onChange(of: model.terminalScrollToBottomTrigger) { _, newValue in
            context.scrollToBottomTrigger.wrappedValue = newValue
        }
    }
}

@MainActor
final class AppLauncher {
    let host = SwiftUIViewHost<RootScreen>()
    private let app: GrepApp<AppViewFactory>
    private var isStarted = false
    /// 공유 확장 대기열(#204). 앱 그룹 권한이 없으면 nil.
    private let shareDrainer: ShareQueueDrainer?
    private var isDraining = false

    init() {
        let baseURL = AppLauncher.resolveBaseURL()
        let authService = AppLauncher.guardShareQueue(AppLauncher.resolveAuthService())
        let httpTransport = URLSessionHTTPTransport(baseURL: baseURL)
        let platform = PlatformServices(
            authService: authService,
            httpTransport: httpTransport,
            clipboard: PasteboardClipboardPort(),
            files: URLSessionFilePort(),
            historyStore: UserDefaultsHistoryStore(),
            shareFailures: AppLauncher.shareFailureLog() ?? EmptyShareFailureInbox()
        )
        let viewFactory = AppViewFactory(authService: authService, httpTransport: httpTransport)
        self.app = GrepApp(viewFactory: viewFactory, platform: platform)
        self.shareDrainer = AppLauncher.makeShareDrainer(baseURL: baseURL, authService: authService)
    }

    /// 대기열을 한 번 비운다. 이미 비우는 중이면 넘어간다.
    func drainShareQueue() {
        guard let shareDrainer, !isDraining else { return }
        isDraining = true
        Task {
            await shareDrainer.drain()
            isDraining = false
        }
    }

    /// 계정이 바뀌면 공유 대기열을 지운다(#267). 앱 그룹 권한이 없으면 감싸지 않는다.
    private static func guardShareQueue(_ authService: any AuthService) -> any AuthService {
        guard let queue = FileShareQueue.appGroup() else { return authService }
        return ShareAccountGuard(wrapping: authService, queue: queue)
    }

    private static func makeShareDrainer(baseURL: URL, authService: any AuthService) -> ShareQueueDrainer? {
        guard let queue = FileShareQueue.appGroup() else { return nil }
        let transfer = BackgroundShareTransfer(baseURL: baseURL, bodyDirectory: queue.directory.appendingPathComponent("Bodies", isDirectory: true))
        let saver = CoreShareSaver(
            saveRepository: SaveRepositoryImpl(httpTransport: transfer),
            accessToken: { try? await authService.accessToken() },
            fileDirectory: queue.directory,
            uploader: transfer
        )
        return ShareQueueDrainer(queue: queue, saver: saver, failureLog: FileShareFailureLog(directory: queue.directory))
    }

    /// 공유로 끝내 저장하지 못한 기록(#269). 터미널이 열릴 때 꺼내 첫 줄에 알린다.
    private static func shareFailureLog() -> FileShareFailureLog? {
        FileShareQueue.appGroup().map { FileShareFailureLog(directory: $0.directory) }
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        app.start(host: host)
    }

    private static func resolveBaseURL() -> URL {
        if let raw = UserDefaults.standard.string(forKey: "grepBaseURL"),
           let url = URL(string: raw),
           ["http", "https"].contains(url.scheme?.lowercased())
        {
            return url
        }
        if let raw = Bundle.main.object(forInfoDictionaryKey: "GREP_API_BASE_URL") as? String,
           let url = URL(string: raw),
           ["http", "https"].contains(url.scheme?.lowercased())
        {
            return url
        }
        return URL(string: "http://localhost:8080")!
    }

    private static func resolveAuthService() -> any AuthService {
        let urlString = UserDefaults.standard.string(forKey: "supabaseURL")
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String)
        let key = UserDefaults.standard.string(forKey: "supabasePublishableKey")
            ?? (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String)
        if let urlString, let url = URL(string: urlString), let key, !key.isEmpty {
            return WebAuthService(configuration: .init(supabaseURL: url, publishableKey: key))
        }
        return UnconfiguredAuthService()
    }
}
