import AppKit
import Carbon.HIToolbox
import CoreGraphics

/// 빠른 창 값과 키 판단(DSK-003). Windows `lib.rs` `build_quick`, `quick-control.ts`와 같다.
public enum QuickWindow {
    /// 처음 크기(DSK-003 값).
    public static let size = CGSize(width: 420, height: 548)

    /// 이 키를 누르면 빠른 창을 닫는가(규칙 3). 한글 조합 중의 Esc는 조합 취소라 넘긴다.
    public static func closes(keyCode: UInt16, isComposing: Bool) -> Bool {
        keyCode == UInt16(kVK_Escape) && !isComposing
    }

    /// 빠른 창이 열려 있는 동안만 Dock과 ⌘Tab에 아이콘을 보인다(DSK-003 규칙 9, ADR-0022).
    /// Windows 빠른 창이 열려 있을 때만 작업 표시줄에 뜨는 것과 같다. 평소에는 메뉴 막대 앱이다.
    public static func activationPolicy(isOpen: Bool) -> NSApplication.ActivationPolicy {
        isOpen ? .regular : .accessory
    }
}
