import AppKit

/// 메뉴 막대 메뉴(Windows 트레이와 같은 항목·순서, DSK-001 규칙 6~8, COM-003 규칙 1). 설정 창이 없어 체크 항목이 설정을 대신한다.
@MainActor
public final class StatusMenu: NSObject {
    public struct Actions {
        public let openQuick: () -> Void
        public let hideForAnHour: () -> Void
        public let showMole: () -> Void
        /// 바꾼 뒤의 값을 받아 적용하고, 실제로 적용된 값을 돌려준다.
        public let setAutostart: (Bool) -> Bool
        public let setClipboardLinks: (Bool) -> Void

        public init(
            openQuick: @escaping () -> Void,
            hideForAnHour: @escaping () -> Void,
            showMole: @escaping () -> Void,
            setAutostart: @escaping (Bool) -> Bool,
            setClipboardLinks: @escaping (Bool) -> Void
        ) {
            self.openQuick = openQuick
            self.hideForAnHour = hideForAnHour
            self.showMole = showMole
            self.setAutostart = setAutostart
            self.setClipboardLinks = setClipboardLinks
        }
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let actions: Actions
    private let autostartItem = NSMenuItem(title: "컴퓨터 켤 때 시작", action: #selector(toggleAutostart), keyEquivalent: "")
    private let linksItem = NSMenuItem(title: "복사한 링크 알림", action: #selector(toggleLinks), keyEquivalent: "")

    public init(actions: Actions, autostartOn: Bool, clipboardLinksOn: Bool) {
        self.actions = actions
        super.init()
        if let button = item.button {
            // 두더지 실루엣(앱 에셋 `MenuBarIcon`, `Scripts/make-app-icons.py`가 만든다). 에셋이 없는 테스트 실행에서는 시스템 기호로.
            let mole = NSImage(named: "MenuBarIcon")
            mole?.accessibilityDescription = "그렙"
            button.image = mole ?? NSImage(systemSymbolName: "tray.and.arrow.down", accessibilityDescription: "그렙")
            button.image?.isTemplate = true
            button.toolTip = "grep"
        }
        autostartItem.state = autostartOn ? .on : .off
        linksItem.state = clipboardLinksOn ? .on : .off
        let menu = NSMenu()
        menu.addItem(menuItem("빠른 창 열기", #selector(openQuick)))
        menu.addItem(menuItem("1시간 숨기기", #selector(hideForAnHour)))
        menu.addItem(menuItem("다시 보이기", #selector(showMole)))
        menu.addItem(.separator())
        for check in [autostartItem, linksItem] {
            check.target = self
            menu.addItem(check)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
    }

    private func menuItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func openQuick() { actions.openQuick() }
    @objc private func hideForAnHour() { actions.hideForAnHour() }
    @objc private func showMole() { actions.showMole() }

    @objc private func toggleAutostart() {
        let applied = actions.setAutostart(autostartItem.state != .on)
        autostartItem.state = applied ? .on : .off
    }

    @objc private func toggleLinks() {
        let on = linksItem.state != .on
        linksItem.state = on ? .on : .off
        actions.setClipboardLinks(on)
    }
}
