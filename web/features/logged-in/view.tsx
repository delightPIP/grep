// 로그인 뒤 화면. 폭에 따라 사이드바·아이콘 레일·하단 탭으로 터미널·보관함·설정을 오간다(COM-011, MOB-001).
// 순수 뷰: 받은 상태만 그린다. 탭·폭·자세히 보기 칸은 뷰 상태이고, 세 화면은 늘 붙여 둬 폭·탭이 바뀌어도 상태가 남는다.
import { useEffect, useRef, useState } from "react";
import type { TerminalLine } from "../../support/view-state";
import { ErrorBoundary } from "../../ui/grep";
import { ArchiveScreen } from "../archive/archive";
import { ArchiveSidebar } from "../archive/archive-sections";
import type { ArchiveFilter, LoggedInState } from "../../support/view-state";
import { useLayout, type Tab } from "./layout";
import { Nav } from "./nav";
import { SettingsScreen, type ThemeChoice } from "../settings/settings";
import { TerminalScreen, type TerminalScreenProps } from "../terminal/terminal-screen";

export type { ThemeChoice } from "../settings/settings";

export type LoggedInViewProps = Omit<TerminalScreenProps, "selection"> &
  Omit<LoggedInState, "finishedDrops"> & {
    /**
     * 보관함·설정을 열었다, 보관함 구역을 골랐다, 보관함 `더 보기`(계약 `archiveOpen`·`archiveSelect`·`archiveMore`·`settingsOpen`).
     * shortcut: 선택 속성. 어댑터가 handle로 이으면(통합) 필수로 바꾼다.
     */
    onArchiveOpen?: () => void;
    onArchiveSelect?: (filter: ArchiveFilter) => void;
    /** 보관함 날짜를 골랐다. 걸린 날짜를 다시 누르면 null(계약 `archivePeriod`, #278). */
    onArchivePeriod?: (period: string | null) => void;
    onArchiveMore?: () => void;
    onArchiveThumbnailFailed?: () => void;
    onSettingsOpen?: () => void;
    /** 화면 버튼·칩에서 실행할 때 입력줄에 치던 글을 지우지 않는다(U16-A-12). */
    onSubmitPreservingInput?: (text: string) => void;
    /** COM-012 고른 테마. 없으면 시스템 따름. 저장은 `support/theme-store.ts`(M). */
    theme?: ThemeChoice;
    onThemeChange?: (theme: ThemeChoice) => void;
  };

/** 확인 줄이 떠 있다(답을 기다림). 하단 탭을 숨긴다(MOB-001 규칙 4). */
const CONFIRM_KINDS: ReadonlySet<TerminalLine["kind"]> = new Set([
  "handoffConfirm",
  "dropConfirm",
  "binEmptyConfirm",
  "signOutEverywhereConfirm",
  "bundleDeleteConfirm",
  "savedSearchDeleteConfirm",
  "disconnectConfirm",
]);

/** 화면 키보드가 올라오는 기기. 마우스 기기의 좁은 창은 입력줄에 늘 초점이 있으므로 탭을 숨기지 않는다. */
const isTouchDevice = () => typeof window.matchMedia === "function" && window.matchMedia("(pointer: coarse)").matches;

