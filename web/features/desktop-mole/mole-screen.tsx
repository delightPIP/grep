// 데스크톱 상주 두더지 창의 화면(DSK-001·002, COM-003, #140). 데스크톱 앱이 이 페이지(`/mole.html`)를 작은 창에 띄운다.
// 빠른 창과 같은 출처라 로그인 세션을 같이 쓴다. 두더지 그림·동작은 웹 `Burrow` 한 벌이다.
// 소식은 두더지 위에 잠깐 뜨는 카드로 보인다(시안 D1·D3·D10·D11).
// 놓은 것은 [relay]로 빠른 창 코어에 넘겨 저장한다(drop-relay.ts). relay가 없으면(브라우저에서 연 경우) 받은 것만 보인다.
// shortcut: 복사한 것 담기와 자료 수는 아직 없다. COM-003·DSK-001 규칙 9 구현 때 붙인다.
import { useEffect, useRef, useState, type DragEvent, type MouseEvent } from "react";
import { Burrow, type MoleAction } from "../../ui/burrow";
import type { DesktopBridge } from "./desktop-bridge";
import type { DropItem, DropResult } from "./drop-relay";

/** DSK-002 로그 카드 3초. */
const DROP_CARD_MS = 3000;
/** COM-003 `담기?` 8초. 오류 카드도 같은 시간 둔다. */
const PROMPT_CARD_MS = 8000;

type Card = { tone: "info" | "ok" | "error"; title: string; detail?: string; action?: { label: string; run?: () => void } };

/** 끌어 오는 중에는 내용을 읽을 수 없고 형식(types)만 보인다(DSK-002 규칙 2). */
function kindOf(types: readonly string[]): string {
  if (types.includes("Files")) return "파일";
  if (types.includes("text/uri-list")) return "링크";
  if (types.includes("text/plain")) return "글";
  return "모르는 형식";
}

function dropCard(data: DataTransfer): Card {
  if (data.files.length > 0) {
    const names = [...data.files].map((file) => file.name).join(", ");
    return { tone: "ok", title: `✓ 받음 ${data.files.length}건`, detail: `파일: ${names}` };
  }
  const link = data.getData("text/uri-list");
  if (link) return { tone: "ok", title: "✓ 받음 1건", detail: `링크: ${link.split("\n")[0]}` };
  return { tone: "ok", title: "✓ 받음 1건", detail: `글: ${data.getData("text/plain").slice(0, 40)}` };
}

/** 놓은 것을 코어에 넘길 꼴로. 링크는 첫 줄만, 글은 그대로 붙여넣기처럼 넘긴다. */
function dropItem(data: DataTransfer): DropItem {
  if (data.files.length > 0) return { kind: "files", files: [...data.files] };
  const link = data.getData("text/uri-list");
  return { kind: "text", text: link ? link.split("\n")[0] : data.getData("text/plain") };
}

/** ✗가 있으면 저절로 닫지 않는다(DSK-002 규칙 8). */
function resultCard(result: Extract<DropResult, { kind: "done" }>): Card {
  const extra = [
    result.already > 0 ? `이미 저장됨 ${result.already}` : null,
    result.inTrash > 0 ? `휴지통에 있음 ${result.inTrash}` : null,
  ].filter(Boolean);
  if (result.failed > 0) {
    const detail = [result.saved > 0 ? `저장됨 ${result.saved}` : null, ...extra, "이유는 빠른 창에서"].filter(Boolean).join(" · ");
    return { tone: "error", title: `✗ 저장 안 됨 ${result.failed}건`, detail, action: { label: "닫기" } };
  }
  return { tone: "ok", title: `✓ 저장됨 ${result.saved}건`, detail: extra.length > 0 ? extra.join(" · ") : undefined };
}

/** 비밀번호 관리자처럼 기록하지 않음 표시가 붙은 복사는 묻지 않는다(COM-003 규칙 4). */
function isExcluded(payload: unknown): boolean {
  return typeof payload === "object" && payload !== null && (payload as { excluded?: unknown }).excluded === true;
}

