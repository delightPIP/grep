import CoreGraphics

/// 창 폭에 따른 배치(COM-011, 웹 `web/features/logged-in/layout.ts`와 같은 값).
/// 아이폰은 늘 600pt 미만이라 하단 탭이고, 맥 빠른 창(ADR-0021)과 iPad는 폭을 넓히면 레일·사이드바가 된다.
public enum LoggedInLayout: Equatable, Sendable {
    /// 600pt 미만: 하단 탭(MOB-001).
    case tabs
    /// 600pt 이상 1008pt 미만: 왼쪽 아이콘 레일. 자세히 보기는 새 화면.
    case rail
    /// 1008pt 이상: 왼쪽 사이드바. 자세히 보기는 목록 오른쪽 칸(ARC-011 규칙 8).
    case sidebar

    public static let railMinWidth: CGFloat = 600
    public static let sidebarMinWidth: CGFloat = 1008
    /// 웹 `.gt-rail`·`.gt-sidebar` 폭.
    public static let railWidth: CGFloat = 72
    public static let sidebarWidth: CGFloat = 240

    public static func forWidth(_ width: CGFloat) -> LoggedInLayout {
        if width >= sidebarMinWidth { return .sidebar }
        if width >= railMinWidth { return .rail }
        return .tabs
    }
}
