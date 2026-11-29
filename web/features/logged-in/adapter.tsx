import type { ComponentType } from "react";
import { type BridgedLoggedInState, flattenArchiveFilter, toLoggedInState } from "../../support/bridge-state";
import { ReactScreen } from "../../support/react-screen";
import type { LoggedInScreenHandle, LoggedInViewBridge } from "../../support/swift";
import { applyTheme, readTheme, saveTheme, type Theme } from "../../support/theme-store";
import { DropReceiver, type RelayChannel } from "../desktop-mole/drop-relay";
import type { QuickStatus } from "../desktop-mole/quick-control";
import type { DroppedFile } from "../../support/view-state";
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

/** 어댑터. Swift `LoggedInViewBridge`(Sources/GrepWeb/LoggedInBridge.swift)를 구현하고 값을 순수 뷰에 넘긴다. */
export class LoggedInAdapter implements LoggedInViewBridge {
  #screen = new ReactScreen<LoggedInScreenHandle>();
  #files: FileHolder;
  /** COM-012 고른 테마. 뷰 상태라 코어를 거치지 않는다. */
  #theme: Theme = readTheme();
  #lastState: BridgedLoggedInState | null = null;
  #dropChannel: RelayChannel | null;
  /** 데스크톱 두더지 창이 넘긴 것을 받는 쪽(DSK-002, ADR-0019). 화면이 붙은 뒤 만든다. */
  #dropReceiver: DropReceiver | null = null;

  #onStatus: ((status: QuickStatus) => void) | null;

  /**
   * [dropChannel]이 있으면 두더지 창이 넘긴 파일·글을 터미널에 놓기·붙여넣기와 같은 코어 경로로 저장한다.
   * [onStatus]는 화면 상태가 올 때마다 자료 수·고른 수를 받는다(데스크톱 두더지 카드, DSK-001 규칙 9).
   */
  constructor(files: FileHolder, dropChannel: RelayChannel | null = null, onStatus: ((status: QuickStatus) => void) | null = null) {
    this.#files = files;
    this.#dropChannel = dropChannel;
    this.#onStatus = onStatus;
  }

  mount(host: Element, handle: LoggedInScreenHandle): void {
    this.#screen.mount(host, handle);
    if (this.#dropChannel && !this.#dropReceiver) {
      this.#dropReceiver = new DropReceiver(this.#dropChannel, {
        files: (files) => handle.filesDropped(this.#files.hold(files)),
        text: (text) => handle.pasted(text),
      });
    }
  }

  render(state: BridgedLoggedInState): void {
    this.#lastState = state;
    const viewState = toLoggedInState(state);
    this.#dropReceiver?.onLines(viewState.lines);
    // 자료 수를 아직 모르면(null) 알리지 않는다. 두더지 카드는 단축키만 보인다.
    if (state.itemCount !== null) this.#onStatus?.({ itemCount: state.itemCount, selectionCount: state.selection.length });
    this.#screen.render((handle) => (
      <ExtendedLoggedInView
        {...viewState}
        onInputChange={(text) => handle.inputChanged(text)}
        onSubmit={(text) => handle.submitted(text)}
        onPaste={(text) => handle.pasted(text)}
        onFilesDrop={(files) => handle.filesDropped(this.#files.hold(files))}
        onMoreRequested={() => handle.moreRequested()}
        onReviseSubmit={(number, title, summary) => handle.reviseSubmitted(number, title, summary)}
        onReviseCancel={() => handle.reviseCancelled()}
        onSamplesRequest={() => handle.samplesRequested()}
        onArchiveOpen={() => handle.archiveOpen()}
        onArchiveSelect={(filter) => handle.archiveSelect(...flattenArchiveFilter(filter))}
        onArchivePeriod={(period) => handle.archivePeriod(period)}
        onArchiveMore={() => handle.archiveMore()}
        onSettingsOpen={() => handle.settingsOpen()}
        theme={this.#theme}
        onThemeChange={(theme) => this.#changeTheme(theme)}
      />
    ));
  }

  #changeTheme(theme: Theme): void {
    this.#theme = theme;
    saveTheme(theme);
    applyTheme(theme);
    if (this.#lastState) this.render(this.#lastState);
  }
}
