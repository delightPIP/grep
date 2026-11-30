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
}
