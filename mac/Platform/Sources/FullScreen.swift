import AppKit

/// 화면에 보이는 창 한 장. 좌표는 왼쪽 위가 원점이다(`CGWindowListCopyWindowInfo`).
public struct OnScreenWindow: Equatable, Sendable {
    public let ownerPID: pid_t
    public let layer: Int
    public let bounds: CGRect

    public init(ownerPID: pid_t, layer: Int, bounds: CGRect) {
        self.ownerPID = ownerPID
        self.layer = layer
        self.bounds = bounds
    }
}

/// 전체 화면인지 볼 화면 한 대. 좌표는 왼쪽 위가 원점이다(`CGDisplayBounds`).
public struct FullScreenDisplay: Equatable, Sendable {
    public let bounds: CGRect
    /// 카메라 자리(노치) 높이. 없으면 0.
    public let notchHeight: CGFloat

    public init(bounds: CGRect, notchHeight: CGFloat) {
        self.bounds = bounds
        self.notchHeight = notchHeight
    }

    var areaBelowNotch: CGRect {
        CGRect(x: bounds.minX, y: bounds.minY + notchHeight, width: bounds.width, height: bounds.height - notchHeight)
    }
}

/// 앞에 있는 앱이 전체 화면인지 판정한다.
/// `NSApp.currentSystemPresentationOptions`는 다른 앱의 기본 전체 화면을 알려 주지 않아(macOS 27.0.1에서 확인) 창 목록으로 본다.
public enum FullScreen {
    public static let menuBarLayer = Int(CGWindowLevelForKey(.mainMenuWindow))

    /// 지금 화면에서 판정한다. 창 제목은 읽지 않아 화면 기록 권한이 필요 없다.
    @MainActor
    public static func isInFront() -> Bool {
        isInFront(
            frontPID: NSWorkspace.shared.frontmostApplication?.processIdentifier,
            windows: onScreenWindows(),
            displays: NSScreen.screens.compactMap(display)
        )
    }

    /// 앞 앱의 창 하나가 화면 한 대를 다 덮으면 전체 화면이다. 바탕화면(음수 층)은 세지 않는다.
    /// shortcut: 메뉴 막대와 Dock을 늘 숨기는 사용자가 창을 가득 키워도 전체 화면으로 본다. 불편하다는 의견이 오면 손쉬운 사용 권한(`AXFullScreen`)을 검토한다.
    public static func isInFront(frontPID: pid_t?, windows: [OnScreenWindow], displays: [FullScreenDisplay]) -> Bool {
        guard let frontPID else { return false }
        let front = windows.filter { $0.ownerPID == frontPID && $0.layer >= 0 }
        return displays.contains { display in
            if front.contains(where: { $0.bounds.contains(display.bounds) }) { return true }
            // 노치가 있으면 전체 화면 창이 카메라 자리 아래에서 시작해, 가득 키운 창과 크기가 같을 수 있다. 메뉴 막대가 없을 때만 전체 화면이다.
            guard display.notchHeight > 0, !showsMenuBar(windows, on: display) else { return false }
            return front.contains { $0.bounds.contains(display.areaBelowNotch) }
        }
    }

    private static func showsMenuBar(_ windows: [OnScreenWindow], on display: FullScreenDisplay) -> Bool {
        windows.contains { $0.layer == menuBarLayer && $0.bounds.intersects(display.bounds) }
    }

    private static func onScreenWindows() -> [OnScreenWindow] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { info in
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return OnScreenWindow(ownerPID: pid, layer: layer, bounds: rect)
        }
    }

    @MainActor
    private static func display(_ screen: NSScreen) -> FullScreenDisplay? {
        guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { return nil }
        return FullScreenDisplay(bounds: CGDisplayBounds(id), notchHeight: screen.safeAreaInsets.top)
    }
}
