import { type ComponentType, useEffect, useRef, useState } from "react";
import { type FeatureView, useChildScreen } from "../../support/channel-tree";
import { applyTheme, readTheme, saveTheme, type Theme } from "../../support/theme-store";
import type { DroppedFile } from "../../support/view-state";
import { DropReceiver, type RelayChannel } from "../desktop-mole/drop-relay";
import type { QuickStatus } from "../desktop-mole/quick-control";
import { LoggedInView, type LoggedInViewProps } from "./view";

/** 끌어다 놓은 파일을 쥐는 쪽(`support/browser-file-port.ts`). 코어에는 이름표·이름·크기만 간다. */
export type FileHolder = { hold(files: readonly File[]): DroppedFile[] };

/** W2 갈래(#99·#102)에서 추가되는 선택 콜백까지 포함해 어댑터에서 미리 잇는다. */
type ExtendedLoggedInViewProps = LoggedInViewProps & {
  onReviseSubmit?: (number: number, title: string, summary: string) => void;
  onReviseCancel?: () => void;
  onSamplesRequest?: () => void;
};

const ExtendedLoggedInView = LoggedInView as ComponentType<ExtendedLoggedInViewProps>;

export type TerminalViewDeps = {
  files: FileHolder;
  /** 있으면 두더지 창이 넘긴 파일·글을 터미널에 놓기·붙여넣기와 같은 코어 경로로 저장한다(DSK-002, ADR-0019). */
  dropChannel?: RelayChannel | null;
  /** 화면 상태가 올 때마다 자료 수·고른 수를 받는다(데스크톱 두더지 카드, DSK-001 규칙 9). */
  onStatus?: ((status: QuickStatus) => void) | null;
};

/**
 * 어댑터. 앱 채널의 터미널 화면과, 그 자리(`TerminalSlot`)에 놓인 보관함·설정 탭 화면을 순수 뷰 하나에 넘긴다.
 * Swift 짝: `FeatureTerminalWeb`·`FeatureArchiveWeb`·`FeatureSettingsWeb`, 탭 배치는 `GrepWebApp.swift`.
 */
export function terminalView({ files, dropChannel = null, onStatus = null }: TerminalViewDeps): FeatureView<"Terminal"> {
  return function TerminalChannelView({ screen }) {
    const archive = useChildScreen(screen.slots.archive, "Archive");
    const settings = useChildScreen(screen.slots.settings, "Settings");
    /** COM-012 고른 테마. 뷰 상태라 코어를 거치지 않는다. */
    const [theme, setTheme] = useState<Theme>(readTheme);
    const dispatchRef = useRef(screen.dispatch);
    dispatchRef.current = screen.dispatch;
    const dropReceiver = useRef<DropReceiver | null>(null);

    useEffect(() => {
      if (!dropChannel) return;
      dropReceiver.current = new DropReceiver(dropChannel, {
        files: (id, dropped) => dispatchRef.current({ kind: "relayedDrop", id, files: files.hold(dropped) }),
        text: (id, text) => dispatchRef.current({ kind: "relayedPaste", id, text }),
        command: (text) => dispatchRef.current({ kind: "submittedPreservingInput", text }),
      });
      return () => {
        dropReceiver.current?.stop();
        dropReceiver.current = null;
      };
    }, []);

    const state = screen.state;
    useEffect(() => {
      if (!state) return;
      dropReceiver.current?.onFinished(state.finishedDrops);
      // 자료 수를 아직 모르면(null) 알리지 않는다. 두더지 카드는 단축키만 보인다.
      if (state.itemCount !== null) onStatus?.({ itemCount: state.itemCount, selectionCount: state.selection.length });
    }, [state]);

    if (!state) return null;
    const dispatch = screen.dispatch;
    const changeTheme = (next: Theme) => {
      saveTheme(next);
      applyTheme(next);
      setTheme(next);
    };
    return (
      <section id="loggedIn">
        <ExtendedLoggedInView
          {...state}
          archive={archive?.state?.archive ?? null}
          settings={settings?.state?.settings ?? null}
          onInputChange={(text) => dispatch({ kind: "inputChanged", text })}
          onSubmit={(text) => dispatch({ kind: "submitted", text })}
          onSubmitPreservingInput={(text) => dispatch({ kind: "submittedPreservingInput", text })}
          onPaste={(text) => dispatch({ kind: "pasted", text })}
          onFilesDrop={(dropped) => dispatch({ kind: "filesDropped", files: files.hold(dropped) })}
          onMoreRequested={() => dispatch({ kind: "moreRequested" })}
          onReviseSubmit={(number, title, summary) => dispatch({ kind: "reviseSubmitted", number, title, summary })}
          onReviseCancel={() => dispatch({ kind: "reviseCancelled" })}
          onSamplesRequest={() => dispatch({ kind: "samplesRequested" })}
          onArchiveOpen={() => archive?.dispatch({ kind: "open" })}
          onArchiveSelect={(filter) => archive?.dispatch({ kind: "select", filter })}
          onArchivePeriod={(label) => archive?.dispatch({ kind: "selectPeriod", label })}
          onArchiveMore={() => archive?.dispatch({ kind: "more" })}
          onArchiveThumbnailFailed={() => archive?.dispatch({ kind: "thumbnailFailed" })}
          onSettingsOpen={() => settings?.dispatch({ kind: "open" })}
          theme={theme}
          onThemeChange={changeTheme}
        />
      </section>
    );
  };
}
