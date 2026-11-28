// 데스크톱 빠른 창(웹 앱)에서 두더지 창으로 가는 소식: Esc 닫기(DSK-003 규칙 3), 자료 수·고른 수(DSK-001 규칙 9). ADR-0019.
// 빠른 창(웹 앱)에는 앱 권한을 주지 않으므로, 두더지 창에 BroadcastChannel로 알리고 두더지 창이 앱에 전한다.
// 고치기 칸 취소·자세히 보기 칸 닫기처럼 이미 처리한 Esc(preventDefault)는 넘기지 않는다.
// 브라우저에서는 받을 두더지 창이 없어 아무 일도 일어나지 않는다.

export const CONTROL_CHANNEL = "grep-desktop-control";

export type QuickStatus = { itemCount: number; selectionCount: number };
export type ControlMessage = { type: "hide-quick" } | ({ type: "status" } & QuickStatus);

/** window에서 들어 문서·요소의 Esc 처리가 끝난 뒤에 본다. 듣기를 끝내는 함수를 준다. */
export function listenQuickEscape(channel: { post(message: ControlMessage): void }): () => void {
  const onKeyDown = (event: KeyboardEvent) => {
    if (event.key !== "Escape" || event.defaultPrevented || event.isComposing) return;
    channel.post({ type: "hide-quick" });
  };
  window.addEventListener("keydown", onKeyDown);
  return () => window.removeEventListener("keydown", onKeyDown);
}

export function broadcastControlChannel(): { post(message: ControlMessage): void; listen(listener: (message: unknown) => void): () => void } {
  const channel = new BroadcastChannel(CONTROL_CHANNEL);
  return {
    post: (message) => channel.postMessage(message),
    listen: (listener) => {
      const handler = (event: MessageEvent) => listener(event.data);
      channel.addEventListener("message", handler);
      return () => channel.removeEventListener("message", handler);
    },
  };
}
