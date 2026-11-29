// 데스크톱 상주 두더지 창의 화면(DSK-001·002, COM-003, #140). 데스크톱 앱이 이 페이지(`/mole.html`)를 작은 창에 띄운다.
// 빠른 창과 같은 출처라 로그인 세션을 같이 쓴다. 두더지 그림·동작은 웹 `Burrow` 한 벌이다.
// 소식은 두더지 옆(보통 왼쪽)에 잠깐 뜨는 카드로 보인다(시안 D1·D3·D10·D11).
// 놓은 것은 [relay]로 빠른 창 코어에 넘겨 저장한다(drop-relay.ts). relay가 없으면(브라우저에서 연 경우) 받은 것만 보인다.
// shortcut: 복사한 것 담기와 자료 수는 아직 없다. COM-003·DSK-001 규칙 9 구현 때 붙인다.
import { useEffect, useRef, useState, type DragEvent, type MouseEvent } from "react";
import { Burrow, type MoleAction } from "../../ui/burrow";
import type { DesktopBridge } from "./desktop-bridge";
import type { DropItem, DropResult } from "./drop-relay";
import type { LinkLookup } from "./link-lookup";
import type { ControlMessage, QuickStatus } from "./quick-control";

/** DSK-002 로그 카드 3초. */
const DROP_CARD_MS = 3000;
/** COM-003 `담기?` 8초. 오류 카드도 같은 시간 둔다. */
const PROMPT_CARD_MS = 8000;

/** [hover]는 마우스를 올렸을 때 뜬 카드다. 내릴 때 그 카드만 닫는다. */
type Card = { tone: "info" | "ok" | "error"; title: string; detail?: string | readonly string[]; action?: { label: string; run?: () => void }; hover?: true };

/** DSK-001 사용자 문구: 마우스를 올림. 빠른 창이 자료 수를 알리기 전(로그인 전)에는 첫 줄을 뺀다. */
const HOVER_HINT = ["누르기 열기 · Ctrl Shift G", "끌어다 놓기 저장"] as const;
/** DSK-001 사용자 문구: 첫 실행(규칙 8), 1시간 숨김(규칙 11). */
const AUTOSTART_CARD: Card = { tone: "info", title: "컴퓨터 켤 때 시작함", detail: "트레이 메뉴에서 끌 수 있다", action: { label: "닫기" } };
const HIDING_CARD: Card = { tone: "info", title: "· 두더지 숨김  1시간 뒤 다시 뜸", detail: "  숨긴 동안에도 Ctrl+Shift+G로 빠른 창" };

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

