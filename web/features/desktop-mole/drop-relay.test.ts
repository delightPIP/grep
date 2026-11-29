import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { TerminalLine } from "../../support/view-state";
import { DropReceiver, requestSave, type RelayChannel } from "./drop-relay";

/**
 * 같은 이름의 채널 두 개가 서로에게만 메시지를 전한다(BroadcastChannel은 보낸 쪽 자신에게는 오지 않는다).
 * jsdom의 File은 structuredClone되지 않아 메시지를 그대로 넘긴다. 실제 BroadcastChannel은 File을 복제한다.
 */
function channelPair(): [RelayChannel, RelayChannel] {
  const listeners: [Set<(m: unknown) => void>, Set<(m: unknown) => void>] = [new Set(), new Set()];
  const make = (mine: number): RelayChannel => ({
    post: (message) => listeners[1 - mine].forEach((listener) => listener(message)),
    listen: (listener) => {
      listeners[mine].add(listener);
      return () => listeners[mine].delete(listener);
    },
  });
  return [make(0), make(1)];
}

const item = { number: 1 } as never;
const saved: TerminalLine = { kind: "saved", item };
const already: TerminalLine = { kind: "alreadySaved", item };
const failed: TerminalLine = {
  kind: "saveFailed",
  reason: { kind: "unsupportedFormat", fileExtension: "exe" },
  recovery: { kind: "file", name: "a.exe" },
};
const other: TerminalLine = { kind: "prompt", text: "최근" } as TerminalLine;

beforeEach(() => {
  vi.useFakeTimers();
});

afterEach(() => {
  vi.useRealTimers();
});

describe("두더지에 놓은 것을 빠른 창 코어로 넘기기(DSK-002, ADR-0019)", () => {
  it("빠른창이로그인되어있을때_파일두개를넘기면_코어에넘기고결과줄을세어돌려주는지", async () => {
    // given
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);
    receiver.onLines([other]);
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.png")];

    // when
    const result = requestSave(mole, { kind: "files", files });
    receiver.onLines([other, saved]);
    receiver.onLines([other, saved, other, already]);

    // then
    expect(sink.files).toHaveBeenCalledWith([expect.any(File), expect.any(File)]);
    await expect(result).resolves.toEqual({ kind: "done", saved: 1, already: 1, inTrash: 0, failed: 0, alreadyNumbers: [1], failures: [] });
  });

  it("글을넘기면_붙여넣기로저장하고실패줄을세는지", async () => {
    // given
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);
    receiver.onLines([]);

    // when
    const result = requestSave(mole, { kind: "text", text: "https://example.com/a" });
    receiver.onLines([failed]);

    // then
    expect(sink.text).toHaveBeenCalledWith("https://example.com/a");
    await expect(result).resolves.toEqual({ kind: "done", saved: 0, already: 0, inTrash: 0, failed: 1, alreadyNumbers: [], failures: [{ kind: "unsupportedFormat", fileExtension: "exe" }] });
  });

  it("받는쪽이없을때_넘기면_기다리다가쓸수없음을돌려주는지", async () => {
    // given: 빠른 창이 로그인 전이라 받는 쪽이 없다
    const [mole] = channelPair();

    // when
    const result = requestSave(mole, { kind: "text", text: "글" });
    vi.advanceTimersByTime(3000);

    // then
    await expect(result).resolves.toEqual({ kind: "unavailable" });
  });

  it("결과줄이다오지않을때_넘기면_받은만큼세고나머지는실패로돌려주는지", async () => {
    // given
    const [mole, quick] = channelPair();
    const receiver = new DropReceiver(quick, { files: vi.fn(), text: vi.fn() });
    receiver.onLines([]);
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.pdf")];

    // when
    const result = requestSave(mole, { kind: "files", files });
    receiver.onLines([saved]);
    vi.advanceTimersByTime(30000);

    // then
    await expect(result).resolves.toEqual({ kind: "done", saved: 1, already: 0, inTrash: 0, failed: 1, alreadyNumbers: [], failures: [{ kind: "timedOut" }] });
  });
});
