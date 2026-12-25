// 보관함 구역(ARC-007, 시안 10). 사이드바에는 묶음만, 자동 조건·저장한 찾기는 본문 첫 화면 버튼으로 둔다(#292).
// 들어간 화면은 머리 `‹ 보관함 / 조건 N건`과 날짜 더하기 칩 줄(#278)을 그린다. 순수 뷰다.
import { useState, type ReactNode } from "react";
import type { ArchiveFilter, ArchiveState, AutoGroup, AutoGroupEntry, SavedSearchEntry } from "../../support/view-state";

/** ARC-007 값의 낱말. 형식·날짜는 정책 값 그대로, 출처의 `direct`는 "직접 넣음". */
const FORMAT_LABEL: Record<string, string> = { link: "링크", text: "글", image: "이미지", file: "파일" };
const DATE_LABEL: Record<string, string> = { today: "오늘", week: "이번 주", month: "이번 달", earlier: "그 전" };
/** 태그 묶음 이름표는 ARC-004 `태그 (AI 추정)`. */
const GROUP_TITLE: Record<AutoGroup, string> = { format: "형식", source: "출처", date: "날짜", tag: "태그 (AI 추정)" };
const GROUP_ORDER: readonly AutoGroup[] = ["format", "source", "date", "tag"];

/**
 * 보관함 날짜 낱말(#278). 터미널 `찾기`·`최근`의 시점(F22)과 같은 말이고, 코어가 같은 해석기로 구간을 만든다.
 * 지난달보다 오래된 것은 그 앞 두 달을 `N월`로 보인다.
 */
export function periodChoices(now: Date = new Date()): string[] {
  const month = (back: number) => `${((now.getMonth() - back + 12) % 12) + 1}월`;
  return ["오늘", "어제", "이번주", "지난주", "이번달", "지난달", month(2), month(3)];
}

export function autoGroupLabel({ group, value }: Pick<AutoGroupEntry, "group" | "value">): string {
  if (group === "format") return FORMAT_LABEL[value] ?? value;
  if (group === "date") return DATE_LABEL[value] ?? value;
  if (group === "source") return value === "direct" ? "직접 넣음" : value;
  return `#${value}`;
}

/** 목록 머리 이름. shortcut: `전체`는 정책에 문구가 없어 AI 제안이다. PO 확인 때 바꾼다. */
function filterTitle(filter: ArchiveFilter): string {
  switch (filter.kind) {
    case "all":
      return "전체";
    case "auto":
      return `${GROUP_TITLE[filter.group]} · ${autoGroupLabel(filter)}`;
    case "bundle":
      return `묶음 ${filter.name}`;
    case "savedSearch":
      return `찾기 ${filter.query}`;
  }
}

/** 목록 머리 이름. 날짜가 걸려 있으면 뒤에 붙인다(#278). */
export function archiveTitle(filter: ArchiveFilter, period: string | null | undefined): string {
  const base = filterTitle(filter);
  if (!period) return base;
  return filter.kind === "all" ? period : `${base} · ${period}`;
}

/** 첫 화면인가. 아무 조건도 걸리지 않았을 때다. */
export function isArchiveHome(archive: ArchiveState): boolean {
  return archive.filter.kind === "all" && !archive.period;
}

/** 날짜를 겹쳐 걸 수 있는 조건(#278). 묶음·저장한 찾기는 코어가 날짜를 고르면 전체로 바꾸고, 날짜 묶음은 이미 날짜다. */
export function canAddPeriod(filter: ArchiveFilter): boolean {
  return filter.kind === "all" || (filter.kind === "auto" && filter.group !== "date");
}

/** 앞뒤 공백을 지우고 낱말 사이 공백을 하나로 줄인다(ARC-012 규칙 2). */
const spaceNormalized = (query: string) => query.trim().replace(/\s+/g, " ");

/** 이미 저장된 검색어면 그 저장한 찾기. 0건이라 구역에 없는 것도 찾는다(ARC-012 규칙 12). */
function savedSearchOf(archive: ArchiveState, query: string): SavedSearchEntry | undefined {
  return archive.savedSearches.find((entry) => spaceNormalized(entry.query) === spaceNormalized(query));
}

/** 걸린 조건의 건수. 서버 묶음 건수로 알 수 있을 때만(날짜가 겹치면 모른다). */
function knownCount(archive: ArchiveState): number | null {
  if (archive.period) return null;
  const filter = archive.filter;
  switch (filter.kind) {
    case "all":
      return null;
    case "auto":
      return archive.groups.find((entry) => entry.group === filter.group && entry.value === filter.value)?.count ?? null;
    case "bundle":
      return archive.bundles.find((entry) => entry.name === filter.name)?.count ?? null;
    case "savedSearch":
      return savedSearchOf(archive, filter.query)?.count ?? null;
  }
}

