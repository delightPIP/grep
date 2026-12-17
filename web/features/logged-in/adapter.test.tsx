import { act } from "react";
import { createRoot } from "react-dom/client";
import { afterEach, describe, expect, it, vi } from "vitest";
import { ChannelTree } from "../../support/channel-tree";
import { createChannelStore } from "../../support/generated/view-state";
import type { DroppedFile, TerminalLine, TerminalViewState } from "../../support/view-state";
import type { RelayChannel } from "../desktop-mole/drop-relay";
import { terminalView } from "./adapter";

/** 두더지 창 쪽에서 보낸 것처럼 메시지를 넣고, 어댑터가 보낸 답을 모은다. */
function relayChannel() {
  const listeners = new Set<(message: unknown) => void>();
  const sent: unknown[] = [];
  const channel: RelayChannel = {
    post: (message) => sent.push(message),
    listen: (listener) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
  };
  return { ...channel, sent, send: (message: unknown) => listeners.forEach((listener) => listener(message)) };
}

/**
 * 테스트가 붙인 화면. 끝나면 떼어 두더지(Burrow)의 깜빡임 타이머를 멈춘다.
 * 떼지 않으면 jsdom이 정리된 뒤 타이머가 React를 깨워 `window is not defined`가 난다(CI에서만 가끔).
 */
const mounted: (() => void)[] = [];

afterEach(() => {
  act(() => mounted.splice(0).forEach((unmount) => unmount()));
  document.body.replaceChildren();
});

function terminalState(lines: TerminalLine[]): TerminalViewState {
  return {
    finishedDrops: [],
    openedDetail: null,
    itemCount: 34,
    lines,
    input: "",
    selection: [],
    processingCount: 0,
    isOffline: false,
    revising: null,
    mole: null,
    limits: { handoffInstant: 5, handoffFirstPage: 10, importMax: 200, uploadMaxMegabytes: 20 },
  };
}

/**
 * 앱 채널 스토어에 터미널 화면(`s1`)을 올리고 상태를 그린다. Swift가 보낸 것처럼 메시지를 넣고,
 * 어댑터가 Swift로 보낸 액션 메시지를 모은다.
 */
function mountAdapter(
  held: DroppedFile[] = [],
  lines: TerminalLine[] = [],
  dropChannel?: RelayChannel,
  onStatus?: (status: { itemCount: number; selectionCount: number }) => void,
) {
  const received: { op: string; screenId?: string; action?: unknown }[] = [];
  const store = createChannelStore(
    (message) => received.push(JSON.parse(message)),
    (message) => {
      throw new Error(message);
    },
  );
  const hold = vi.fn((_files: readonly File[]) => held);
  const host = document.createElement("section");
  document.body.append(host);
  const root = createRoot(host);
  const views = { Terminal: terminalView({ files: { hold }, dropChannel, onStatus }) };
  act(() => root.render(<ChannelTree store={store} views={views} />));
  mounted.push(() => root.unmount());
  const swift = (message: object) => act(() => store.send(JSON.stringify({ v: 1, ...message })));
  swift({ op: "mount", screenId: "s1", feature: "Terminal" });
  swift({ op: "render", screenId: "s1", state: terminalState(lines) });
  /** 화면 id별로 어댑터가 보낸 액션. */
  const actions = (screenId = "s1") =>
    received.filter((message) => message.op === "action" && message.screenId === screenId).map((message) => message.action);
  // 붙여 넣기·놓기는 순수 뷰가 받는다. 이벤트는 뷰가 그린 화면에 보낸다.
  const screen = host.querySelector(".gt-terminal")!;
  return { screen, actions, hold, swift, host };
}

function pasteEvent(text: string): Event {
  const event = new Event("paste", { bubbles: true, cancelable: true });
  return Object.assign(event, { clipboardData: { getData: () => text } });
}

function dragEvent(type: "dragover" | "drop", files: File[]): Event {
  const event = new Event(type, { bubbles: true, cancelable: true });
  return Object.assign(event, { dataTransfer: { files, types: files.length > 0 ? ["Files"] : ["text/plain"] } });
}

