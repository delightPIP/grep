import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { FinishedDrop } from "../../support/view-state";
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

/** 코어가 낸 결과. [id]는 두더지가 보낸 요청 id다. */
function finished(id: string, result: FinishedDrop["result"]): FinishedDrop {
  return { id, result };
}

beforeEach(() => {
  vi.useFakeTimers();
});

afterEach(() => {
  vi.useRealTimers();
});

describe("두더지에 놓은 것을 빠른 창 코어로 넘기기(DSK-002, ADR-0019)", () => {
  it("빠른창이로그인되어있을때_파일두개를넘기면_id와함께코어에넘기고코어가합친결과를돌려주는지", async () => {
    // given
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.png")];

    // when
    const result = requestSave(mole, { kind: "files", files });
    const id = sink.files.mock.calls[0][0] as string;
    receiver.onFinished([finished("다른 요청", null)]);
    receiver.onFinished([finished(id, { saved: 1, already: 1, inTrash: 0, alreadyNumbers: [1], inTrashNumbers: [], failures: [], failedFileNames: [] })]);

    // then
    expect(sink.files).toHaveBeenCalledWith(id, [expect.any(File), expect.any(File)]);
    await expect(result).resolves.toEqual({ kind: "done", saved: 1, already: 1, inTrash: 0, failed: 0, alreadyNumbers: [1], inTrashNumbers: [], failures: [], failedFileNames: [] });
  });

  it("결과를기다리는중에받는쪽화면이내려가면_두더지에받을수없음으로답하는지", async () => {
    // given: 저장 중에 세션이 끝나면 터미널 화면이 내려가고, 코어의 결과는 더 오지 않는다
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);
    const result = requestSave(mole, { kind: "text", text: "https://a.test" });

    // when
    receiver.stop();

    // then
    await expect(result).resolves.toEqual({ kind: "unavailable" });
  });

  it("글을넘기면_붙여넣기로저장하고실패를세는지", async () => {
    // given
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);

    // when
    const result = requestSave(mole, { kind: "text", text: "https://example.com/a" });
    const id = sink.text.mock.calls[0][0] as string;
    const failure = { kind: "unsupportedFormat", fileExtension: "exe" } as const;
    receiver.onFinished([finished(id, { saved: 0, already: 0, inTrash: 0, alreadyNumbers: [], inTrashNumbers: [], failures: [failure], failedFileNames: [] })]);

    // then
    expect(sink.text).toHaveBeenCalledWith(id, "https://example.com/a");
    await expect(result).resolves.toEqual({ kind: "done", saved: 0, already: 0, inTrash: 0, failed: 1, alreadyNumbers: [], inTrashNumbers: [], failures: [failure], failedFileNames: [] });
  });

  it("코어가결과없이답하면_쓸수없음을돌려주는지", async () => {
    // given: 빠른 창의 로그인이 끝났다
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);

    // when
    const result = requestSave(mole, { kind: "text", text: "글" });
    receiver.onFinished([finished(sink.text.mock.calls[0][0] as string, null)]);

    // then
    await expect(result).resolves.toEqual({ kind: "unavailable" });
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

  it("코어가답하지않을때_넘기면_모두응답없음으로돌려주는지", async () => {
    // given
    const [mole, quick] = channelPair();
    new DropReceiver(quick, { files: vi.fn(), text: vi.fn() });
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.pdf")];

    // when
    const result = requestSave(mole, { kind: "files", files });
    vi.advanceTimersByTime(2 * 90_000);

    // then
    await expect(result).resolves.toEqual({
      kind: "done", saved: 0, already: 0, inTrash: 0, failed: 2, alreadyNumbers: [], failures: [{ kind: "timedOut" }, { kind: "timedOut" }],
    });
  });

  it("파일두개를차례로저장하는중일때_180초가되기직전에코어가답하면_응답없음이아니라그결과를돌려주는지", async () => {
    // given: 파일은 하나씩 저장하고 한 개에 길게는 80초가 걸린다. 놓은 개수 × 90초를 기다린다(DSK-002 값)
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);
    const files = [new File(["a"], "a.pdf"), new File(["b"], "b.pdf")];

    // when
    const result = requestSave(mole, { kind: "files", files });
    vi.advanceTimersByTime(2 * 90_000 - 1);
    receiver.onFinished([finished(sink.files.mock.calls[0][0] as string, { saved: 2, already: 0, inTrash: 0, alreadyNumbers: [], inTrashNumbers: [], failures: [], failedFileNames: [] })]);

    // then
    await expect(result).resolves.toEqual({ kind: "done", saved: 2, already: 0, inTrash: 0, failed: 0, alreadyNumbers: [], inTrashNumbers: [], failures: [], failedFileNames: [] });
  });

  it("글하나를넘겼을때_90초가되기직전에코어가답하면_그결과를돌려주고90초에는응답없음으로돌려주는지", async () => {
    // given
    const [mole, quick] = channelPair();
    const sink = { files: vi.fn(), text: vi.fn() };
    const receiver = new DropReceiver(quick, sink);

    // when
    const answered = requestSave(mole, { kind: "text", text: "글" });
    vi.advanceTimersByTime(90_000 - 1);
    receiver.onFinished([finished(sink.text.mock.calls[0][0] as string, { saved: 1, already: 0, inTrash: 0, alreadyNumbers: [], inTrashNumbers: [], failures: [], failedFileNames: [] })]);
    const unanswered = requestSave(mole, { kind: "text", text: "다른 글" });
    vi.advanceTimersByTime(90_000);

    // then
    await expect(answered).resolves.toEqual({ kind: "done", saved: 1, already: 0, inTrash: 0, failed: 0, alreadyNumbers: [], inTrashNumbers: [], failures: [], failedFileNames: [] });
    await expect(unanswered).resolves.toEqual({
      kind: "done", saved: 0, already: 0, inTrash: 0, failed: 1, alreadyNumbers: [], failures: [{ kind: "timedOut" }],
    });
  });
});
