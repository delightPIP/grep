// 보관함 이미지 격자와 선택 바(시안 10, #292). 동작은 있던 명령(`열기`·`고르기`·`넘기기`·`묶음`·`고르기 비우기`)으로만 알린다.
import { useState } from "react";
import type { ItemRef, ItemSummary } from "../../support/view-state";
import { pickWords } from "../terminal/format/pick-word";

type GridProps = {
  items: ItemSummary[];
  selected: ReadonlySet<number>;
  /** 칸을 눌러 자세히 보기를 연다(`열기 N`). */
  onOpen: (number: number) => void;
  /** 화면을 옮기지 않고 명령을 실행한다(`고르기 N`·`고르기 빼기 N`). */
  onRun: (command: string) => void;
  /** 썸네일 주소가 만료되어 못 받았을 때 목록을 한 번 다시 받는다(U16-A-14). */
  onThumbnailError?: () => void;
};

/**
 * 칸 그림. 목록의 `previewUrl`(서명 URL, #305)을 보이는 칸에서만 불러온다.
 * 주소가 없거나 못 불러오면(만료, 브라우저가 못 그리는 HEIC) 자리표시로 바꾸고 한 번 다시 받는다(U16-A-14).
 */
function Thumb({ item, onError }: { item: ItemSummary; onError?: () => void }) {
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  if (item.previewUrl === null || item.previewUrl === failedUrl) {
    return (
      <div className="gt-image-thumb" aria-hidden="true">
        이미지
      </div>
    );
  }
  const url = item.previewUrl;
  return (
    <img
      className="gt-image-thumb"
      src={url}
      alt={`${item.title} 미리보기`}
      loading="lazy"
      onError={() => {
        setFailedUrl(url);
        onError?.();
      }}
    />
  );
}

function imageStatusLabel(item: ItemSummary): string | null {
  if (item.status === "received" || item.status === "processing") return "· 요약 생성 중";
  if (item.status === "blocked") return "! 본문 못 가져옴";
  if (item.status === "failed") return "! 요약 못 만듦";
  return null;
}

/** 형식 이미지 묶음의 격자. 칸 제목을 누르면 열고, 체크하면 고른다(ARC-011 규칙 13과 같은 명령). */
export function ImageGrid({ items, selected, onOpen, onRun, onThumbnailError }: GridProps) {
  return (
    <ul className="gt-image-grid" aria-label="이미지 격자">
      {items.map((item) => {
        const isPicked = selected.has(item.number);
        const statusLabel = imageStatusLabel(item);
        const tags = item.tags.slice(0, 3);
        return (
          <li key={item.number} className="gt-image-cell" aria-current={isPicked ? "true" : undefined}>
            <Thumb item={item} onError={onThumbnailError} />
            <input
              type="checkbox"
              className="gt-image-check"
              aria-label={`고르기 ${item.number}`}
              checked={isPicked}
              onChange={() => onRun(isPicked ? `고르기 빼기 ${item.number}` : `고르기 ${item.number}`)}
            />
            <button type="button" className="gt-image-title" aria-label={item.title} onClick={() => onOpen(item.number)}>
              <b className="gt-image-number">{item.number}</b> {item.title}
            </button>
            {statusLabel && <span className={item.status === "blocked" || item.status === "failed" ? "gt-warn" : "gt-hint"}>{statusLabel}</span>}
            {tags.length > 0 && <span className="gt-row-tags">{tags.map((tag) => `#${tag}`).join(" ")}</span>}
          </li>
        );
      })}
    </ul>
  );
}

type BarProps = {
  selection: ItemRef[];
  /** 터미널로 옮겨 실행한다(`넘기기`, 결과 줄이 터미널에 남는다). */
  onRunInTerminal: (command: string) => void;
  /** 터미널 입력줄에 찍는다(`묶음 `, 이름은 사용자가 친다). */
  onInsert: (command: string) => void;
  /** 화면을 옮기지 않고 실행한다(`고르기 비우기`). */
  onRun: (command: string) => void;
};

/** 고른 자료가 있으면 아래에 뜨는 선택 바. 낱말은 터미널 선택 줄과 같다(ARC-003 규칙 14). */
export function SelectionBar({ selection, onRunInTerminal, onInsert, onRun }: BarProps) {
  if (selection.length === 0) return null;
  return (
    <section className="gt-selection-bar" aria-label="선택 바">
      <b>{`선택 ${selection.length}`}</b>
      <span className="gt-selection-words">{pickWords(selection)}</span>
      <button type="button" className="gt-chip" onClick={() => onRunInTerminal("넘기기")}>
        넘기기
      </button>
      <button type="button" className="gt-chip" onClick={() => onInsert("묶음 ")}>
        묶음 _
      </button>
      <button type="button" className="gt-chip" onClick={() => onRun("고르기 비우기")}>
        모두 해제
      </button>
    </section>
  );
}
