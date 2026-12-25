// 두더지 판단 통로(ADR-0020). 두더지 화면은 소식을 보내고 받은 카드를 그리기만 한다. 판단이 어디서 도는지는 모른다.
// 웹(Windows)에서는 늘 숨은 채 떠 있는 빠른 창의 core(`moleHandle`, Swift `FeatureDesktop`)가 판단하고 BroadcastChannel로 돌려준다.
// 두더지 창에 core Wasm을 또 싣지 않기 위해서다. 통로 구현만 바꾸면 판단을 다른 곳으로 옮길 수 있다.
import type { SaveFailure } from "../../support/view-state";
import type { RelayChannel } from "./drop-relay";
import type { QuickStatus } from "./quick-control";

export const MOLE_CHANNEL = "grep-desktop-mole";

/** core `MoleEvent(viewJSON:)`와 같은 모양. */
export type MoleEventMessage =
  | { type: "hover"; entering: boolean }
  | { type: "dragEntered" }
  | { type: "dragLeft" }
  | { type: "dropSaving" }
  | {
      type: "dropFinished";
      saved: number;
      already: number;
      inTrash: number;
      alreadyNumbers: number[];
      inTrashNumbers?: number[];
      failures: SaveFailure[];
      failedFileNames?: string[];
    }
  | { type: "dropUnavailable" }
  | { type: "clipboardLink"; link: string }
  | { type: "autostartEnabled" }
  | { type: "hiding" }
  | { type: "hidingEnded" }
  | { type: "shortcutFailed"; reason: string }
  | { type: "cardExpired"; id: number }
  | { type: "cardButtonPressed"; id: number; index: number }
  | { type: "cardPressed"; id: number }
  /** 카드 위에 마우스를 올렸다·내렸다. `hover`는 두더지 위다. */
  | { type: "cardHover"; entering: boolean };

/** core `MoleCard.viewJSON`. 버튼은 이름만 오고, 누르면 몇 번째인지를 돌려보낸다. */
export type MoleCardView = {
  id: number;
  tone: "info" | "ok" | "error";
  title: string;
  detail: string[];
  buttons: string[];
  pressOpensQuick: boolean;
  closeAfterMs: number | null;
};

/** core가 시키는 일. 앱 권한·저장 통로가 있는 두더지 창이 한다. 이미 저장한 링크 확인은 core가 끝낸다(#336). */
export type MoleEffect =
  | { kind: "saveText"; text: string }
  | { kind: "openQuick" }
  | { kind: "revive"; numbers: number[] };

/** core `MoleOutput.viewJSON`. */
export type MoleOutput = { card: MoleCardView | null; effects: MoleEffect[] };

type ToBrain = { type: "event"; event: MoleEventMessage } | { type: "hello" };
type FromBrain = { type: "output"; output: MoleOutput } | { type: "ready" };

/** 앱이 시작할 때 한 번만 보내는 소식. 빠른 창 core가 뜨기 전에 오면 뜰 때까지 쥐고 있는다(DSK-001 규칙 8, DSK-003 규칙 4). */
const KEPT_UNTIL_READY: ReadonlySet<MoleEventMessage["type"]> = new Set(["autostartEnabled", "shortcutFailed"]);

/** 두더지 화면이 아는 통로. */
export type MoleBrain = {
  send(event: MoleEventMessage): void;
  /** 처리 결과를 듣는다. 듣기를 끝내는 함수를 준다. */
  listen(listener: (output: MoleOutput) => void): () => void;
};

/**
 * 두더지 창 쪽 통로 구현: 빠른 창에 묻는다. 빠른 창 core가 아직 없으면 답이 오지 않아 카드가 뜨지 않는다.
 * 두더지 창은 Wasm이 없어 빠른 창 core보다 먼저 뜬다. 시작 소식만 core가 뜰 때까지 쥐고, 나머지(마우스 올림 등)는 그때의 일이라 그냥 보낸다.
 */
export function relayMoleBrain(channel: RelayChannel): MoleBrain {
  let hostReady = false;
  let kept: MoleEventMessage[] = [];
  const post = (event: MoleEventMessage) => channel.post({ type: "event", event } satisfies ToBrain);
  channel.listen((message) => {
    if ((message as FromBrain)?.type !== "ready") return;
    hostReady = true;
    const waiting = kept;
    kept = [];
    waiting.forEach(post);
  });
  // 빠른 창 core가 먼저 떠 있으면 그쪽 알림은 이미 지나갔다. 물어서 답을 받는다.
  channel.post({ type: "hello" } satisfies ToBrain);
  return {
    send: (event) => {
      if (!hostReady && KEPT_UNTIL_READY.has(event.type)) kept = [...kept, event];
      else post(event);
    },
    listen: (listener) =>
      channel.listen((message) => {
        const reply = message as FromBrain;
        if (reply?.type === "output") listener(reply.output);
      }),
  };
}

/** 빠른 창 쪽. 두더지 창이 보낸 소식을 core에 넘기고 결과를 돌려보낸다. [handle]은 Wasm `moleHandle`. */
export class MoleBrainHost {
  constructor(
    private readonly channel: RelayChannel,
    private readonly handle: (event: string) => string,
  ) {
    channel.listen((message) => {
      const request = message as ToBrain;
      if (request?.type === "event") this.#run(request.event);
      else if (request?.type === "hello") this.announce();
    });
  }

  /** core가 소식을 받을 수 있게 됐다고 두더지 창에 알린다. 두더지 창은 쥐고 있던 시작 소식을 이때 보낸다. */
  announce(): void {
    this.channel.post({ type: "ready" } satisfies FromBrain);
  }

  /** 빠른 창이 아는 자료 수·고른 수(DSK-001 규칙 9). 마우스 올림 카드 첫 줄에 쓴다. */
  statusChanged(status: QuickStatus): void {
    this.#run({ type: "status", ...status } as unknown as MoleEventMessage);
  }

  /** core가 나중에 끝낸 판단 결과(Wasm `moleConnect`로 받는다). 링크 확인 뒤 뜨는 `담기?` 카드가 여기로 온다. */
  deliver(output: string): void {
    this.#post(output);
  }

  #run(event: MoleEventMessage): void {
    this.#post(this.handle(JSON.stringify(event)));
  }

  #post(output: string): void {
    this.channel.post({ type: "output", output: JSON.parse(output) as MoleOutput } satisfies FromBrain);
  }
}

export function broadcastMoleChannel(): RelayChannel {
  const channel = new BroadcastChannel(MOLE_CHANNEL);
  return {
    post: (message) => channel.postMessage(message),
    listen: (listener) => {
      const handler = (event: MessageEvent) => listener(event.data);
      channel.addEventListener("message", handler);
      return () => channel.removeEventListener("message", handler);
    },
  };
}
