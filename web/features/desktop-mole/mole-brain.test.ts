import { describe, expect, it, vi } from "vitest";
import { MoleBrainHost, type MoleEventMessage, type MoleOutput } from "./mole-brain";
import type { RelayChannel } from "./drop-relay";

function pairedChannels(): [RelayChannel & { sent: unknown[] }, RelayChannel & { sent: unknown[] }] {
  const listeners: Array<Set<(message: unknown) => void>> = [new Set(), new Set()];
  const make = (mine: 0 | 1) => {
    const sent: unknown[] = [];
    return {
      sent,
      post: (message: unknown) => {
        sent.push(message);
        listeners[1 - mine].forEach((listener) => listener(message));
      },
      listen: (listener: (message: unknown) => void) => {
        listeners[mine].add(listener);
        return () => listeners[mine].delete(listener);
      },
    };
  };
  return [make(0), make(1)];
}

const output = (title: string): MoleOutput => ({
  card: { id: 1, tone: "info", title, detail: [], buttons: [], pressOpensQuick: false, closeAfterMs: null },
  effects: [],
});

describe("두더지 판단을 빠른 창 core에 묻기(ADR-0020)", () => {
  it("두더지창이소식을보내면_core에넘기고결과를되돌려보내는지", () => {
    // given
    const [mole, quick] = pairedChannels();
    const handle = vi.fn((_event: string) => JSON.stringify(output("받음")));
    new MoleBrainHost(quick, handle);
    const event: MoleEventMessage = { type: "hover", entering: true };

    // when
    mole.post({ type: "event", event });

    // then
    expect(handle).toHaveBeenCalledWith(JSON.stringify(event));
    expect(quick.sent).toEqual([{ type: "output", output: output("받음") }]);
  });

  it("빠른창이자료수를알리면_core에상태소식으로넘기고결과를두더지에보내는지", () => {
    // given: DSK-001 규칙 9
    const [, quick] = pairedChannels();
    const handle = vi.fn((_event: string) => JSON.stringify({ card: null, effects: [] }));
    const host = new MoleBrainHost(quick, handle);

    // when
    host.statusChanged({ itemCount: 34, selectionCount: 2 });

    // then
    expect(JSON.parse(handle.mock.calls[0][0])).toEqual({ type: "status", itemCount: 34, selectionCount: 2 });
    expect(quick.sent).toEqual([{ type: "output", output: { card: null, effects: [] } }]);
  });

  it("두더지쪽메시지가아니면_core를부르지않는지", () => {
    // given
    const [mole, quick] = pairedChannels();
    const handle = vi.fn((_event: string) => "{}");
    new MoleBrainHost(quick, handle);

    // when
    mole.post({ type: "output", output: output("x") });
    mole.post("엉뚱한 것");

    // then
    expect(handle).not.toHaveBeenCalled();
  });
});