export function MoleScreen({
  desktop = null,
  relay = null,
}: {
  desktop?: DesktopBridge | null;
  relay?: ((item: DropItem) => Promise<DropResult>) | null;
}) {
  const [action, setAction] = useState<MoleAction>("idle");
  const [actionKey, setActionKey] = useState(0);
  const [card, setCard] = useState<Card | null>(null);
  // 자식 요소를 지날 때도 dragenter·dragleave가 오므로 깊이로 진짜 들어오고 나감을 가린다.
  const depth = useRef(0);
  const closeTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  function act(next: MoleAction) {
    setAction(next);
    setActionKey((key) => key + 1);
  }

  /** 카드를 띄운다. [ms]가 있으면 그 뒤 닫고, 없으면 다른 카드가 오거나 닫을 때까지 둔다. */
  function show(next: Card | null, ms?: number) {
    if (closeTimer.current) clearTimeout(closeTimer.current);
    closeTimer.current = ms ? setTimeout(() => setCard(null), ms) : null;
    setCard(next);
  }

  useEffect(() => {
    if (!desktop) return;
    const stops = [
      desktop.listen("clipboard-changed", (payload) => {
        if (!isExcluded(payload)) show({ tone: "info", title: "복사한 것 담기?", action: { label: "담기" } }, PROMPT_CARD_MS);
      }),
      desktop.listen("shortcut-failed", (payload) =>
        show({ tone: "error", title: "✗ 단축키를 쓰지 못함", detail: String(payload) }, PROMPT_CARD_MS),
      ),
    ];
    return () => stops.forEach((stop) => stop());
  }, [desktop]);

  useEffect(() => () => {
    if (closeTimer.current) clearTimeout(closeTimer.current);
  }, []);

  /** 두더지(누르면 찌르기)만 빼고 어디를 눌러도 창을 끌어 옮긴다(DSK-001 규칙 4). */
  function onMouseDown(event: MouseEvent) {
    if (!desktop || event.button !== 0) return;
    if ((event.target as Element).closest("button")) return;
    desktop.startDragging();
  }

  /** 다른 소식 카드가 떠 있으면 그대로 둔다. */
  function onHover(entering: boolean) {
    if (entering && !card) show({ tone: "info", title: "Ctrl+Shift+G 빠른 창" });
    if (!entering && card?.title === "Ctrl+Shift+G 빠른 창") show(null);
  }

  function onDragEnter(event: DragEvent) {
    event.preventDefault();
    depth.current += 1;
    if (depth.current > 1) return;
    show({ tone: "info", title: `놓으면 저장: ${kindOf([...event.dataTransfer.types])}` });
    act("dragover");
  }

  function onDragLeave() {
    depth.current = Math.max(0, depth.current - 1);
    if (depth.current > 0) return;
    show(null);
    act("idle");
  }

  function onDrop(event: DragEvent) {
    event.preventDefault();
    depth.current = 0;
    act("save");
    if (!relay) {
      show(dropCard(event.dataTransfer), DROP_CARD_MS);
      return;
    }
    show({ tone: "info", title: "저장 중…" });
    void relay(dropItem(event.dataTransfer)).then((result) => {
      if (result.kind === "unavailable") {
        show({
          tone: "error",
          title: "✗ 저장 안 됨: 로그인 안 됨",
          action: { label: "빠른 창 열기", run: () => desktop?.openQuick() },
        });
        act("error");
        return;
      }
      const next = resultCard(result);
      show(next, next.tone === "error" ? undefined : DROP_CARD_MS);
      if (next.tone === "error") act("error");
    });
  }

  return (
    <main
      className="gt-desktop-mole"
      onMouseDown={onMouseDown}
      onDragEnter={onDragEnter}
      onDragOver={(event) => event.preventDefault()}
      onDragLeave={onDragLeave}
      onDrop={onDrop}
    >
      <div className="gt-desktop-mole-card-slot">
        {card && (
          <div className="gt-desktop-mole-card" data-tone={card.tone} role="status">
            <strong>{card.title}</strong>
            {card.detail && <span>{card.detail}</span>}
            {card.action && (
              <button
                type="button"
                className="gt-desktop-mole-card-action"
                onClick={() => {
                  card.action?.run?.();
                  show(null);
                }}
              >
                {card.action.label}
              </button>
            )}
          </div>
        )}
      </div>
      {/* 두더지를 누르면 찌르기 동작과 함께 빠른 창을 열고 닫는다(DSK-003 규칙 1). */}
      <div
        onMouseEnter={() => onHover(true)}
        onMouseLeave={() => onHover(false)}
        onClick={(event) => {
          if ((event.target as Element).closest("button")) desktop?.toggleQuick();
        }}
      >
        <Burrow action={action} actionKey={actionKey} size={48} start={0.5} />
      </div>
    </main>
  );
}
