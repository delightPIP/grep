// 데스크톱 앱(Tauri, desktop/)과 두더지 페이지 사이의 연결부(#140).
// 앱이 띄운 창에서만 `window.__TAURI__`가 있다. 브라우저에서 열면 null이라 아무 일도 하지 않는다.

export type DesktopBridge = {
  /** 마우스를 누른 채로 창을 끌어 옮기기 시작한다. */
  startDragging(): void;
  /** 빠른 창을 연다(DSK-003). 앱에 `open-quick` 소식을 보낸다. */
  openQuick(): void;
  /** 빠른 창을 열거나 닫는다(DSK-003 규칙 1). 앱에 `toggle-quick` 소식을 보낸다. */
  toggleQuick(): void;
  /** 빠른 창을 닫는다(Esc, DSK-003 규칙 3). 앱에 `hide-quick` 소식을 보낸다. */
  hideQuick(): void;
  /** 두더지 화면이 소식을 들을 준비가 됐다. 앱이 미뤄 둔 소식(첫 실행 카드)을 이때 보낸다. `mole-ready` 소식. */
  ready(): void;
  /** 카드가 떴다(true)·닫혔다(false). 앱이 카드 자리에서 클릭을 받을지 정한다. `mole-card` 소식. */
  cardChanged(open: boolean): void;
  /** 앱이 보내는 소식(`clipboard-link`, `shortcut-failed`, `autostart-enabled`, `mole-hiding`, `mole-hiding-ended`, `mole-card-side`)을 듣는다. 듣기를 끝내는 함수를 준다. */
  listen(event: string, handler: (payload: unknown) => void): () => void;
};

type TauriGlobal = {
  window: { getCurrentWindow(): { startDragging(): Promise<void> } };
  event: {
    listen(event: string, handler: (event: { payload: unknown }) => void): Promise<() => void>;
    emit(event: string, payload?: unknown): Promise<void>;
  };
};

export function tauriDesktopBridge(): DesktopBridge | null {
  const tauri = (window as { __TAURI__?: TauriGlobal }).__TAURI__;
  if (!tauri) return null;
  return {
    startDragging: () => {
      void tauri.window.getCurrentWindow().startDragging();
    },
    openQuick: () => {
      void tauri.event.emit("open-quick");
    },
    toggleQuick: () => {
      void tauri.event.emit("toggle-quick");
    },
    hideQuick: () => {
      void tauri.event.emit("hide-quick");
    },
    ready: () => {
      void tauri.event.emit("mole-ready");
    },
    cardChanged: (open) => {
      void tauri.event.emit("mole-card", open);
    },
    listen: (event, handler) => {
      let stopped = false;
      let unlisten: (() => void) | null = null;
      void tauri.event.listen(event, ({ payload }) => handler(payload)).then((stop) => {
        if (stopped) stop();
        else unlisten = stop;
      });
      return () => {
        stopped = true;
        unlisten?.();
      };
    },
  };
}
