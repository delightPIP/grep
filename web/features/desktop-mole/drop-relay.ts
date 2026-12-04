// 두더지 창에 놓은 것을 빠른 창의 웹 앱(코어)에게 넘기고 저장 결과를 돌려받는다(DSK-002, ADR-0019).
// 두 창은 같은 출처라 BroadcastChannel로 File을 그대로 넘긴다. 저장은 터미널에 끌어 놓을 때와 같은 코어 경로다.
import type { SaveFailure, TerminalLine } from "../../support/view-state";

export const DROP_CHANNEL = "grep-desktop-drop";
/** 받는 쪽(로그인한 빠른 창)이 이 안에 받았다고 답하지 않으면 쓸 수 없다고 본다. */
const ACK_TIMEOUT_MS = 2500;
/** 결과 줄을 기다리는 최대 시간. 큰 파일 업로드를 생각해 넉넉히 둔다. */
const RESULT_TIMEOUT_MS = 30000;

export type DropItem = { kind: "files"; files: File[] } | { kind: "text"; text: string };
/** [alreadyNumbers]는 이미 저장된 자료 번호, [failures]는 실패한 것마다의 이유(DSK-002 카드 문구에 쓴다). */
export type DropResult =
  | {
      kind: "done";
      saved: number;
      already: number;
      inTrash: number;
      failed: number;
      alreadyNumbers: number[];
      failures: SaveFailure[];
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

const RESULT_KINDS = new Set(["saved", "alreadySaved", "inTrash", "saveFailed"]);

type Pending = { id: string; from: number; expected: number; timer: ReturnType<typeof setTimeout> };

/** 빠른 창 쪽. 받은 것을 코어에 넘기고, 그 뒤 터미널에 붙는 저장 결과 줄을 세어 답한다. */
export class DropReceiver {
  #lines: readonly TerminalLine[] = [];
  #pending: Pending[] = [];
  #unlisten: () => void;

  constructor(
    private readonly channel: RelayChannel,
    private readonly sink: { files(files: File[]): void; text(text: string): void },
  ) {
    this.#unlisten = channel.listen((message) => this.#receive(message as Request));
  }

  /** 터미널 화면이 내려갈 때 부른다. 더 받지 않고, 기다리던 답의 타이머를 멈춘다. */
  stop(): void {
    this.#unlisten();
    for (const pending of this.#pending) clearTimeout(pending.timer);
    this.#pending = [];
  }

  /** 코어가 새 화면 상태를 줄 때마다 부른다. */
  onLines(lines: readonly TerminalLine[]): void {
    this.#lines = lines;
    for (const pending of [...this.#pending]) {
      const result = this.#count(pending);
      if (result.saved + result.already + result.inTrash + result.failed >= pending.expected) this.#reply(pending, result);
    }
  }

  #receive(request: Request): void {
    if (request?.type !== "save") return;
    this.channel.post({ type: "ack", id: request.id } satisfies Ack);
    const expected = request.item.kind === "files" ? request.item.files.length : 1;
    const pending: Pending = {
      id: request.id,
      from: this.#lines.length,
      expected,
      timer: setTimeout(() => {
        const result = this.#count(pending);
        const counted = result.saved + result.already + result.inTrash + result.failed;
        // 결과 줄이 오지 않은 것은 응답 없음으로 센다.
        const missing = Math.max(0, expected - counted);
        const timedOut: SaveFailure[] = Array.from({ length: missing }, () => ({ kind: "timedOut" }));
        this.#reply(pending, { ...result, failed: result.failed + missing, failures: [...result.failures, ...timedOut] });
      }, RESULT_TIMEOUT_MS),
    };
    this.#pending.push(pending);
    if (request.item.kind === "files") this.sink.files(request.item.files);
    else this.sink.text(request.item.text);
  }

  #count(pending: Pending): Extract<DropResult, { kind: "done" }> {
    const lines = this.#lines.slice(pending.from).filter((line) => RESULT_KINDS.has(line.kind));
    const count = (kind: string) => lines.filter((line) => line.kind === kind).length;
    const alreadyNumbers = lines.flatMap((line) => (line.kind === "alreadySaved" ? [line.item.number] : []));
    const failures = lines.flatMap((line) => (line.kind === "saveFailed" ? [line.reason] : []));
    return {
      kind: "done",
      saved: count("saved"),
      already: count("alreadySaved"),
      inTrash: count("inTrash"),
      failed: count("saveFailed"),
      alreadyNumbers,
      failures,
    };
  }

  #reply(pending: Pending, result: DropResult): void {
    clearTimeout(pending.timer);
    this.#pending = this.#pending.filter((p) => p !== pending);
    this.channel.post({ type: "done", id: pending.id, result } satisfies Done);
  }
}