export function MoleScreen({
  desktop = null,
  relay = null,
  control = null,
  lookupLink = null,
}: {
  desktop?: DesktopBridge | null;
  relay?: ((item: DropItem) => Promise<DropResult>) | null;
  /** 빠른 창 웹 앱이 보내는 소식(자료 수·고른 수). quick-control.ts */
  control?: { listen(listener: (message: unknown) => void): () => void } | null;
  /** 이미 저장한 링크 찾기(COM-003 규칙 5). 없거나 확인을 못 하면 묻는다. link-lookup.ts */
  lookupLink?: LinkLookup | null;
}) {
  const [action, setAction] = useState<MoleAction>("idle");
  const [actionKey, setActionKey] = useState(0);
  const [card, setCard] = useState<Card | null>(null);
  /** 앱이 카드를 연 쪽. 두더지가 화면 왼쪽 끝이면 오른쪽에 연다(card.rs). */
  const [cardSide, setCardSide] = useState<"left" | "right">("left");
  const hasCard = card !== null;
  // 자식 요소를 지날 때도 dragenter·dragleave가 오므로 깊이로 진짜 들어오고 나감을 가린다.
  const depth = useRef(0);
  const closeTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const [status, setStatus] = useState<QuickStatus | null>(null);
  /** 이번 실행에서 이미 물은 링크. 무시했거나 그냥 사라진 링크는 다시 묻지 않는다(COM-003 규칙 6, 메모리에만 둔다). */
  const askedLinks = useRef(new Set<string>());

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
      // 앱은 알림이 켜져 있고, 기록하지 않음 표시가 없고, 글 전체가 링크일 때만 보낸다(COM-003 규칙 1·3·4).
      desktop.listen("clipboard-link", (payload) => {
        const link = String(payload);
        if (askedLinks.current.has(link)) return;
        askedLinks.current.add(link);
        const ask = () =>
          show({ tone: "info", title: "복사한 링크 담기?", detail: link, action: { label: "담기", run: () => save({ kind: "text", text: link }) } }, PROMPT_CARD_MS);
        // 이미 저장한 링크면 묻지 않는다(규칙 5). 찾기가 없거나 확인을 못 하면 묻는다.
        if (!lookupLink) return ask();
        void lookupLink(link).then((found) => {
          if (found !== "saved") ask();
        });
      }),
      desktop.listen("shortcut-failed", (payload) =>
        show({ tone: "error", title: "✗ 단축키를 쓰지 못함", detail: String(payload) }, PROMPT_CARD_MS),
      ),
      // 닫기를 누를 때까지 둔다. 앱이 처음 실행에서만 보낸다.
      desktop.listen("autostart-enabled", () => show(AUTOSTART_CARD)),
      // 앱이 카드를 보인 뒤 창을 숨긴다(lib.rs `hide_mole_for`).
      desktop.listen("mole-hiding", () => show(HIDING_CARD)),
      desktop.listen("mole-card-side", (payload) => setCardSide(payload === "right" ? "right" : "left")),
    ];
    // 듣기를 건 뒤에 알려야 앱이 미뤄 둔 소식(첫 실행 카드)을 놓치지 않는다.
    desktop.ready();
    return () => stops.forEach((stop) => stop());
  }, [desktop, lookupLink]);

  // 평소 창은 두더지만큼이다. 카드가 뜨고 닫힐 때 앱이 창을 옆으로 넓히고 줄인다(DSK-001 값).
  useEffect(() => {
    desktop?.cardChanged(hasCard);
  }, [desktop, hasCard]);

  useEffect(() => {
    if (!control) return;
    return control.listen((message) => {
      const next = message as ControlMessage;
      if (next?.type === "status") setStatus({ itemCount: next.itemCount, selectionCount: next.selectionCount });
    });
  }, [control]);

  useEffect(() => () => {
    if (closeTimer.current) clearTimeout(closeTimer.current);
  }, []);

  /** 두더지(누르면 찌르기)만 빼고 어디를 눌러도 창을 끌어 옮긴다(DSK-001 규칙 4). */
  function onMouseDown(event: MouseEvent) {
    if (!desktop || event.button !== 0) return;
    if ((event.target as Element).closest("button")) return;
    desktop.startDragging();
  }

  /** 자료 수·선택 수·단축키 한 장(DSK-001 규칙 9). 빠른 창이 아직 알리지 않았으면(로그인 전) 단축키만. 다른 소식 카드가 떠 있으면 그대로 둔다. */
  function onHover(entering: boolean) {
    if (entering && !card) {
      show(
        status
          ? { tone: "info", title: `그렙  자료 ${status.itemCount} · 선택 ${status.selectionCount}`, detail: HOVER_HINT, hover: true }
          : { tone: "info", title: HOVER_HINT[0], detail: HOVER_HINT[1], hover: true },
      );
    }
    if (!entering && card?.hover) show(null);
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
    save(dropItem(event.dataTransfer));
  }

  /** 빠른 창 코어로 넘겨 저장하고 결과 카드를 띄운다(놓기 DSK-002, 복사한 링크 담기 COM-003 규칙 8). */
  function save(item: DropItem) {
    if (!relay) return;
    show({ tone: "info", title: "저장 중…" });
    void relay(item).then((result) => {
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
      data-card-side={cardSide}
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
            {(typeof card.detail === "string" ? [card.detail] : (card.detail ?? [])).map((line) => (
              <span key={line}>{line}</span>
            ))}
            {card.action && (
              <button
                type="button"
                className="gt-desktop-mole-card-action"
                onClick={() => {
                  const run = card.action?.run;
                  show(null);
                  run?.();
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
        className="gt-desktop-mole-burrow"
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
