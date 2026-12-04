// 코어 `HistoryStore`의 브라우저 처리. 코어가 앱 채널로 부른다(ADR-0024). 터미널 기록을 localStorage 한 칸에 둔다(COM-009).
// 본문은 코어가 만든 JSON 글이라 해석하지 않는다. 같은 기기의 창·탭은 한 칸을 같이 쓰고, 마지막에 쓴 것이 남는다.
import type { HistoryRecord, HistoryStoreShell } from "./generated/view-state";

export const HISTORY_KEY = "grep.terminal-history.v1";

function isRecord(value: unknown): value is HistoryRecord {
  if (typeof value !== "object" || value === null) return false;
  const { subject, payload } = value as Record<string, unknown>;
  return typeof subject === "string" && typeof payload === "string";
}

/** 저장소를 못 쓰는 브라우저(용량 초과, 사생활 보호 설정)에서도 터미널은 돌아야 한다. 기록만 남지 않는다.
 * 읽지 못하면 기록이 없는 것(null)으로, 쓰지 못하면 `unavailable`로 답한다. */
function warn(action: string, error: unknown): void {
  console.warn(`터미널 기록 ${action} 실패`, error);
}

function read(): HistoryRecord | null {
  try {
    const stored = localStorage.getItem(HISTORY_KEY);
    if (stored === null) return null;
    const value: unknown = JSON.parse(stored);
    return isRecord(value) ? { subject: value.subject, payload: value.payload } : null;
  } catch (error) {
    warn("읽기", error);
    return null;
  }
}

function write(action: string, change: () => void) {
  try {
    change();
    return { kind: "success" } as const;
  } catch (error) {
    warn(action, error);
    return { kind: "failure", error: { kind: "unavailable" } } as const;
  }
}

export const localHistoryStore: HistoryStoreShell = {
  async load() {
    return { kind: "success", value: read() };
  },
  async save(record) {
    return write("남기기", () => localStorage.setItem(HISTORY_KEY, JSON.stringify(record)));
  },
  async clear() {
    return write("지우기", () => localStorage.removeItem(HISTORY_KEY));
  },
};