export function LoggedInView(props: LoggedInViewProps) {
  const {
    archive,
    settings,
    lines,
    openedDetail,
    input,
    selection,
    revising,
    theme = "system",
    onSubmit,
    onSubmitPreservingInput,
    onInputChange,
    onArchiveOpen,
    onArchiveSelect,
    onArchivePeriod,
    onArchiveMore,
    onArchiveThumbnailFailed,
    onSettingsOpen,
    onThemeChange,
  } = props;
  const layout = useLayout();
  // COM-011 규칙 6: 늘 터미널에서 시작한다.
  const [tab, setTab] = useState<Tab>("terminal");
  const [isTyping, setTyping] = useState(false);
  // 같은 탭을 다시 눌렀을 때 맨 아래·맨 위·처음으로 되돌리는 카운터(U8-B2-02).
  const [terminalReset, setTerminalReset] = useState(0);
  const [archiveReset, setArchiveReset] = useState(0);
  // 보관함·설정은 처음 열 때 붙이고, 그 뒤로는 떼지 않는다(보던 위치가 남게).
  const [opened, setOpened] = useState<ReadonlySet<Tab>>(() => new Set(["terminal"]));

  const terminalPane = useRef<HTMLDivElement>(null);
  const settingsPane = useRef<HTMLDivElement>(null);
  const shownTab = useRef(tab);
  // 터미널로 돌아오면 초점을 입력줄(고치기 칸이 열려 있으면 그 칸)로 옮긴다. 누른 탭 버튼에 남으면 붙여 넣기와 엔터가 입력줄에 닿지 않는다.
  // 화면 키보드가 올라오는 기기에서는 옮기지 않는다.
  useEffect(() => {
    const isBack = shownTab.current !== "terminal" && tab === "terminal";
    shownTab.current = tab;
    if (isBack && !isTouchDevice()) terminalPane.current?.querySelector<HTMLInputElement>(".gt-field-input, .gt-input-field")?.focus();
  }, [tab]);

  function show(next: Tab) {
    setTab(next);
    setOpened((prev) => (prev.has(next) ? prev : new Set([...prev, next])));
  }

  function select(next: Tab) {
    if (next === tab) {
      if (next === "terminal") setTerminalReset((count) => count + 1);
      if (next === "archive") setArchiveReset((count) => count + 1);
      if (next === "settings" && settingsPane.current) settingsPane.current.scrollTop = 0;
      return;
    }
    show(next);
    // 다른 기기에서 바뀐 자료가 보이게 들어올 때마다 첫 쪽을 새로 받는다(ARC-007 규칙 14, 앱과 같음).
    if (next === "archive") onArchiveOpen?.();
    if (next === "settings") onSettingsOpen?.();
  }

  function selectFilter(filter: ArchiveFilter) {
    show("archive");
    onArchiveSelect?.(filter);
  }

  function selectPeriod(period: string | null) {
    show("archive");
    onArchivePeriod?.(period);
  }

  // 다른 화면에서 실행한 명령이 치던 글을 지우지 않게 한다(COM-011 규칙 5, U16-A-12).
  function run(command: string) {
    if (onSubmitPreservingInput) {
      onSubmitPreservingInput(command);
      return;
    }
    onSubmit(command);
    if (input !== "") onInputChange(input);
  }

  function runInTerminal(command: string) {
    setTab("terminal");
    run(command);
  }

  function insertInTerminal(command: string) {
    setTab("terminal");
    onInputChange(command);
  }

  const lastLine = lines[lines.length - 1];
  const isAsking = lastLine !== undefined && CONFIRM_KINDS.has(lastLine.kind);

  // 설정의 `이 기기 로그아웃`: 확인 대기 중이면 먼저 취소한 뒤 로그아웃을 보낸다(U16-A-01).
  function signOutThisDevice() {
    setTab("terminal");
    if (isAsking) run("취소");
    run("로그아웃");
  }
  // MOB-001 규칙 4: 입력 중(화면 키보드)·확인 줄·고르기 중(선택 줄)·고치기 칸에는 하단 탭을 숨긴다.
  const hidesTabs = tab === "terminal" && (isTyping || isAsking || selection.length > 0 || Boolean(revising));
  const nav = (
    <Nav
      layout={layout}
      current={tab}
      onSelect={select}
      archiveSections={<ArchiveSidebar archive={archive} onSelect={selectFilter} />}
    />
  );

  return (
    <ErrorBoundary>
      <main className={`gt-screen gt-shell gt-shell-${layout}`}>
        {layout !== "tabs" && nav}
        <div className="gt-shell-content">
          <div
            ref={terminalPane}
            className="gt-pane"
            hidden={tab !== "terminal"}
            onFocus={(event) => setTyping(event.target instanceof HTMLInputElement && isTouchDevice())}
            onBlur={() => setTyping(false)}
          >
            <TerminalScreen {...props} scrollResetKey={terminalReset} />
          </div>
          {opened.has("archive") && (
            <div className="gt-pane" hidden={tab !== "archive"}>
              <ArchiveScreen
                layout={layout}
                archive={archive}
                lines={lines}
                openedDetail={openedDetail}
                selection={selection}
                onRun={run}
                onInsert={insertInTerminal}
                onRunInTerminal={runInTerminal}
                onSelect={selectFilter}
                onPeriod={selectPeriod}
                onMore={() => onArchiveMore?.()}
                onThumbnailFailed={() => onArchiveThumbnailFailed?.()}
                resetKey={archiveReset}
              />
            </div>
          )}
          {opened.has("settings") && (
            <div ref={settingsPane} className="gt-pane" hidden={tab !== "settings"}>
              <SettingsScreen
                settings={settings}
                theme={theme}
                onThemeChange={onThemeChange}
                onRun={runInTerminal}
                onRetry={() => onSettingsOpen?.()}
                onSignOutThisDevice={signOutThisDevice}
              />
            </div>
          )}
        </div>
        {layout === "tabs" && !hidesTabs && nav}
      </main>
    </ErrorBoundary>
  );
}
