// 코어 `ClipboardPort`의 브라우저 처리. 코어가 앱 채널로 부른다(ADR-0024). 타입은 생성 인터페이스다.
import type { ClipboardPortShell } from "./generated/view-state";

/** 권한 거부, 보안 컨텍스트가 아니어서 `navigator.clipboard`가 없는 경우 모두 `클립보드 거부`다(COM-008). */
export const browserClipboard: ClipboardPortShell = {
  async copy(text) {
    try {
      await navigator.clipboard.writeText(text);
      return { kind: "success" };
    } catch {
      return { kind: "failure", error: { kind: "denied" } };
    }
  },
};
