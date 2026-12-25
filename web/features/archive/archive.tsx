// 보관함 화면(#168, ARC-007·ARC-011, 시안 10·28, #292). 순수 뷰: archive 상태만 그리고 동작은 콜백·명령으로만 알린다.
// 자료 열기(`열기 N`)·고르기(`고르기 N`)는 있던 명령을 그대로 쓴다(계약).
import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import type { ArchiveFilter, ArchiveState, ItemDetail, ItemRef, TerminalLine } from "../../support/view-state";
import { Line } from "../../ui/grep";
import { ArchiveEnteredHead, ArchiveHome, isArchiveHome } from "./archive-sections";
import { ImageGrid, SelectionBar } from "./archive-selection";
import type { Layout } from "../logged-in/layout";
import { ItemDetailLines } from "../terminal/lines/detail";
import { OutputLine } from "../terminal/output-line";
import { ListRow } from "../terminal/lines/list";
import { ChipContext, MoreChip, Plain, type TerminalChips } from "../terminal/parts";

/**
 * 누른 자료의 자세히 보기. 코어가 처리 끝까지 새로 받아 주는 `openedDetail`이 그 자료면 그것을 그린다(ARC-011 규칙 9).
 * 그사이 다른 자료를 열었으면 그 번호의 마지막 출력 줄을 그린다.
 */
function latestDetail(openedDetail: ItemDetail | null, lines: TerminalLine[], number: number): ItemDetail | null {
  if (openedDetail?.item.number === number) return openedDetail;
  for (let index = lines.length - 1; index >= 0; index -= 1) {
    const line = lines[index];
    if (line.kind === "itemDetail" && line.detail.item.number === number) return line.detail;
  }
  return null;
}

/**
 * 마지막 `열기 <번호>`가 자세히 보기 없이 끝났으면 그 블록의 줄들(`✗ 없는 번호` 등). 아직 답이 없으면 빈 목록.
 * Android `openFailureLines`와 같은 규칙이다.
 */
const isOpenPrompt = (line: TerminalLine, number: number) => line.kind === "prompt" && line.text.trim() === `열기 ${number}`;

function openFailure(lines: TerminalLine[], number: number): TerminalLine[] {
  let asked = lines.length - 1;
  while (asked >= 0 && !isOpenPrompt(lines[asked], number)) asked -= 1;
  if (asked < 0) return [];
  const next = lines.findIndex((line, index) => index > asked && line.kind === "prompt");
  const block = lines.slice(asked + 1, next < 0 ? undefined : next);
  return block.some((line) => line.kind === "itemDetail") ? [] : block;
}

/** shortcut: `· 불러오는 중`·`✗ 불러오기 안 됨`·`다시 시도`는 iOS 보관함 탭 문구를 따랐다. 정책 문구가 생기면 바꾼다. */
function ListStatus({ archive, onRetry }: { archive: ArchiveState; onRetry: () => void }) {
  if (archive.status === "loading") return <Plain dim>· 불러오는 중</Plain>;
  if (archive.status === "error") {
    return (
      <Line tone="error">
        {"불러오기 안 됨  "}
        <button type="button" className="gt-chip" onClick={onRetry}>
          다시 시도
        </button>
      </Line>
    );
  }
  if (archive.items.length === 0) return <Line tone="info">자료 0건</Line>;
  return null;
}

/**
 * [onClose]가 있으면 `닫기` 칩을 보인다(넓은 폭). [onEscape]는 Esc로 닫기다. 좁은 폭은 새 화면이라 뒤로 가기지만 버튼 이름은 같은 `닫기`다(규칙 14).
 */
function DetailPane({
  detail,
  failure,
  backButton,
  onClose,
  onEscape,
}: {
  detail: ItemDetail | null;
  /** 자세히 보기가 없을 때 대신 보일 실패 줄. 비어 있으면 `· 여는 중`. */
  failure: TerminalLine[];
  backButton?: ReactNode;
  onClose?: () => void;
  onEscape?: () => void;
}) {
  const pane = useRef<HTMLElement>(null);
  // ARC-011 규칙 14: 칸은 `닫기`나 Esc로 닫는다. 화면에서만 닫고 명령은 남기지 않는다.
  useEffect(() => {
    if (!onEscape) return;
    const closeOnEscape = (event: KeyboardEvent) => {
      if (event.key !== "Escape") return;
      // 보관함은 탭을 옮겨도 숨기기만 한다. 숨은 칸이 받으면 보이는 화면의 Esc(빠른 창 닫기)를 가로챈다.
      if (pane.current?.closest("[hidden]")) return;
      // 처리했다고 표시해 데스크톱 빠른 창이 같은 Esc로 창까지 닫지 않게 한다(DSK-003 규칙 3).
      event.preventDefault();
      onEscape();
    };
    document.addEventListener("keydown", closeOnEscape);
    return () => document.removeEventListener("keydown", closeOnEscape);
  }, [onEscape]);
  return (
    <section ref={pane} className="gt-detail-pane" aria-label="자세히 보기 칸">
      {backButton}
      {onClose && (
        <button type="button" className="gt-chip gt-detail-close" onClick={onClose}>
          닫기
        </button>
      )}
      {detail !== null && <ItemDetailLines key={detail.item.number} detail={detail} />}
      {detail === null && failure.length === 0 && <Plain dim>· 여는 중</Plain>}
      {detail === null &&
        failure.map((line, index) => <OutputLine key={index} line={line} failed={false} savedInBlock={false} />)}
    </section>
  );
}