/** 자료 건수. 자료마다 형식이 하나라 형식 묶음 건수의 합이다(ARC-007 값). */
function totalCount(archive: ArchiveState): number {
  return archive.groups.filter((entry) => entry.group === "format").reduce((sum, entry) => sum + entry.count, 0);
}

function SectionEntry({ label, count, onClick }: { label: string; count: number; onClick: () => void }) {
  return (
    <li>
      <button type="button" className="gt-section-entry" aria-label={`${label} ${count}건`} onClick={onClick}>
        <span className="gt-section-name">{label}</span>
        <span className="gt-section-count">{count}</span>
      </button>
    </li>
  );
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="gt-section" role="group" aria-label={title}>
      <div className="gt-section-title">{title}</div>
      <ul className="gt-section-list">{children}</ul>
    </div>
  );
}

function BundleSection({ archive, onSelect }: { archive: ArchiveState; onSelect: (filter: ArchiveFilter) => void }) {
  return (
    <Section title="묶음">
      {archive.bundles.map((bundle) => (
        <SectionEntry
          key={bundle.name}
          label={bundle.name}
          count={bundle.count}
          onClick={() => onSelect({ kind: "bundle", name: bundle.name })}
        />
      ))}
    </Section>
  );
}

/** 넓은 폭 사이드바의 보관함 아래. 늘 있는 묶음만 둔다(시안 10 `WSidebar`). 0건 묶음도 보인다(ARC-003 규칙 9). */
export function ArchiveSidebar({ archive, onSelect }: { archive: ArchiveState | null | undefined; onSelect: (filter: ArchiveFilter) => void }) {
  if (!archive) return null;
  return (
    <div className="gt-sections">
      <BundleSection archive={archive} onSelect={onSelect} />
    </div>
  );
}

/** 보관함 찾기 칸. 엔터로 그 낱말의 `찾기` 결과를 보관함에 띄운다. */
function SearchBox({ onSearch }: { onSearch: (query: string) => void }) {
  const [text, setText] = useState("");
  return (
    <label className="gt-archive-search">
      <span>찾기</span>
      <input
        type="text"
        aria-label="보관함에서 찾기"
        placeholder="낱말 또는 #태그, 엔터"
        value={text}
        onChange={(event) => setText(event.target.value)}
        onKeyDown={(event) => {
          if (event.key !== "Enter" || event.nativeEvent.isComposing) return;
          const query = text.trim();
          if (query !== "") onSearch(query);
        }}
      />
    </label>
  );
}

type HomeProps = {
  archive: ArchiveState;
  onSelect: (filter: ArchiveFilter) => void;
  /** 찾기 칸에 검색어를 넣었다. */
  onSearch: (query: string) => void;
  /** 터미널로 옮겨 명령을 실행한다(`휴지통`). */
  onRunInTerminal: (command: string) => void;
};

/**
 * 보관함 첫 화면(시안 10 `Archive`). 머리(자료 건수·찾기 칸) 아래 구역 버튼. 차례는 묶음 → 저장한 찾기 → 형식·출처·날짜·태그.
 * 0건 저장한 찾기는 숨기고(ARC-012), 0건 자동 묶음은 서버가 뺀다(ARC-007 규칙 7).
 */
export function ArchiveHome({ archive, onSelect, onSearch, onRunInTerminal }: HomeProps) {
  const savedSearches = archive.savedSearches.filter((entry) => entry.count > 0);
  return (
    <>
      <div className="gt-archive-head">
        <b>보관함</b>
        <span className="gt-archive-count">{`자료 ${totalCount(archive)}`}</span>
        <SearchBox onSearch={onSearch} />
      </div>
      <div className="gt-sections gt-archive-home">
        <BundleSection archive={archive} onSelect={onSelect} />
        {savedSearches.length > 0 && (
          <Section title="저장한 찾기">
            {savedSearches.map((entry) => (
              <SectionEntry
                key={entry.query}
                label={entry.query}
                count={entry.count}
                onClick={() => onSelect({ kind: "savedSearch", query: entry.query })}
              />
            ))}
          </Section>
        )}
        {GROUP_ORDER.map((group) => {
          const entries = archive.groups.filter((entry) => entry.group === group && entry.count > 0);
          if (entries.length === 0) return null;
          return (
            <Section key={group} title={GROUP_TITLE[group]}>
              {entries.map((entry) => (
                <SectionEntry
                  key={entry.value}
                  label={autoGroupLabel(entry)}
                  count={entry.count}
                  onClick={() => onSelect({ kind: "auto", group, value: entry.value })}
                />
              ))}
            </Section>
          );
        })}
        {/* shortcut: 휴지통 건수는 보관함 상태에 없어 이름만 보인다. 건수가 계약에 생기면 붙인다. */}
        <button type="button" className="gt-chip gt-archive-bin" onClick={() => onRunInTerminal("휴지통")}>
          휴지통
        </button>
      </div>
      <div className="gt-archive-title">전체</div>
    </>
  );
}

