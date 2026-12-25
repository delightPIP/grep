// 두더지 창에 놓은 것을 빠른 창의 웹 앱(코어)에게 넘기고 저장 결과를 돌려받는다(DSK-002, ADR-0019).
// 두 창은 같은 출처라 BroadcastChannel로 File을 그대로 넘긴다. 저장과 결과 합치기는 코어가 한다(#336).
import type { FinishedDrop, SaveFailure } from "../../support/view-state";

export const DROP_CHANNEL = "grep-desktop-drop";
/** 받는 쪽(로그인한 빠른 창)이 이 안에 받았다고 답하지 않으면 쓸 수 없다고 본다. */
const ACK_TIMEOUT_MS = 2500;
/**
 * 놓은 것 하나마다 코어 결과를 기다리는 시간(DSK-002 값 `결과 대기`). 코어는 하나씩 차례로 저장하고,
 * 파일 하나에 길게는 80초(올릴 주소 10초, 올리기 60초, 자료 만들기 10초)를 쓴다. 그보다 길어야 저장 중에 끊기지 않는다.
 */
const RESULT_TIMEOUT_PER_ITEM_MS = 90_000;
/** DSK-002 값 `한 번에 놓는 항목 수`. core `MoleLogic.maxDropItems`와 같다. */
export const MAX_DROP_ITEMS = 20;

export type DropItem =
  | { kind: "files"; files: File[] }
  | { kind: "text"; text: string }
  | { kind: "command"; text: string };
/** [alreadyNumbers]는 이미 저장된 자료 번호, [failures]는 실패한 것마다의 이유(DSK-002 카드 문구에 쓴다). */
export type DropResult =
  | {
      kind: "done";
      saved: number;
      already: number;
      inTrash: number;
      failed: number;
      alreadyNumbers: number[];
      inTrashNumbers?: number[];
      failures: SaveFailure[];
      failedFileNames?: string[];
    }
  | { kind: "unavailable" };

/** BroadcastChannel의 필요한 부분. 테스트는 짝 채널로 바꾼다. */
export type RelayChannel = { post(message: unknown): void; listen(listener: (message: unknown) => void): () => void };

type Request = { type: "save"; id: string; item: DropItem };
type Ack = { type: "ack"; id: string };
type Done = { type: "done"; id: string; result: DropResult };

export function broadcastRelayChannel(): RelayChannel {
  const channel = new BroadcastChannel(DROP_CHANNEL);
  return {
    post: (message) => channel.postMessage(message),
    listen: (listener) => {
      const handler = (event: MessageEvent) => listener(event.data);
      channel.addEventListener("message", handler);
      return () => channel.removeEventListener("message", handler);
    },
  };
}

/** 두더지 쪽. 받는 쪽이 받았다고 답하면 결과를 기다리고, 답이 없으면 `unavailable`이다. */
export function requestSave(channel: RelayChannel, item: DropItem): Promise<DropResult> {
  const id = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
  return new Promise((resolve) => {
    let acked = false;
    const finish = (result: DropResult) => {
      stop();
      clearTimeout(ackTimer);
      resolve(result);
    };
    const stop = channel.listen((message) => {
      const reply = message as Ack | Done;
      if (reply?.id !== id) return;
      if (reply.type === "ack") acked = true;
      if (reply.type === "done") finish(reply.result);
    });
    const ackTimer = setTimeout(() => {
      if (!acked) finish({ kind: "unavailable" });
    }, ACK_TIMEOUT_MS);
    channel.post({ type: "save", id, item } satisfies Request);
  });
}

type Pending = { id: string; expected: number; timer: ReturnType<typeof setTimeout> };

/** 코어가 합친 결과(`FinishedDrop`)를 두더지에 보낼 꼴로. 결과가 없으면 로그인이 없거나 끝났다. */
function dropResult(finished: FinishedDrop): DropResult {
  const tally = finished.result;
  if (!tally) return { kind: "unavailable" };
  return { kind: "done", ...tally, failed: tally.failures.length };
}

/**
 * 빠른 창 쪽. 받은 것을 [id]와 함께 코어에 넘기고(`relayedDrop`·`relayedPaste`),
 * 코어가 터미널 상태의 `finishedDrops`에 그 [id]의 결과를 내면 답한다.
 */
export class DropReceiver {
  #pending: Pending[] = [];
  #unlisten: () => void;

  constructor(
    private readonly channel: RelayChannel,
    private readonly sink: {
      files(id: string, files: File[]): void;
      text(id: string, text: string): void;
      command?(text: string): void;
    },
  ) {
    this.#unlisten = channel.listen((message) => this.#receive(message as Request));
  }

  /**
   * 터미널 화면이 내려갈 때 부른다. 더 받지 않고, 기다리던 요청에는 받을 수 없다고 답한다.
   * 답하지 않으면 두더지는 받았다는 답 뒤로 결과만 기다려 `저장 중` 카드에 걸린다.
   */
  stop(): void {
    this.#unlisten();
    for (const pending of [...this.#pending]) this.#reply(pending, { kind: "unavailable" });
  }

  /** 코어가 새 화면 상태를 줄 때마다 부른다. */
  onFinished(finished: readonly FinishedDrop[]): void {
    for (const pending of [...this.#pending]) {
      const found = finished.find((drop) => drop.id === pending.id);
      if (found) this.#reply(pending, dropResult(found));
    }
  }

  #receive(request: Request): void {
    if (request?.type !== "save") return;
    this.channel.post({ type: "ack", id: request.id } satisfies Ack);
    if (request.item.kind === "command") {
      this.sink.command?.(request.item.text);
      this.channel.post({
        type: "done",
        id: request.id,
        result: { kind: "done", saved: 0, already: 0, inTrash: 0, failed: 0, alreadyNumbers: [], failures: [] },
      } satisfies Done);
      return;
    }
    const expected = request.item.kind === "files" ? request.item.files.length : 1;
    const pending: Pending = {
      id: request.id,
      expected,
      // 코어가 답하지 않으면(빠른 창이 멈춤 등) 모두 응답 없음으로 센다.
      timer: setTimeout(() => {
        const failures: SaveFailure[] = Array.from({ length: expected }, () => ({ kind: "timedOut" }));
        this.#reply(pending, { kind: "done", saved: 0, already: 0, inTrash: 0, failed: expected, alreadyNumbers: [], failures });
      }, expected * RESULT_TIMEOUT_PER_ITEM_MS),
    };
    this.#pending.push(pending);
    if (request.item.kind === "files") this.sink.files(request.id, request.item.files);
    else this.sink.text(request.id, request.item.text);
  }

  #reply(pending: Pending, result: DropResult): void {
    clearTimeout(pending.timer);
    this.#pending = this.#pending.filter((p) => p !== pending);
    this.channel.post({ type: "done", id: pending.id, result } satisfies Done);
  }
}