describe("터미널 화면 어댑터", () => {
  it("더보기있는목록이있을때_더보기를누르면_moreRequested를보내는지", () => {
    // given
    const { screen, actions } = mountAdapter([], [{ kind: "recentList", items: [], hasMore: true, total: null, period: null }]);
    const more = Array.from(screen.querySelectorAll("button")).find((button) => button.textContent?.includes("더 보기"));

    // when
    act(() => more?.click());

    // then
    expect(actions()).toEqual([{ kind: "moreRequested" }]);
  });

  it("화면이붙어있을때_글을붙여넣으면_그글을pasted로보내는지", () => {
    // given
    const { screen, actions } = mountAdapter();

    // when
    screen.dispatchEvent(pasteEvent("https://example.com/pay"));

    // then
    expect(actions()).toEqual([{ kind: "pasted", text: "https://example.com/pay" }]);
  });

  it("클립보드에글이없을때_붙여넣으면_아무것도보내지않는지", () => {
    // given
    const { screen, actions } = mountAdapter();

    // when
    screen.dispatchEvent(pasteEvent(""));

    // then
    expect(actions()).toEqual([]);
  });

  it("파일을끌어왔을때_화면에놓으면_쥔파일값을filesDropped로보내고브라우저기본동작을막는지", () => {
    // given
    const held = [{ id: "f1", name: "결제.pdf", size: 8 }];
    const { screen, actions, hold } = mountAdapter(held);
    const file = new File(["%PDF-1.7"], "결제.pdf");
    const drop = dragEvent("drop", [file]);

    // when
    screen.dispatchEvent(drop);

    // then
    expect(hold).toHaveBeenCalledWith([file]);
    expect(actions()).toEqual([{ kind: "filesDropped", files: held }]);
    expect(drop.defaultPrevented).toBe(true);
  });

  it("파일을끌고있을때_화면위를지나면_놓을수있게기본동작을막는지", () => {
    // given
    const { screen } = mountAdapter();
    const dragOver = dragEvent("dragover", [new File(["x"], "a.md")]);

    // when
    screen.dispatchEvent(dragOver);

    // then
    expect(dragOver.defaultPrevented).toBe(true);
  });

  it("파일이아닌것을끌어왔을때_화면에놓으면_아무것도보내지않는지", () => {
    // given
    const { screen, actions, hold } = mountAdapter();

    // when
    screen.dispatchEvent(dragEvent("drop", []));

    // then
    expect(hold).not.toHaveBeenCalled();
    expect(actions()).toEqual([]);
  });

  it("데스크톱두더지가파일과글을넘기면_요청id와함께코어에넘기는지", () => {
    // given: 두더지 창이 BroadcastChannel로 보낸 저장 요청(DSK-002, ADR-0019)
    const held: DroppedFile[] = [{ id: "f1", name: "a.pdf", size: 1 }];
    const channel = relayChannel();
    const { actions, hold } = mountAdapter(held, [], channel);
    const file = new File(["a"], "a.pdf");

    // when
    channel.send({ type: "save", id: "1", item: { kind: "files", files: [file] } });
    channel.send({ type: "save", id: "2", item: { kind: "text", text: "https://example.com/a" } });

    // then
    expect(hold).toHaveBeenCalledWith([file]);
    expect(actions()).toEqual([
      { kind: "relayedDrop", id: "1", files: held },
      { kind: "relayedPaste", id: "2", text: "https://example.com/a" },
    ]);
    expect(channel.sent).toContainEqual({ type: "ack", id: "1" });
  });

  it("화면상태가오면_자료수와고른수를데스크톱두더지에알리는지", () => {
    // given: 두더지에 마우스를 올리면 자료 수·고른 수를 보인다(DSK-001 규칙 9)
    const onStatus = vi.fn();

    // when
    mountAdapter([], [], undefined, onStatus);

    // then
    expect(onStatus).toHaveBeenCalledWith({ itemCount: 34, selectionCount: 0 });
  });

  it("보관함탭이터미널자리에있을때_보관함을처음열면_보관함화면에open을보내는지", () => {
    // given: Swift가 보관함 화면을 터미널의 archive 자리에 올렸다(TerminalSlot)
    const { host, actions, swift } = mountAdapter();
    swift({ op: "mount", screenId: "s2", feature: "Archive", parentId: "s1", slot: "archive" });
    swift({ op: "render", screenId: "s2", state: { archive: null } });
    const archiveTab = Array.from(host.querySelectorAll("nav button")).find((button) => button.textContent?.includes("보관함"));

    // when
    act(() => (archiveTab as HTMLButtonElement | undefined)?.click());

    // then
    expect(actions("s2")).toEqual([{ kind: "open" }]);
    expect(actions("s1")).toEqual([]);
  });
});
