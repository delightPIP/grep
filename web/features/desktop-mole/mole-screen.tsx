// 데스크톱 상주 두더지 창의 화면(DSK-001·002, COM-003, #140). 데스크톱 앱이 이 페이지(`/mole.html`)를 작은 창에 띄운다.
// 판단(어떤 카드를 몇 초, 링크를 물을지, 놓기 결과 문구)은 core가 하고 이 화면은 통로([brain])로 소식을 보내고 받은 카드를 그린다(ADR-0020).
// core가 시키는 일(담기 저장, 빠른 창 열기)은 앱 권한·저장 통로가 있는 이 화면이 한다.
// 두더지 그림·동작은 웹 `Burrow` 한 벌이다. 통로가 없으면(브라우저에서 연 경우) 카드 없이 두더지만 움직인다.
import { useEffect, useRef, useState, type DragEvent, type MouseEvent } from "react";
import { Burrow, type MoleAction } from "../../ui/burrow";
import type { DesktopBridge } from "./desktop-bridge";
import { MAX_DROP_ITEMS, type DropItem, type DropResult } from "./drop-relay";
import type { MoleBrain, MoleCardView, MoleEffect, MoleEventMessage } from "./mole-brain";

/**
 * 놓은 것을 코어에 넘길 꼴로. 링크는 첫 줄만, 글은 그대로 붙여넣기처럼 넘긴다.
 * 파일은 앞 20개만 넘긴다(DSK-002 규칙 13). [skipped]는 넘기지 않은 나머지 수다.
 */
function dropItem(data: DataTransfer): { item: DropItem; skipped: number } {
  if (data.files.length > 0) {
    const files = [...data.files].slice(0, MAX_DROP_ITEMS);
    return { item: { kind: "files", files }, skipped: data.files.length - files.length };
  }
  const link = data.getData("text/uri-list");
  return { item: { kind: "text", text: link ? link.split("\n")[0] : data.getData("text/plain") }, skipped: 0 };
}

/** 저장 결과를 core 소식으로. 받는 쪽(로그인한 빠른 창)이 없으면 `dropUnavailable`. */
function resultEvent(result: DropResult, skipped: number): MoleEventMessage {
  if (result.kind === "unavailable") return { type: "dropUnavailable" };
  const { saved, already, inTrash, alreadyNumbers, inTrashNumbers, failures, failedFileNames } = result;
  const event: MoleEventMessage = { type: "dropFinished", saved, already, inTrash, alreadyNumbers, inTrashNumbers, failures, failedFileNames };
  return skipped > 0 ? { ...event, skipped } : event;
}

function CardText({ card }: { card: MoleCardView }) {
  return (
    <>
      <strong>{card.title}</strong>
      {card.detail.map((line) => (
        <span key={line}>{line}</span>
      ))}
    </>
  );
}