export type ArchiveScreenProps = {
  layout: Layout;
  archive: ArchiveState | null | undefined;
  lines: TerminalLine[];
  /** 코어가 마지막으로 연 자료의 자세히 보기. 처리 중이면 끝날 때까지 새로 온다. */
  openedDetail: ItemDetail | null;
  selection: ItemRef[];
  /** 명령을 화면을 옮기지 않고 실행한다(`열기 N`·`고르기 N`). */
  onRun: (command: string) => void;
  /** 명령을 터미널 입력줄에 찍고 터미널로 옮긴다(자세히 보기의 동작, ARC-011 규칙 10). */
  onInsert: (command: string) => void;
  /** 터미널로 옮겨 명령을 실행한다(`휴지통`·`넘기기`·`찾아두기`). */
  onRunInTerminal: (command: string) => void;
  onSelect: (filter: ArchiveFilter) => void;
  onPeriod: (period: string | null) => void;
  onMore: () => void;
  /** 썸네일 주소가 만료되어 못 받았을 때 목록을 한 번 다시 받는다(U16-A-14). */
  onThumbnailFailed?: () => void;
  /** 같은 탭을 다시 눌렀을 때 맨 위·자세히 닫기로 되돌린다(U8-B2-02). */
  resetKey?: number;
};

const isImageFilter = (archive: ArchiveState) =>
  archive.filter.kind === "auto" && archive.filter.group === "format" && archive.filter.value === "image";

export function ArchiveScreen({
  layout,
  archive,
  lines,
  openedDetail,
  selection,
  onRun,
  onInsert,
  onRunInTerminal,
  onSelect,
  onPeriod,
  onMore,
  onThumbnailFailed,
  resetKey,
}: ArchiveScreenProps) {
  const [opened, setOpened] = useState<number | null>(null);
  // 찾기 칸에 넣은 검색어. 코어 거르기는 구역에서 연 저장한 찾기와 같아서 머리줄을 가르려면 뷰가 기억한다(ARC-012 규칙 10·11).
  const [typedQuery, setTypedQuery] = useState<string | null>(null);
  const listRef = useRef<HTMLElement>(null);
  useEffect(() => {
    if (!resetKey) return;
    setOpened(null);
    if (listRef.current) listRef.current.scrollTop = 0;
  }, [resetKey]);
  const selected = new Set(selection.map((ref) => ref.number));
  // 목록: 제목은 `열기 N`으로 열고, 번호는 `고르기 N`을 바로 실행한다(ARC-011 규칙 4). 입력줄이 없는 화면이라 찍지 않고 실행한다.
  const listChips: TerminalChips = {
    insert: (command) => {
      const open = /^열기 (\d+)$/.exec(command);
      if (open) setOpened(Number(open[1]));
      onRun(command);
    },
    selected,
  };
  const detailChips: TerminalChips = { insert: onInsert, selected };
  function selectSection(filter: ArchiveFilter) {
    setTypedQuery(null);
    onSelect(filter);
  }
  function search(query: string) {
    setTypedQuery(query);
    onSelect({ kind: "savedSearch", query });
  }
  const isWide = layout === "sidebar";
  const closeDetail = useCallback(() => setOpened(null), []);
  const detail = opened === null ? null : latestDetail(openedDetail, lines, opened);
  const failure = opened === null || detail !== null ? [] : openFailure(lines, opened);

  if (!isWide && opened !== null) {
    const back = (
      <button type="button" className="gt-chip gt-back" onClick={() => setOpened(null)}>
        닫기
      </button>
    );
    return (
      <ChipContext.Provider value={detailChips}>
        <DetailPane detail={detail} failure={failure} backButton={back} onEscape={closeDetail} />
      </ChipContext.Provider>
    );
  }

  return (
    <div className={isWide ? "gt-archive gt-archive-wide" : "gt-archive"}>
      <section ref={listRef} className="gt-archive-list" aria-label="보관함">
        {archive ? (
          <>
            {isArchiveHome(archive) ? (
              <ArchiveHome archive={archive} onSelect={selectSection} onSearch={search} onRunInTerminal={onRunInTerminal} />
            ) : (
              <ArchiveEnteredHead
                archive={archive}
                typedQuery={typedQuery}
                onSelect={onSelect}
                onPeriod={onPeriod}
                onRunInTerminal={onRunInTerminal}
              />
            )}
            {isImageFilter(archive) ? (
              <ImageGrid
                items={archive.items}
                selected={selected}
                onOpen={(number) => listChips.insert(`열기 ${number}`)}
                onRun={onRun}
                onThumbnailError={onThumbnailFailed}
              />
            ) : (
              <ChipContext.Provider value={listChips}>
                {archive.items.map((item) => (
                  <ListRow key={item.number} item={item} />
                ))}
              </ChipContext.Provider>
            )}
            <ListStatus archive={archive} onRetry={archive.items.length > 0 ? onMore : () => onSelect(archive.filter)} />
            {archive.pickError && (
              <Line tone="error">
                {"고르기 안 됨 · "}
                <button type="button" className="gt-chip" onClick={() => onRun(archive.pickError!)}>
                  다시
                </button>
              </Line>
            )}
            {archive.hasMore && archive.status === "idle" && <MoreChip onMoreRequested={onMore} />}
          </>
        ) : (
          <Plain dim>· 불러오는 중</Plain>
        )}
        <SelectionBar selection={selection} onRunInTerminal={onRunInTerminal} onInsert={onInsert} onRun={onRun} />
      </section>
      {isWide && opened !== null && (
        <ChipContext.Provider value={detailChips}>
          <DetailPane detail={detail} failure={failure} onClose={closeDetail} onEscape={closeDetail} />
        </ChipContext.Provider>
      )}
    </div>
  );
}
