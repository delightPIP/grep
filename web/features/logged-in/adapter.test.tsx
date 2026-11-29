import { act } from "react";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { LoggedInScreenHandle } from "../../support/swift";
import type { BridgedLoggedInState } from "../../support/bridge-state";
import type { DroppedFile } from "../../support/view-state";
import type { RelayChannel } from "../desktop-mole/drop-relay";
import { LoggedInAdapter } from "./adapter";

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
 * 어댑터는 떼는 함수가 없어, 빈 자리에 다시 붙여 앞 화면의 루트를 내린다(ReactScreen.mount).
 */
const mounted: (() => void)[] = [];

afterEach(() => {
  act(() => mounted.splice(0).forEach((unmount) => unmount()));
  document.body.replaceChildren();
});

function mountAdapter(
  held: DroppedFile[] = [],
  lines: BridgedLoggedInState["lines"] = [],
  dropChannel?: RelayChannel,
  onStatus?: (status: { itemCount: number; selectionCount: number }) => void,
) {
  const handle = {
    inputChanged: vi.fn(),
    submitted: vi.fn(),
    pasted: vi.fn(),
    filesDropped: vi.fn(),
    moreRequested: vi.fn(),
    samplesRequested: vi.fn(),
    reviseSubmitted: vi.fn(),
    reviseCancelled: vi.fn(),
    archiveOpen: vi.fn(),
    archiveSelect: vi.fn(),
    archiveMore: vi.fn(),
    archivePeriod: vi.fn(),
    settingsOpen: vi.fn(),
    release: vi.fn(),
  } satisfies LoggedInScreenHandle;
  const hold = vi.fn((_files: readonly File[]) => held);
  const host = document.createElement("section");
  document.body.append(host);
  const adapter = new LoggedInAdapter({ hold }, dropChannel, onStatus);
  adapter.mount(host, handle);
  mounted.push(() => adapter.mount(document.createElement("div"), handle));
  act(() =>
    adapter.render({ itemCount: 34, lines, input: "", selection: [], processingCount: 0, isOffline: false }),
  );
  // 붙여 넣기·놓기는 순수 뷰가 받는다. 이벤트는 뷰가 그린 화면에 보낸다.
  const screen = host.querySelector(".gt-terminal")!;
  return { screen, handle, hold };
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
    const { screen, handle } = mountAdapter([], [{ kind: "recentList", items: [], hasMore: true }]);
    const more = Array.from(screen.querySelectorAll("button")).find((button) => button.textContent?.includes("더 보기"));

    // when
    act(() => more?.click());

    // then
    expect(handle.moreRequested).toHaveBeenCalledTimes(1);
  });

  it("화면이붙어있을때_글을붙여넣으면_그글을pasted로보내는지", () => {
    // given
    const { screen, handle } = mountAdapter();

    // when
    screen.dispatchEvent(pasteEvent("https://example.com/pay"));

    // then
    expect(handle.pasted).toHaveBeenCalledWith("https://example.com/pay");
  });

  it("클립보드에글이없을때_붙여넣으면_아무것도보내지않는지", () => {
    // given
    const { screen, handle } = mountAdapter();

    // when
    screen.dispatchEvent(pasteEvent(""));

    // then
    expect(handle.pasted).not.toHaveBeenCalled();
  });

  it("파일을끌어왔을때_화면에놓으면_쥔파일값을filesDropped로보내고브라우저기본동작을막는지", () => {
    // given
    const held = [{ id: "f1", name: "결제.pdf", size: 8 }];
    const { screen, handle, hold } = mountAdapter(held);
    const file = new File(["%PDF-1.7"], "결제.pdf");
    const drop = dragEvent("drop", [file]);

    // when
    screen.dispatchEvent(drop);

    // then
    expect(hold).toHaveBeenCalledWith([file]);
    expect(handle.filesDropped).toHaveBeenCalledWith(held);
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
    const { screen, handle, hold } = mountAdapter();

    // when
    screen.dispatchEvent(dragEvent("drop", []));

    // then
    expect(hold).not.toHaveBeenCalled();
    expect(handle.filesDropped).not.toHaveBeenCalled();
  });

  it("데스크톱두더지가파일과글을넘기면_터미널에놓기·붙여넣기와같은코어경로로넘기는지", () => {
    // given: 두더지 창이 BroadcastChannel로 보낸 저장 요청(DSK-002, ADR-0019)
    const held: DroppedFile[] = [{ id: "f1", name: "a.pdf", size: 1 }];
    const channel = relayChannel();
    const { handle, hold } = mountAdapter(held, [], channel);
    const file = new File(["a"], "a.pdf");

    // when
    channel.send({ type: "save", id: "1", item: { kind: "files", files: [file] } });
    channel.send({ type: "save", id: "2", item: { kind: "text", text: "https://example.com/a" } });

    // then
    expect(hold).toHaveBeenCalledWith([file]);
    expect(handle.filesDropped).toHaveBeenCalledWith(held);
    expect(handle.pasted).toHaveBeenCalledWith("https://example.com/a");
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
});
