import AppKit
import FeatureDesktop
import FeatureMacMole
import GrepMacPlatform
import ItemData
import RIBsSwiftUI
import SwiftUI

/// 맥 앱 조립 지점(Composition Root). 빠른 창·두더지 창·메뉴 막대·OS 감시를 만들고 잇는다.
@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    /// 빠른 창 처음 크기(DSK-003 값 420×548, Windows와 같다). COM-011 폭 600 미만이라 iOS 배치를 그대로 쓴다.
    static let quickSize = NSSize(width: QuickWindow.size.width, height: QuickWindow.size.height)
    static let quickMinSize = NSSize(width: 360, height: 480)
    /// 빠른 창과 두더지 사이 틈(Windows `QUICK_GAP`).
    static let quickGap: CGFloat = 8
    /// 1시간 숨기기(DSK-001 규칙 7)와 숨기기 전 안내 카드 시간(규칙 11).
    static let hideFor: Duration = .seconds(60 * 60)
    static let hidingCardFor: Duration = .seconds(3)
    private static let hideReason = "1시간 숨기기"

    private let settings = MoleSettings()
    private var launcher: MacAppLauncher?
    private var quickWindow: NSWindow?
    private var mole: MolePanel?
    private var dropSaver: MacDropSaver?
    private var controller: MoleController?
    private var statusMenu: StatusMenu?
    private let shortcut = GlobalShortcut()
    private let loginItem = MainAppLoginItem()
    private var hideTask: Task<Void, Never>?
    private var clipboardWatcher: ClipboardLinkWatcher?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let launcher = MacAppLauncher(onStatus: { [weak self] itemCount, selectionCount in
            self?.controller?.send(.statusChanged(MoleStatus(itemCount: itemCount, selectionCount: selectionCount)))
        })
        self.launcher = launcher
        let controller = MoleController(
            logic: MoleLogic(platform: .mac),
            handler: self
        )
        self.controller = controller
        quickWindow = makeQuickWindow(launcher: launcher)
        listenQuickEscape()
        launcher.start()

        let authService = launcher.authService
        let dropSaver = MacDropSaver(
            saveRepository: SaveRepositoryImpl(httpTransport: launcher.httpTransport),
            accessToken: { try? await authService.accessToken() },
            uploader: URLSessionFileUploader()
        )
        self.dropSaver = dropSaver
        let mole = MolePanel(
            controller: controller,
            settings: settings,
            onMolePressed: { [weak self] in self?.toggleQuick() },
            saveDropped: { await dropSaver.save($0) }
        )
        self.mole = mole
        mole.show()

        let shortcutFailure = shortcut.start(.quickDefault, onPress: { [weak self] in self?.toggleQuick() })
        let autostartEnabled = Autostart.enableOnce(settings: settings, loginItem: loginItem)
        controller.sendStartupNotices(autostartEnabled: autostartEnabled, shortcutFailure: shortcutFailure)
        // 첫 실행 자동 등록 뒤에 만들어야 체크가 켜진 채로 시작한다(U9-A-01).
        statusMenu = makeStatusMenu()
        let settings = settings
        let watcher = ClipboardLinkWatcher(
            pasteboard: SystemPasteboard(),
            isOn: { settings.clipboardLinks },
            onLink: { link in controller.send(.clipboardLink(link)) }
        )
        watcher.start()
        clipboardWatcher = watcher
    }

    private func makeStatusMenu() -> StatusMenu {
        StatusMenu(
            actions: .init(
                openQuick: { [weak self] in self?.toggleQuick() },
                hideForAnHour: { [weak self] in self?.hideMoleForAnHour() },
                showMole: { [weak self] in self?.showMoleAgain() },
                isAutostartOn: { [weak self] in self?.loginItem.isEnabled ?? false },
                setAutostart: { [weak self] on in self?.setAutostart(on) ?? false },
                setClipboardLinks: { [weak self] on in self?.settings.clipboardLinks = on }
            ),
            clipboardLinksOn: settings.clipboardLinks
        )
    }

    /// 안내 카드를 잠깐 보이고 숨긴 뒤 1시간 뒤 저절로 다시 보인다(Windows `hide_mole_for`).
    private func hideMoleForAnHour() {
        controller?.send(.hiding)
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: Self.hidingCardFor)
            guard !Task.isCancelled else { return }
            self?.controller?.dismissCard()
            self?.mole?.setHidden(true, reason: Self.hideReason)
            try? await Task.sleep(for: Self.hideFor)
            guard !Task.isCancelled else { return }
            self?.mole?.setHidden(false, reason: Self.hideReason)
            self?.hideTask = nil
        }
    }

    private func showMoleAgain() {
        // 안내 카드가 떠 있는 중(규칙 11)이면 카드도 거둔다.
        if hideTask != nil { controller?.dismissCard() }
        hideTask?.cancel()
        hideTask = nil
        mole?.setHidden(false, reason: Self.hideReason)
    }

    /// 켜진 채로 다시 실행했을 때(DSK-001 규칙 13): Dock 아이콘, Finder·Launchpad·Spotlight로 다시 열기.
    /// 숨긴 두더지를 다시 보이고 빠른 창을 연다. 열려 있으면 닫지 않고 앞으로 가져온다.
    /// 전체 화면 때문에 숨은 두더지는 그 이유가 남아 숨은 채다(규칙 3).
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMoleAgain()
        showQuick()
        return false
    }

    /// 실패하면 실제 상태를 돌려줘 메뉴 체크를 되돌린다.
    private func setAutostart(_ on: Bool) -> Bool {
        do {
            try loginItem.setEnabled(on)
        } catch {
            NSLog("컴퓨터 켤 때 시작을 바꾸지 못함: %@", String(describing: error))
        }
        return loginItem.isEnabled
    }

    func showQuick() {
        guard let quickWindow else { return }
        quickWindow.setFrameOrigin(quickOrigin(size: quickWindow.frame.size))
        NSApp.setActivationPolicy(QuickWindow.activationPolicy(isOpen: true))
        NSApp.activate()
        quickWindow.makeKeyAndOrderFront(nil)
    }

    /// 두더지가 보이면 두더지 위(DSK-003 규칙 2), 숨겼으면 기본 자리(규칙 6)다.
    private func quickOrigin(size: CGSize) -> CGPoint {
        let screens = NSScreen.screens
        guard let mole, !mole.isHidden else {
            return MolePlacement.quickDefaultOrigin(
                cursor: NSEvent.mouseLocation,
                quickSize: size,
                displays: screens.map { DisplayArea(frame: $0.frame, workArea: $0.visibleFrame) }
            )
        }
        return MolePlacement.quickOrigin(
            moleFrame: mole.moleFrame, quickSize: size, areas: screens.map(\.visibleFrame), gap: Self.quickGap
        )
    }

    /// 빠른 창 닫기는 숨기기다. 치던 글자는 남고, Dock 아이콘은 사라진다.
    func hideQuick() {
        quickWindow?.orderOut(nil)
        NSApp.setActivationPolicy(QuickWindow.activationPolicy(isOpen: false))
    }

    func toggleQuick() {
        guard let quickWindow else { return }
        if quickWindow.isVisible {
            hideQuick()
        } else {
            showQuick()
        }
    }

    /// 빠른 창에서 `Esc`를 누르면 닫는다(DSK-003 규칙 3). 숨기기만 해서 치던 글자는 남는다.
    /// 글칸이 먼저 `Esc`를 받으면 자동 완성으로 쓰여 닫히지 않아, 창으로 가기 전에 본다.
    private func listenQuickEscape() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let quickWindow, event.window === quickWindow else { return event }
            let composing = (quickWindow.firstResponder as? NSTextInputClient)?.hasMarkedText() ?? false
            guard QuickWindow.closes(keyCode: event.keyCode, isComposing: composing) else { return event }
            hideQuick()
            return nil
        }
    }

    private func makeQuickWindow(launcher: MacAppLauncher) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.quickSize),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "그렙"
        window.titlebarAppearsTransparent = true
        window.minSize = Self.quickMinSize
        // 닫기는 숨기기다. 앱은 메뉴 막대에 남는다.
        window.isReleasedWhenClosed = false
        window.delegate = self
        let hosting = NSHostingView(
            rootView: RIBSlotView(slot: launcher.host.slot).frame(maxWidth: .infinity, maxHeight: .infinity)
        )
        // 창 크기는 빠른 창이 정한다. SwiftUI 화면 크기에 창을 맞추지 않는다.
        hosting.sizingOptions = []
        window.contentView = hosting
        window.setContentSize(Self.quickSize)
        return window
    }
}

extension MacAppDelegate: MoleEffectHandler {
    func saveText(_ text: String) async -> MoleDropResult? {
        await dropSaver?.save([.text(text)])
    }

    func openQuick() { showQuick() }

    func revive(_ numbers: [Int]) {
        if !numbers.isEmpty {
            launcher?.commandSink.run("되살리기 " + numbers.map(String.init).joined(separator: " "))
        }
        showQuick()
    }
}

extension MacAppDelegate: NSWindowDelegate {
    /// 빠른 창 닫기 단추도 숨기기로 처리해 Dock 아이콘을 함께 거둔다.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard sender === quickWindow else { return true }
        hideQuick()
        return false
    }
}
