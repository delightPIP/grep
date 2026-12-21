import FeatureArchiveInterface
import FeatureLoggedInAdapter
import FeatureLoggedInUI
import FeatureLoggedOutAdapter
import FeatureLoggedOutInterface
import FeatureSettingsInterface
import FeatureTerminalAdapter
import FeatureTerminalInterface
import GrepAppRoot
import GrepCore
import ItemData
import RIBs
import RIBsSwiftUI
import SwiftUI

// 빠른 창 화면 조립(ADR-0021). iOS 앱(`ios/App/Sources/GrepIOSApp.swift`)과 같은 화면 모듈을 쓰고,
// 맥에서는 자료 수·고른 수를 두더지에 넘긴다(`onStatus`).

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

/// 빠른 창 밖(두더지 카드)에서 빠른 창 터미널에 명령을 실행하는 통로. 로그인한 터미널이 떠 있을 때만 붙는다.
@MainActor
final class QuickCommandSink {
    fileprivate var send: (@MainActor (String) -> Void)?

    /// 터미널이 없으면(로그인 전) 아무것도 하지 않고 false.
    @discardableResult
    func run(_ command: String) -> Bool {
        guard let send else { return false }
        send(command)
        return true
    }
}

/// 피처 어댑터 모듈의 팩토리를 모아 `GrepAppViewFactory`를 채운다.
@MainActor
final class MacAppViewFactory: GrepAppViewFactory {
    private let loggedOut = LoggedOutScreenFactory()
    private let tabs = LoggedInTabsComposer()
    private let terminal: TerminalScreenFactory

    init(
        authService: any AuthService,
        httpTransport: any HTTPTransport,
        commandSink: QuickCommandSink,
        onStatus: @escaping @MainActor (_ itemCount: Int, _ selectionCount: Int) -> Void
    ) {
        let tabs = tabs
        self.terminal = TerminalScreenFactory { terminalView, context in
            AnyView(
                MacLoggedInTabWrapper(
                    authService: authService,
                    httpTransport: httpTransport,
                    tabs: tabs,
                    context: context,
                    terminalView: terminalView,
                    commandSink: commandSink,
                    onStatus: onStatus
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

/// 터미널 화면을 하단 탭 컨테이너(MOB-001)로 감싸고 보관함·설정 탭을 연결한다. iOS `LoggedInTabWrapper`와 같은 연결이다.
private struct MacLoggedInTabWrapper: View {
    let tabs: LoggedInTabsComposer
    let context: TerminalHostContext
    let terminalView: AnyView
    let commandSink: QuickCommandSink
    @State private var model: LoggedInTabsModel
    @State private var trashModel: TrashScreenModel

    init(
        authService: any AuthService,
        httpTransport: any HTTPTransport,
        tabs: LoggedInTabsComposer,
        context: TerminalHostContext,
        terminalView: AnyView,
        commandSink: QuickCommandSink,
        onStatus: @escaping @MainActor (_ itemCount: Int, _ selectionCount: Int) -> Void
    ) {
        self.tabs = tabs
        self.context = context
        self.terminalView = terminalView
        self.commandSink = commandSink
        let sendCommand = context.sendCommand
        let stageInput = context.stageInput
        let isAwaitingAnswer = context.isAwaitingAnswer
        let model = LoggedInTabsModel(
            onArchiveAction: { [weak tabs] action in tabs?.sendArchive(action) },
            onSettingsAction: { [weak tabs] action in tabs?.sendSettings(action) },
            // 확인 질문을 기다리는 중이면 먼저 빈 답으로 취소한다. `모든 기기 로그아웃?`에 `로그아웃`이 답으로 들어가지 않게 한다(U16-A-01).
            onSignOut: {
                if isAwaitingAnswer() { sendCommand("") }
                sendCommand("로그아웃")
            },
            onSignOutEverywhere: {
                sendCommand("로그아웃 모든기기")
                sendCommand("로그아웃")
            },
            onPickItem: { number in sendCommand("고르기 \(number)") },
            onUnpickItem: { number in sendCommand("고르기 빼기 \(number)") },
            onClearPicked: { sendCommand("고르기 비우기") },
            onRunCommand: { command in sendCommand(command) },
            onStageCommand: { text in stageInput(text) },
            onStatus: onStatus
        )
        self._model = State(initialValue: model)
        self._trashModel = State(
            initialValue: TrashScreenModel(client: HTTPTrashClient(
                authService: authService, trashRepository: TrashRepositoryImpl(httpTransport: httpTransport)
            ))
        )
    }

    var body: some View {
        LoggedInTabsView(
            model: model,
            trashModel: trashModel,
            hidesTabBar: context.isKeyboardVisible.wrappedValue || !context.pickedNumbers.isEmpty,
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
            commandSink.send = context.sendCommand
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
        // 로그아웃으로 터미널이 내려가면 두더지 카드가 명령을 보내지 않게 끊는다.
        .onDisappear { commandSink.send = nil }
    }
}