/**
 * 날짜 더하기 칩 줄(#278). 날짜는 건수로 고르는 묶음이 아니라 걸린 조건에 덧붙이는 범위라 건수 없이 가로로 감긴다.
 * 걸린 날짜를 다시 누르면 푼다.
 */
function PeriodRow({ current, onPeriod }: { current: string | null | undefined; onPeriod: (period: string | null) => void }) {
  return (
    <div className="gt-period-chips" role="group" aria-label="날짜 더하기">
      <span className="gt-section-title">날짜 더하기</span>
      {periodChoices().map((label) => (
        <button
          key={label}
          type="button"
          className="gt-period-chip"
          aria-label={label}
          aria-current={current === label ? "true" : undefined}
          onClick={() => onPeriod(current === label ? null : label)}
        >
          {current === label ? `${label} ✕` : label}
        </button>
      ))}
    </div>
  );
}

type SavedSearchControlProps = {
  archive: ArchiveState;
  /** 찾기 칸에 넣어 보고 있는 검색어. 구역에서 연 것이면 null. */
  typedQuery: string | null;
  /** 터미널로 옮겨 명령을 실행한다(`찾아두기`). */
  onRunInTerminal: (command: string) => void;
};

/**
 * 찾기 결과 머리줄 끝(ARC-012 규칙 10·11). 저장하지 않은 검색어면 `이 찾기 저장`, 저장한 검색어를 찾기 칸으로 찾았으면
 * `저장한 찾기`라고만 쓰고, 구역에서 열었으면 `지우기`를 둔다. 지우기 확인은 터미널이 받는다(규칙 7).
 */
function SavedSearchControl({ archive, typedQuery, onRunInTerminal }: SavedSearchControlProps) {
  if (archive.filter.kind !== "savedSearch") return null;
  const { query } = archive.filter;
  if (!savedSearchOf(archive, query)) {
    return (
      <button type="button" className="gt-chip" onClick={() => onRunInTerminal(`찾아두기 ${query}`)}>
        이 찾기 저장
      </button>
    );
  }
  if (query === typedQuery) return <span className="gt-hint">저장한 찾기</span>;
  return (
    <button
      type="button"
      className="gt-chip"
      aria-label="저장한 찾기 지우기"
      onClick={() => onRunInTerminal(`찾아두기 ${query} 지우기`)}
    >
      지우기
    </button>
  );
}

type EnteredHeadProps = SavedSearchControlProps & {
  onSelect: (filter: ArchiveFilter) => void;
  onPeriod: (period: string | null) => void;
};

/** 들어간 화면 머리. `‹ 보관함`은 걸린 날짜와 조건을 모두 풀고 첫 화면으로 돌아간다. */
export function ArchiveEnteredHead({ archive, typedQuery, onSelect, onPeriod, onRunInTerminal }: EnteredHeadProps) {
  const count = knownCount(archive);
  function goHome() {
    // 날짜를 먼저 풀어야 코어가 전체로 바꿀 때 날짜를 남기지 않는다(전체는 날짜와 겹쳐 걸린다).
    if (archive.period) onPeriod(null);
    if (archive.filter.kind !== "all") onSelect({ kind: "all" });
  }
  return (
    <>
      <div className="gt-archive-head">
        <button type="button" className="gt-chip gt-back" onClick={goHome}>
          ‹ 보관함
        </button>
        <span className="gt-archive-sep" aria-hidden="true">
          /
        </span>
        <b className="gt-archive-title">{archiveTitle(archive.filter, archive.period)}</b>
        {count !== null && <span className="gt-archive-count">{`${count}건`}</span>}
        <SavedSearchControl archive={archive} typedQuery={typedQuery} onRunInTerminal={onRunInTerminal} />
      </div>
      {canAddPeriod(archive.filter) && <PeriodRow current={archive.period} onPeriod={onPeriod} />}
    </>
  );
}
