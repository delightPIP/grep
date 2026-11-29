import AppKit
import DesktopDomain
import FeatureMacMole
import GrepMacPlatform
import RIBsSwiftUI
import SwiftUI

/// 맥 앱 조립 지점(Composition Root). 빠른 창·두더지 창·메뉴 막대·OS 감시를 만들고 잇는다.
@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    /// 빠른 창 처음 크기. COM-011 폭 600 미만이라 iOS 배치를 그대로 쓴다.
    static let quickSize = NSSize(width: 440, height: 640)
    static let quickMinSize = NSSize(width: 360, height: 480)
    /// 빠른 창과 두더지 사이 틈(Windows `QUICK_GAP`).
    static let quickGap: CGFloat = 8

    private let settings = MoleSettings()
    private var launcher: MacAppLauncher?
    private var quickWindow: NSWindow?
    private var mole: MolePanel?
    private var dropSaver: MacDropSaver?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = MoleController(handler: self)
        let launcher = MacAppLauncher(onStatus: { itemCount, selectionCount in
            controller.send(.statusChanged(MoleStatus(itemCount: itemCount, selectionCount: selectionCount)))
        })
        self.launcher = launcher
        quickWindow = makeQuickWindow(launcher: launcher)
        launcher.start()

        let authService = launcher.authService
        let dropSaver = MacDropSaver(
            transport: launcher.httpTransport,
            accessToken: { await authService.accessToken() },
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
    }

    func showQuick() {
        guard let quickWindow else { return }
        if let mole {
            let origin = MolePlacement.quickOrigin(
                moleFrame: mole.moleFrame,
                quickSize: quickWindow.frame.size,
                areas: NSScreen.screens.map(\.visibleFrame),
                gap: Self.quickGap
            )
            quickWindow.setFrameOrigin(origin)
        }
        NSApp.activate()
        quickWindow.makeKeyAndOrderFront(nil)
    }

    func toggleQuick() {
        guard let quickWindow else { return }
        if quickWindow.isVisible {
            quickWindow.orderOut(nil)
        } else {
            showQuick()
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
    /// core에 이미 저장한 링크 찾기 API가 없어 늘 확인 못 함이다. 그래도 묻는다(COM-003 규칙 5).
    func lookUpLink(_ link: String) async -> MoleLinkLookup { .unknown }

    func saveText(_ text: String) async -> MoleDropResult? {
        await dropSaver?.save([.text(text)])
    }

    func openQuick() { showQuick() }
}
