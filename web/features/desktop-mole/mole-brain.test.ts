import { describe, expect, it, vi } from "vitest";
import { MoleBrainHost, relayMoleBrain, type MoleEventMessage, type MoleOutput } from "./mole-brain";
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

describe("빠른 창 core가 뜨기 전에 온 시작 소식(DSK-001 규칙 8, DSK-003 규칙 4)", () => {
  const reply = () => vi.fn((event: string) => JSON.stringify(output(JSON.parse(event).type)));

  it("빠른창core가아직없을때_첫실행소식을보내면_core가뜬뒤에넘기고카드를받는지", () => {
    // given
    const [mole, quick] = pairedChannels();
    const brain = relayMoleBrain(mole);
    const cards: MoleOutput[] = [];
    brain.listen((received) => cards.push(received));

    // when: 두더지 창이 먼저 떠서 소식을 보내고, 빠른 창 core는 나중에 뜬다
    brain.send({ type: "autostartEnabled" });
    const handle = reply();
    new MoleBrainHost(quick, handle).announce();

    // then
    expect(handle.mock.calls.map(([event]) => JSON.parse(event))).toEqual([{ type: "autostartEnabled" }]);
    expect(cards).toEqual([output("autostartEnabled")]);
  });

  it("첫실행과단축키실패소식을쥐고있을때_core가뜨면_온차례대로넘기는지", () => {
    // given: DSK-003 규칙 4. 첫 실행 카드가 먼저다
    const [mole, quick] = pairedChannels();
    const brain = relayMoleBrain(mole);
    brain.send({ type: "autostartEnabled" });
    brain.send({ type: "shortcutFailed", reason: "다른 앱이 쓰는 중" });

    // when
    const handle = reply();
    new MoleBrainHost(quick, handle).announce();

    // then
    expect(handle.mock.calls.map(([event]) => JSON.parse(event).type)).toEqual(["autostartEnabled", "shortcutFailed"]);
  });

  it("빠른창core가아직없을때_단축키실패소식을보내면_core가뜬뒤에넘기는지", () => {
    // given
    const [mole, quick] = pairedChannels();
    const brain = relayMoleBrain(mole);

    // when
    brain.send({ type: "shortcutFailed", reason: "이미 쓰는 중" });
    const handle = reply();
    new MoleBrainHost(quick, handle).announce();

    // then
    expect(handle.mock.calls.map(([event]) => JSON.parse(event))).toEqual([
      { type: "shortcutFailed", reason: "이미 쓰는 중" },
    ]);
  });

  it("빠른창core가먼저떠있을때_두더지창이뜨면_시작소식을바로넘기는지", () => {
    // given: 두더지 창만 다시 불러온 경우. 빠른 창의 알림은 이미 지나갔다
    const [mole, quick] = pairedChannels();
    const handle = reply();
    new MoleBrainHost(quick, handle).announce();
    const brain = relayMoleBrain(mole);

    // when
    brain.send({ type: "autostartEnabled" });

    // then
    expect(handle).toHaveBeenCalledTimes(1);
  });

  it("빠른창을다시불러왔을때_core가다시뜨면_넘긴소식을또넘기지않는지", () => {
    // given
    const [mole, quick] = pairedChannels();
    const brain = relayMoleBrain(mole);
    brain.send({ type: "autostartEnabled" });
    const handle = reply();
    const host = new MoleBrainHost(quick, handle);
    host.announce();

    // when
    host.announce();

    // then
    expect(handle).toHaveBeenCalledTimes(1);
  });

  it("빠른창core가아직없을때_마우스올림소식을보내면_core가뜬뒤에넘기지않는지", () => {
    // given: 그때의 일이라 나중에 카드를 띄우면 안 되는 소식
    const [mole, quick] = pairedChannels();
    const brain = relayMoleBrain(mole);

    // when
    brain.send({ type: "hover", entering: true });
    const handle = reply();
    new MoleBrainHost(quick, handle).announce();

    // then
    expect(handle).not.toHaveBeenCalled();
  });
});