export function MoleScreen({
  desktop = null,
  relay = null,
  brain = null,
}: {
  desktop?: DesktopBridge | null;
  /** 놓은 것·담을 링크를 빠른 창 코어로 넘겨 저장한다(drop-relay.ts). */
  relay?: ((item: DropItem) => Promise<DropResult>) | null;
  /** 두더지 판단 통로(mole-brain.ts). */
  brain?: MoleBrain | null;
}) {
  const [action, setAction] = useState<MoleAction>("idle");
  const [actionKey, setActionKey] = useState(0);
  const [card, setCard] = useState<MoleCardView | null>(null);
  /** 앱이 카드를 연 쪽. 창이 화면 왼쪽 가장자리에 붙으면 오른쪽이다(card.rs). */
  const [cardSide, setCardSide] = useState<"left" | "right">("left");
  const hasCard = card !== null;
  // 자식 요소를 지날 때도 dragenter·dragleave가 오므로 깊이로 진짜 들어오고 나감을 가린다.
  const depth = useRef(0);
  const shownCard = useRef<MoleCardView | null>(null);
  // 효과가 최신 통로·저장 통로를 쓰게 한다(듣기는 한 번만 건다).
  const deps = useRef({ brain, relay, desktop });
  deps.current = { brain, relay, desktop };

  function act(next: MoleAction) {
    setAction(next);
    setActionKey((key) => key + 1);
  }

  const send = (event: MoleEventMessage) => deps.current.brain?.send(event);

  /** 저장 통로로 넘기고 결과를 core에 알린다(놓기 DSK-002, 담기 COM-003 규칙 8). [skipped]는 상한을 넘어 넘기지 않은 수. */
  function save(item: DropItem, skipped = 0) {
    const save = deps.current.relay;
    if (!save) return;
    void save(item).then((result) => send(resultEvent(result, skipped)));
  }

  /** core가 시킨 일. */
  function run(effect: MoleEffect) {
    const app = deps.current.desktop;
    switch (effect.kind) {
      case "saveText":
        save({ kind: "text", text: effect.text });
        return;
      case "openQuick":
        app?.openQuick();
        return;
      case "revive":
        if (effect.numbers.length > 0) {
          void deps.current.relay?.({ kind: "command", text: `되살리기 ${effect.numbers.join(" ")}` });
        }
        app?.openQuick();
        return;
    }
  }

  useEffect(() => {
    if (!brain) return;
    return brain.listen((output) => {
      // 빠른 창 상태가 바뀔 때마다 지금 카드가 다시 온다. 같은 카드면 그대로 두어 닫을 시간과 실패 동작을 되풀이하지 않는다.
      // 카드에 마우스를 올리고 내리면 같은 카드가 닫을 시간만 바뀌어 온다(DSK-002 규칙 7). 그때는 시간을 새로 잰다.
      const previous = shownCard.current;
      const isNewCard = output.card?.id !== previous?.id;
      shownCard.current = output.card;
      if (isNewCard || output.card?.closeAfterMs !== previous?.closeAfterMs) setCard(output.card);
      if (isNewCard && output.card?.tone === "error") act("error");
      output.effects.forEach(run);
    });
    // run·save는 deps 참조로 최신 값을 쓴다.
  }, [brain]);

  // 카드에 적힌 시간이 지나면 core에 알린다. 그 사이 다른 카드가 오면 core가 예전 카드 것은 무시한다.
  useEffect(() => {
    if (!card || card.closeAfterMs === null) return;
    const timer = setTimeout(() => send({ type: "cardExpired", id: card.id }), card.closeAfterMs);
    return () => clearTimeout(timer);
  }, [card]);

  useEffect(() => {
    if (!desktop) return;
    const stops = [
      // 앱은 알림이 켜져 있고, 기록하지 않음 표시가 없고, 글 전체가 링크일 때만 보낸다(COM-003 규칙 1·3·4).
      desktop.listen("clipboard-link", (payload) => send({ type: "clipboardLink", link: String(payload) })),
      desktop.listen("shortcut-failed", (payload) => send({ type: "shortcutFailed", reason: String(payload) })),
      // 앱이 처음 실행에서만 보낸다.
      desktop.listen("autostart-enabled", () => send({ type: "autostartEnabled" })),
      // 앱이 카드를 보인 뒤 창을 숨긴다(lib.rs `hide_mole_for`).
      desktop.listen("mole-hiding", () => send({ type: "hiding" })),
      // 창을 숨기기 직전과 숨김을 풀 때 온다. 거두지 않으면 두더지가 다시 뜰 때 안내 카드가 남는다.
      desktop.listen("mole-hiding-ended", () => send({ type: "hidingEnded" })),
      desktop.listen("mole-card-side", (payload) => setCardSide(payload === "right" ? "right" : "left")),
    ];
    // 듣기를 건 뒤에 알려야 앱이 미뤄 둔 소식(첫 실행 카드)을 놓치지 않는다.
    desktop.ready();
    return () => stops.forEach((stop) => stop());
  }, [desktop]);

  // 창은 두더지 + 카드 자리 크기로 고정이다. 카드가 떠 있는 동안만 앱이 카드 자리에서도 클릭을 받는다(card.rs).
  useEffect(() => {
    desktop?.cardChanged(hasCard);
  }, [desktop, hasCard]);

  /** 두더지(누르면 찌르기)만 빼고 어디를 눌러도 창을 끌어 옮긴다(DSK-001 규칙 4). */
  function onMouseDown(event: MouseEvent) {
    if (!desktop || event.button !== 0) return;
    if ((event.target as Element).closest("button")) return;
    desktop.startDragging();
  }

  function onDragEnter(event: DragEvent) {
    event.preventDefault();
    depth.current += 1;
    if (depth.current > 1) return;
    send({ type: "dragEntered" });
    act("dragover");
  }

  function onDragLeave() {
    depth.current = Math.max(0, depth.current - 1);
    if (depth.current > 0) return;
    send({ type: "dragLeft" });
    act("idle");
  }

  function onDrop(event: DragEvent) {
    event.preventDefault();
    depth.current = 0;
    act("save");
    if (!relay) return;
    send({ type: "dropSaving" });
    const { item, skipped } = dropItem(event.dataTransfer);
    save(item, skipped);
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
          <div
            className="gt-desktop-mole-card"
            data-tone={card.tone}
            role="status"
            onMouseEnter={() => send({ type: "cardHover", entering: true })}
            onMouseLeave={() => send({ type: "cardHover", entering: false })}
          >
            {card.pressOpensQuick ? (
              // 누르면 그렙 열기. 버튼이라 창 끌기를 시작하지 않는다(onMouseDown).
              <button type="button" className="gt-desktop-mole-card-press" onClick={() => send({ type: "cardPressed", id: card.id })}>
                <CardText card={card} />
              </button>
            ) : (
              <CardText card={card} />
            )}
            {card.buttons.length > 0 && (
              <div className="gt-desktop-mole-card-actions">
                {card.buttons.map((label, index) => (
                  <button
                    key={label}
                    type="button"
                    className="gt-desktop-mole-card-action"
                    onClick={() => send({ type: "cardButtonPressed", id: card.id, index })}
                  >
                    {label}
                  </button>
                ))}
              </div>
            )}
          </div>
        )}
      </div>
      {/* 두더지를 누르면 찌르기 동작과 함께 빠른 창을 열고 닫는다(DSK-003 규칙 1). */}
      <div
        className="gt-desktop-mole-burrow"
        data-dragging={action === "dragover" ? "true" : undefined}
        onMouseEnter={() => send({ type: "hover", entering: true })}
        onMouseLeave={() => send({ type: "hover", entering: false })}
        onClick={(event) => {
          if ((event.target as Element).closest("button")) desktop?.toggleQuick();
        }}
      >
        <Burrow action={action} actionKey={actionKey} size={48} start={0.5} />
      </div>
    </main>
  );
}
