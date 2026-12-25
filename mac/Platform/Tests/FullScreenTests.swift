import CoreGraphics
import GrepMacPlatform
import Testing

/// 앞 앱이 전체 화면인지 창 목록으로 판정한다(DSK-001 규칙 3). 좌표는 왼쪽 위가 원점이다.
struct FullScreenTests {
    private let front: pid_t = 100
    private let other: pid_t = 200
    private let plain = FullScreenDisplay(bounds: CGRect(x: 0, y: 0, width: 1440, height: 900), notchHeight: 0)
    private let notched = FullScreenDisplay(bounds: CGRect(x: 0, y: 0, width: 1512, height: 982), notchHeight: 32)
    private let second = FullScreenDisplay(bounds: CGRect(x: 1440, y: 0, width: 1920, height: 1080), notchHeight: 0)

    private func window(_ pid: pid_t, layer: Int = 0, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> OnScreenWindow {
        OnScreenWindow(ownerPID: pid, layer: layer, bounds: CGRect(x: x, y: y, width: width, height: height))
    }

    /// 메뉴 막대도 창 목록에 한 장으로 나온다.
    private func menuBar(width: CGFloat, height: CGFloat) -> OnScreenWindow {
        window(1, layer: FullScreen.menuBarLayer, 0, 0, width, height)
    }

    @Test func 앞앱창이화면을다덮을때_판정하면_전체화면인지() {
        // given
        let windows = [window(front, 0, 0, 1440, 900)]

        // when
        let result = FullScreen.isInFront(frontPID: front, windows: windows, displays: [plain])

        // then
        #expect(result)
    }

    @Test func 둘째화면을다덮을때_판정하면_전체화면인지() {
        // given: 발표·게임은 메뉴 막대보다 위 층에 뜬다
        let windows = [window(front, layer: 25, 1440, 0, 1920, 1080), menuBar(width: 1440, height: 30)]

        // when
        let result = FullScreen.isInFront(frontPID: front, windows: windows, displays: [plain, second])

        // then
        #expect(result)
    }

    @Test func 창을메뉴막대아래까지만키웠을때_판정하면_전체화면이아닌지() {
        // given
        let windows = [menuBar(width: 1440, height: 30), window(front, 0, 30, 1440, 870)]

        // when
        let result = FullScreen.isInFront(frontPID: front, windows: windows, displays: [plain])

        // then
        #expect(!result)
    }

    @Test func 뒤에있는앱이화면을다덮을때_판정하면_전체화면이아닌지() {
        // given: 규칙 3은 앞에 있는 앱만 본다
        let windows = [window(front, 100, 100, 600, 400), window(other, 1440, 0, 1920, 1080)]

        // when
        let result = FullScreen.isInFront(frontPID: front, windows: windows, displays: [plain, second])

        // then
        #expect(!result)
    }

    @Test func Finder바탕화면창이화면을다덮을때_판정하면_전체화면이아닌지() {
        // given: 바탕화면은 음수 층이다
        let windows = [window(front, layer: -2_147_483_603, 0, 0, 1440, 900)]

        // when
        let result = FullScreen.isInFront(frontPID: front, windows: windows, displays: [plain])

        // then
        #expect(!result)
    }

    @Test func 노치아래를다덮고메뉴막대가없을때_판정하면_전체화면인지() {
        // given: 노치가 있는 맥은 전체 화면 창이 카메라 자리 아래에서 시작한다
        let windows = [window(front, 0, 32, 1512, 950)]

        // when
        let result = FullScreen.isInFront(frontPID: front, windows: windows, displays: [notched])

        // then
        #expect(result)
    }

    @Test func 노치아래를다덮어도메뉴막대가있을때_판정하면_전체화면이아닌지() {
        // given: Dock을 숨기고 창을 가득 키운 경우
        let windows = [menuBar(width: 1512, height: 32), window(front, 0, 32, 1512, 950)]

        // when
        let result = FullScreen.isInFront(frontPID: front, windows: windows, displays: [notched])

        // then
        #expect(!result)
    }

    @Test func 앞앱을모를때_판정하면_전체화면이아닌지() {
        // given
        let windows = [window(other, 0, 0, 1440, 900)]

        // when
        let result = FullScreen.isInFront(frontPID: nil, windows: windows, displays: [plain])

        // then
        #expect(!result)
    }
}
